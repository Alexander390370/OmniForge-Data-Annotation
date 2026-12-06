import json
import urllib.request

body = {
    "model": "qwopus4b",
    "messages": [{"role": "user", "content": "客户投诉：客服半天不回消息，太慢了。请写一段客服回复，只输出回复本身。"}],
    "stream": False,
    "max_tokens": 500,
}
data = json.dumps(body, ensure_ascii=False).encode("utf-8")
req = urllib.request.Request(
    "http://127.0.0.1:8400/v1/chat/completions",
    data=data,
    headers={"Content-Type": "application/json", "Authorization": "Bearer none"},
)
with urllib.request.urlopen(req, timeout=180) as r:
    out = json.loads(r.read().decode("utf-8"))

print("=== 完整响应结构 ===")
print(json.dumps(out, ensure_ascii=False, indent=2)[:3000])
