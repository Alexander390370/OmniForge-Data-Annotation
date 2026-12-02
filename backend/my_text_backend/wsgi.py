from label_studio_ml.api import init_app
from model import OllamaTextPreannotator

app = init_app(model_class=OllamaTextPreannotator)
