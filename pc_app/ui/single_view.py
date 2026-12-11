"""单张精修视图：选图 → 处理 → 前后对比 → 另存为。"""

import os
import subprocess
import sys
from pathlib import Path

from PySide6.QtCore import QRect, QSize, Qt, QTimer, Signal
from PySide6.QtGui import QColor, QImage, QPainter, QPixmap
from PySide6.QtWidgets import (
    QFileDialog, QFrame, QHBoxLayout, QLabel, QPushButton, QVBoxLayout, QWidget,
)

from core.models import MattingSettings
from ui.theme import Palette
from ui.widgets import SegmentPicker
from ui.worker import Worker

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".bmp", ".tif", ".tiff"}

VIEW_MODES = [("split", "前后对比", ""), ("result", "成片", ""), ("original", "原图", "")]


class PreviewCanvas(QWidget):
    """画布：支持原图/成片/前后对比三种模式，透明区域画棋盘格。"""

    file_dropped = Signal(str)

    def __init__(self, parent=None):
        super().__init__(parent)
        self.setAcceptDrops(True)
        self.setMinimumSize(QSize(320, 280))
        self._p = None
        self.mode = "split"
        self.original = None      # QPixmap
        self.result = None
        self.result_has_alpha = False
        self.hint = "把图片拖到这里，或点上方「选择图片」"

    def set_palette(self, p: Palette):
        self._p = p
        self.update()

    def set_original(self, path):
        self.original = QPixmap(path) if path and Path(path).exists() else None
        self.update()

    def set_result(self, path):
        self.result = QPixmap(path) if path and Path(path).exists() else None
        # 只有 PNG 成片才需要透明棋盘格，JPG 画格会让人误以为背景透明
        self.result_has_alpha = bool(path) and Path(path).suffix.lower() == ".png"
        self.update()

    def clear(self):
        self.original = None
        self.result = None
        self.result_has_alpha = False
        self.update()

    def set_mode(self, mode):
        self.mode = mode
        self.update()

    # ---- 绘制 ----
    def _base_fill(self):
        p = self._p
        return QColor(20, 21, 24) if p.is_dark else QColor(240, 242, 245)

    def _draw_alpha_grid(self, painter, rect):
        """透明区域的棋盘格。"""
        if self._p.is_dark:
            base, mark = QColor(28, 29, 33), QColor(255, 255, 255, 16)
        else:
            base, mark = QColor(250, 251, 252), QColor(0, 0, 0, 16)
        painter.fillRect(rect, base)
        painter.setPen(Qt.NoPen)
        painter.setBrush(mark)
        cell = 12
        y = rect.top()
        row = 0
        while y < rect.bottom():
            x = rect.left() + (cell if row % 2 else 0)
            while x < rect.right():
                painter.drawRect(QRect(x, y, min(cell, rect.right() - x),
                                       min(cell, rect.bottom() - y)))
                x += cell * 2
            y += cell
            row += 1

    def _fit(self, pix, cell_rect, pad=16):
        if pix is None or pix.isNull():
            return None
        area = cell_rect.adjusted(pad, pad, -pad, -pad)
        scaled = pix.scaled(area.size(), Qt.KeepAspectRatio, Qt.SmoothTransformation)
        x = area.left() + (area.width() - scaled.width()) // 2
        y = area.top() + (area.height() - scaled.height()) // 2
        return scaled, QRect(x, y, scaled.width(), scaled.height())

    def paintEvent(self, _):
        p = self._p
        if p is None:
            return
        painter = QPainter(self)
        painter.setRenderHint(QPainter.Antialiasing)
        painter.setRenderHint(QPainter.SmoothPixmapTransform)

        full = self.rect()
        painter.fillRect(full, QColor(p.canvas_bg))

        has_any = self.original is not None or self.result is not None
        if not has_any:
            painter.setPen(QColor(p.subtle_text))
            f = painter.font()
            f.setPixelSize(13)
            painter.setFont(f)
            painter.drawText(full, Qt.AlignCenter, self.hint)
            painter.end()
            return

        if self.mode == "split":
            half = full.width() // 2
            cells = [("原图", QRect(0, 0, half, full.height()), self.original, False),
                     ("成片", QRect(half, 0, full.width() - half, full.height()), self.result, True)]
        elif self.mode == "result":
            cells = [("成片", full, self.result or self.original, True)]
        else:
            cells = [("原图", full, self.original, False)]

        for caption, rect, pix, is_result in cells:
            if is_result and self.result_has_alpha:
                self._draw_alpha_grid(painter, rect)
            else:
                painter.fillRect(rect, self._base_fill())
            fitted = self._fit(pix, rect)
            if fitted:
                scaled, target = fitted
                painter.drawPixmap(target, scaled)
            painter.setPen(QColor(p.subtle_text))
            f = painter.font()
            f.setPixelSize(11)
            painter.setFont(f)
            painter.drawText(rect.adjusted(12, 8, -12, 0), Qt.AlignLeft | Qt.AlignTop, caption)
        if self.mode == "split":
            painter.setPen(QColor(p.border))
            painter.drawLine(full.width() // 2, 0, full.width() // 2, full.height())
        painter.end()

    # ---- 拖拽 ----
    def dragEnterEvent(self, e):
        if any(Path(u.toLocalFile()).suffix.lower() in IMAGE_EXTS for u in e.mimeData().urls()):
            e.acceptProposedAction()

    def dropEvent(self, e):
        for u in e.mimeData().urls():
            path = u.toLocalFile()
            if Path(path).suffix.lower() in IMAGE_EXTS:
                self.file_dropped.emit(path)
                break


class StatCell(QWidget):
    def __init__(self, title, value="—", parent=None):
        super().__init__(parent)
        lay = QVBoxLayout(self)
        lay.setContentsMargins(0, 0, 0, 0)
        lay.setSpacing(2)
        self.t = QLabel(title)
        self.t.setObjectName("Hint")
        self.v = QLabel(value)
        self.v.setObjectName("Value")
        lay.addWidget(self.t)
        lay.addWidget(self.v)

    def set_value(self, text):
        self.v.setText(text)


class SingleView(QWidget):
    message_changed = Signal(str, str)     # (文本, 类型)

    def __init__(self, api, settings: MattingSettings, parent=None):
        super().__init__(parent)
        self.api = api
        self.settings = settings
        self.input_path = ""
        self.output_path = ""
        self.busy = False
        self._p = None
        self._worker = None

        lay = QVBoxLayout(self)
        lay.setContentsMargins(16, 14, 16, 16)
        lay.setSpacing(12)

        # 顶部工具条
        bar = QHBoxLayout()
        bar.setSpacing(10)
        self.choose_btn = QPushButton("选择图片")
        self.choose_btn.setObjectName("Primary")
        self.choose_btn.setCursor(Qt.PointingHandCursor)
        self.choose_btn.clicked.connect(self.pick_file)

        self.mode_picker = SegmentPicker(VIEW_MODES, "split", height=32)
        self.mode_picker.setFixedWidth(230)
        self.mode_picker.changed.connect(lambda v: self.canvas.set_mode(str(v)))

        self.reprocess_btn = QPushButton("按当前参数重跑")
        self.reprocess_btn.setObjectName("Secondary")
        self.reprocess_btn.clicked.connect(self.process)
        self.reprocess_btn.setEnabled(False)

        bar.addWidget(self.choose_btn)
        bar.addWidget(self.reprocess_btn)
        bar.addStretch(1)
        bar.addWidget(self.mode_picker)
        lay.addLayout(bar)

        # 画布卡片
        card = QFrame()
        card.setObjectName("Card")
        card_lay = QVBoxLayout(card)
        card_lay.setContentsMargins(8, 8, 8, 8)
        self.canvas = PreviewCanvas()
        self.canvas.file_dropped.connect(self.load_file)
        card_lay.addWidget(self.canvas)
        lay.addWidget(card, 1)

        # 状态条
        status = QFrame()
        status.setObjectName("Card")
        status_lay = QHBoxLayout(status)
        status_lay.setContentsMargins(16, 10, 16, 10)
        status_lay.setSpacing(24)

        self.stat_name = StatCell("文件")
        self.stat_size = StatCell("尺寸")
        self.stat_elapsed = StatCell("耗时")
        self.stat_corner = StatCell("角落像素")
        self.stat_bytes = StatCell("文件大小")
        for w in (self.stat_name, self.stat_size, self.stat_elapsed,
                  self.stat_corner, self.stat_bytes):
            status_lay.addWidget(w)

        status_lay.addStretch(1)
        self.msg = QLabel("")
        self.msg.setObjectName("Hint")
        status_lay.addWidget(self.msg)

        self.save_btn = QPushButton("另存为…")
        self.save_btn.setObjectName("Secondary")
        self.save_btn.clicked.connect(self.save_as)
        self.save_btn.setEnabled(False)
        status_lay.addWidget(self.save_btn)

        self.reveal_btn = QPushButton("打开所在文件夹")
        self.reveal_btn.setObjectName("Secondary")
        self.reveal_btn.clicked.connect(self.reveal)
        self.reveal_btn.setEnabled(False)
        status_lay.addWidget(self.reveal_btn)
        lay.addWidget(status)

    # ---- 外部接口 ----
    def set_enabled_state(self, ready: bool):
        self.choose_btn.setEnabled(ready)

    def pick_file(self):
        path, _ = QFileDialog.getOpenFileName(
            self, "选择图片", "",
            "图片文件 (*.jpg *.jpeg *.png *.webp *.bmp *.tif *.tiff)",
        )
        if path:
            self.load_file(path)

    def load_file(self, path):
        self.input_path = path
        self.output_path = ""
        self.canvas.set_original(path)
        self.canvas.set_result(None)
        self.stat_name.set_value(Path(path).name)
        self.save_btn.setEnabled(False)
        self.reveal_btn.setEnabled(False)
        self.reprocess_btn.setEnabled(True)
        self.process()

    def process(self):
        if self.busy or not self.input_path:
            return
        self.busy = True
        self.msg.setText("处理中…")
        self.msg.setObjectName("Hint")
        self._restyle_msg()
        self.choose_btn.setEnabled(False)
        self.reprocess_btn.setEnabled(False)

        payload = self.settings.single_payload(self.input_path)
        worker = Worker(lambda: self.api.process_single(payload))
        worker.done.connect(self._on_done)
        worker.failed.connect(self._on_failed)
        self._worker = worker
        worker.start()

    def _restyle_msg(self):
        kind = {"Error": "error", "Success": "success"}.get(self.msg.objectName(), "hint")
        if self._p:
            color = {"error": self._p.danger, "success": self._p.success}.get(kind, self._p.subtle_text)
            self.msg.setStyleSheet(f"color: {color}; font-size: 12px;")
        self.message_changed.emit(self.msg.text(), kind)

    def _on_done(self, resp):
        self.busy = False
        self.choose_btn.setEnabled(True)
        self.reprocess_btn.setEnabled(True)
        if not resp.get("ok"):
            self.msg.setObjectName("Error")
            self.msg.setText(resp.get("error", "处理失败"))
            self._restyle_msg()
            return

        self.output_path = resp.get("output_path", "")
        preview = resp.get("preview_path") or self.output_path
        self.canvas.set_result(preview)
        self.stat_size.set_value(f'{resp.get("width")}×{resp.get("height")}')
        self.stat_elapsed.set_value(f'{resp.get("elapsed")}s')
        corner = resp.get("corner_rgb") or []
        self.stat_corner.set_value(
            ",".join(str(c) for c in corner) if corner else "—"
        )
        size = resp.get("file_size_bytes") or 0
        self.stat_bytes.set_value(
            f"{size / 1024 / 1024:.2f} MB" if size > 1024 * 1024 else f"{size / 1024:.0f} KB"
        )
        pure_white = len(corner) >= 3 and all(c >= 250 for c in corner)
        if resp.get("is_png"):
            self.msg.setObjectName("Success")
            self.msg.setText("完成 · 透明底 PNG")
        else:
            self.msg.setObjectName("Success" if pure_white else "Hint")
            self.msg.setText("完成 · 背景纯白" if pure_white else "完成 · 背景非纯白，请检查")
        self._restyle_msg()
        self.save_btn.setEnabled(True)
        self.reveal_btn.setEnabled(True)

    def _on_failed(self, message):
        self.busy = False
        self.choose_btn.setEnabled(True)
        self.reprocess_btn.setEnabled(True)
        self.msg.setObjectName("Error")
        self.msg.setText(message)
        self._restyle_msg()

    def save_as(self):
        if not self.output_path:
            return
        src = Path(self.output_path)
        target, _ = QFileDialog.getSaveFileName(
            self, "另存为", str(Path.home() / src.name),
            "PNG 图片 (*.png)" if src.suffix.lower() == ".png" else "JPG 图片 (*.jpg)",
        )
        if not target:
            return
        try:
            with open(src, "rb") as r, open(target, "wb") as w:
                w.write(r.read())
            self.msg.setObjectName("Success")
            self.msg.setText(f"已保存到 {Path(target).name}")
            self._restyle_msg()
        except Exception as exc:  # noqa: BLE001
            self.msg.setObjectName("Error")
            self.msg.setText(f"保存失败：{exc}")
            self._restyle_msg()

    def reveal(self):
        if not self.output_path:
            return
        folder = str(Path(self.output_path).parent)
        if sys.platform == "win32":
            subprocess.Popen(["explorer", os.path.normpath(folder)])
        else:
            subprocess.Popen(["open", folder])

    def apply_palette(self, p: Palette):
        self._p = p
        self.canvas.set_palette(p)
        self.mode_picker.set_palette(p)
        self._restyle_msg()
        for cell in (self.stat_name, self.stat_size, self.stat_elapsed,
                     self.stat_corner, self.stat_bytes):
            cell.t.setStyleSheet(f"color: {p.subtle_text}; font-size: 11px;")
            cell.v.setStyleSheet(f"color: {p.primary_text}; font-size: 12px; font-weight: 600;")
