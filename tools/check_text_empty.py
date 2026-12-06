import json
import urllib.request
import time

body = {
    "model": "qwopus4b",
    "messages": [{"role": "user", "content": "客户投诉客服太慢，写一段回复，只要正文。"}],
    "stream": False,
    "max_tokens": 300,
}
data = json.dumps(body, ensure_ascii=False).encode("utf-8")
req = urllib.request.Request(
    "http://127.0.0.1:8400/v1/chat/completions",
    data=data,
    headers={"Content-Type": "application/json", "Authorization": "Bearer none"},
)
t0 = time.time()
with urllib.request.urlopen(req, timeout=180) as r:
    out = json.loads(r.read().decode("utf-8"))
elapsed = time.time() - t0

msg = out["choices"][0]["message"]
content = msg.get("content") or ""
reasoning = msg.get("reasoning_content") or ""

print(f"耗时: {elapsed:.1f}s")
print(f"finish_reason: {out['choices'][0].get('finish_reason')}")
print(f"content 长度: {len(content)}")
print(f"reasoning 长度: {len(reasoning)}")
print(f"usage: {out.get('usage')}")
print("--- content ---")
print(content if content else "(空)")
print("--- reasoning 前 200 字 ---")
print(reasoning[:200] if reasoning else "(空)")
