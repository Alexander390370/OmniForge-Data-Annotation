#!/bin/bash
# 智能启动：根据显存自动决定能开几个后端
# 文本(Qwopus)需要 6.6GB，独占
# 图像(yolo) + 音频(whisper) 可共存

export XDG_RUNTIME_DIR="/run/user/$(id -u)"

free_mb() {
    nvidia-smi --query-gpu=memory.free --format=csv,noheader,nounits 2>/dev/null | head -1 | tr -d ' '
}

stop_all() {
    pkill -f 'llama-server' 2>/dev/null || true
    pkill -f 'gunicorn.*909' 2>/dev/null || true
    sleep 3
}

wait_port() {
    local port=$1
    local max=${2:-60}
    for i in $(seq 1 $max); do
        if ss -tln 2>/dev/null | grep -q ":$port "; then
            echo "  :$port ready (${i}s)"
            return 0
        fi
        sleep 1
    done
    echo "  :$port TIMEOUT"
    return 1
}

case "$1" in
  text)
    echo "[TEXT] Qwopus3.5-4B (exclusive, ~6.6GB)"
    stop_all
    echo "  空闲显存: $(free_mb) MiB"
    setsid bash -c "cd /home/alxai/bonsai && bash start-local-model.sh qwopus" \
        > /home/alxai/text_svc.log 2>&1 < /dev/null &
    disown 2>/dev/null || true
    wait_port 8400 90
    ;;

  vision)
    echo "[VISION] yolo26m + whisper-large-v3 (both fit in 8GB)"
    stop_all
    echo "  空闲显存: $(free_mb) MiB"

    setsid bash -c "source /home/alxai/miniconda3/etc/profile.d/conda.sh && conda activate ls_ml && cd /home/alxai/label-studio-ml-backend/my_yolo_backend && exec gunicorn -b 0.0.0.0:9091 wsgi:app --workers 1 --threads 2 --timeout 300" \
        > /home/alxai/image_svc.log 2>&1 < /dev/null &
    disown 2>/dev/null || true

    setsid bash -c "source /home/alxai/miniconda3/etc/profile.d/conda.sh && conda activate ls_ml && cd /home/alxai/label-studio-ml-backend/my_whisper_backend && exec gunicorn -b 0.0.0.0:9092 wsgi:app --workers 1 --threads 2 --timeout 600" \
        > /home/alxai/audio_svc.log 2>&1 < /dev/null &
    disown 2>/dev/null || true

    wait_port 9091 60
    wait_port 9092 90
    ;;

  all)
    echo "[ALL] 尝试全部启动（可能 OOM）"
    stop_all
    setsid bash -c "source /home/alxai/miniconda3/etc/profile.d/conda.sh && conda activate ls_ml && cd /home/alxai/label-studio-ml-backend/my_yolo_backend && exec gunicorn -b 0.0.0.0:9091 wsgi:app --workers 1 --threads 2 --timeout 300" > /home/alxai/image_svc.log 2>&1 < /dev/null &
    disown 2>/dev/null || true
    setsid bash -c "source /home/alxai/miniconda3/etc/profile.d/conda.sh && conda activate ls_ml && cd /home/alxai/label-studio-ml-backend/my_whisper_backend && exec gunicorn -b 0.0.0.0:9092 wsgi:app --workers 1 --threads 2 --timeout 600" > /home/alxai/audio_svc.log 2>&1 < /dev/null &
    disown 2>/dev/null || true
    wait_port 9091 60
    wait_port 9092 90
    echo "  (文本未启动，显存不足)"
    ;;

  stop)
    echo "[STOP]"
    stop_all
    echo "  done"
    ;;

  status)
    echo "=== AI Backend Status ==="
    for entry in "8400:Qwopus3.5-4B (text)" "9091:yolo26m (image)" "9092:whisper-large-v3 (audio)"; do
        port=${entry%%:*}
        name=${entry#*:}
        if ss -tln 2>/dev/null | grep -q ":$port "; then
            h=$(curl -s -m 3 "http://127.0.0.1:$port/health" 2>/dev/null | head -c 60)
            [ -z "$h" ] && h="(llama.cpp, no /health)"
            echo "  :$port  $name  RUNNING  $h"
        else
            echo "  :$port  $name  stopped"
        fi
    done
    echo "  VRAM free: $(free_mb) MiB"
    ;;

  *)
    echo "usage: $0 text|vision|all|stop|status"
    exit 1
    ;;
esac

echo
echo "=== 最终状态 ==="
ss -tln 2>/dev/null | grep -E ':(8400|9091|9092) ' || echo "  (无监听)"
echo "VRAM free: $(free_mb) MiB"
