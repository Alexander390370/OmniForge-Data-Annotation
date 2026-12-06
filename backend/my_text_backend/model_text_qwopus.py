import os
import requests
from label_studio_ml.model import LabelStudioMLBase

# 本地 llama.cpp（Qwopus3.5-4B）OpenAI 兼容接口
LLAMACPP_URL = os.environ.get("LLAMACPP_URL", "http://127.0.0.1:8400/v1")
LLAMACPP_MODEL = os.environ.get("LLAMACPP_MODEL", "qwopus4b")
LLAMACPP_KEY = os.environ.get("LLAMACPP_API_KEY", "none")

# 保留 Ollama 作为兜底
OLLAMA_URL = os.environ.get("OLLAMA_URL", "http://localhost:11434")
OLLAMA_MODEL = os.environ.get("OLLAMA_MODEL", "qwen2.5:7b-instruct-q4_K_M")


def _llamacpp_alive():
    try:
        r = requests.get(f"{LLAMACPP_URL}/models", timeout=3,
                         headers={"Authorization": f"Bearer {LLAMACPP_KEY}"})
        if r.status_code == 200:
            ids = [m.get("id") for m in r.json().get("data", [])]
            print(f"[text] llama.cpp 可用, models={ids}", flush=True)
            return True
    except Exception as e:
        print(f"[text] llama.cpp 不可用: {e}", flush=True)
    return False


_BACKEND = None


def _pick_backend():
    global _BACKEND
    if _BACKEND is not None:
        return _BACKEND
    if _llamacpp_alive():
        _BACKEND = "llamacpp"
        print(f"[text] 使用 llama.cpp: {LLAMACPP_MODEL} @ {LLAMACPP_URL}", flush=True)
    else:
        _BACKEND = "ollama"
        print(f"[text] 回退到 Ollama: {OLLAMA_MODEL} @ {OLLAMA_URL}", flush=True)
    return _BACKEND


class OllamaTextPreannotator(LabelStudioMLBase):
    """
    文本预标注后端
    - 优先用本地 Qwopus3.5-4B（llama.cpp, 96K 上下文, 63 tok/s）
    - llama.cpp 挂了自动回退 Ollama
    - 只取 content，丢弃 reasoning_content
    """

    def __init__(self, **kwargs):
        super(OllamaTextPreannotator, self).__init__(**kwargs)
        self.backend = _pick_backend()

    def _call_llamacpp(self, prompt):
        payload = {
            "model": LLAMACPP_MODEL,
            "messages": [{"role": "user", "content": prompt}],
            "stream": False,
            "max_tokens": 512,
            "temperature": 0.3,
        }
        r = requests.post(
            f"{LLAMACPP_URL}/chat/completions",
            json=payload,
            timeout=180,
            headers={"Authorization": f"Bearer {LLAMACPP_KEY}"},
        )
        r.raise_for_status()
        msg = r.json()["choices"][0]["message"]
        # 只取正文，reasoning_content 丢弃
        return (msg.get("content") or "").strip()

    def _call_ollama(self, prompt):
        payload = {"model": OLLAMA_MODEL, "prompt": prompt, "stream": False}
        r = requests.post(f"{OLLAMA_URL}/api/generate", json=payload, timeout=120)
        return r.json().get("response", "").strip()

    def predict(self, tasks, **kwargs):
        predictions = []
        for task in tasks:
            text = task["data"].get("text", "")
            if not text:
                predictions.append({"result": []})
                continue

            prompt = (
                "你是一个专业的电商客服。请阅读以下客户的反馈，"
                "直接输出一段标准的客服安抚和解决问题的回复。"
                "只输出回复正文，不要任何解释。\n\n"
                f"客户反馈：{text}\n标准回复："
            )

            answer = ""
            try:
                if self.backend == "llamacpp":
                    answer = self._call_llamacpp(prompt)
                else:
                    answer = self._call_ollama(prompt)
            except Exception as e:
                print(f"[text] {self.backend} 失败: {e}", flush=True)
                # 交叉兜底
                try:
                    answer = (self._call_ollama(prompt)
                              if self.backend == "llamacpp"
                              else self._call_llamacpp(prompt))
                except Exception as e2:
                    print(f"[text] 兜底也失败: {e2}", flush=True)
                    answer = ""

            if answer:
                predictions.append({
                    "result": [{
                        "from_name": "output",
                        "to_name": "prompt",
                        "type": "textarea",
                        "value": {"text": [answer]},
                    }]
                })
            else:
                predictions.append({"result": []})

        return predictions
