#!/bin/bash
cd "$HOME/label-studio-ml-backend" || exit 1
source ~/miniconda3/etc/profile.d/conda.sh
conda activate ls_ml

echo "############ YOLO 后端 ############"
cd my_yolo_backend
python - <<'PY'
import os, glob, json
from model import YoloImagePreannotator
# 找一张 project2 里真实存在的图
cands = glob.glob(os.path.expanduser("~/label_studio_data/media/upload/2/*.jpg"))[:1]
print("测试图:", cands)
m = YoloImagePreannotator.__new__(YoloImagePreannotator)
m.from_name = "label"; m.to_name = "image"
tasks = [{"data": {"image": "/data/upload/2/" + os.path.basename(cands[0])}}]
print("传入 URL:", tasks[0]["data"]["image"])
out = YoloImagePreannotator.predict(m, tasks)
n = len(out[0].get("result", [])) if out else 0
print(f"检测到 {n} 个框")
if n:
    print(json.dumps(out[0]["result"][0], ensure_ascii=False)[:400])
print("结论:", "✅ YOLO 通过" if out and len(out)==1 else "❌ YOLO 失败")
PY

echo
echo "############ Whisper 后端 ############"
cd ../my_whisper_backend
python - <<'PY'
import os, glob
try:
    from model import WhisperASRBackend
    print("✅ model.py 可导入（含 WhisperModel 初始化）")
except Exception as e:
    print(f"❌ 导入失败: {type(e).__name__}: {e}")
    raise SystemExit(1)
cands = glob.glob(os.path.expanduser("~/label_studio_data/media/upload/6/*.mp3"))[:1]
print("测试音频:", cands)
if cands:
    m = WhisperASRBackend.__new__(WhisperASRBackend)
    m.from_name = "transcription"; m.to_name = "audio"
    tasks = [{"data": {"audio": "/data/upload/6/" + os.path.basename(cands[0])}}]
    out = WhisperASRBackend.predict(m, tasks)
    r = out[0].get("result", []) if out else []
    print("转写结果:", (r[0]["value"]["text"][0][:120] if r else "(空)"))
    print("结论:", "✅ Whisper 通过" if r else "⚠ Whisper 未产出文本")
PY
