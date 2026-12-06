import json
import urllib.request
import time

def test(prompt, disable_thinking=True, label=""):
    body = {
        "model": "qwen3.5:4b",
        "prompt": prompt,
        "stream": False,
        "options": {"num_predict": 200, "temperature": 0.3},
    }
    if disable_thinking:
        # qwen3.5 支持 think 参数控制
        body["think"] = False

    data = json.dumps(body, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(
        "http://127.0.0.1:11434/api/generate",
        data=data,
        headers={"Content-Type": "application/json; charset=utf-8"},
    )
    t0 = time.time()
    try:
        with urllib.request.urlopen(req, timeout=300) as resp:
            out = json.loads(resp.read().decode("utf-8"))
        elapsed = time.time() - t0
        txt = out.get("response", "")
        n = out.get("eval_count", 0)
        dur = out.get("eval_duration", 1) / 1e9
        print(f"\n=== {label or prompt[:20]} ===")
        print(f"耗时 {elapsed:.1f}s | {n} tokens | {n/dur:.1f} tok/s")
        print(f"回复:\n{txt}")
        return txt
    except Exception as e:
        print(f"\n=== {label} 失败: {e}")
        return None

# 测试1: 关闭 thinking
p = "客户投诉：客服半天不回消息，太慢了。请写一段客服回复。只输出回复本身，不要解释。"
r1 = test(p, disable_thinking=True, label="关闭thinking")

print("\n" + "=" * 60)

# 测试2: 对照，开启 thinking
r2 = test(p, disable_thinking=False, label="开启thinking(对照)")
