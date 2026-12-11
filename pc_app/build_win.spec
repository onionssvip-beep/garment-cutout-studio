# -*- mode: python ; coding: utf-8 -*-
"""PyInstaller 打包配置 —— 目录版（推荐）。

用法（Windows、本目录内）：
    pyinstaller build_win.spec --noconfirm

产物：
    dist/白底精修台/白底精修台.exe      ← 双击即用
    整个 dist/白底精修台 即绿色版，可整体拷到任意 Windows 电脑
"""

import importlib.util
import os
import sys
from pathlib import Path

PC_APP = Path(SPECPATH).resolve()
REPO = PC_APP.parent


def _pkg_root(name):
    """按实际会被 import 的那个包定位，避免多环境串味。"""
    spec = importlib.util.find_spec(name)
    return Path(spec.origin).parent if spec and spec.origin else None


# ---------- 1. 模型目录 ----------
_candidates = []
if os.environ.get("WHITEBG_HF_DIR"):
    _candidates.append(Path(os.environ["WHITEBG_HF_DIR"]).expanduser())
_candidates += [REPO / "hf_cache_win", REPO / "hf_cache"]   # 拍平版优先
HF_DIR = next((p for p in _candidates if (p / "hub").is_dir()), None)

if HF_DIR is None:
    raise SystemExit(
        "\n[打包中止] 找不到模型缓存，请先执行：\n"
        "    python pc_app/tools/stage_hf_cache.py\n"
    )


def _check_weights(root):
    """权重若是符号链接，拷到 Windows 会变 0 字节死链，这里提前拦下。"""
    files = list(root.rglob("model.safetensors")) + list(root.rglob("*.bin"))
    if not files:
        raise SystemExit("\n[打包中止] 模型目录里没有权重文件。\n")
    for f in files:
        try:
            size = f.stat().st_size
        except OSError:
            size = 0
        if size < 300 * 1024 * 1024:
            raise SystemExit(
                f"\n[打包中止] 权重只有 {size / 1024 / 1024:.0f} MB（应约 424 MB）：{f}\n"
                "多半是符号链接没解开，请先执行 pc_app/tools/stage_hf_cache.py\n"
            )


_check_weights(HF_DIR)

# ---------- 2. 动态库（必须在 Analysis 之前算好） ----------
binaries = []
_tv_root = _pkg_root("torchvision")
if _tv_root:
    # torchvision 的 C++ 扩展（_C_stable.so / image_stable.so / *.pyd）
    # 不收集会在运行时抛「operator torchvision::nms does not exist」
    for pattern in ("*.so", "*.dylib", "*.pyd", "*.dll"):
        for f in _tv_root.glob(pattern):
            binaries.append((str(f), "torchvision"))
    _dylibs = _tv_root / ".dylibs"
    if _dylibs.is_dir():
        for f in _dylibs.iterdir():
            binaries.append((str(f), "torchvision/.dylibs"))

# ---------- 3. 数据文件 ----------
datas = [(str(HF_DIR), "hf_cache")]

_tf_root = _pkg_root("transformers")
if _tf_root and (_tf_root / "models" / "auto").is_dir():
    # transformers 的 Auto* 是惰性属性，PyInstaller 静态分析看不到对应模块，
    # 而 hook 又把 transformers 当源码文件收集，hiddenimports 补不进来，
    # 结果打包后 ImportError: cannot import name 'AutoModelForImageSegmentation'。
    datas.append((str(_tf_root / "models" / "auto"), "transformers/models/auto"))

# ---------- 4. 模块 ----------
hiddenimports = [
    "engine_server",
    "timm", "timm.layers", "einops", "kornia",
    "skimage", "scipy", "scipy.ndimage",
    "transformers",
    "transformers.models.auto",
    "transformers.models.auto.modeling_auto",
    "transformers.models.auto.configuration_auto",
    "transformers.models.auto.image_processing_auto",
    "PIL.Image", "PIL.ImageOps",
]

# 注意：不要排除 unittest —— torch.utils._config_module 导入期就 import 它，
# 排除后打包产物会直接 ModuleNotFoundError 启动失败（实测踩过）。
excludes = [
    "matplotlib", "IPython", "notebook", "jupyter",
    "tkinter", "pydoc_data",
    "torch.utils.tensorboard", "tensorboard",
    # transformers 会间接牵入 gradio 全家桶（fastapi/uvicorn 等），本项目完全用不到
    "gradio", "gradio_client", "fastapi", "uvicorn", "starlette", "websockets",
    "PySide6.QtWebEngineCore", "PySide6.QtWebEngineWidgets", "PySide6.QtMultimedia",
    "PySide6.QtQuick", "PySide6.QtQml", "PySide6.Qt3DCore", "PySide6.QtCharts",
    "PySide6.QtDataVisualization", "PySide6.QtBluetooth", "PySide6.QtNfc",
]

print(f"[spec] 模型目录：{HF_DIR}")
print(f"[spec] torchvision 动态库：{len(binaries)} 个")
print(f"[spec] transformers：{_tf_root}")

a = Analysis(
    ["main.py"],
    pathex=[str(PC_APP), str(REPO)],
    binaries=binaries,
    datas=datas,
    hiddenimports=hiddenimports,
    hookspath=[],
    runtime_hooks=[],
    excludes=excludes,
    noarchive=False,
)

pyz = PYZ(a.pure)

exe = EXE(
    pyz,
    a.scripts,
    [],
    exclude_binaries=True,
    name="白底精修台",
    debug=False,
    bootloader_ignore_signals=False,
    strip=False,
    upx=False,
    console=False,
    disable_windowed_traceback=False,
    icon=str(PC_APP / "assets" / "app.ico")
    if sys.platform == "win32" and (PC_APP / "assets" / "app.ico").exists() else None,
)

coll = COLLECT(
    exe,
    a.binaries,
    a.datas,
    strip=False,
    upx=False,
    name="白底精修台",
)
