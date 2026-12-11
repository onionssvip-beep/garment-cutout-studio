"""白底精修台 · Windows 版入口。

架构：PySide6 界面 + engine_server 的 HTTP 服务跑在同一进程的后台线程。
算法逻辑全部复用仓库根目录的 engine_server.py，不维护第二份实现。
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from PySide6.QtCore import QObject, Qt, Signal  # noqa: E402
from PySide6.QtWidgets import QApplication  # noqa: E402

from core import paths  # noqa: E402

paths.setup_env()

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
    window._engine_host = host      # 持有引用，避免被回收

    window.show()
    host.start()                    # 后台导入 torch 并预热模型

    def _cleanup():
        host.shutdown()

    app.aboutToQuit.connect(_cleanup)
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())
