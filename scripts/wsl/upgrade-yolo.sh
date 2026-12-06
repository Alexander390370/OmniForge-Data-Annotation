#!/bin/bash
# 升级 YOLO 模型：yolov8n -> yolo11m
set -e
source ~/miniconda3/etc/profile.d/conda.sh
conda activate ls_ml
cd ~/label-studio-ml-backend/my_yolo_backend

echo "=== 当前模型 ==="
ls -la *.pt 2>/dev/null

echo
echo "=== 下载 yolo11m.pt（约 40MB）==="
python - <<'PY'
from ultralytics import YOLO
import os
print("正在下载 yolo11m...")
m = YOLO("yolo11m.pt")
print("OK, 路径:", m.ckpt_path if hasattr(m,'ckpt_path') else 'n/a')
print("类别数:", len(m.names))
PY

echo
echo "=== 文件确认 ==="
ls -la yolo11m.pt 2>/dev/null || echo "未找到 yolo11m.pt"
