"""后台任务小工具：把阻塞调用丢进线程，用信号回主线程。"""

import threading
import traceback

from PySide6.QtCore import QObject, Signal


class Worker(QObject):
    done = Signal(object)
    failed = Signal(str)

    def __init__(self, fn, *args, **kwargs):
        super().__init__()
        self._fn = fn
        self._args = args
        self._kwargs = kwargs

    def start(self):
        threading.Thread(target=self._run, daemon=True).start()
        return self

    def _run(self):
        try:
            result = self._fn(*self._args, **self._kwargs)
        except Exception as exc:  # noqa: BLE001
            traceback.print_exc()
            self.failed.emit(str(exc))
            return
        self.done.emit(result)
