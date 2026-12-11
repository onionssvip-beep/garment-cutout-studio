# -*- mode: python ; coding: utf-8 -*-
"""PyInstaller 配置 · 单文件 exe 版本（可选）。

用法（Windows 上、本目录内）：
    pyinstaller build_win_onefile.spec --noconfirm

产物：dist/白底精修台.exe —— 一个文件，双击即用，可任意拷贝。

⚠️ 代价（务必知情）：
    torch(CPU) + 模型 + PySide6 约 1.4 GB 全部塞进一个 exe。
    Windows 每次启动都要把这 1.4 GB 解压到临时目录，首启约 30–90 秒，
    且运行期间磁盘会额外占用一份空间。
    日常使用建议用目录版（build_win.spec），启动只需 3–8 秒。
"""

import os
import sys
from pathlib import Path

from PyInstaller.utils.hooks import collect_dynamic_libs

PC_APP = Path(SPECPATH).resolve()
REPO = PC_APP.parent

_candidates = []
if os.environ.get("WHITEBG_HF_DIR"):
    _candidates.append(Path(os.environ["WHITEBG_HF_DIR"]).expanduser())
_candidates += [REPO / "hf_cache_win", REPO / "hf_cache"]
HF_DIR = next((p for p in _candidates if (p / "hub").is_dir()), None)

if HF_DIR is None:
    raise SystemExit(
        "\n[打包中止] 找不到模型缓存。请先执行：\n"
        "    python pc_app/tools/stage_hf_cache.py\n"
    )


def _check_weights(root: Path) -> None:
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
                "多半是符号链接没解开，请先执行 tools/stage_hf_cache.py\n"
            )


_check_weights(HF_DIR)

datas = [(str(HF_DIR), "hf_cache")]
print(f"[spec] 使用模型目录：{HF_DIR}")

hiddenimports = [
    "engine_server",
    "timm", "timm.layers", "einops", "kornia",
    "skimage", "scipy", "scipy.ndimage",
    # transformers 的 Auto* 类是惰性属性，PyInstaller 静态分析看不到，
    # 必须点名具体模块，否则打包后 from transformers import AutoModel... 直接 ImportError
    "transformers",
    "transformers.models.auto",
    "transformers.models.auto.modeling_auto",
    "transformers.models.auto.configuration_auto",
    "transformers.models.auto.image_processing_auto",
    "transformers.models.auto.processing_auto",
    "transformers.utils.import_utils",
    "PIL.Image", "PIL.ImageOps",
]

excludes = [
    # 注意：不能排除 unittest —— torch.utils._config_module 在导入期就 import 它，
    # 排除后打包产物会直接 ModuleNotFoundError 启动失败（实测踩过）。
    "matplotlib", "IPython", "notebook", "jupyter",
    "tkinter", "pydoc_data",
    "torch.utils.tensorboard", "tensorboard",
    "gradio", "gradio_client", "fastapi", "uvicorn", "starlette", "websockets",
    "PySide6.QtWebEngineCore", "PySide6.QtWebEngineWidgets", "PySide6.QtMultimedia",
    "PySide6.QtQuick", "PySide6.QtQml", "PySide6.Qt3DCore", "PySide6.QtCharts",
    "PySide6.QtDataVisualization", "PySide6.QtBluetooth", "PySide6.QtNfc",
]

# torchvision 的 C++ 扩展（image/_C）与 torch 的 dylib 必须显式收集，
# 否则打包后报「operator torchvision::nms does not exist」
binaries = collect_dynamic_libs("torchvision") + collect_dynamic_libs("torch")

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
