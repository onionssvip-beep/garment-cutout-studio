"""白底精修台 · Windows 版入口。

架构：PySide6 界面 + engine_server 的 HTTP 服务跑在同一进程的后台线程。
算法逻辑全部复用仓库根目录的 engine_server.py，不维护第二份实现。
"""

import os
import sys
import tempfile
import traceback
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from PySide6.QtCore import QObject, Qt, Signal  # noqa: E402
from PySide6.QtWidgets import QApplication  # noqa: E402

from core import paths  # noqa: E402

paths.setup_env()


def _setup_logging():
    """打包成无控制台 exe 后，sys.stdout/stderr 是 None。

    engine_server 里有大量 print 与 tqdm 输出，若 stdout 为 None，
    任何一次打印都会抛 AttributeError 把模型加载打断。这里把它们重定向到日志文件，
    同时也让用户机器上的崩溃能留下可诊断的记录。
    """
    if not getattr(sys, "frozen", False):
        return None
    base = os.environ.get("LOCALAPPDATA") or tempfile.gettempdir()
    candidates = [Path(base) / "WhiteBGStudio", Path(tempfile.gettempdir())]
    for folder in candidates:
        try:
            folder.mkdir(parents=True, exist_ok=True)
            handle = open(folder / "app.log", "a", buffering=1, encoding="utf-8")
            break
        except Exception:  # noqa: BLE001
            handle = None
    else:
        return None

    if sys.stdout is None:
        sys.stdout = handle
    if sys.stderr is None:
        sys.stderr = handle

    def _hook(exc_type, exc, tb):
        handle.write("".join(traceback.format_exception(exc_type, exc, tb)))
        handle.flush()
        sys.__excepthook__(exc_type, exc, tb)

    sys.excepthook = _hook
    return handle


_LOG_HANDLE = _setup_logging()

from core.api import Api  # noqa: E402
from core.engine_host import EngineHost  # noqa: E402
from ui.main_window import MainWindow  # noqa: E402


class EngineBridge(QObject):
    """把引擎线程的回调安全地送回界面线程。"""

    ready = Signal(int)
    failed = Signal(str)


def main():
    app = QApplication(sys.argv)
    app.setApplicationName("白底精修台")
    app.setApplicationDisplayName("白底精修台")
    app.setStyle("Fusion")

    api = Api()
    window = MainWindow(api)

    bridge = EngineBridge()
    bridge.ready.connect(window.set_engine_port, Qt.QueuedConnection)
    bridge.failed.connect(window.set_engine_error, Qt.QueuedConnection)

    host = EngineHost(
        on_ready=lambda port: bridge.ready.emit(port),
        on_error=lambda message: bridge.failed.emit(message),
    )
    window.engine_host = host      # 持有引用，避免被回收

    window.show()
    host.start()                    # 后台导入 torch 并预热模型

    def _cleanup():
        host.shutdown()

    app.aboutToQuit.connect(_cleanup)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
