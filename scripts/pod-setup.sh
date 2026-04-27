#!/usr/bin/env bash
# pod-setup.sh — One-time software setup on a fresh pod.
#
# Run this after creating a new pod if the on_start.sh script didn't auto-run,
# or if you need to re-install marimo after a full pod reset.
#
# Usage: ./scripts/pod-setup.sh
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

SSH_KEY_EXPANDED="${SSH_KEY/#\~/$HOME}"
SSH_OPTS="-o StrictHostKeyChecking=accept-new -o ServerAliveInterval=30"

echo "Running one-time setup on pod $POD_SSH_HOST:$POD_SSH_PORT..."

# Upload and run the on_start.sh script on the pod
scp $SSH_OPTS \
    -i "$SSH_KEY_EXPANDED" \
    -P "$POD_SSH_PORT" \
    "$SCRIPT_DIR/../runpod/on_start.sh" \
    root@"$POD_SSH_HOST":/tmp/on_start.sh

ssh $SSH_OPTS \
    -i "$SSH_KEY_EXPANDED" \
    -p "$POD_SSH_PORT" \
    root@"$POD_SSH_HOST" \
    "bash /tmp/on_start.sh"

echo ""
echo "Setup complete. Run 'make connect' to start working."
