import json
import urllib.request
import urllib.error

# 直接调 ML Backend 的 /predict 接口，模拟 Label Studio 的调用
def predict(port, tasks, label):
    url = f"http://127.0.0.1:{port}/predict"
    body = json.dumps({"tasks": tasks}, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(
        url, data=body, headers={"Content-Type": "application/json"}, method="POST"
    )
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        return {"error": f"HTTP {e.code}: {e.read().decode()[:200]}"}
    except Exception as e:
        return {"error": str(e)}


print("=" * 60)
print("图像后端 /predict 测试 (yolo26m :9091)")
print("=" * 60)
img_tasks = [{"data": {"image": "/data/upload/2/90a5004d-mmexport1691860914583.jpg"}}]
out = predict(9091, img_tasks, "image")
if "error" in out:
    print(f"  失败: {out['error']}")
else:
    for i, p in enumerate(out.get("results", [])):
        r = p.get("result", [])
        print(f"  task {i}: {len(r)} 个框")
        for item in r[:3]:
            v = item["value"]
            print(f"    {v['rectanglelabels'][0]} conf={item['score']:.3f} "
                  f"x={v['x']:.1f}% y={v['y']:.1f}% w={v['width']:.1f}% h={v['height']:.1f}%")

print()
print("=" * 60)
print("音频后端 /predict 测试 (whisper-large-v3 :9092)")
print("=" * 60)
audio_tasks = [{"data": {"audio": "/data/upload/6/20e6ab0c-越来越不懂.mp3"}}]
out = predict(9092, audio_tasks, "audio")
if "error" in out:
    print(f"  失败: {out['error']}")
else:
    for i, p in enumerate(out.get("results", [])):
        r = p.get("result", [])
        if r:
            txt = r[0]["value"]["text"][0]
            print(f"  task {i}: {len(txt)} 字")
            print(f"    {txt[:100]}")
        else:
            print(f"  task {i}: 空")
