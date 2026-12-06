import os
import requests
import json
from label_studio_ml.model import LabelStudioMLBase


def _resolve_ollama_url():
    """
    自动解析可用的 Ollama 地址。

    背景（2026-11-27 修复）：
      原来写死 http://localhost:11434。后端跑在 WSL 里，localhost 指 WSL 自己，
      访问不到 Windows 上跑的 Ollama。
      实测：WSL 内 localhost:11434 = 200（但那不是 Windows 的 Ollama），
            默认网关 <GW>:11434 = 502（网关被别的服务占了）。
      所以这里按优先级逐个探测，选中第一个真正返回 200 的地址。
    """
    candidates = []

    env_url = os.environ.get("OLLAMA_URL")
    if env_url:
        candidates.append(env_url.rstrip("/"))

    candidates.append("http://localhost:11434")

    gw_file = "/etc/resolv.conf"
    try:
        with open(gw_file, "r") as f:
            for line in f:
                if line.strip().startswith("nameserver"):
                    gw = line.split()[1].strip()
                    if gw:
                        candidates.append(f"http://{gw}:11434")
                    break
    except Exception:
        pass

    candidates.append("http://host.docker.internal:11434")
    candidates.append("http://172.17.0.1:11434")

    for url in candidates:
        try:
            r = requests.get(f"{url}/api/tags", timeout=3)
            if r.status_code == 200:
                models = [m.get("name", "") for m in r.json().get("models", [])]
                print(f"[ollama] 选中地址 {url}", flush=True)
                print(f"[ollama] 可用模型 {models}", flush=True)
                return url, models
        except Exception:
            continue

    print("[ollama] 所有候选地址都探测失败，回退 localhost", flush=True)
    return "http://localhost:11434", []


def _pick_model(preferred, available):
    """
    模型名兜底解析（2026-11-27 修复）。

    背景：代码原来写死 "qwen2.5:7b"，但本地只拉了
          qwen2.5:7b-instruct-q4_K_M 和 qwen2.5:1.5b。
          实测 /api/generate 返回 {"error":"model 'qwen2.5:7b' not found"}。
          这里先在可用列表里精确匹配，再按前缀/族名模糊匹配。
    """
    if preferred in available:
        return preferred
    for name in available:
        if name.startswith(preferred) or preferred.startswith(name.split(":")[0]):
            return name
    for name in available:
        if "7b" in name.lower():
            return name
    for name in available:
        if "qwen" in name.lower():
            return name
    return preferred


_OLLAMA_URL, _AVAILABLE = _resolve_ollama_url()
_MODEL_NAME = _pick_model(os.environ.get("OLLAMA_MODEL", "qwen2.5:7b"), _AVAILABLE)
print(f"[ollama] 使用 URL={_OLLAMA_URL} MODEL={_MODEL_NAME}", flush=True)


class OllamaTextPreannotator(LabelStudioMLBase):
    def __init__(self, **kwargs):
        super(OllamaTextPreannotator, self).__init__(**kwargs)
        self.ollama_url = f"{_OLLAMA_URL}/api/generate"
        self.model_name = _MODEL_NAME

    def predict(self, tasks, **kwargs):
        predictions = []
        for task in tasks:
            text_to_annotate = task['data'].get('text', '')
            if not text_to_annotate:
                predictions.append({"result": []})
                continue

            prompt = f"""
你是一个专业的电商客服。请阅读以下客户的反馈，直接输出一段标准的客服安抚和解决问题的回复。

客户反馈：{text_to_annotate}
标准回复：
"""
            payload = {
                "model": self.model_name,
                "prompt": prompt,
                "stream": False
            }
            try:
                response = requests.post(self.ollama_url, json=payload, timeout=120)
                ai_response = response.json().get('response', '').strip()

                result = [{
                    "from_name": "output",
                    "to_name": "prompt",
                    "type": "textarea",
                    "value": {
                        "text": [ai_response]
                    }
                }]
                predictions.append({"result": result})
            except Exception as e:
                print(f"AI 预测失败: {e}", flush=True)
                predictions.append({"result": []})

        return predictions
