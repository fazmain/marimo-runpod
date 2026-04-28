---
name: runpod-marimo-ops
description: Operate this repository's RunPod and marimo workflow safely using Makefile targets and scripts. Use when working in this repo, managing pod lifecycle, syncing notebooks, troubleshooting connect/tunnel issues, or when asked how to run/create/destroy pods.
---

# RunPod Marimo Ops

Use this skill when acting in the `marimo` repository so operations follow the project's expected workflow and safety rules.

## What this repository does

- Local machine orchestrates a remote RunPod GPU pod.
- marimo runs on the pod, forwarded to local `http://localhost:${MARIMO_PORT:-2718}`.
- Notebook files sync between local `notebooks/` and remote `/workspace/notebooks`.

## Source of truth

- Use `Makefile` targets as the public interface.
- Under the hood, targets call scripts in `scripts/`.
- Runtime configuration/state lives in `.env` (do not print secrets).

## Safe operating rules

1. Never run `make destroy` unless user explicitly requests destruction.
2. Before cost-impacting actions (`create`, `destroy`), restate intent in one sentence.
3. Never expose `RUNPOD_API_KEY` or full secret values in output.
4. Treat `.env` as mutable state written by scripts; do not hand-edit runtime fields unless fixing corruption.
5. Prefer non-destructive checks first: `make status`, then `make connect` / `make disconnect`.
6. On macOS, keep shell compatibility in mind (Bash 3.2 constraints).

## Standard workflows

### First-time setup

1. Ensure `.env` exists (from `.env.example`) and `RUNPOD_API_KEY` is set.
2. Run `make deps`.
3. Run `make quickstart`.
4. Verify with `make status` and confirm marimo URL opens.

### Daily working loop

1. `make connect`
2. `make sync`
3. Work in notebook session
4. `make pull`
5. `make disconnect`

### Full teardown

1. Confirm user explicitly wants teardown.
2. Run `make destroy`.
3. Confirm pod fields were cleared from `.env` and billing stop message appeared.

## Make target map

- `make quickstart`: end-to-end bootstrap (deps, create, setup, connect, open).
- `make create`: create pod and write pod connection fields into `.env`.
- `make setup`: install/verify tools on pod.
- `make connect`: start remote marimo and local SSH tunnel.
- `make sync`: push local notebooks to pod.
- `make pull`: pull notebooks back from pod.
- `make disconnect`: stop tunnel / remote marimo process.
- `make destroy`: permanently delete pod and stop billing.
- `make status`: show tunnel health.
- `make open`: open local marimo URL.
- `make ssh`: open SSH shell into pod.

## Troubleshooting playbook

### `make connect` fails

- Run `make status`.
- Check required `.env` pod fields (`POD_ID`, `POD_SSH_HOST`, `POD_SSH_PORT`, `SSH_KEY`).
- If pod metadata is missing, run `make create` then `make setup`.

### Tunnel appears down

- Run `make status`.
- Re-run `make connect`.
- If PID file is stale, run `make disconnect` then `make connect`.

### `make destroy` shell errors on macOS

- Prefer Bash 3.2-compatible syntax in scripts.
- Avoid Bash 4-only expansions like `${var,,}`.

## Agent behavior in this repo

- Explain what command you are about to run and why.
- Use smallest action that makes forward progress.
- After lifecycle commands, report outcome and next recommended command.
