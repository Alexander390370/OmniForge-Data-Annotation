from label_studio_ml.api import init_app
from model import YoloImagePreannotator

app = init_app(model_class=YoloImagePreannotator)