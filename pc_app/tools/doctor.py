"""Windows 环境自检。出问题时先跑这个，比截图有用得多。

用法（Windows，源码方式）：
    .venv-win\\Scripts\\python.exe tools\\doctor.py

它会依次检查：Python 版本 → 依赖是否齐全 → 模型缓存是否完好 → 能否真的跑通一张图。
每一步失败都会直接告诉你怎么修。
"""

import platform
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

# 必须在导入 transformers / torch 之前设好 HF_HOME：它们导入时就会把路径固化下来，
# 设晚了会去默认的 ~/.cache/huggingface 找模型，然后报「离线也找不到文件」。
from core import paths  # noqa: E402

paths.setup_env()
paths.ensure_engine_importable()

OK, BAD, WARN = "[通过]", "[失败]", "[注意]"
problems = []


def line(tag, text):
    print(f"{tag} {text}")


def check_python():
    ver = sys.version_info
    line(OK if ver >= (3, 9) else BAD, f"Python {platform.python_version()} ({platform.machine()})")
    if ver[:2] != (3, 11):
        line(WARN, "推荐 Python 3.11（torch/transformers 版本按 3.11 锁定）")


def check_deps():
    mods = [
        ("PySide6", "PySide6"), ("torch", "torch"), ("torchvision", "torchvision"),
        ("transformers", "transformers"), ("cv2", "opencv-python"),
        ("PIL", "pillow"), ("numpy", "numpy"), ("scipy", "scipy"),
        ("timm", "timm"), ("einops", "einops"), ("kornia", "kornia"),
        ("skimage", "scikit-image"),
    ]
    for mod, name in mods:
        try:
            m = __import__(mod)
            ver = getattr(m, "__version__", "?")
            line(OK, f"{name:16s} {ver}")
        except Exception as exc:  # noqa: BLE001
            line(BAD, f"{name:16s} 导入失败：{exc}")
            problems.append(f"缺少依赖 {name}：pip install -r pc_app/requirements-win.txt")


def check_device():
    try:
        import torch
        cuda = torch.cuda.is_available()
        if cuda:
            name = torch.cuda.get_device_name(0)
            line(OK, f"计算设备 CUDA · {name}")
        else:
            line(WARN, "计算设备 CPU（无 CUDA）。可用，但单张约 8–20 秒；"
                       "想更快请装 CUDA 版 torch")
    except Exception as exc:  # noqa: BLE001
        line(BAD, f"设备检查失败：{exc}")


def check_cache():
    from core import paths
    root = paths.hf_cache_dir()
    if not (root / "hub").is_dir():
        line(BAD, f"模型缓存缺失：{root}/hub 不存在")
        problems.append("把 hf_cache_win 放到程序目录下（见 pc_app/README.md）")
        return None
    weights = list(root.rglob("model.safetensors"))
    if not weights:
        line(BAD, "找不到 model.safetensors")
        problems.append("模型缓存不完整，请重新执行 tools/stage_hf_cache.py")
        return None
    size = weights[0].stat().st_size if weights[0].exists() else 0
    mb = size / 1024 / 1024
    if size < 300 * 1024 * 1024:
        line(BAD, f"权重只有 {mb:.0f} MB（应约 424 MB）—— 多半是符号链接死链")
        problems.append("在 Mac 上跑 tools/stage_hf_cache.py 重新拍平后拷贝")
        return None
    line(OK, f"模型缓存完好：{mb:.0f} MB @ {root}")
    return root


def check_inference(root):
    try:
        from core import paths
        paths.setup_env()
        paths.ensure_engine_importable()      # 仓库根目录加入 sys.path
        import engine_server as es
        from PIL import Image, ImageDraw

        t0 = time.time()
        es.get_model()
        line(OK, f"模型加载 {time.time() - t0:.1f}s · 设备 {es.DEVICE.upper()}")

        im = Image.new("RGB", (900, 1200), (198, 199, 197))
        d = ImageDraw.Draw(im)
        d.polygon([(300, 210), (600, 210), (770, 430), (640, 470), (640, 1010),
                   (260, 1010), (260, 470), (130, 430)], fill=(247, 247, 245))
        t0 = time.time()
        _, corner = es.process_garment(im)
        cost = time.time() - t0
        white = all(c >= 250 for c in corner)
        if white:
            line(OK, f"试抠一张 {cost:.1f}s，背景纯白 {corner}")
        else:
            line(WARN, f"试抠完成 {cost:.1f}s，但角落像素为 {corner}（非纯白）")
    except Exception as exc:  # noqa: BLE001
        line(BAD, f"推理失败：{exc}")
        problems.append(f"推理异常：{exc}")


def main():
    print("=" * 52)
    print(" 白底精修台 · Windows 环境自检")
    print("=" * 52)
    check_python()
    print("\n-- 依赖 --")
    check_deps()
    print("\n-- 设备 --")
    check_device()
    print("\n-- 模型缓存 --")
    root = check_cache()
    print("\n-- 端到端试跑 --")
    if root:
        check_inference(root)

    print("\n" + "=" * 52)
    if problems:
        print("发现问题，按下面处理：")
        for i, p in enumerate(problems, 1):
            print(f"  {i}. {p}")
        return 1
    print("全部通过，可以正常使用。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
