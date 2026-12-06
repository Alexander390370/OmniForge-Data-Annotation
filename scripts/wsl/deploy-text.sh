#!/bin/bash
set -e
B=$HOME/label-studio-ml-backend
echo "=== 部署 Qwopus 文本后端 ==="
cp "/mnt/c/Users/34246/Documents/deepseek-harness/default-workspace/_biaozhu_scan/_fix/model_text_qwopus.py" "$B/my_ollama_backend/model.py"

echo "=== 冒烟测试 ==="
source ~/miniconda3/etc/profile.d/conda.sh
conda activate ls_ml
cd "$B/my_ollama_backend"

python - <<'PY'
import json
from model import OllamaTextPreannotator, _pick_backend
print("backend =", _pick_backend())

m = OllamaTextPreannotator.__new__(OllamaTextPreannotator)
m.backend = _pick_backend()

tasks = [
    {"data": {"text": "客服半天不回消息，太慢了"}},
    {"data": {"text": "快递三天还没到，什么情况"}},
    {"data": {"text": ""}},
]
out = OllamaTextPreannotator.predict(m, tasks)

print("\n=== 结果 ===")
ok = 0
for i, p in enumerate(out):
    r = p.get("result", [])
    if not r:
        print(f"[{i}] 空（空文本跳过，符合预期）")
        continue
    item = r[0]
    txt = item["value"]["text"][0]
    print(f"[{i}] {item['from_name']}/{item['to_name']}/{item['type']}")
    print(f"     {txt[:100]}")
    ok += 1
print(f"\n结论: {'✅ 通过' if ok == 2 else '❌ 失败'} (产出 {ok}/2)")
PY
