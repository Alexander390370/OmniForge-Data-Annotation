#!/bin/bash
set -e
B=~/label-studio-ml-backend/my_yolo_backend
echo "=== 部署 yolo26m 后端 ==="
cp "/mnt/c/Users/34246/Documents/deepseek-harness/default-workspace/_biaozhu_scan/_fix/model_yolo26.py" "$B/model.py"

source ~/miniconda3/etc/profile.d/conda.sh
conda activate ls_ml
cd "$B"

echo "=== 冒烟测试 ==="
python - <<'PY'
import os, glob, json
from model import YoloImagePreannotator

imgs = glob.glob(os.path.expanduser("~/label_studio_data/media/upload/2/*.jpg"))[:2]
m = YoloImagePreannotator.__new__(YoloImagePreannotator)
m.from_name = "label"; m.to_name = "image"

tasks = [{"data": {"image": "/data/upload/2/" + os.path.basename(p)}} for p in imgs]
out = YoloImagePreannotator.predict(m, tasks)

ok = 0
for i, p in enumerate(out):
    r = p.get("result", [])
    print(f"[{i}] {os.path.basename(imgs[i])[:32]}: {len(r)} 个框")
    for item in r[:2]:
        v = item["value"]
        print(f"     {v['rectanglelabels'][0]} conf={item['score']:.3f} x={v['x']:.1f} y={v['y']:.1f} w={v['width']:.1f} h={v['height']:.1f}")
    if r: ok += 1
print(f"\n结论: {'✅ 通过' if ok >= 1 else '❌ 无检测'}")
PY
