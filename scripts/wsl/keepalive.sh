#!/bin/bash
# 在 WSL 内持续产生活动，防止 VM 空闲回收。
# 同时确保 docker 服务和容器在 VM 重启后自动回来。
echo "keepalive started at $(date)"

# 1. 确保 docker 服务活着
if ! systemctl is-active --quiet docker; then
  echo "docker not active, starting..." 
  sudo -n systemctl start docker 2>/dev/null || systemctl start docker 2>/dev/null || true
fi

# 2. 确保容器活着
if ! docker inspect -f '{{.State.Running}}' label-studio 2>/dev/null | grep -q true; then
  echo "restarting label-studio container..."
  docker start label-studio >/dev/null 2>&1 || true
fi

# 3. 每 20 秒心跳一次，永不退出
while true; do
  sleep 20
  if ! docker inspect -f '{{.State.Running}}' label-studio 2>/dev/null | grep -q true; then
    docker start label-studio >/dev/null 2>&1 || true
    echo "$(date) container restarted"
  fi
done
