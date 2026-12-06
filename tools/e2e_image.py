import json
import urllib.request

url = "http://172.17.0.1:9091/predict"
tasks = {"tasks": [{"data": {"image": "/data/upload/2/90a5004d-mmexport1691860914583.jpg"}}]}
req = urllib.request.Request(
    url,
    data=json.dumps(tasks).encode(),
    headers={"Content-Type": "application/json"},
    method="POST",
)
try:
    with urllib.request.urlopen(req, timeout=90) as r:
        out = json.loads(r.read().decode())
    res = out.get("results", [{}])[0].get("result", [])
    print(f"  OK: {len(res)} 个框")
    for item in res[:2]:
        v = item["value"]
        print(
            f"    {v['rectanglelabels'][0]} conf={item['score']:.3f} "
            f"x={v['x']:.1f}% y={v['y']:.1f}% w={v['width']:.1f}% h={v['height']:.1f}%"
        )
except Exception as e:
    print(f"  FAIL: {type(e).__name__}: {e}")
