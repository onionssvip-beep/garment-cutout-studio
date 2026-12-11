# -*- mode: python ; coding: utf-8 -*-
"""PyInstaller 打包配置（Windows）。

用法（在 Windows 上、本目录内）：
    pyinstaller build_win.spec --noconfirm --clean

产物：
    dist/白底精修台/白底精修台.exe      ← 双击即用（推荐）
    整个 dist/白底精修台 目录即绿色版，可整体拷贝到任意 Windows 电脑
"""

import os
import sys
from pathlib import Path

# SPECPATH 由 PyInstaller 注入，指向本文件所在目录（pc_app）
PC_APP = Path(SPECPATH).resolve()
REPO = PC_APP.parent
HF_CACHE = REPO / "hf_cache"

datas = []
if HF_CACHE.is_dir():
    # 模型与分词器一起打包，保证离线可用
    datas.append((str(HF_CACHE), "hf_cache"))
else:
    print("!! 警告：未找到 hf_cache/，打出来的包无法离线加载模型", file=sys.stderr)

# 引擎是仓库根目录下的模块，必须显式声明，否则 PyInstaller 扫描不到
hiddenimports = [
    "engine_server",
    "timm", "timm.layers", "einops", "kornia",
    "skimage", "scipy", "scipy.ndimage",
    "transformers", "transformers.models",
    "PIL.Image", "PIL.ImageOps",
]

# 明确排除掉与抠图无关的重型包，否则体积会翻倍
excludes = [
    "matplotlib", "IPython", "notebook", "jupyter", "pandas",
    "tkinter", "test", "unittest", "pydoc_data",
    "torch.utils.tensorboard", "tensorboard",
    # transformers 会间接牵入 gradio 全家桶（fastapi/uvicorn 等），本项目完全用不到
    "gradio", "gradio_client", "fastapi", "uvicorn", "starlette", "websockets",
    "PySide6.QtWebEngineCore", "PySide6.QtWebEngineWidgets", "PySide6.QtMultimedia",
    "PySide6.QtQuick", "PySide6.QtQml", "PySide6.Qt3DCore", "PySide6.QtCharts",
    "PySide6.QtDataVisualization", "PySide6.QtBluetooth", "PySide6.QtNfc",
]

a = Analysis(
    ["main.py"],
    pathex=[str(PC_APP), str(REPO)],
    binaries=[],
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
    console=False,          # 无控制台窗口
    disable_windowed_traceback=False,
    # .ico 仅 Windows 可用；在其它平台验证 spec 时忽略，避免构建失败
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
