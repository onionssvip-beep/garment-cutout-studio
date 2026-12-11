"""批量队列视图：选目录 → 跑批 → 进度与列表 → 暂停 / 一键重试失败。"""

from pathlib import Path

from PySide6.QtCore import Qt, QTimer, Signal
from PySide6.QtWidgets import (
    QAbstractItemView, QFileDialog, QFrame, QHBoxLayout, QHeaderView, QLabel,
    QProgressBar, QPushButton, QTableWidget, QTableWidgetItem, QVBoxLayout, QWidget,
)

from core.models import MattingSettings
from ui.theme import Palette
from ui.worker import Worker

POLL_MS = 600


class BatchView(QWidget):
    status_message = Signal(str, str)      # (文本, 类型 hint|error|success)

    def __init__(self, api, settings: MattingSettings, parent=None):
        super().__init__(parent)
        self.api = api
        self.settings = settings
        self.input_dir = ""
        self.output_dir = ""
        self.running = False
        self.failed_count = 0
        self._p = None
        self._last_signature = None
        self._stop_requested = False

        lay = QVBoxLayout(self)
        lay.setContentsMargins(16, 14, 16, 16)
        lay.setSpacing(12)

        # ---- 目录选择 ----
        dirs = QFrame()
        dirs.setObjectName("Card")
        dirs_lay = QVBoxLayout(dirs)
        dirs_lay.setContentsMargins(16, 14, 16, 14)
        dirs_lay.setSpacing(10)

        dirs_lay.addLayout(self._dir_row("原图文件夹", True))
        dirs_lay.addLayout(self._dir_row("输出文件夹", False))
        self.dir_hint = QLabel("更换原图文件夹后需要重新选择输出文件夹，避免成片跑到旧目录里。")
        self.dir_hint.setObjectName("Hint")
        dirs_lay.addWidget(self.dir_hint)
        lay.addWidget(dirs)

        # ---- 操作区 ----
        ops = QHBoxLayout()
        ops.setSpacing(10)
        self.start_btn = QPushButton("开始批量处理")
        self.start_btn.setObjectName("Primary")
        self.start_btn.clicked.connect(self.start_batch)
        self.stop_btn = QPushButton("暂停")
        self.stop_btn.setObjectName("Secondary")
        self.stop_btn.clicked.connect(self.stop_batch)
        self.stop_btn.setEnabled(False)
        self.retry_btn = QPushButton("重试失败的 0 张")
        self.retry_btn.setObjectName("Danger")
        self.retry_btn.clicked.connect(self.retry_failed)
        self.retry_btn.hide()
        ops.addWidget(self.start_btn)
        ops.addWidget(self.stop_btn)
        ops.addWidget(self.retry_btn)
        ops.addStretch(1)
        self.summary = QLabel("")
        self.summary.setObjectName("Hint")
        ops.addWidget(self.summary)
        lay.addLayout(ops)

        # ---- 进度 ----
        self.progress = QProgressBar()
        self.progress.setRange(0, 100)
        self.progress.setValue(0)
        self.progress.setTextVisible(False)
        self.progress.setFixedHeight(8)
        lay.addWidget(self.progress)

        self.progress_text = QLabel("尚未开始")
        self.progress_text.setObjectName("Hint")
        lay.addWidget(self.progress_text)

        # ---- 结果表 ----
        self.table = QTableWidget(0, 5)
        self.table.setHorizontalHeaderLabels(["文件", "状态", "耗时", "输出", "说明"])
        self.table.verticalHeader().setVisible(False)
        self.table.setShowGrid(False)
        self.table.setSelectionMode(QAbstractItemView.NoSelection)
        self.table.setEditTriggers(QAbstractItemView.NoEditTriggers)
        self.table.setWordWrap(False)
        head = self.table.horizontalHeader()
        head.setSectionResizeMode(0, QHeaderView.Stretch)
        head.setSectionResizeMode(1, QHeaderView.Fixed)
        head.setSectionResizeMode(2, QHeaderView.Fixed)
        head.setSectionResizeMode(3, QHeaderView.Stretch)
        head.setSectionResizeMode(4, QHeaderView.Stretch)
        self.table.setColumnWidth(1, 72)
        self.table.setColumnWidth(2, 68)
        lay.addWidget(self.table, 1)

    # ---- 目录行 ----
    def _dir_row(self, title, is_input):
        row = QHBoxLayout()
        row.setSpacing(10)
        label = QLabel(title)
        label.setObjectName("SettingLabel")
        label.setFixedWidth(74)
        box = QLabel("未选择")
        box.setObjectName("PathBox")
        box.setMinimumWidth(200)
        btn = QPushButton("选择…")
        btn.setObjectName("Secondary")
        btn.setFixedWidth(76)
        if is_input:
            self.in_box = box
            btn.clicked.connect(self.pick_input)
        else:
            self.out_box = box
            btn.clicked.connect(self.pick_output)
        row.addWidget(label)
        row.addWidget(box, 1)
        row.addWidget(btn)
        return row

    def pick_input(self):
        path = QFileDialog.getExistingDirectory(self, "选择原图文件夹", self.input_dir or str(Path.home()))
        if not path:
            return
        self.input_dir = path
        self.in_box.setText(self._ellipsis(path))
        self.in_box.setToolTip(path)
        # 换原图目录必须重选输出目录（与 macOS 版一致的决策）
        if self.output_dir:
            self.output_dir = ""
            self.out_box.setText("未选择（请为新原图目录重新选择）")
            self.out_box.setToolTip("")
        self._reset_table()

    def pick_output(self):
        path = QFileDialog.getExistingDirectory(self, "选择输出文件夹", self.output_dir or str(Path.home()))
        if not path:
            return
        self.output_dir = path
        self.out_box.setText(self._ellipsis(path))
        self.out_box.setToolTip(path)

    @staticmethod
    def _ellipsis(path, limit=48):
        return path if len(path) <= limit else "…" + path[-(limit - 1):]

    # ---- 批处理 ----
    def start_batch(self):
        if self.running:
            return
        if not self.input_dir:
            self.status_message.emit("请先选择原图文件夹", "error")
            return
        if not self.output_dir:
            self.status_message.emit("请先选择输出文件夹", "error")
            return
        if Path(self.input_dir).resolve() == Path(self.output_dir).resolve():
            self.status_message.emit("输出文件夹不能与原图文件夹相同", "error")
            return

        self.start_btn.setEnabled(False)
        self._reset_table()
        payload = self.settings.batch_payload(self.input_dir, self.output_dir)
        worker = Worker(lambda: self.api.batch_start(payload))
        worker.done.connect(self._on_started)
        worker.failed.connect(self._on_start_failed)
        self._worker = worker
        worker.start()

    def _on_started(self, resp):
        if not resp.get("ok"):
            self.start_btn.setEnabled(True)
            self.status_message.emit(resp.get("error", "无法启动批量任务"), "error")
            return
        conflicts = resp.get("conflicts") or 0
        if conflicts > 0:
            if resp.get("overwrite"):
                self.status_message.emit(f"将覆盖 {conflicts} 个同名文件", "error")
            else:
                self.status_message.emit(f"{conflicts} 个同名文件将自动加后缀保存", "hint")
        self.running = True
        self._stop_requested = False
        self.retry_btn.hide()
        self.stop_btn.setEnabled(True)
        self.start_btn.setEnabled(False)
        self.timer = QTimer(self)
        self.timer.timeout.connect(self.poll)
        self.timer.start(POLL_MS)
        self.poll()

    def _on_start_failed(self, message):
        self.start_btn.setEnabled(True)
        self.status_message.emit(message, "error")

    def poll(self):
        try:
            status = self.api.batch_status()
        except Exception:  # noqa: BLE001
            return
        self._render(status)
        if not status.get("running"):
            self._finish(status)

    def _render(self, s):
        total = s.get("total") or 0
        done = s.get("done") or 0
        success = s.get("success") or 0
        failed = s.get("failed") or 0
        renamed = s.get("renamed") or 0
        elapsed = s.get("elapsed") or 0
        eta = s.get("eta_sec") or 0
        current = s.get("current_file") or ""

        pct = int(done * 100 / total) if total else 0
        self.progress.setValue(pct)
        parts = [f"{done}/{total}", f"成功 {success}", f"失败 {failed}"]
        if renamed:
            parts.append(f"改名 {renamed}")
        parts.append(f"已用 {self._dur(elapsed)}")
        if s.get("running") and eta:
            parts.append(f"剩余约 {self._dur(eta)}")
        if s.get("running") and current:
            parts.append(f"正在处理 {current}")
        self.progress_text.setText(" · ".join(parts))

        items = s.get("items") or []
        signature = (len(items), items[0].get("name") if items else "", total)
        if signature != self._last_signature:
            self._last_signature = signature
            self._fill_table(items)
        self.failed_count = failed

    def _fill_table(self, items):
        self._last_items = list(items)
        self.table.setRowCount(len(items))
        for row, item in enumerate(items):
            ok = item.get("status") == "ok"
            name = item.get("name", "")
            self.table.setItem(row, 0, QTableWidgetItem(name))
            status_item = QTableWidgetItem("成功" if ok else "失败")
            if self._p is not None:
                from PySide6.QtGui import QColor
                status_item.setForeground(QColor(self._p.success if ok else self._p.danger))
            self.table.setItem(row, 1, status_item)
            self.table.setItem(row, 2, QTableWidgetItem(f'{item.get("elapsed", 0)}s'))
            self.table.setItem(row, 3, QTableWidgetItem(item.get("saved_name") or ""))
            note = item.get("error") or ("重名已加后缀" if item.get("renamed") else "")
            self.table.setItem(row, 4, QTableWidgetItem(note))
            self.table.item(row, 0).setToolTip(name)

    def _finish(self, s):
        self.running = False
        if getattr(self, "timer", None):
            self.timer.stop()
        self.start_btn.setEnabled(True)
        self.stop_btn.setEnabled(False)
        failed = s.get("failed") or 0
        self.failed_count = failed
        summary = s.get("summary") or ""
        renamed = s.get("renamed") or 0
        text = f"完成 · 成功 {s.get('success', 0)}"
        if failed:
            text += f" · 失败 {failed}"
        if renamed:
            text += f" · 其中 {renamed} 张因重名已加后缀"
        self.summary.setText(text)
        if summary:
            self.summary.setToolTip(summary)
        if failed and not self.running:
            self.retry_btn.setText(f"重试失败的 {failed} 张")
            self.retry_btn.show()
        else:
            self.retry_btn.hide()
        kind = "error" if failed else "success"
        self.status_message.emit(text, kind)

    def stop_batch(self):
        if not self.running or self._stop_requested:
            return
        self._stop_requested = True
        self.stop_btn.setEnabled(False)
        worker = Worker(lambda: self.api.batch_stop())
        worker.done.connect(lambda _r: self.status_message.emit(
            "已发送停止指令，当前图片完成后将立即停止", "hint"))
        self._worker = worker
        worker.start()

    def retry_failed(self):
        if self.running:
            return
        self.retry_btn.setEnabled(False)
        payload = {"overwrite": self.settings.overwrite_existing}
        worker = Worker(lambda: self.api.batch_retry(payload))
        worker.done.connect(self._on_retried)
        worker.failed.connect(lambda m: (self.retry_btn.setEnabled(True),
                                        self.status_message.emit(m, "error")))
        self._worker = worker
        worker.start()

    def _on_retried(self, resp):
        self.retry_btn.setEnabled(True)
        if not resp.get("ok"):
            self.status_message.emit(resp.get("error", "重试失败"), "error")
            return
        self.status_message.emit(f"正在重试 {resp.get('total', 0)} 张失败图片", "hint")
        self.retry_btn.hide()
        self.running = True
        self._stop_requested = False
        self.start_btn.setEnabled(False)
        self.stop_btn.setEnabled(True)
        self._last_signature = None
        if not getattr(self, "timer", None):
            self.timer = QTimer(self)
            self.timer.timeout.connect(self.poll)
        self.timer.start(POLL_MS)

    def _reset_table(self):
        self.table.setRowCount(0)
        self.progress.setValue(0)
        self.progress_text.setText("尚未开始")
        self.summary.setText("")
        self._last_signature = None
        self.retry_btn.hide()

    @staticmethod
    def _dur(seconds):
        seconds = int(seconds or 0)
        if seconds < 60:
            return f"{seconds}秒"
        if seconds < 3600:
            return f"{seconds // 60}分{seconds % 60:02d}秒"
        return f"{seconds // 3600}时{(seconds % 3600) // 60:02d}分"

    def set_enabled_state(self, ready: bool):
        self.start_btn.setEnabled(ready and not self.running)

    def apply_palette(self, p: Palette):
        self._p = p
        for w in self.findChildren(QLabel):
            if w.objectName() == "Hint":
                w.setStyleSheet(f"color: {p.subtle_text}; font-size: 12px;")
            elif w.objectName() == "SettingLabel":
                w.setStyleSheet(f"color: {p.primary_text}; font-size: 12px;")
            elif w.objectName() == "PathBox":
                w.setStyleSheet(
                    f"color: {p.subtle_text}; background: {p.card_bg};"
                    f"border: 1px solid {p.border}; border-radius: 8px;"
                    "padding: 6px 10px; font-size: 12px;"
                )
        if self.table.rowCount():
            self._last_signature = None
            if getattr(self, "_last_items", None):
                self._fill_table(self._last_items)
