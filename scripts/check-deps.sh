#!/usr/bin/env bash
# check-deps.sh — Verify all required local tools are installed.
set -euo pipefail

MISSING=()

check() {
    local cmd="$1"
    local brew_pkg="${2:-$1}"
    local apt_pkg="${3:-$1}"
    if ! command -v "$cmd" &>/dev/null; then
        echo "  MISSING: $cmd"
        if [[ "$(uname)" == "Darwin" ]]; then
            echo "    → brew install $brew_pkg"
        else
            echo "    → sudo apt-get install -y $apt_pkg"
        fi
        MISSING+=("$cmd")
    else
        echo "  OK: $cmd"
    fi
}

echo "Checking dependencies..."
check curl
check jq
check rsync
check ssh openssh

if [[ ${#MISSING[@]} -gt 0 ]]; then
    echo ""
    echo "Install the missing tools above, then re-run."
    exit 1
fi

echo ""
echo "All dependencies satisfied."
