import json
import os
import urllib.request
import urllib.error

# 配置从环境变量读取，避免把凭据写进代码
#   export LS_BASE=http://127.0.0.1:18080
#   export LS_TOKEN=<你的 Label Studio API token>
BASE = os.environ.get("LS_BASE", "http://127.0.0.1:18080")
TOKEN = os.environ.get("LS_TOKEN", "")

if not TOKEN:
    raise SystemExit(
        "缺少 LS_TOKEN 环境变量。\n"
        "获取方式：登录 Label Studio → Account & Settings → Access Token"
    )


def api(method, path, data=None):
    url = f"{BASE}/api{path}"
    headers = {
        "Authorization": f"Token {TOKEN}",
        "Content-Type": "application/json",
    }
    body = json.dumps(data, ensure_ascii=False).encode("utf-8") if data else None
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read().decode("utf-8")
            return r.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8")[:300]
    except Exception as e:
        return None, str(e)


print("=== 现有 ML Backend ===")
code, data = api("GET", "/ml")
if isinstance(data, list):
    for b in data:
        print(f"  id={b['id']} title={b['title']!r} url={b['url']}")
else:
    print(f"  HTTP {code}: {data}")

print("\n=== 项目-后端关联（正确接口）===")
code, projects = api("GET", "/projects")
if isinstance(projects, list):
    for p in projects:
        print(f"  project {p['id']}: {p['title']!r} backends={p.get('ml_backends', [])}")
else:
    print(f"  HTTP {code}: {projects}")
