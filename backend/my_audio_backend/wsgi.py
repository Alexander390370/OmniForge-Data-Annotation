from model import WhisperASRBackend
from label_studio_ml.api import init_app

app = init_app(model_class=WhisperASRBackend)
