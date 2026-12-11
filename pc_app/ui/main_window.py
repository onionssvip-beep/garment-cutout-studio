"""主窗口：标题栏 + 模式侧栏 + 内容区 + 精修面板。"""

from PySide6.QtCore import QTimer, Qt
from PySide6.QtWidgets import (
    QButtonGroup, QHBoxLayout, QLabel, QMainWindow, QPushButton, QStackedWidget,
    QVBoxLayout, QWidget,
)

from core.models import MattingSettings
from ui.batch_view import BatchView
from ui.inspector import Inspector
from ui.single_view import SingleView
from ui.theme import THEMES, THEME_LABELS, Palette, qss
from ui.widgets import SegmentPicker

THEME_OPTIONS = [(k, v, "") for k, v in THEME_LABELS.items()]


class MainWindow(QMainWindow):
    def __init__(self, api):
        super().__init__()
        self.api = api
        self.settings = MattingSettings()
        self.palette: Palette = THEMES["dark"]
        self.engine_ready = False
        self._health_timer = None

        self.setWindowTitle("白底精修台 · Windows")
        self.resize(1320, 860)
        self.setMinimumSize(1120, 720)
        self.setAcceptDrops(True)

        root = QWidget()
        root.setObjectName("Root")
        self.setCentralWidget(root)

        outer = QVBoxLayout(root)
        outer.setContentsMargins(0, 0, 0, 0)
        outer.setSpacing(0)

        outer.addWidget(self._build_titlebar())

        body = QHBoxLayout()
        body.setContentsMargins(0, 0, 0, 0)
        body.setSpacing(0)

        body.addWidget(self._build_sidebar())

        self.stack = QStackedWidget()
        self.single_view = SingleView(self.api, self.settings)
        self.batch_view = BatchView(self.api, self.settings)
        self.single_view.message_changed.connect(self.show_message)
        self.stack.addWidget(self.single_view)
        self.stack.addWidget(self.batch_view)
        body.addWidget(self.stack, 1)

        self.inspector = Inspector(self.settings)
        self.inspector.settings_changed.connect(self._on_settings_changed)
        body.addWidget(self.inspector)

        outer.addLayout(body, 1)
        outer.addWidget(self._build_statusbar())

        self.batch_view.status_message.connect(self.show_message)
        self.apply_theme("dark")
        self._set_ready(False)

    # ---------- 构建 ----------
    def _build_titlebar(self):
        bar = QWidget()
        bar.setObjectName("TitleBar")
        bar.setFixedHeight(56)
        lay = QHBoxLayout(bar)
        lay.setContentsMargins(20, 0, 16, 0)
        lay.setSpacing(10)

        name = QLabel("白底精修台")
        name.setObjectName("AppName")
        sub = QLabel("本地离线 · 批量服装白底抠图")
        sub.setObjectName("AppSub")
        self.sub_label = sub

        lay.addWidget(name)
        lay.addWidget(sub)
        lay.addStretch(1)

        self.theme_picker = SegmentPicker(THEME_OPTIONS, "dark", height=28)
        self.theme_picker.setFixedWidth(228)
        self.theme_picker.changed.connect(lambda v: self.apply_theme(str(v)))
        lay.addWidget(self.theme_picker)

        self.dot = QLabel("●")
        self.dot.setStyleSheet("font-size: 12px;")
        self.status_text = QLabel("引擎启动中…")
        self.status_text.setObjectName("AppSub")
        lay.addSpacing(6)
        lay.addWidget(self.dot)
        lay.addWidget(self.status_text)
        return bar

    def _build_sidebar(self):
        side = QWidget()
        side.setObjectName("Sidebar")
        side.setFixedWidth(190)
        lay = QVBoxLayout(side)
        lay.setContentsMargins(12, 16, 12, 16)
        lay.setSpacing(6)

        self.mode_group = QButtonGroup(self)
        self.mode_group.setExclusive(True)
        for index, text in enumerate(("单张精修", "批量队列")):
            btn = QPushButton(text)
            btn.setObjectName("ModeButton")
            btn.setCheckable(True)
            btn.setCursor(Qt.PointingHandCursor)
            if index == 0:
                btn.setChecked(True)
            self.mode_group.addButton(btn, index)
            lay.addWidget(btn)
        self.mode_group.idClicked.connect(self.stack_set_mode)

        lay.addSpacing(16)
        tip = QLabel("把图片或文件夹直接\n拖进窗口也可以")
        tip.setObjectName("Hint")
        lay.addWidget(tip)
        lay.addStretch(1)

        self.device_label = QLabel("设备 —")
        self.device_label.setObjectName("Hint")
        lay.addWidget(self.device_label)
        return side

    def _build_statusbar(self):
        bar = QWidget()
        bar.setObjectName("TitleBar")
        bar.setFixedHeight(36)
        lay = QHBoxLayout(bar)
        lay.setContentsMargins(20, 0, 16, 0)
        lay.setSpacing(8)
        self.message = QLabel("")
        self.message.setObjectName("Hint")
        lay.addWidget(self.message, 1)
        self.hint_right = QLabel("引擎：127.0.0.1 动态端口")
        self.hint_right.setObjectName("Hint")
        lay.addWidget(self.hint_right)
        return bar

    # ---------- 逻辑 ----------
    def stack_set_mode(self, index):
        self.stack.setCurrentIndex(index)

    def _on_settings_changed(self):
        self.inspector.sync_from_toggles()

    def show_message(self, text, kind="hint"):
        p = self.palette
        color = {"error": p.danger, "success": p.success}.get(kind, p.subtle_text)
        self.message.setText(text)
        self.message.setStyleSheet(f"color: {color}; font-size: 12px;")

    def set_engine_port(self, port):
        self.api.set_port(port)
        self.hint_right.setText(f"引擎：127.0.0.1:{port}")
        self._health_ticks = 0
        self._health_timer = QTimer(self)
        self._health_timer.timeout.connect(self._poll_health)
        self._health_timer.start(700)
        self._poll_health()

    def set_engine_error(self, message):
        self.status_text.setText("引擎启动失败")
        self.dot.setStyleSheet(f"color: {self.palette.danger}; font-size: 12px;")
        self.show_message(f"引擎启动失败：{message}", "error")

    def _poll_health(self):
        self._health_ticks = getattr(self, "_health_ticks", 0) + 1
        try:
            health = self.api.health(timeout=2)
        except Exception:  # noqa: BLE001
            if self._health_ticks > 160:      # 约 110 秒仍无响应
                self._health_timer.stop()
                self.set_engine_error("引擎无响应（端口未监听）")
            return
        status = health.get("status")
        if status == "ready":
            self._health_timer.stop()
            device = (health.get("device") or "CPU").upper()
            load = health.get("load_time") or 0
            self.status_text.setText(f"引擎就绪 · {device} · 加载 {load}s")
            self.device_label.setText(f"设备 {device}")
            self._set_ready(True)
            self.show_message("模型已加载，可以开始处理", "success")
        elif status == "error":
            self._health_timer.stop()
            self.set_engine_error(health.get("error") or "未知错误")
        else:
            self.status_text.setText(f"模型加载中…（{self._health_ticks * 0.7:.0f}s）")
            # 正常 3~8 秒；超过 90 秒基本可判定 hf_cache 缺失或损坏
            if self._health_ticks > 130:
                self._health_timer.stop()
                self.set_engine_error(
                    "模型加载超时。请确认程序目录下的 hf_cache 文件夹完整"
                    "（尤其 _internal/hf_cache/hub）"
                )

    def _set_ready(self, ready):
        self.engine_ready = ready
        self.single_view.set_enabled_state(ready)
        self.batch_view.set_enabled_state(ready)

    # ---------- 主题 ----------
    def apply_theme(self, name):
        p = THEMES.get(name, THEMES["dark"])
        self.palette = p
        self.setStyleSheet(qss(p))
        self.theme_picker.set_palette(p)
        self.inspector.apply_palette(p)
        self.single_view.apply_palette(p)
        self.batch_view.apply_palette(p)
        ready = self.engine_ready
        color = p.success if ready else p.warning
        self.dot.setStyleSheet(f"color: {color}; font-size: 12px;")
        self.status_text.setStyleSheet(f"color: {p.subtle_text}; font-size: 11px;")
        self.sub_label.setStyleSheet(f"color: {p.subtle_text}; font-size: 11px;")
        self.device_label.setStyleSheet(f"color: {p.subtle_text}; font-size: 11px;")
        if not ready and self.engine_ready is False:
            self.status_text.setText("引擎启动中…")

    # ---------- 拖拽 ----------
    def dragEnterEvent(self, e):
        if e.mimeData().hasUrls():
            e.acceptProposedAction()

    def dropEvent(self, e):
        for url in e.mimeData().urls():
            path = url.toLocalFile()
            from pathlib import Path
            if Path(path).is_dir():
                self.batch_view.input_dir = path
                self.batch_view.in_box.setText(path)
                self.batch_view.in_box.setToolTip(path)
                self.stack.setCurrentIndex(1)
                self.mode_group.button(1).setChecked(True)
                self.show_message(f"已载入文件夹：{path}", "hint")
            else:
                self.single_view.load_file(path)
                self.stack.setCurrentIndex(0)
                self.mode_group.button(0).setChecked(True)
            break

    def closeEvent(self, event):
        self.api.shutdown()
        super().closeEvent(event)
