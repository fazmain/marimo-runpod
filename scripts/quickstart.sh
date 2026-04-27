#!/usr/bin/env bash
# quickstart.sh — Full first-time setup in one command.
#
# Prerequisites:
#   • .env file with RUNPOD_API_KEY set
#   • curl, jq, rsync, ssh installed (this script checks)
#
# Usage: ./scripts/quickstart.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

step() {
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "  $1"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

step "1/6  Checking local dependencies"
bash "$SCRIPT_DIR/check-deps.sh"

step "2/6  Installing marimo Claude Code skills"
if [[ ! -d "$SCRIPT_DIR/../.agents/skills/marimo-pair" ]]; then
    npx skills add marimo-team/skills marimo-team/marimo-pair --yes
    bash "$SCRIPT_DIR/apply-settings.sh"
else
    echo "  Skills already installed — skipping."
fi

step "3/6  Creating RunPod pod"
bash "$SCRIPT_DIR/pod-create.sh"

step "4/6  Installing software on pod (uv + marimo)"
bash "$SCRIPT_DIR/pod-setup.sh"

step "5/6  Opening SSH tunnel + starting marimo"
bash "$SCRIPT_DIR/pod-connect.sh"

step "6/6  Opening marimo in browser"

# Re-source .env to get the final MARIMO_PORT
ENV_FILE="$SCRIPT_DIR/../.env"
set -a; source "$ENV_FILE"; set +a
MARIMO_PORT="${MARIMO_PORT:-2718}"

sleep 1  # brief pause so marimo server is ready

if command -v open &>/dev/null; then
    open "http://localhost:$MARIMO_PORT"
elif command -v xdg-open &>/dev/null; then
    xdg-open "http://localhost:$MARIMO_PORT"
else
    echo "  Open http://localhost:$MARIMO_PORT in your browser."
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Setup complete! marimo is running on your RunPod GPU."
echo ""
echo "  marimo UI : http://localhost:$MARIMO_PORT"
echo ""
echo "  Useful commands:"
echo "    make sync        push local notebooks → pod"
echo "    make pull        pull pod notebooks → local"
echo "    make disconnect  stop tunnel (pod keeps running)"
echo "    make destroy     delete pod (stops all billing)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
