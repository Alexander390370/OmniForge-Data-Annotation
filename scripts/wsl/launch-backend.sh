#!/bin/bash
# 由 switch-backend.ps1 调用：启动指定后端
# 用法: launch-backend.sh text|image|audio

ACTION="$1"
LOG=/home/alxai/${ACTION}_start.log

source ~/miniconda3/etc/profile.d/conda.sh 2>/dev/null

case "$ACTION" in
  text)
    cd ~/bonsai || exit 1
    nohup setsid bash start-local-model.sh qwopus > "$LOG" 2>&1 < /dev/null &
    echo "started qwopus, log=$LOG"
    ;;
  image)
    conda activate ls_ml 2>/dev/null
    cd ~/label-studio-ml-backend/my_yolo_backend || exit 1
    nohup setsid gunicorn -b 0.0.0.0:9091 wsgi:app \
      --workers 1 --threads 2 --timeout 300 > "$LOG" 2>&1 < /dev/null &
    echo "started yolo backend, log=$LOG"
    ;;
  audio)
    conda activate ls_ml 2>/dev/null
    cd ~/label-studio-ml-backend/my_whisper_backend || exit 1
    nohup setsid gunicorn -b 0.0.0.0:9092 wsgi:app \
      --workers 1 --threads 2 --timeout 600 > "$LOG" 2>&1 < /dev/null &
    echo "started whisper backend, log=$LOG"
    ;;
  *)
    echo "usage: $0 text|image|audio"
    exit 1
    ;;
esac

sleep 2
echo "--- 2s later ---"
ss -tln 2>/dev/null | grep -E '8400|9091|9092' || echo "(no port yet)"
