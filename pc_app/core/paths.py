"""资源路径解析：兼容开发目录与 PyInstaller 打包后的运行环境。"""

import os
import sys
from pathlib import Path

APP_NAME = "白底精修台"
APP_VERSION = "1.0.0-win"


def resource_root() -> Path:
    """返回随程序分发的内容目录（hf_cache、模型等放在这里）。"""
    if getattr(sys, "frozen", False):
        # PyInstaller: onedir 模式在 _internal，onefile 模式在临时解包目录
        base = getattr(sys, "_MEIPASS", None)
        if base:
            return Path(base)
        return Path(sys.executable).resolve().parent
    # 开发模式：pc_app/core/paths.py -> 仓库根目录
    return Path(__file__).resolve().parent.parent.parent


def hf_cache_dir() -> Path:
    return resource_root() / "hf_cache"


def setup_env():
    """必须在导入 torch / transformers 之前调用。"""
    os.environ.setdefault("HF_HOME", str(hf_cache_dir()))
    os.environ.setdefault("HF_HUB_OFFLINE", "1")
    os.environ.setdefault("HF_HUB_DISABLE_XET", "1")
    os.environ.setdefault("PYTORCH_ENABLE_MPS_FALLBACK", "1")
    # 减少 Windows 控制台噪声
    os.environ.setdefault("KMP_WARNINGS", "0")


def ensure_engine_importable():
    """开发模式下把仓库根目录加入 sys.path，使 import engine_server 可用。"""
    root = str(resource_root())
    if root not in sys.path:
        sys.path.insert(0, root)
