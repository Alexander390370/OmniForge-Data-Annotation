#!/bin/bash
# 停止所有 AI 后端
echo "stopping all AI backends..."

# llama.cpp
pkill -f 'llama-server' 2>/dev/null && echo "  killed llama-server"

# gunicorn (9091/9092)
pkill -f 'gunicorn.*wsgi' 2>/dev/null && echo "  killed gunicorn"

# 按端口兜底
for port in 8400 9091 9092; do
  pids=$(ss -tlnp 2>/dev/null | grep ":$port " | grep -oP 'pid=\K[0-9]+' | sort -u)
  for p in $pids; do
    kill -9 "$p" 2>/dev/null && echo "  killed pid $p on :$port"
  done
done

sleep 2
echo "--- 剩余监听 ---"
ss -tln 2>/dev/null | grep -E ':(8400|9091|9092) ' || echo "  (none)"
