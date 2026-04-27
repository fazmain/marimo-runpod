# marimo + RunPod

Run AI/ML research notebooks in [marimo](https://marimo.io) on a RunPod GPU — with [Claude Code](https://claude.ai/code) driving your experiments via the [marimo pair](https://github.com/marimo-team/marimo-pair) skill.

Your Mac runs Claude Code locally. The GPU lives on RunPod. An SSH tunnel makes the remote marimo server appear at `localhost:2718`, so all the marimo skills work without modification.

```
Mac (Claude Code + marimo skills)
  │
  │  SSH tunnel → localhost:2718 ↔ pod:2718
  │  rsync      → /workspace/notebooks/
  │
RunPod Pod (RTX 4090 / A100)
  └── marimo server + your Python env (uv)
```

---

## Prerequisites

- A [RunPod account](https://www.runpod.io) with billing set up
- Your RunPod API key (Settings → API Keys)
- macOS or Linux with: `curl`, `jq`, `rsync`, `ssh`

Install the only non-standard dep on Mac:
```bash
brew install jq
```

---

## Quickstart

```bash
git clone <this-repo>
cd marimo-runpod
cp .env.example .env          # then open .env and add your RUNPOD_API_KEY
make quickstart
```

`make quickstart` will:
1. Check local dependencies
2. Generate an SSH key (if you don't have one)
3. Create a RunPod pod with GPU via the API — no clicking in the UI
4. Wait for the pod to be assigned a public IP
5. Install `uv` and `marimo` on the pod
6. Open an SSH tunnel to the pod
7. Open marimo in your browser

That's it. You're ready to research.

---

## Daily Workflow

```bash
make connect      # open tunnel + start marimo on pod
make sync         # push local notebooks/ → pod (before a session)
# work in marimo / let Claude Code drive experiments
make pull         # pull results back locally (after a session)
make disconnect   # close tunnel (pod stays running, disk is billed)
```

---

## Stopping vs. Destroying

| Command | What happens | Cost |
|---------|-------------|------|
| `make disconnect` | Closes local tunnel, stops marimo. Pod is still running on RunPod. | GPU billed per minute |
| (RunPod console) Stop pod | Pod is paused. GPU freed. | Disk storage billed |
| `make destroy` | **Deletes the pod entirely.** All data outside `/workspace` is gone. | No charge |

Your notebooks in `/workspace` persist as long as the pod exists. When you `make destroy` and `make create` again, run `make sync` to push them back.

---

## GPU Options

The default is an **RTX 4090** (~$0.74/hr), good for LLM inference and moderate training. To use a different GPU, add it to `.env` before running `make create`:

```bash
# .env
RUNPOD_API_KEY=rp_xxxx
GPU_TYPE=NVIDIA A100 80GB PCIe
VOLUME_GB=100
```

Common GPU type strings:
- `NVIDIA GeForce RTX 4090` (default)
- `NVIDIA A100 80GB PCIe`
- `NVIDIA H100 80GB HBM3`

---

## Claude Code Skills

This repo ships with the following marimo skills for Claude Code, installed in `.agents/skills/`:

| Skill | What it does |
|-------|-------------|
| `marimo-pair` | Drive a live marimo session — create cells, run code, inspect variables |
| `marimo-notebook` | Create well-structured marimo notebooks |
| `implement-paper` | Implement a research paper as a notebook |
| `auto-paper-demo` | Auto-generate a paper demo notebook |
| `implement-paper-auto` | Fully automated paper implementation |
| `jupyter-to-marimo` | Convert Jupyter notebooks |
| `streamlit-to-marimo` | Convert Streamlit apps |
| `anywidget-generator` | Generate custom interactive widgets |
| `wasm-compatibility` | Make notebooks run in the browser (WASM) |
| `marimo-batch` | Run notebooks in batch/headless mode |

To re-install or add skills:
```bash
make skills
make apply-settings   # authorizes marimo pair in Claude Code
```

---

## All Commands

```
make quickstart    First-time: create pod, install, connect, open browser
make create        Create a pod via RunPod API
make destroy       Delete pod — zero billing after this
make connect       SSH tunnel + start marimo
make disconnect    Tear down tunnel
make sync          Push notebooks/ → pod
make pull          Pull notebooks/ ← pod
make status        Check if tunnel is alive
make open          Open marimo in browser
make ssh           SSH shell on the pod
make deps          Check local dependencies
make setup         Re-install uv + marimo on pod
make skills        Install/update marimo Claude Code skills
make apply-settings Authorize marimo pair in ~/.claude/settings.json
```

---

## How It Works

marimo pair's discovery scripts connect to `http://localhost:2718`. The SSH tunnel (`pod-connect.sh`) maps that to the marimo server running on the RunPod pod. The skills work identically to a local session — they just happen to execute on a GPU thousands of miles away.

Pod creation uses the [RunPod REST API](https://rest.runpod.io/v1/docs). The SSH public key is injected via the `SSH_PUBLIC_KEY` environment variable — no manual key registration needed.
