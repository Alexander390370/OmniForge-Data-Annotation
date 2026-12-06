import json
import os
import urllib.request
import urllib.error

# 配置从环境变量读取
#   export LS_BASE=http://127.0.0.1:18080
#   export LS_USER=you@example.com
BASE = os.environ.get("LS_BASE", "http://127.0.0.1:18080")
USER = os.environ.get("LS_USER", "")

if not USER:
    raise SystemExit(
        "缺少 LS_USER 环境变量。\n"
        "用法：export LS_USER=<你的 Label Studio 登录邮箱>"
    )


def post_json(path, data):
    url = f"{BASE}{path}"
    body = json.dumps(data, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(
        url, data=body, headers={"Content-Type": "application/json"}, method="POST"
    )
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read().decode("utf-8")
            return r.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8")[:400]
    except Exception as e:
        return None, str(e)


print("=== 尝试生成新 token（新 API）===")
for path in ["/api/token/refresh", "/api/current-user/token", "/api/auth/token"]:
    code, data = post_json(path, {"email": USER})
    print(f"  POST {path} -> {code}: {str(data)[:150]}")
