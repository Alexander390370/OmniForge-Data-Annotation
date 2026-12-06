#!/bin/bash
set -e
B=~/label-studio-ml-backend/my_whisper_backend

echo "=== 部署 whisper-large-v3 后端 ==="
cp "/mnt/c/Users/34246/Documents/deepseek-harness/default-workspace/_biaozhu_scan/_fix/model_whisper_large.py" "$B/model.py"

source ~/miniconda3/etc/profile.d/conda.sh
conda activate ls_ml
cd "$B"

echo
echo "=== 冒烟测试（3 条音频）==="
python - <<'PY'
import os, glob, time
from model import WhisperASRBackend, _pick_model_dir

print("模型目录:", _pick_model_dir())

cands = sorted(glob.glob(os.path.expanduser("~/label_studio_data/media/upload/6/*.mp3")))[:2]
if not cands:
    print("无测试音频")
    raise SystemExit

m = WhisperASRBackend.__new__(WhisperASRBackend)
m.from_name = "transcription"; m.to_name = "audio"

tasks = [{"data": {"audio": "/data/upload/6/" + os.path.basename(c)}} for c in cands]
t0 = time.time()
out = WhisperASRBackend.predict(m, tasks)
dt = time.time() - t0

ok = 0
for i, p in enumerate(out):
    r = p.get("result", [])
    txt = r[0]["value"]["text"][0] if r else ""
    print(f"[{i}] {len(txt)} 字 | {txt[:80]}")
    if txt: ok += 1
print(f"\n总耗时 {dt:.1f}s")
print(f"结论: {'✅ 通过' if ok >= 1 else '❌ 失败'}")
PY
