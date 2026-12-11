# -*- mode: python ; coding: utf-8 -*-
"""PyInstaller 打包配置 —— 单文件 exe（可选）。

用法（Windows、本目录内）：
    pyinstaller build_win_onefile.spec --noconfirm

产物：dist/白底精修台.exe —— 一个文件，双击即用，可任意拷贝。

⚠️ 代价：torch(CPU) + 模型 + PySide6 合计约 1.4GB 全塞进一个 exe。
   Windows 每次启动都要把它解压到临时目录，首启约 30–90 秒，运行期间额外占一份磁盘。
   日常使用建议用目录版（build_win.spec），启动只需 3–8 秒。
"""

import importlib.util
import os
import sys
from pathlib import Path

PC_APP = Path(SPECPATH).resolve()
REPO = PC_APP.parent


def _pkg_root(name):
    spec = importlib.util.find_spec(name)
    return Path(spec.origin).parent if spec and spec.origin else None


# ---------- 1. 模型目录 ----------
_candidates = []
if os.environ.get("WHITEBG_HF_DIR"):
    _candidates.append(Path(os.environ["WHITEBG_HF_DIR"]).expanduser())
_candidates += [REPO / "hf_cache_win", REPO / "hf_cache"]
HF_DIR = next((p for p in _candidates if (p / "hub").is_dir()), None)

if HF_DIR is None:
    raise SystemExit(
        "\n[打包中止] 找不到模型缓存，请先执行：\n"
        "    python pc_app/tools/stage_hf_cache.py\n"
    )


def _check_weights(root):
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
    # transformers 的 Auto* 是惰性属性，静态分析看不到，必须作为数据带上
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

# 注意：不要排除 unittest —— torch 导入期就依赖它
excludes = [
    "matplotlib", "IPython", "notebook", "jupyter",
    "tkinter", "pydoc_data",
    "torch.utils.tensorboard", "tensorboard",
    "gradio", "gradio_client", "fastapi", "uvicorn", "starlette", "websockets",
    "PySide6.QtWebEngineCore", "PySide6.QtWebEngineWidgets", "PySide6.QtMultimedia",
    "PySide6.QtQuick", "PySide6.QtQml", "PySide6.Qt3DCore", "PySide6.QtCharts",
    "PySide6.QtDataVisualization", "PySide6.QtBluetooth", "PySide6.QtNfc",
]

print(f"[spec] 模型目录：{HF_DIR}")
print(f"[spec] torchvision 动态库：{len(binaries)} 个")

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
    a.binaries,
    a.datas,
    [],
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
