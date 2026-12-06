# OmniForge - Full-Modal Private Data Annotation Platform

A fully local, privacy-first data annotation platform with AI-assisted pre-annotation for text, image, and audio. Built around Label Studio plus local model inference on a single consumer GPU.

![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)
![Python 3.10](https://img.shields.io/badge/Python-3.10-blue)
![Docker](https://img.shields.io/badge/Docker-Enabled-blue)
![GPU](https://img.shields.io/badge/VRAM-8GB-green)

---

## What's inside

This repo contains the **working code** behind the platform, not just a description of it:

| Layer | Contents | Lines |
|---|---|---|
| `backend/` | Three Label Studio ML backends (text / image / audio) | ~410 |
| `backend/integration/` | Label Studio wiring & DB repair scripts | ~370 |
| `scripts/wsl/` | Linux-side launchers, model manager, deploy scripts | ~520 |
| `scripts/windows/` | Startup, switching, diagnostics, watchdog | ~560 |
| `tools/` | E2E tests, health probes, network verification | ~450 |
| `docs/` | Upgrade log, deployment guide, integration guide | — |

**~2,300 lines total.** Every script here ran on real hardware.

---

## Quick Start

**Prerequisites**: Windows 11 + WSL2 (Ubuntu), Docker, NVIDIA GPU (tested on RTX 4060 Laptop 8GB).

```text
1. Create conda env:  conda create -n ls_ml python=3.10 -y
2. Install deps:      pip install -r backend/my_image_backend/requirements.txt
3. Start platform:    scripts\windows\start_all.bat
4. Start AI backend:  scripts\windows\ai-manager.bat  (choose vision or text)
5. Open browser:      http://<LAN-IP>:18080
```

---

## AI Pipelines

All three run as [Label Studio ML Backends](https://labelstud.io/guide/ml.html) — Gunicorn + Flask, OpenAI-compatible where applicable.

### Text — Qwopus3.5-4B-Coder-MTP

| | |
|---|---|
| Engine | llama.cpp (OpenAI-compatible API) |
| Port | 8400 |
| Context | 96K |
| VRAM | ~6.6 GB |
| Throughput | 63 tok/s measured |
| Fallback | Ollama `qwen2.5:7b-instruct-q4_K_M` |

Serves text classification and customer-service reply pre-annotation. Thinking content is returned in a separate `reasoning_content` field, so the `content` field stays clean for annotation.

### Image — YOLO26m

| | |
|---|---|
| Engine | Ultralytics |
| Port | 9091 |
| Classes | COCO 80 (mapped to project labels) |
| VRAM | ~1.5 GB |
| Confidence | 0.15 (annotation favours recall over precision) |

**Key workaround**: reads images directly from disk (`~/label_studio_data/media/...`) instead of fetching over HTTP. This bypasses Label Studio's 401 on internal image URLs.

### Audio — faster-whisper-large-v3

| | |
|---|---|
| Engine | CTranslate2 (CUDA float16) |
| Port | 9092 |
| Size | 3.09 GB |
| VRAM | ~2.5 GB |
| Params | `beam_size=5, best_of=5, language=zh` |

Falls back through `cuda/float16` → `cuda/int8_float32` → `cpu/int8` if the GPU is unavailable.

---

## VRAM Strategy

Measured on an 8 GB RTX 4060 Laptop:

| Combination | VRAM | Result |
|---|---|---|
| image + audio | 4579 MiB | ✅ coexists |
| text alone | 5648 MiB | ✅ |
| all three | > 8 GB | ❌ OOM |

So the manager exposes two modes:

```bash
./ai-manager.sh vision   # yolo26m + whisper-large-v3 together
./ai-manager.sh text     # Qwopus exclusive (stops the others)
./ai-manager.sh stop
./ai-manager.sh status
```

---

## Project Structure

```text
OmniForge/
├── backend/
│   ├── my_text_backend/            # Qwopus / Ollama, port 8400
│   │   ├── model.py
│   │   ├── model_text_qwopus.py    # llama.cpp variant
│   │   └── model_ollama_fixed.py   # Ollama fallback
│   ├── my_image_backend/           # YOLO26m, port 9091
│   │   ├── model.py
│   │   └── model_yolo26.py
│   ├── my_audio_backend/           # faster-whisper-large-v3, port 9092
│   │   ├── model.py
│   │   ├── model_whisper_large.py
│   │   └── model_whisper_fixed.py
│   ├── integration/                # ⭐ Label Studio wiring
│   │   ├── fix_ml_backends.py      # 127.0.0.1 -> 172.17.0.1 + backup
│   │   ├── link_backends.py        # project <-> backend association
│   │   ├── fix_gateway.py
│   │   ├── fix_via_container.sh
│   │   ├── ls_api.py               # REST API wrapper
│   │   ├── ls_inspect.py           # read-only DB inspection
│   │   └── ls_token.py             # JWT acquisition
│   └── .env.example
├── scripts/
│   ├── wsl/
│   │   ├── ai-manager.sh           # vision / text / stop / status
│   │   ├── start-local-model.sh    # llama.cpp launcher with VRAM guard
│   │   ├── deploy-yolo26.sh
│   │   ├── deploy-whisper-large.sh
│   │   ├── deploy-text.sh
│   │   ├── install-ai-services.sh
│   │   ├── start-detached.sh       # setsid wrapper (survives session exit)
│   │   ├── keepalive.sh
│   │   ├── upgrade-yolo.sh
│   │   ├── stop-backends.sh
│   │   └── launch-backend.sh
│   └── windows/
│       ├── start_all.bat           # platform: WSL + container + keepalive
│       ├── stop_all.bat
│       ├── ai-manager.bat          # AI backend menu
│       ├── switch-backend.ps1
│       ├── show-urls.ps1           # prints current LAN / ZeroTier URLs
│       ├── setup-firewall.ps1      # opens 18080
│       ├── ls-daemon.ps1           # watchdog: restarts container if it dies
│       └── probe.ps1               # TCP probe that bypasses system proxy
├── tools/
│   ├── e2e_image.py                # end-to-end: image pre-annotation
│   ├── e2e_audio.py                # end-to-end: audio transcription
│   ├── test_predict.py
│   ├── test_no_think.py            # verify reasoning_content separation
│   ├── check_text_empty.py
│   ├── depcheck.py
│   ├── raw_resp.py
│   ├── verify_lan.ps1              # LAN reachability
│   ├── verify_zerotier.ps1
│   ├── final_verify.ps1            # full stack check
│   ├── hairpin_test.ps1            # NAT hairpin behaviour
│   ├── manual_test.ps1
│   ├── verify_vision_audio.sh
│   └── verify_from_container.sh
└── docs/
    ├── UPGRADE-2026-12.md          # upgrade log with measurements
    ├── DEPLOYMENT.md               # ⭐ zero-to-working guide
    └── LABEL-STUDIO-INTEGRATION.md # ⭐ the part that actually blocks people
```

---

## Network Architecture

```
Browser (team)
    ↓
<LAN-IP>:18080          ← netsh portproxy (kernel-level)
    ↓
127.0.0.1:18082         ← Docker port mapping
    ↓
container :8080         ← Label Studio
```

**Why the extra hop**: WSL containers have no listening socket on the Windows side. `localhost:18080` works because WSL forwards it internally — but that forward is loopback-only and never binds a real NIC, so the LAN cannot reach it.

`netsh portproxy` gives Windows a genuine `0.0.0.0:18080` listener. Rules persist in the registry across reboots.

> ⚠️ Do **not** implement this as a user-mode TCP forwarder (PowerShell/C#). Measured 8 s per request vs 0.008 s for portproxy — a 1000× regression that makes the browser hang.

### LAN vs ZeroTier

- **Same Wi-Fi** → `http://<LAN-IP>:18080`, nothing to install
- **Remote** → ZeroTier; the other side must install the client, join the network, and be authorised in my.zerotier.com

The LAN IP changes when you switch networks, so `show-urls.ps1` prints the current addresses each time you run it.

---

## Wiring Backends into Label Studio

**Full walkthrough: [docs/LABEL-STUDIO-INTEGRATION.md](docs/LABEL-STUDIO-INTEGRATION.md)**

Two rows in the SQLite database matter:

```sql
-- backend address
ml_mlbackend

-- project ↔ backend link (empty by default!)
ml_models_modelinterface_associated_projects
```

**Critical**: inside the container, `127.0.0.1` points at the container itself, not the host. Use the docker0 gateway:

```bash
docker exec label-studio curl -s http://172.17.0.1:9091/health
# {"model_class":"YoloImagePreannotator","status":"UP"}
```

The DB is owned by `1001:root`, so edits must happen inside the container:

```bash
docker cp backend/integration/fix_ml_backends.py label-studio:/tmp/
docker exec label-studio python /tmp/fix_ml_backends.py

docker cp backend/integration/link_backends.py label-studio:/tmp/
docker exec label-studio python /tmp/link_backends.py
```

### Diagnostic helpers

```bash
# read-only: what's the current state?
docker cp backend/integration/ls_inspect.py label-studio:/tmp/
docker exec label-studio python /tmp/ls_inspect.py

# end-to-end: does pre-annotation actually work?
docker cp tools/e2e_image.py label-studio:/tmp/
docker exec label-studio python /tmp/e2e_image.py
```

---

## Process Management

`nohup cmd &` does **not** survive the WSL session — the process dies when the `wsl.exe` call returns. Use:

```bash
setsid bash -c "your_command" > log 2>&1 < /dev/null &
disown
```

`setsid` creates a new session, detaching from the parent process group. Verified to survive overnight.

`systemctl --user` was tried and rejected: the DBus socket at `/run/user/1000/bus` is absent in this WSL setup.

---

## Known Limitations

- **SQLite** is the database. Fine for shift-based teams; migrate to PostgreSQL before running many annotators concurrently.
- **Backend ports 8400 / 9091 / 9092 have no authentication.** Any host on the LAN can call them. Never expose them to the public internet.
- **Single GPU.** One modality set at a time (text exclusive, or image + audio together).
- **COCO-only image classes.** Custom classes (e.g. industrial defects) require retraining.
- **Label Studio 1.23** disabled legacy API tokens; use JWT or edit the DB directly.

---

## Known Pitfalls

| Symptom | Cause | Fix |
|---|---|---|
| LAN can't reach, `localhost` works | WSL forward is loopback-only | `netsh portproxy` (see above) |
| Service "down" but actually fine | Stale `http_proxy` pointing at a dead port | Probe with `TcpClient`, or clear `ProxyEnable` |
| Container stops after a few minutes | WSL VM reclaimed when last session exits | `setsid` holder process |
| `'lse' is not recognized` in a `.bat` | UTF-8 BOM breaks `cmd` parsing | Keep `.bat` pure ASCII, no BOM |
| PowerShell ps1 garbled / syntax error | Missing BOM with Chinese text | Save `.ps1` as UTF-8 **with** BOM |
| Pre-annotate button missing | Backend not linked to project | Insert into `ml_models_modelinterface_associated_projects` |
| `curl -C -` hangs at 0 bytes | Resume flag on empty file | Drop `-C -` |
| Model download stalls | GitHub / HF blocked | Use a proxy or a domestic mirror |

---

## Related Work

- **[sd-forge-8gb-vram-setup](https://github.com/Alexander390370/sd-forge-8gb-vram-setup)** — Stable Diffusion on the same 8 GB card
- **[esp32-edge-ai-security](https://github.com/Alexander390370/esp32-edge-ai-security)** — edge AI on the hardware side
- **[esp32-pwm-fan-controller](https://github.com/Alexander390370/esp32-pwm-fan-controller)** — hardware-side firmware

---

Distributed under the MIT License.
