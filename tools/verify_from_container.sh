#!/bin/bash
# 从容器内部验证三个 ML Backend 是否可达
echo "=== 容器内访问三个后端 ==="
for entry in "5:yolo:9091" "6:whisper:9092" "7:qwopus:8400"; do
  id=$(echo $entry | cut -d: -f1)
  name=$(echo $entry | cut -d: -f2)
  port=$(echo $entry | cut -d: -f3)
  echo -n "  backend $id ($name :$port) -> "
  docker exec label-studio bash -c "curl -s -m 6 -o /dev/null -w '%{http_code}' http://172.17.0.1:$port/health 2>/dev/null || echo 000"
  echo ""
done

echo
echo "=== 各后端 health 详情 ==="
for entry in "9091:yolo26m" "9092:whisper-large-v3" "8400:qwopus"; do
  port=$(echo $entry | cut -d: -f1)
  name=$(echo $entry | cut -d: -f2)
  echo "--- $name (:$port) ---"
  docker exec label-studio bash -c "curl -s -m 6 http://172.17.0.1:$port/health 2>/dev/null" | head -c 200
  echo ""
done
