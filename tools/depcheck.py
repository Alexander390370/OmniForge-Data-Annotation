import importlib
mods = ["torch", "transformers", "peft", "datasets", "bitsandbytes", "accelerate"]
for m in mods:
    try:
        mod = importlib.import_module(m)
        v = getattr(mod, "__version__", "")
        print("OK   %-14s %s" % (m, v))
    except Exception:
        print("MISS %s" % m)
try:
    import torch
    print("cuda available:", torch.cuda.is_available())
    if torch.cuda.is_available():
        print("gpu:", torch.cuda.get_device_name(0))
except Exception as e:
    print("torch probe fail:", e)
