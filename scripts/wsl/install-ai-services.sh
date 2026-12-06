#!/bin/bash
# 用 systemd 用户服务托管三个 AI 后端
# 这样进程不会因为 wsl 会话结束而被杀

set -e

mkdir -p ~/.config/systemd/user

# ---------- 1. 文本后端 (Qwopus llama.cpp) ----------
cat > ~/.config/systemd/user/ai-text.service <<'EOF'
[Unit]
Description=AI Text Backend (Qwopus3.5-4B llama.cpp :8400)
After=network.target

[Service]
Type=simple
WorkingDirectory=/home/alxai/bonsai
ExecStart=/bin/bash /home/alxai/bonsai/start-local-model.sh qwopus
Restart=no
StandardOutput=append:/home/alxai/ai-text.log
StandardError=append:/home/alxai/ai-text.log

[Install]
WantedBy=default.target
EOF

# ---------- 2. 图像后端 (yolo26m :9091) ----------
cat > ~/.config/systemd/user/ai-image.service <<'EOF'
[Unit]
Description=AI Image Backend (yolo26m :9091)
After=network.target

[Service]
Type=simple
Environment="PATH=/home/alxai/miniconda3/envs/ls_ml/bin:/usr/local/bin:/usr/bin:/bin"
WorkingDirectory=/home/alxai/label-studio-ml-backend/my_yolo_backend
ExecStart=/home/alxai/miniconda3/envs/ls_ml/bin/gunicorn -b 0.0.0.0:9091 wsgi:app --workers 1 --threads 2 --timeout 300
Restart=always
RestartSec=10
StandardOutput=append:/home/alxai/ai-image.log
StandardError=append:/home/alxai/ai-image.log

[Install]
WantedBy=default.target
EOF

# ---------- 3. 音频后端 (whisper-large-v3 :9092) ----------
cat > ~/.config/systemd/user/ai-audio.service <<'EOF'
[Unit]
Description=AI Audio Backend (faster-whisper-large-v3 :9092)
After=network.target

[Service]
Type=simple
Environment="PATH=/home/alxai/miniconda3/envs/ls_ml/bin:/usr/local/bin:/usr/bin:/bin"
WorkingDirectory=/home/alxai/label-studio-ml-backend/my_whisper_backend
ExecStart=/home/alxai/miniconda3/envs/ls_ml/bin/gunicorn -b 0.0.0.0:9092 wsgi:app --workers 1 --threads 2 --timeout 600
Restart=always
RestartSec=10
StandardOutput=append:/home/alxai/ai-audio.log
StandardError=append:/home/alxai/ai-audio.log

[Install]
WantedBy=default.target
EOF

echo "=== 服务文件已创建 ==="
ls -la ~/.config/systemd/user/ai-*.service

echo
echo "=== 重载 systemd ==="
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
systemctl --user daemon-reload
echo "done"
