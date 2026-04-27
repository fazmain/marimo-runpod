#!/bin/bash
# RunPod pod startup script
# Paste the contents of this file into the "On Start Script" field when creating your pod.
# It installs uv and marimo into /workspace so they persist across pod restarts.
set -e

LOG=/workspace/setup.log
exec > >(tee -a "$LOG") 2>&1

echo "=== marimo-runpod on_start.sh ==="
echo "Started at: $(date)"

# ── marimo (into system Python so torch/cuda are available in notebooks) ─────
if ! python3 -c "import marimo" 2>/dev/null; then
    echo "Installing marimo into system Python..."
    pip3 install -q marimo
fi

# ── system tools ─────────────────────────────────────────────────────────────
if ! command -v rsync &>/dev/null; then
    echo "Installing rsync..."
    apt-get update -q && apt-get install -y -q rsync
fi

# ── workspace layout ─────────────────────────────────────────────────────────
mkdir -p /workspace/notebooks

echo "=== Setup complete at: $(date) ==="
echo "marimo version: $(marimo --version 2>/dev/null || echo 'not found')"
