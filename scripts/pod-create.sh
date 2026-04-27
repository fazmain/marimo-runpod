#!/usr/bin/env bash
# pod-create.sh — Create a RunPod GPU pod via the REST API.
#
# What it does:
#   1. Generates an SSH key if one doesn't exist
#   2. Creates a pod with SSH_PUBLIC_KEY injected (no manual RunPod UI needed)
#   3. Polls until the pod is assigned a public IP and SSH port
#   4. Writes POD_ID, POD_SSH_HOST, POD_SSH_PORT back into .env
#
# Only RUNPOD_API_KEY is required in .env.
# All other values have sensible defaults; override in .env if needed.
#
# Usage: ./scripts/pod-create.sh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/../.env"
RUNPOD_API="https://rest.runpod.io/v1"

# ── load .env ────────────────────────────────────────────────────────────────
if [[ ! -f "$ENV_FILE" ]]; then
    echo "ERROR: .env not found."
    echo "Create it with: echo 'RUNPOD_API_KEY=your_key_here' > .env"
    exit 1
fi
set -a; source "$ENV_FILE"; set +a

: "${RUNPOD_API_KEY:?RUNPOD_API_KEY is not set in .env}"

# ── defaults (override via .env) ──────────────────────────────────────────────
GPU_TYPE="${GPU_TYPE:-NVIDIA GeForce RTX 4090}"
GPU_COUNT="${GPU_COUNT:-1}"
VOLUME_GB="${VOLUME_GB:-50}"
CONTAINER_DISK_GB="${CONTAINER_DISK_GB:-20}"
POD_IMAGE="${POD_IMAGE:-runpod/pytorch:2.4.0-py3.11-cuda12.4.1-devel-ubuntu22.04}"
POD_NAME="${POD_NAME:-marimo-research}"
SSH_KEY="${SSH_KEY:-~/.ssh/runpod_ed25519}"
SSH_KEY_EXPANDED="${SSH_KEY/#\~/$HOME}"

# ── check for existing pod ────────────────────────────────────────────────────
if grep -q "^POD_ID=.\+" "$ENV_FILE" 2>/dev/null; then
    EXISTING_ID=$(grep "^POD_ID=" "$ENV_FILE" | cut -d= -f2 | tr -d ' ')
    echo "A pod is already configured in .env (POD_ID=$EXISTING_ID)."
    echo "Run 'make destroy' first to delete it, or 'make connect' to reconnect."
    exit 1
fi

# ── SSH key ───────────────────────────────────────────────────────────────────
if [[ ! -f "$SSH_KEY_EXPANDED" ]]; then
    echo "Generating SSH key at $SSH_KEY_EXPANDED..."
    ssh-keygen -t ed25519 -C "runpod-marimo" -f "$SSH_KEY_EXPANDED" -N ""
    echo "SSH key generated."
fi

SSH_PUBLIC_KEY=$(cat "${SSH_KEY_EXPANDED}.pub")

# ── create pod ────────────────────────────────────────────────────────────────
echo "Creating pod..."
echo "  Image    : $POD_IMAGE"
echo "  Volume   : ${VOLUME_GB}GB at /workspace"
echo "  Disk     : ${CONTAINER_DISK_GB}GB container"
echo ""

