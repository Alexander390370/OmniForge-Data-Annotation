#!/bin/bash
# start-local-model.sh - launch local models on 8GB VRAM
#
# Two models (both Qwen3.5-4B, both multimodal with mmproj):
#   qwopus   - Qwopus3.5-4B-Coder-MTP  (censored, tool calls, 96K)  port 8400
#   heretic  - Qwen3.5-4B-Heretic      (uncensored, 96K, vision)    port 8420
#
# Config: 96K context + q4_0 KV cache + mmproj -> ~6.6GB VRAM, ~1.3GB headroom.
#   Measured: 128K hits 7.3GB/8GB and OOMs when the desktop is busy.
#   96K is the safe ceiling for this 8GB card.
#
# VISION: mmproj is required for image input. Without -mm the model is text-only.
#
# REASONING CONTROL (important):
#   Qwen3.5 thinking loops can run away. --reasoning-budget caps them.
#     qwopus  : no cap needed (stops naturally around 600 chars)
#     heretic : budget 400 (stops at ~1500 chars, reasoning intact)
#
# Usage:
#   ./start-local-model.sh qwopus    # port 8400
#   ./start-local-model.sh heretic   # port 8420
#   ./start-local-model.sh stop      # stop everything
#   ./start-local-model.sh status    # show what is running
#
# Only ONE model at a time on 8GB VRAM.

set -e

# Model directory: override with OMNIFORGE_MODELS env var
MODELS="${OMNIFORGE_MODELS:-/mnt/c/Users/$USER/Documents/deepseek-harness/default-workspace/models}"
LLAMA_DIR=/home/alxai/bonsai/llama-prism-b10743-adfffbe
NV=/home/alxai/miniconda3/envs/dsh-bonsai/lib/python3.11/site-packages/nvidia

export LD_LIBRARY_PATH="$NV/cublas/lib:$NV/cuda_runtime/lib:$NV/cuda_nvrtc/lib:/usr/lib/wsl/lib:$LLAMA_DIR"

QWOPUS_MODEL="$MODELS/Qwopus3.5-4B-Coder-MTP-Q4_K_M.gguf"
QWOPUS_MM="$MODELS/Qwopus3.5-4B-Coder-MTP.mmproj-F32.gguf"
HERETIC_MODEL="$MODELS/Qwen35-4B-Heretic-Q4_K_M.gguf"
HERETIC_MM="$MODELS/Qwen3.5-4B-heretic.mmproj-Q8_0.gguf"

CTX=98304           # 96K. 128K (131072) OOMs on this 8GB card under load.
BUDGET_MSG="Stop thinking and give the final answer now."

start_model() {
    local name=$1 model=$2 port=$3 budget=$4 mmproj=$5
    if [ ! -f "$model" ]; then
        echo "ERROR: model not found: $model"
        return 1
    fi
    local mmargs=()
    if [ -n "$mmproj" ] && [ -f "$mmproj" ]; then
        mmargs=(-mm "$mmproj")
        echo "  vision: $(basename "$mmproj")"
    else
        echo "  WARNING: mmproj missing -> text only"
    fi
    echo "Starting $name on port $port (ctx=$CTX) ..."
    cd "$LLAMA_DIR"

    local extra=()
    if [ -n "$budget" ]; then
        extra=(--reasoning-budget "$budget" --reasoning-budget-message "$BUDGET_MSG")
        echo "  reasoning budget: $budget tokens"
    fi

    setsid nohup ./llama-server \
        -m "$model" \
        "${mmargs[@]}" \
        --host 0.0.0.0 --port "$port" \
        -ngl 99 -fa on -c "$CTX" \
        --cache-type-k q4_0 --cache-type-v q4_0 \
        --parallel 1 --fit off --jinja --no-warmup \
        "${extra[@]}" \
        --alias "$name" \
        > "/home/alxai/bonsai/${name}.log" 2>&1 < /dev/null &
    disown

    for i in $(seq 1 40); do
        sleep 3
        if curl -sf -m 2 "http://127.0.0.1:${port}/v1/models" >/dev/null 2>&1; then
            echo "  ready on :$port"
            return 0
        fi
    done
    echo "  ERROR: did not become ready in 120s"
    tail -5 "/home/alxai/bonsai/${name}.log"
    return 1
}

case "${1:-}" in
    qwopus)  start_model qwopus4b  "$QWOPUS_MODEL"  8400 ""  "$QWOPUS_MM" ;;
    heretic) start_model heretic4b "$HERETIC_MODEL" 8420 400 "$HERETIC_MM" ;;
    stop)
        pkill -f "llama-server.*84" 2>/dev/null || true
        sleep 3
        echo "stopped"
        ;;
    status)
        nvidia-smi --query-gpu=memory.used,memory.free --format=csv,noheader
        for p in 8400 8420; do
            if curl -sf -m 2 "http://127.0.0.1:$p/v1/models" >/dev/null 2>&1; then
                echo "  :$p online"
            fi
        done
        ;;
    *)
        echo "usage: $0 {qwopus|heretic|stop|status}"
        exit 1
        ;;
esac