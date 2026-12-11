"""在后台线程里启动 engine_server 的 HTTP 服务（单进程方案）。

相比 macOS 版的「独立子进程 + 端口探测 + 看门狗」，这里直接把同一个
EngineHandler 挂在进程内的 ThreadingHTTPServer 上：
  · 端口由系统分配，不存在冲突
  · 进程退出即释放，不需要看门狗
  · 算法代码 100% 复用 engine_server.py，不产生第二份实现
"""

import threading
import traceback

from core import paths


class EngineHost:
    def __init__(self, on_ready=None, on_error=None):
        self.port = None
        self.server = None
        self._thread = None
        self._on_ready = on_ready
        self._on_error = on_error
        self.error = ""

    def start(self):
        self._thread = threading.Thread(target=self._boot, daemon=True, name="engine-boot")
        self._thread.start()

    def _boot(self):
        try:
            paths.setup_env()
            paths.ensure_engine_importable()
            import engine_server as es

            from http.server import ThreadingHTTPServer

            # 端口传 0 让系统挑一个空闲端口，彻底避免与其它程序撞车
            self.server = ThreadingHTTPServer(("127.0.0.1", 0), es.EngineHandler)
            self.port = self.server.server_address[1]

            threading.Thread(target=self.server.serve_forever, daemon=True,
                             name="engine-http").start()
            # 模型预热与 macOS 版一致：后台加载，界面出图前即可就绪
            threading.Thread(target=es._safe_preload, daemon=True,
                             name="engine-preload").start()

            if self._on_ready:
                self._on_ready(self.port)
        except Exception as exc:  # noqa: BLE001
            self.error = f"{exc}"
            traceback.print_exc()
            if self._on_error:
                self._on_error(self.error)

    def shutdown(self):
        try:
            if self.server is not None:
                self.server.shutdown()
                self.server.server_close()
        except Exception:  # noqa: BLE001
            pass
