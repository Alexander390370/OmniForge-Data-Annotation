import os
import requests
import json
from label_studio_ml.model import LabelStudioMLBase
from ultralytics import YOLO
import numpy as np
import cv2

# 模型：yolo26m（2026-01 Ultralytics 官方推荐，精度高于 v8n）
MODEL_NAME = os.environ.get("YOLO_MODEL", "yolo26m.pt")
CONF_THRESHOLD = float(os.environ.get("YOLO_CONF", "0.15"))
IMG_SIZE = int(os.environ.get("YOLO_IMGSZ", "640"))

model = YOLO(MODEL_NAME)
print(f"[yolo] loaded {MODEL_NAME}, classes={len(model.names)}, conf={CONF_THRESHOLD}", flush=True)

# COCO 类别 -> Label Studio 标签
# 你的项目里定义了 person / car / airplane / face
COCO_TO_CN = {
    "person": "person",
    "car": "car",
    "airplane": "airplane",
}


class YoloImagePreannotator(LabelStudioMLBase):
    def __init__(self, **kwargs):
        super(YoloImagePreannotator, self).__init__(**kwargs)
        self.from_name = "label"
        self.to_name = "image"

    def predict(self, tasks, **kwargs):
        print(f"\n>>> [预测触发] 收到 {len(tasks)} 个任务", flush=True)
        predictions = []

        for task in tasks:
            image_url = task['data'].get('image', '')
            if not image_url:
                predictions.append({"result": []})
                continue

            img = None

            # 本地读图，绕过 HTTP 401
            if image_url.startswith('/data/'):
                local_path = os.path.expanduser(
                    f"~/label_studio_data/media{image_url.replace('/data', '')}"
                )
                if os.path.exists(local_path):
                    img = cv2.imread(local_path)
                    print(f">>> 本地读取: {os.path.basename(local_path)}", flush=True)

            if img is None:
                if image_url.startswith('/'):
                    image_url = f"http://localhost:8080{image_url}"
                try:
                    r = requests.get(image_url, timeout=10)
                    if r.status_code != 200:
                        predictions.append({"result": []})
                        continue
                    arr = np.frombuffer(r.content, np.uint8)
                    img = cv2.imdecode(arr, cv2.IMREAD_COLOR)
                except Exception as e:
                    print(f">>> HTTP 下载失败: {e}", flush=True)
                    predictions.append({"result": []})
                    continue

            if img is None:
                predictions.append({"result": []})
                continue

            h, w, _ = img.shape

            # 推理
            results = model(img, imgsz=IMG_SIZE, conf=CONF_THRESHOLD, verbose=False)
            r0 = results[0]
            result_list = []

            for box in r0.boxes:
                x1, y1, x2, y2 = box.xyxy[0].tolist()
                conf = float(box.conf[0])
                cls_id = int(box.cls[0])
                class_name = model.names[cls_id]

                mapped = COCO_TO_CN.get(class_name)
                if not mapped:
                    continue  # 只保留项目里定义的类别

                result_list.append({
                    "from_name": self.from_name,
                    "to_name": self.to_name,
                    "type": "rectanglelabels",
                    "value": {
                        "x": (x1 / w) * 100,
                        "y": (y1 / h) * 100,
                        "width": ((x2 - x1) / w) * 100,
                        "height": ((y2 - y1) / h) * 100,
                        "rectanglelabels": [mapped],
                    },
                    "score": conf,
                })

            print(f">>> 检出 {len(result_list)} 个目标", flush=True)
            predictions.append({"result": result_list})

        return predictions
