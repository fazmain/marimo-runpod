#!/usr/bin/env bash
# pod-disconnect.sh — Tear down the SSH tunnel and stop marimo on the pod.
#
# Usage: ./scripts/pod-disconnect.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"
TUNNEL_PID_FILE="/tmp/runpod-tunnel.pid"

# ── kill local tunnel ─────────────────────────────────────────────────────────
if [[ -f "$TUNNEL_PID_FILE" ]]; then
    TUNNEL_PID=$(cat "$TUNNEL_PID_FILE")
    if kill -0 "$TUNNEL_PID" 2>/dev/null; then
        echo "Killing SSH tunnel (PID $TUNNEL_PID)..."
        kill "$TUNNEL_PID"
    else
        echo "Tunnel process $TUNNEL_PID not found (already dead)."
    fi
    rm -f "$TUNNEL_PID_FILE"
else
    echo "No tunnel PID file found. Nothing to kill locally."
fi

# ── stop marimo on pod (best-effort) ─────────────────────────────────────────
if [[ -f "$ENV_FILE" ]]; then
    # shellcheck disable=SC1090
    set -a; source "$ENV_FILE"; set +a
    SSH_KEY_EXPANDED="${SSH_KEY/#\~/$HOME}"
    SSH_OPTS="-o StrictHostKeyChecking=accept-new -o ConnectTimeout=10"

    echo "Stopping marimo on the pod..."
    ssh $SSH_OPTS \
        -i "$SSH_KEY_EXPANDED" \
        -p "$POD_SSH_PORT" \
        root@"$POD_SSH_HOST" \
        "pkill -f 'marimo edit' 2>/dev/null && echo 'marimo stopped' || echo 'marimo was not running'" \
        2>/dev/null || echo "Could not reach pod (it may already be stopped)."
fi

echo "Disconnected."
