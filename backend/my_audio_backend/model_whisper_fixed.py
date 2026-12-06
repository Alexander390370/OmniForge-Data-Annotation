import os
from label_studio_ml.model import LabelStudioMLBase
from faster_whisper import WhisperModel


def _load_model():
    """
    GPU 优先，失败自动降级 CPU。

    背景（2026-11-27 修复）：
      ls_ml 环境里 torch 是 cu13，nvidia-cublas 装的是 libcublas.so.13，
      但 CTranslate2 4.8.2 硬找 libcublas.so.12 →
      报 "Library libcublas.so.12 is not found or cannot be loaded"。
      已把 cu13 库软链到 .so.12（见 _fix/fix_whisper2.sh），GPU 恢复可用；
      但仍保留 CPU 兜底，避免换机器/重装环境后再挂。
    """
    model_dir = os.path.expanduser(
        os.environ.get("WHISPER_MODEL_DIR", "~/faster-whisper-small")
    )
    attempts = [
        ("cuda", "int8_float32"),
        ("cuda", "float16"),
        ("cpu", "int8"),
    ]
    for device, compute_type in attempts:
        try:
            m = WhisperModel(model_dir, device=device, compute_type=compute_type)
            print(f"[whisper] 加载成功 device={device} compute_type={compute_type}", flush=True)
            return m
        except Exception as e:
            print(f"[whisper] device={device}/{compute_type} 失败: {e}", flush=True)
            continue
    raise RuntimeError("Whisper 模型在所有 device 组合下都加载失败")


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

            # 本地读音频逻辑，避开HTTP 401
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
                # VAD过滤静音，best_of=1降显存
                segments, info = model.transcribe(
                    audio_path, language="zh", vad_filter=True,
                    best_of=1, beam_size=2, initial_prompt="以下是普通话语音转写。"
                )
                full_text = "".join([seg.text for seg in segments]).strip()
                if full_text:
                    predictions.append({
                        "result": [{
                            "from_name": self.from_name, "to_name": self.to_name,
                            "type": "textarea", "value": {"text": [full_text]}
                        }]
                    })
                else:
                    predictions.append({"result": []})
            except Exception as e:
                print(f"[Whisper错误] {e}", flush=True)
                predictions.append({"result": []})
        return predictions
