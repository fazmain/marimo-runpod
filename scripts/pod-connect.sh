#!/usr/bin/env bash
# pod-connect.sh — Start marimo on RunPod and open an SSH tunnel to localhost.
#
# After this script exits successfully:
#   • marimo is running on the pod at port $MARIMO_PORT
#   • localhost:$MARIMO_PORT tunnels to pod:$MARIMO_PORT
#   • Claude Code's marimo pair skill can discover the session automatically
#
# Usage: ./scripts/pod-connect.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"

# ── load .env ────────────────────────────────────────────────────────────────
if [[ ! -f "$ENV_FILE" ]]; then
    echo "ERROR: .env not found. Copy .env.example → .env and fill it in."
    exit 1
fi
# shellcheck disable=SC1090
set -a; source "$ENV_FILE"; set +a

# ── validate required vars ───────────────────────────────────────────────────
: "${POD_SSH_HOST:?Set POD_SSH_HOST in .env}"
: "${POD_SSH_PORT:?Set POD_SSH_PORT in .env}"
: "${SSH_KEY:?Set SSH_KEY in .env}"
: "${MARIMO_PORT:=2718}"
: "${WORKSPACE:=/workspace}"

SSH_KEY_EXPANDED="${SSH_KEY/#\~/$HOME}"
TUNNEL_PID_FILE="/tmp/runpod-tunnel.pid"
SSH_BASE=(-o StrictHostKeyChecking=accept-new -o ServerAliveInterval=30 -o ServerAliveCountMax=6 -i "$SSH_KEY_EXPANDED" -p "$POD_SSH_PORT")

# ── check for existing tunnel ─────────────────────────────────────────────────
if [[ -f "$TUNNEL_PID_FILE" ]]; then
    OLD_PID=$(cat "$TUNNEL_PID_FILE")
    if kill -0 "$OLD_PID" 2>/dev/null; then
        echo "Tunnel already running (PID $OLD_PID). Run 'make disconnect' first."
        exit 0
    else
        rm -f "$TUNNEL_PID_FILE"
    fi
fi

echo "Connecting to pod at $POD_SSH_HOST:$POD_SSH_PORT..."

# ── upload a startup script and run it on the pod ────────────────────────────
# Avoids all quoting issues with inline SSH commands.
REMOTE_START=$(cat <<SCRIPT
#!/bin/bash
MARIMO_BIN=\$(command -v marimo 2>/dev/null || echo "/usr/local/bin/marimo")
pkill -f 'marimo edit' 2>/dev/null || true
sleep 1
mkdir -p ${WORKSPACE}/notebooks
nohup "\$MARIMO_BIN" edit \\
    --no-token \\
    --port ${MARIMO_PORT} \\
    --host 127.0.0.1 \\
    ${WORKSPACE}/notebooks \\
    > ${WORKSPACE}/marimo.log 2>&1 &
sleep 3
MPID=\$(pgrep -f "marimo edit" | head -1)
echo "marimo PID: \${MPID:-not found}"
cat ${WORKSPACE}/marimo.log
SCRIPT
)

echo "Starting marimo on the pod..."
echo "$REMOTE_START" | ssh "${SSH_BASE[@]}" root@"$POD_SSH_HOST" 'bash -s'

echo ""
echo "Waiting for marimo to settle..."
sleep 2

# ── open SSH tunnel ───────────────────────────────────────────────────────────
echo "Opening SSH tunnel: localhost:$MARIMO_PORT → pod:$MARIMO_PORT"
ssh "${SSH_BASE[@]}" \
    -N \
    -o ExitOnForwardFailure=yes \
    -L "${MARIMO_PORT}:127.0.0.1:${MARIMO_PORT}" \
    root@"$POD_SSH_HOST" &

TUNNEL_PID=$!
echo "$TUNNEL_PID" > "$TUNNEL_PID_FILE"

# give it a moment to establish
sleep 2

if ! kill -0 "$TUNNEL_PID" 2>/dev/null; then
    echo "ERROR: SSH tunnel failed to start."
    rm -f "$TUNNEL_PID_FILE"
    exit 1
fi

echo ""
echo "Connected!"
echo "  marimo UI  : http://localhost:$MARIMO_PORT"
echo "  Tunnel PID : $TUNNEL_PID"
echo ""
echo "Use 'make open' to open the browser, or 'make disconnect' to shut down."
