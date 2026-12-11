"""自绘控件：分段选择器、滑动开关、带数值的滑杆。"""

from PySide6.QtCore import QRectF, Qt, Signal
from PySide6.QtGui import QColor, QPainter, QPen
from PySide6.QtWidgets import QHBoxLayout, QLabel, QSlider, QVBoxLayout, QWidget

from ui.theme import Palette


class ThemeAware:
    """主题切换时由主窗口统一调用 apply_palette。"""

    def apply_palette(self, p: Palette):
        raise NotImplementedError


class SegmentPicker(QWidget, ThemeAware):
    """等价于 macOS 版的分段控件（分辨率 / 输出格式）。"""

    changed = Signal(object)

    def __init__(self, options, current=None, height=30, parent=None):
        super().__init__(parent)
        self.options = list(options)          # [(value, label, tooltip)]
        self.current = current if current is not None else self.options[0][0]
        self._p = None
        self._hover = -1
        self.setFixedHeight(height)
        self.setMinimumWidth(120)
        self.setMouseTracking(True)
        self.setCursor(Qt.PointingHandCursor)
        self.setEnabled(True)

    def set_palette(self, p: Palette):
        self._p = p
        self.update()

    def set_value(self, value):
        if value != self.current:
            self.current = value
            self.update()

    def setEnabled(self, enabled):
        super().setEnabled(enabled)
        self.update()

    def _rects(self):
        n = max(1, len(self.options))
        w = self.width() - 4
        seg = w / n
        return [QRectF(2 + i * seg, 2, seg, self.height() - 4) for i in range(n)]

    def paintEvent(self, _):
        p = self._p
        if p is None:
            return
        painter = QPainter(self)
        painter.setRenderHint(QPainter.Antialiasing)
        painter.setPen(Qt.NoPen)
        painter.setBrush(QColor(p.track_bg))
        painter.drawRoundedRect(QRectF(0, 0, self.width(), self.height()), 8, 8)

        for i, (val, label, _tip) in enumerate(self.options):
            r = self._rects()[i]
            selected = val == self.current
            if selected:
                painter.setBrush(QColor(p.elevated_bg))
                painter.drawRoundedRect(r, 6, 6)
            elif i == self._hover and self.isEnabled():
                painter.setBrush(QColor(p.card_bg))
                painter.drawRoundedRect(r, 6, 6)

            color = QColor(p.primary_text if selected else p.subtle_text)
            if not self.isEnabled():
                color.setAlpha(120)
            f = painter.font()
            f.setPixelSize(12)
            f.setBold(selected)
            painter.setFont(f)
            painter.setPen(QPen(color))
            painter.drawText(r, Qt.AlignCenter, label)
        painter.end()

    def mouseMoveEvent(self, e):
        for i, r in enumerate(self._rects()):
            if r.contains(e.position()):
                if i != self._hover:
                    self._hover = i
                    self.update()
                return
        if self._hover != -1:
            self._hover = -1
            self.update()

    def leaveEvent(self, _):
        self._hover = -1
        self.update()

    def mousePressEvent(self, e):
        if not self.isEnabled():
            return
        for i, r in enumerate(self._rects()):
            if r.contains(e.position()):
                value = self.options[i][0]
                if value != self.current:
                    self.current = value
                    self.update()
                    self.changed.emit(value)
                return


