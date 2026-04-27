#!/usr/bin/env bash
# apply-settings.sh — Add marimo pair script permissions to ~/.claude/settings.json
#
# Safely merges the required Bash allow-rules without clobbering existing settings.
# Requires: jq
set -euo pipefail

SETTINGS="$HOME/.claude/settings.json"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Skills are installed project-locally by `npx skills add`
SKILLS_PATH="$PROJECT_ROOT/.agents/skills/marimo-pair"
# Fall back to global Claude skills location
if [[ ! -d "$SKILLS_PATH" ]]; then
    SKILLS_PATH="$HOME/.claude/skills/marimo-pair"
fi

if [[ ! -d "$SKILLS_PATH" ]]; then
    echo "ERROR: marimo-pair skill not found."
    echo "Run 'make skills' first."
    exit 1
fi

if ! command -v jq &>/dev/null; then
    echo "ERROR: jq is required. Install it with: brew install jq"
    exit 1
fi

DISCOVER="$SKILLS_PATH/scripts/discover-servers.sh"
EXECUTE="$SKILLS_PATH/scripts/execute-code.sh"
RULE_1="Bash(bash $DISCOVER *)"
RULE_2="Bash(bash $EXECUTE *)"

# Create settings file with empty structure if it doesn't exist
if [[ ! -f "$SETTINGS" ]]; then
    echo '{}' > "$SETTINGS"
fi

# Merge the two allow rules in (idempotent)
UPDATED=$(jq \
    --arg r1 "$RULE_1" \
    --arg r2 "$RULE_2" \
    '
    .permissions //= {}
    | .permissions.allow //= []
    | if (.permissions.allow | index($r1)) == null then .permissions.allow += [$r1] else . end
    | if (.permissions.allow | index($r2)) == null then .permissions.allow += [$r2] else . end
    ' \
    "$SETTINGS")

echo "$UPDATED" > "$SETTINGS"

echo "Updated $SETTINGS"
echo "  + $RULE_1"
echo "  + $RULE_2"
echo ""
echo "Claude Code will now allow marimo pair scripts without per-call prompts."
