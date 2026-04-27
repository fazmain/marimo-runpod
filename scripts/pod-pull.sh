#!/usr/bin/env bash
# pod-pull.sh — Pull notebooks from the pod back to local (remote → local).
#
# Usage: ./scripts/pod-pull.sh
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
REMOTE_DIR="root@${POD_SSH_HOST}:${WORKSPACE}/notebooks/"
LOCAL_DIR="$SCRIPT_DIR/../notebooks/"

echo "Pulling notebooks ← pod..."
echo "  $REMOTE_DIR → $LOCAL_DIR"

rsync -avz --progress \
    --exclude '__pycache__/' \
    --exclude '*.pyc' \
    -e "ssh -i $SSH_KEY_EXPANDED -p $POD_SSH_PORT -o StrictHostKeyChecking=accept-new" \
    "$REMOTE_DIR" \
    "$LOCAL_DIR"

echo "Pull complete."
