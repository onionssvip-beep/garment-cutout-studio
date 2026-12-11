"""极简 HTTP 客户端（只用标准库，避免额外依赖）。"""

import json
import urllib.error
import urllib.request


class ApiError(RuntimeError):
    pass


class Api:
    def __init__(self):
        self.port = None
        # 显式禁用代理：本机回环地址绝不该走系统代理
        self._opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))

    def set_port(self, port: int):
        self.port = port

    @property
    def base(self):
        if not self.port:
            raise ApiError("引擎尚未就绪")
        return f"http://127.0.0.1:{self.port}"

    def _request(self, path, payload=None, timeout=30):
        url = self.base + path
        data = None
        if payload is not None:
            data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        req = urllib.request.Request(
            url, data=data,
            method="POST" if payload is not None else "GET",
            headers={"Content-Type": "application/json"},
        )
        try:
            with self._opener.open(req, timeout=timeout) as resp:
                return json.loads(resp.read().decode("utf-8"))
        except urllib.error.HTTPError as exc:
            body = exc.read().decode("utf-8", "replace")
            try:
                return json.loads(body)
            except Exception:  # noqa: BLE001
                raise ApiError(f"HTTP {exc.code}: {body[:200]}") from exc
        except urllib.error.URLError as exc:
            raise ApiError(f"无法连接引擎：{exc.reason}") from exc
        except TimeoutError as exc:
            raise ApiError("引擎响应超时") from exc

    # ---- 接口封装 ----
    def health(self, timeout=3):
        return self._request("/health", timeout=timeout)

    def process_single(self, payload, timeout=600):
        return self._request("/process_single", payload, timeout=timeout)

    def batch_start(self, payload, timeout=60):
        return self._request("/batch/start", payload, timeout=timeout)

    def batch_status(self, timeout=10):
        return self._request("/batch/status", timeout=timeout)

    def batch_stop(self, timeout=15):
        return self._request("/batch/stop", {}, timeout=timeout)

    def batch_retry(self, payload, timeout=30):
        return self._request("/batch/retry", payload, timeout=timeout)

    def shutdown(self):
        try:
            self._request("/shutdown", {}, timeout=5)
        except Exception:  # noqa: BLE001
            pass
