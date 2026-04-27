#!/usr/bin/env bash
# pod-sync.sh — Push local notebooks/ to the pod (local → remote).
#
# Usage: ./scripts/pod-sync.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"

if [[ ! -f "$ENV_FILE" ]]; then
    echo "ERROR: .env not found. Copy .env.example → .env and fill it in."
    exit 1
fi
# shellcheck disable=SC1090
set -a; source "$ENV_FILE"; set +a

: "${POD_SSH_HOST:?Set POD_SSH_HOST in .env}"
: "${POD_SSH_PORT:?Set POD_SSH_PORT in .env}"
: "${SSH_KEY:?Set SSH_KEY in .env}"
: "${WORKSPACE:=/workspace}"

SSH_KEY_EXPANDED="${SSH_KEY/#\~/$HOME}"
LOCAL_DIR="$SCRIPT_DIR/../notebooks/"
REMOTE_DIR="root@${POD_SSH_HOST}:${WORKSPACE}/notebooks/"

echo "Syncing notebooks → pod..."
echo "  $LOCAL_DIR → $REMOTE_DIR"

rsync -avz --progress \
    --exclude '__pycache__/' \
    --exclude '*.pyc' \
    --exclude '.DS_Store' \
    -e "ssh -i $SSH_KEY_EXPANDED -p $POD_SSH_PORT -o StrictHostKeyChecking=accept-new" \
    "$LOCAL_DIR" \
    "$REMOTE_DIR"

echo "Sync complete."