# Ordered fallback list — if GPU_TYPE is set, try it first, then fall through
# to progressively cheaper/available alternatives.
GPU_FALLBACK_LIST=(
    "$GPU_TYPE"
    "NVIDIA RTX 2000 Ada Generation"
    "NVIDIA RTX A4000"
    "NVIDIA RTX A4500"
    "NVIDIA RTX 4000 Ada Generation"
    "NVIDIA RTX A5000"
    "NVIDIA L4"
    "NVIDIA GeForce RTX 3090"
)
# Deduplicate (keep first occurrence) — bash 3 compatible
GPU_TRY_LIST=()
for g in "${GPU_FALLBACK_LIST[@]}"; do
    already=0
    if [[ ${#GPU_TRY_LIST[@]} -gt 0 ]]; then
        for existing in "${GPU_TRY_LIST[@]}"; do
            [[ "$g" == "$existing" ]] && already=1 && break
        done
    fi
    [[ "$already" -eq 0 ]] && GPU_TRY_LIST+=("$g")
done

RESPONSE=""
CHOSEN_GPU=""
for GPU_TRY in "${GPU_TRY_LIST[@]}"; do
    echo "  Trying GPU: $GPU_TRY..."
    PAYLOAD=$(jq -n \
        --arg name       "$POD_NAME" \
        --arg image      "$POD_IMAGE" \
        --arg gpu        "$GPU_TRY" \
        --argjson gpuCnt "$GPU_COUNT" \
        --argjson vol    "$VOLUME_GB" \
        --argjson disk   "$CONTAINER_DISK_GB" \
        --arg pubkey     "$SSH_PUBLIC_KEY" \
        '{
            cloudType: "SECURE",
            name: $name,
            imageName: $image,
            gpuTypeIds: [$gpu],
            gpuCount: $gpuCnt,
            volumeInGb: $vol,
            containerDiskInGb: $disk,
            volumeMountPath: "/workspace",
            ports: ["22/tcp"],
            env: { PUBLIC_KEY: $pubkey }
        }')

    RESPONSE=$(curl -s -X POST \
        -H "Authorization: Bearer $RUNPOD_API_KEY" \
        -H "Content-Type: application/json" \
        "$RUNPOD_API/pods" \
        -d "$PAYLOAD")

    if echo "$RESPONSE" | jq -e '.error' &>/dev/null; then
        ERR=$(echo "$RESPONSE" | jq -r '.error')
        echo "    → $ERR — trying next option"
        continue
    fi
    CHOSEN_GPU="$GPU_TRY"
    break
done

if [[ -z "$CHOSEN_GPU" ]]; then
    echo ""
    echo "ERROR: No GPUs available from the fallback list. Check RunPod availability or try again later."
    exit 1
fi

echo "  GPU      : $CHOSEN_GPU (x$GPU_COUNT)"

POD_ID=$(echo "$RESPONSE" | jq -r '.id // empty')
if [[ -z "$POD_ID" ]]; then
    echo "ERROR: Could not extract pod ID from response:"
    echo "$RESPONSE" | jq .
    exit 1
fi

echo "Pod created: $POD_ID"
echo "Waiting for public IP and SSH port (this takes 1-3 minutes)..."

# ── poll for ready state ──────────────────────────────────────────────────────
TIMEOUT=300  # 5 minutes
ELAPSED=0
INTERVAL=5

while true; do
    POD_INFO=$(curl -s \
        -H "Authorization: Bearer $RUNPOD_API_KEY" \
        "$RUNPOD_API/pods/$POD_ID")

    PUBLIC_IP=$(echo "$POD_INFO" | jq -r '.publicIp // empty')
    SSH_PORT=$(echo "$POD_INFO"  | jq -r '.portMappings["22"] // empty')
    STATUS=$(echo "$POD_INFO"    | jq -r '.desiredStatus // "unknown"')

    if [[ -n "$PUBLIC_IP" && -n "$SSH_PORT" ]]; then
        echo ""
        echo "Pod IP assigned: $PUBLIC_IP:$SSH_PORT"
        break
    fi

    if [[ "$ELAPSED" -ge "$TIMEOUT" ]]; then
        echo ""
        echo "ERROR: Timed out waiting for pod after ${TIMEOUT}s."
        echo "Check the RunPod console for pod status."
        exit 1
    fi

    printf "\r  [%3ds] Status: %-12s  Waiting for IP..." "$ELAPSED" "$STATUS"
    sleep "$INTERVAL"
    ELAPSED=$((ELAPSED + INTERVAL))
done

# ── write connection details into .env ────────────────────────────────────────
# Update existing keys in-place, or append if they don't exist
update_env() {
    local key="$1" val="$2"
    if grep -q "^#\?${key}=" "$ENV_FILE" 2>/dev/null; then
        # Replace commented or uncommented line
        sed -i.bak "s|^#\?${key}=.*|${key}=${val}|" "$ENV_FILE"
    else
        echo "${key}=${val}" >> "$ENV_FILE"
    fi
}

update_env "POD_ID"       "$POD_ID"
update_env "POD_SSH_HOST" "$PUBLIC_IP"
update_env "POD_SSH_PORT" "$SSH_PORT"
update_env "SSH_KEY"      "$SSH_KEY"

rm -f "${ENV_FILE}.bak"

echo "Connection details written to .env."

# ── wait for SSH to actually accept our key ───────────────────────────────────
echo "Waiting for SSH to become available (startup scripts need to run)..."
SSH_READY=0
SSH_ATTEMPTS=30   # up to 5 minutes (30 × 10s)
SSH_KEY_EXPANDED_LOCAL="${SSH_KEY/#\~/$HOME}"

for ((i=1; i<=SSH_ATTEMPTS; i++)); do
    if ssh -o BatchMode=yes \
           -o ConnectTimeout=5 \
           -o StrictHostKeyChecking=accept-new \
           -o PasswordAuthentication=no \
           -i "$SSH_KEY_EXPANDED_LOCAL" \
           -p "$SSH_PORT" \
           root@"$PUBLIC_IP" \
           "exit 0" 2>/dev/null; then
        SSH_READY=1
        break
    fi
    printf "\r  [%2d/%d] SSH not ready yet, retrying in 10s..." "$i" "$SSH_ATTEMPTS"
    sleep 10
done

echo ""
if [[ "$SSH_READY" -eq 1 ]]; then
    echo "SSH is ready."
else
    echo "WARNING: SSH key auth not working yet after $((SSH_ATTEMPTS * 10))s."
    echo ""
    echo "The pod is created and connection details are in .env."
    echo "To fix SSH manually:"
    echo "  1. Open RunPod console → your pod → Connect → Web Terminal"
    echo "  2. Run: mkdir -p /root/.ssh && echo '$(cat "${SSH_KEY_EXPANDED_LOCAL}.pub")' >> /root/.ssh/authorized_keys && chmod 700 /root/.ssh && chmod 600 /root/.ssh/authorized_keys"
    echo "  3. Then run: make setup"
fi
