import os
from label_studio_ml.model import LabelStudioMLBase
from faster_whisper import WhisperModel

# 模型目录：优先用 large-v3，回退 small
_MODEL_CANDIDATES = [
    "/mnt/c/Users/34246/Documents/deepseek-harness/default-workspace/models/faster-whisper-large-v3",
    os.path.expanduser("~/faster-whisper-large-v3"),
    os.path.expanduser("~/faster-whisper-small"),
]


def _pick_model_dir():
    for p in _MODEL_CANDIDATES:
        if os.path.isdir(p) and os.path.exists(os.path.join(p, "model.bin")):
            return p
    return os.path.expanduser("~/faster-whisper-small")


def _load_model():
    model_dir = _pick_model_dir()
    print(f"[whisper] model dir = {model_dir}", flush=True)

    attempts = [
        ("cuda", "float16"),
        ("cuda", "int8_float32"),
        ("cpu", "int8"),
    ]
    for device, compute_type in attempts:
        try:
            m = WhisperModel(model_dir, device=device, compute_type=compute_type)
            print(f"[whisper] loaded device={device} compute={compute_type}", flush=True)
            return m
        except Exception as e:
            print(f"[whisper] {device}/{compute_type} failed: {e}", flush=True)
    raise RuntimeError("whisper 在所有 device 组合下都加载失败")


model = _load_model()


class WhisperASRBackend(LabelStudioMLBase):
    def __init__(self, **kwargs):
        super(WhisperASRBackend, self).__init__(**kwargs)
        self.from_name = "transcription"
        self.to_name = "audio"

    def predict(self, tasks, **kwargs):
        predictions = []
        for task in tasks:
            audio_url = task['data'].get('audio', '')
            audio_path = None

            if audio_url.startswith('/data/'):
                local_path = os.path.expanduser(
                    f"~/label_studio_data/media{audio_url.replace('/data', '')}"
                )
                if os.path.exists(local_path):
                    audio_path = local_path

            if audio_path is None:
                print(f"[whisper] 找不到音频: {audio_url}", flush=True)
                predictions.append({"result": []})
                continue

            try:
                segments, info = model.transcribe(
                    audio_path,
                    language="zh",
                    vad_filter=True,
                    beam_size=5,
                    best_of=5,
                    initial_prompt="以下是普通话语音转写。",
                )
                full_text = "".join([seg.text for seg in segments]).strip()
                if full_text:
                    predictions.append({
                        "result": [{
                            "from_name": self.from_name,
                            "to_name": self.to_name,
                            "type": "textarea",
                            "value": {"text": [full_text]},
                        }]
                    })
                else:
                    predictions.append({"result": []})
            except Exception as e:
                print(f"[Whisper错误] {e}", flush=True)
                predictions.append({"result": []})
        return predictions
