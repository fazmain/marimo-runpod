# marimo + RunPod GPU research tooling
# ─────────────────────────────────────────────────────────────────────────────
# First time:   cp .env.example .env  →  add RUNPOD_API_KEY  →  make quickstart
# Every session: make connect  →  (work)  →  make disconnect
# ─────────────────────────────────────────────────────────────────────────────

SHELL := /bin/bash
.DEFAULT_GOAL := help

.PHONY: help quickstart create destroy deps connect disconnect sync pull setup status open ssh skills settings apply-settings

# ── load .env so make targets can use vars directly ───────────────────────────
-include .env
export

help:
	@echo ""
	@echo "  marimo + RunPod GPU Research Tooling"
	@echo "  ────────────────────────────────────────────────────────────"
	@echo "  First time:"
	@echo "    make quickstart  Create pod, install software, open browser"
	@echo ""
	@echo "  Pod lifecycle:"
	@echo "    make create      Create pod via RunPod API (auto SSH key)"
	@echo "    make destroy     Delete pod — stops all billing"
	@echo ""
	@echo "  Every session:"
	@echo "    make connect     SSH tunnel + start marimo on pod"
	@echo "    make disconnect  Close tunnel + stop marimo"
	@echo ""
	@echo "  File sync:"
	@echo "    make sync        Push local notebooks/ → pod"
	@echo "    make pull        Pull pod notebooks/ → local"
	@echo ""
	@echo "  Utilities:"
	@echo "    make deps        Check local tool dependencies"
	@echo "    make setup       Re-install uv + marimo on pod"
	@echo "    make status      Check if tunnel is alive"
	@echo "    make open        Open marimo in your browser"
	@echo "    make ssh         Open SSH shell on the pod"
	@echo "    make skills      Install marimo Claude Code skills"
	@echo "  ────────────────────────────────────────────────────────────"

quickstart:
	@bash scripts/quickstart.sh

create:
	@bash scripts/pod-create.sh

destroy:
	@bash scripts/pod-destroy.sh

deps:
	@bash scripts/check-deps.sh

setup:
	@bash scripts/pod-setup.sh

connect:
	@bash scripts/pod-connect.sh

disconnect:
	@bash scripts/pod-disconnect.sh

sync:
	@bash scripts/pod-sync.sh

pull:
	@bash scripts/pod-pull.sh

status:
	@if [ -f /tmp/runpod-tunnel.pid ] && kill -0 $$(cat /tmp/runpod-tunnel.pid) 2>/dev/null; then \
		echo "Tunnel UP  (PID $$(cat /tmp/runpod-tunnel.pid))"; \
		echo "marimo   : http://localhost:$${MARIMO_PORT:-2718}"; \
	else \
		echo "Tunnel DOWN — run 'make connect' to start"; \
	fi

open:
	@open "http://localhost:$${MARIMO_PORT:-2718}" 2>/dev/null || \
	 xdg-open "http://localhost:$${MARIMO_PORT:-2718}" 2>/dev/null || \
	 echo "Open http://localhost:$${MARIMO_PORT:-2718} in your browser"

ssh:
	@SSH_KEY_EXPANDED="$${SSH_KEY/#\~/${HOME}}"; \
	ssh -o StrictHostKeyChecking=accept-new \
	    -i "$$SSH_KEY_EXPANDED" \
	    -p "$${POD_SSH_PORT}" \
	    root@"$${POD_SSH_HOST}"

skills:
	@echo "Installing marimo Claude Code skills..."
	npx skills add marimo-team/skills
	npx skills add marimo-team/marimo-pair
	@echo ""
	@echo "Skills installed. Run 'make settings' to authorize them in Claude Code."

settings:
	@SKILLS_PATH="$$(ls -d ~/.claude/skills/marimo-pair 2>/dev/null || echo '')"; \
	if [ -z "$$SKILLS_PATH" ]; then \
		echo "marimo-pair skill not found. Run 'make skills' first."; exit 1; \
	fi; \
	DISCOVER="$$SKILLS_PATH/scripts/discover-servers.sh"; \
	EXECUTE="$$SKILLS_PATH/scripts/execute-code.sh"; \
	echo "Add these to ~/.claude/settings.json under permissions.allow:"; \
	echo ""; \
	echo "  \"Bash(bash $$DISCOVER *)\""; \
	echo "  \"Bash(bash $$EXECUTE *)\""; \
	echo ""; \
	echo "Or run: make apply-settings"

apply-settings:
	@bash scripts/apply-settings.sh
