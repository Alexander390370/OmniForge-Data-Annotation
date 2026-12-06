#!/bin/bash
# 启动后端，让它真正脱离 wsl 会话
# 关键：setsid + nohup + 重定向全部 fd + disown

ACTION="$1"
LOG="/home/alxai/${ACTION}_svc.log"

start_bg() {
    local cmd="$1"
    local log="$2"
    # 用 setsid 创建新会话，所有 fd 重定向，彻底脱离父进程
    setsid bash -c "$cmd" > "$log" 2>&1 < /dev/null &
    disown 2>/dev/null || true
    echo "launched (pid group detached)"
}

case "$ACTION" in
  text)
    pkill -f 'llama-server' 2>/dev/null; sleep 2
    start_bg "cd /home/alxai/bonsai && bash start-local-model.sh qwopus" "$LOG"
    ;;
  image)
    pkill -f 'gunicorn.*9091' 2>/dev/null; sleep 2
    start_bg "source /home/alxai/miniconda3/etc/profile.d/conda.sh && conda activate ls_ml && cd /home/alxai/label-studio-ml-backend/my_yolo_backend && exec gunicorn -b 0.0.0.0:9091 wsgi:app --workers 1 --threads 2 --timeout 300" "$LOG"
    ;;
  audio)
    pkill -f 'gunicorn.*9092' 2>/dev/null; sleep 2
    start_bg "source /home/alxai/miniconda3/etc/profile.d/conda.sh && conda activate ls_ml && cd /home/alxai/label-studio-ml-backend/my_whisper_backend && exec gunicorn -b 0.0.0.0:9092 wsgi:app --workers 1 --threads 2 --timeout 600" "$LOG"
    ;;
  *)
    echo "usage: $0 text|image|audio"
    exit 1
    ;;
esac

sleep 3
echo "--- 3s 后端口 ---"
ss -tln 2>/dev/null | grep -E ':(8400|9091|9092) ' || echo "(无)"
