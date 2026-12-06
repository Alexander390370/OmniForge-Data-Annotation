import json
import urllib.request

url = "http://172.17.0.1:9092/predict"
tasks = {"tasks": [{"data": {"audio": "/data/upload/6/20e6ab0c-越来越不懂.mp3"}}]}
req = urllib.request.Request(
    url,
    data=json.dumps(tasks).encode(),
    headers={"Content-Type": "application/json"},
    method="POST",
)
try:
    with urllib.request.urlopen(req, timeout=180) as r:
        out = json.loads(r.read().decode())
    res = out.get("results", [{}])[0].get("result", [])
    if res:
        txt = res[0]["value"]["text"][0]
        print(f"  OK: {len(txt)} 字")
        print(f"    {txt[:80]}")
    else:
        print("  空结果")
except Exception as e:
    print(f"  FAIL: {type(e).__name__}: {e}")
