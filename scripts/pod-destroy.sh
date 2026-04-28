#!/usr/bin/env bash
# pod-destroy.sh — Permanently delete the RunPod pod (stops all billing).
#
# This is different from 'make disconnect', which just closes the tunnel.
# A stopped pod still incurs disk storage charges. A destroyed pod does not.
#
# Usage: ./scripts/pod-destroy.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"
RUNPOD_API="https://rest.runpod.io/v1"

if [[ ! -f "$ENV_FILE" ]]; then
    echo "No .env file found — nothing to destroy."
    exit 0
fi
set -a; source "$ENV_FILE"; set +a

: "${RUNPOD_API_KEY:?RUNPOD_API_KEY is not set in .env}"

if [[ -z "${POD_ID:-}" ]]; then
    echo "No POD_ID in .env — nothing to destroy."
    exit 0
fi

echo "Destroying pod $POD_ID..."
echo "WARNING: All data NOT in /workspace will be lost."
echo ""
read -rp "Confirm destroy? [y/N] " CONFIRM
# macOS ships Bash 3.2, so avoid ${var,,} (Bash 4+ only).
if [[ "$(printf '%s' "$CONFIRM" | tr '[:upper:]' '[:lower:]')" != "y" ]]; then
    echo "Aborted."
    exit 0
fi

# ── close tunnel first (best-effort) ─────────────────────────────────────────
TUNNEL_PID_FILE="/tmp/runpod-tunnel.pid"
if [[ -f "$TUNNEL_PID_FILE" ]]; then
    TUNNEL_PID=$(cat "$TUNNEL_PID_FILE")
    kill "$TUNNEL_PID" 2>/dev/null || true
    rm -f "$TUNNEL_PID_FILE"
    echo "SSH tunnel closed."
fi

# ── delete pod via API ────────────────────────────────────────────────────────
HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" \
    -X DELETE \
    -H "Authorization: Bearer $RUNPOD_API_KEY" \
    "$RUNPOD_API/pods/$POD_ID")

if [[ "$HTTP_STATUS" != "200" && "$HTTP_STATUS" != "204" ]]; then
    echo "WARNING: API returned HTTP $HTTP_STATUS. The pod may already be gone or check the RunPod console."
fi

# ── remove connection details from .env ───────────────────────────────────────
sed -i.bak \
    -e 's|^POD_ID=.*|POD_ID=|' \
    -e 's|^POD_SSH_HOST=.*|POD_SSH_HOST=|' \
    -e 's|^POD_SSH_PORT=.*|POD_SSH_PORT=|' \
    "$ENV_FILE"
rm -f "${ENV_FILE}.bak"

echo ""
echo "Pod $POD_ID destroyed."
echo "Billing for GPU and disk has stopped."
echo "Run 'make create' to provision a new pod."