class ToggleSwitch(QWidget, ThemeAware):
    """等价于 macOS 版的自绘开关（关闭态中性灰，开启态文字色）。"""

    toggled = Signal(bool)

    def __init__(self, checked=False, parent=None):
        super().__init__(parent)
        self._checked = checked
        self._p = None
        self.setFixedSize(30, 20)
        self.setCursor(Qt.PointingHandCursor)

    def set_palette(self, p: Palette):
        self._p = p
        self.update()

    def isChecked(self):
        return self._checked

    def setChecked(self, value):
        value = bool(value)
        if value != self._checked:
            self._checked = value
            self.update()

    def setEnabled(self, enabled):
        super().setEnabled(enabled)
        self.update()

    def paintEvent(self, _):
        p = self._p
        if p is None:
            return
        painter = QPainter(self)
        painter.setRenderHint(QPainter.Antialiasing)
        painter.setPen(Qt.NoPen)

        track = QRectF(2, 4, 26, 12)
        if self._checked:
            c = QColor(p.primary_text)
            c.setAlpha(220 if self.isEnabled() else 110)
        else:
            c = QColor(p.track_bg)
            if not self.isEnabled():
                c.setAlpha(120)
        painter.setBrush(c)
        painter.drawRoundedRect(track, 6, 6)

        knob_x = track.x() + (14 if self._checked else 2)
        painter.setBrush(QColor(p.card_bg))
        painter.drawEllipse(QRectF(knob_x, 6, 8, 8))
        painter.end()

    def mousePressEvent(self, e):
        if not self.isEnabled():
            return
        self._checked = not self._checked
        self.update()
        self.toggled.emit(self._checked)


class LabeledSlider(QWidget, ThemeAware):
    """标题 + 当前值 + 滑杆，步进吸附。"""

    changed = Signal(float)

    def __init__(self, title, minimum, maximum, step, decimals=1, parent=None):
        super().__init__(parent)
        self.minimum = minimum
        self.maximum = maximum
        self.step = step
        self.decimals = decimals
        self._p = None

        lay = QVBoxLayout(self)
        lay.setContentsMargins(0, 0, 0, 0)
        lay.setSpacing(6)

        head = QHBoxLayout()
        head.setContentsMargins(0, 0, 0, 0)
        self.label = QLabel(title)
        self.label.setObjectName("SettingLabel")
        self.value_label = QLabel(self._fmt(minimum))
        self.value_label.setObjectName("Value")
        self.value_label.setAlignment(Qt.AlignRight | Qt.AlignVCenter)
        head.addWidget(self.label)
        head.addStretch(1)
        head.addWidget(self.value_label)
        lay.addLayout(head)

        self.slider = QSlider(Qt.Horizontal)
        self.slider.setRange(0, self._steps())
        self.slider.setSingleStep(1)
        self.slider.setPageStep(1)
        self.slider.setFixedHeight(18)
        self.slider.setCursor(Qt.PointingHandCursor)
        self.slider.valueChanged.connect(self._on_slide)
        lay.addWidget(self.slider)

    def _steps(self):
        return max(1, int(round((self.maximum - self.minimum) / self.step)))

    def _fmt(self, v):
        return f"{v:.{self.decimals}f}"

    def _on_slide(self, idx):
        value = self.minimum + idx * self.step
        self.value_label.setText(self._fmt(value))
        self.changed.emit(value)

    def set_value(self, value):
        idx = int(round((value - self.minimum) / self.step))
        idx = max(0, min(self._steps(), idx))
        self.slider.blockSignals(True)
        self.slider.setValue(idx)
        self.slider.blockSignals(False)
        self.value_label.setText(self._fmt(self.minimum + idx * self.step))

    def value(self):
        return self.minimum + self.slider.value() * self.step

    def set_palette(self, p: Palette):
        self._p = p
        self.slider.setStyleSheet(f"""
            QSlider::groove:horizontal {{
                height: 5px; background: {p.border}; border-radius: 2px;
            }}
            QSlider::sub-page:horizontal {{
                height: 5px; background: {p.primary_text}; border-radius: 2px;
            }}
            QSlider::handle:horizontal {{
                width: 14px; height: 14px; margin: -5px 0;
                background: {p.card_bg}; border: 1px solid {p.border};
                border-radius: 7px;
            }}
            QSlider::handle:horizontal:hover {{ border: 1px solid {p.accent}; }}
            QSlider::groove:horizontal:disabled {{ background: {p.track_bg}; }}
        """)
