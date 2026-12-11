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

from PyInstaller.utils.hooks import collect_dynamic_libs

# SPECPATH 由 PyInstaller 注入，指向本文件所在目录（pc_app）
PC_APP = Path(SPECPATH).resolve()
REPO = PC_APP.parent

# 模型目录选择顺序：
#   1) 环境变量 WHITEBG_HF_DIR（build_windows.bat 会设置）
#   2) repo/hf_cache_win —— 由 tools/stage_hf_cache.py 拍平、可直接拷到 Windows
#   3) repo/hf_cache —— macOS 本地的原始缓存（含符号链接）
_candidates = []
if os.environ.get("WHITEBG_HF_DIR"):
    _candidates.append(Path(os.environ["WHITEBG_HF_DIR"]).expanduser())
_candidates += [REPO / "hf_cache_win", REPO / "hf_cache"]
HF_DIR = next((p for p in _candidates if (p / "hub").is_dir()), None)

if HF_DIR is None:
    raise SystemExit(
        "\n[打包中止] 找不到模型缓存。请先执行：\n"
        "    python pc_app/tools/stage_hf_cache.py\n"
        "或把 hf_cache 放到仓库根目录。\n"
    )


def _check_weights(root: Path) -> None:
    """权重是符号链接时，Windows 上会变成 0 字节死链，这里提前拦住。"""
    files = list(root.rglob("model.safetensors")) + list(root.rglob("*.bin"))
    if not files:
        raise SystemExit("\n[打包中止] 模型目录里没有权重文件（model.safetensors）。\n")
    for f in files:
        try:
            size = f.stat().st_size
        except OSError:
            size = 0
        if size < 300 * 1024 * 1024:
            raise SystemExit(
                f"\n[打包中止] 权重文件只有 {size / 1024 / 1024:.0f} MB（应约 424 MB）：{f}\n"
                "多半是符号链接没解开。请先执行：\n"
                "    python pc_app/tools/stage_hf_cache.py\n"
            )


_check_weights(HF_DIR)

datas = [(str(HF_DIR), "hf_cache")]
print(f"[spec] 使用模型目录：{HF_DIR}")

# 引擎是仓库根目录下的模块，必须显式声明，否则 PyInstaller 扫描不到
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

# 明确排除掉与抠图无关的重型包，否则体积会翻倍
excludes = [
    # 注意：不能排除 unittest —— torch.utils._config_module 在导入期就 import 它，
    # 排除后打包产物会直接 ModuleNotFoundError 启动失败（实测踩过）。
    "matplotlib", "IPython", "notebook", "jupyter",
    "tkinter", "pydoc_data",
    "torch.utils.tensorboard", "tensorboard",
    # transformers 会间接牵入 gradio 全家桶（fastapi/uvicorn 等），本项目完全用不到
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
