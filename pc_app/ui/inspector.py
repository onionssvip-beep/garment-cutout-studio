"""右侧精修设置面板。"""

from PySide6.QtCore import Qt, Signal
from PySide6.QtWidgets import (
    QFrame, QHBoxLayout, QLabel, QPushButton, QScrollArea, QVBoxLayout, QWidget,
)

from core.models import (
    FORMATS, HELP_TEXT, RESOLUTIONS, RESOLUTION_HINT, MattingSettings,
)
from ui.theme import Palette
from ui.widgets import LabeledSlider, SegmentPicker, ToggleSwitch


class Inspector(QWidget):
    settings_changed = Signal()

    def __init__(self, settings: MattingSettings, parent=None):
        super().__init__(parent)
        self.setObjectName("Inspector")
        self.setFixedWidth(288)
        self.settings = settings
        self._locked = False

        outer = QVBoxLayout(self)
        outer.setContentsMargins(0, 0, 0, 0)
        outer.setSpacing(0)

        scroll = QScrollArea()
        scroll.setWidgetResizable(True)
        scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        scroll.setFrameShape(QFrame.NoFrame)
        outer.addWidget(scroll)

        body = QWidget()
        self.body_layout = QVBoxLayout(body)
        self.body_layout.setContentsMargins(16, 14, 16, 16)
        self.body_layout.setSpacing(0)
        scroll.setWidget(body)

        # 标题行
        head = QHBoxLayout()
        title = QLabel("精修设置")
        title.setStyleSheet("font-size: 13px; font-weight: 600;")
        self.lock_label = QLabel("处理中已锁定")
        self.lock_label.setObjectName("Hint")
        self.lock_label.hide()
        head.addWidget(title)
        head.addStretch(1)
        head.addWidget(self.lock_label)
        self.body_layout.addLayout(head)
        self.body_layout.addSpacing(6)

        # 推理分辨率
        self.res_picker = SegmentPicker(RESOLUTIONS, settings.max_side, height=30)
        self.res_picker.changed.connect(self._on_resolution)
        self.res_hint = QLabel(RESOLUTION_HINT[settings.max_side])
        self.res_hint.setObjectName("Hint")
        self.res_picker.setToolTip(
            "数字是\"推理时缩放到的长边像素数\"，不是输出尺寸。\n\n"
            "原图会先缩小到该长边再做模型推理，推理完成后再放大回原始分辨率输出。\n"
            "数值越大边缘越精细，但耗时与显存占用也随之增加。\n\n"
            "成片始终是原图完整分辨率，不受此处设置影响。"
        )
        self._section("推理分辨率", [self.res_picker, self._gap(), self.res_hint])

        # 边缘与细节
        self.edge_shrink = LabeledSlider("边缘微收", 0.0, 3.0, 0.5, decimals=1)
        self.fur_boost = LabeledSlider("毛绒蓬松度", 0.70, 1.20, 0.05, decimals=2)
        self.contrast_boost = LabeledSlider("白墙防吞色", 0.0, 4.0, 0.5, decimals=1)
        for w, key in (
            (self.edge_shrink, "edge_shrink"),
            (self.fur_boost, "fur_boost"),
            (self.contrast_boost, "contrast_boost"),
        ):
            w.set_value(getattr(settings, key))
            w.setToolTip(HELP_TEXT[key])
            w.changed.connect(self._on_slider)
        self._section(
            "边缘与细节",
            [self.edge_shrink, self._gap(14), self.fur_boost,
             self._gap(14), self.contrast_boost],
            help_text="调整抠图边缘的精细程度，鼠标悬停在标题上可查看用法。",
        )

        # 智能后处理
        self.decontaminate = self._toggle_row("极速色彩去污", settings.decontaminate,
                                             HELP_TEXT["decontaminate"])
        self.keep_sku_note = self._toggle_row("保留墙面货号纸", settings.keep_sku_note,
                                             HELP_TEXT["keep_sku_note"])
        self.edge_sharpen = self._toggle_row("边缘引导滤波", settings.edge_sharpen,
                                            HELP_TEXT["edge_sharpen"])
        self._section(
            "智能后处理",
            [self.decontaminate[0], self._gap(10), self.keep_sku_note[0],
             self._gap(10), self.edge_sharpen[0]],
            help_text="模型推理完成后的自动修正开关，鼠标悬停在标题上可查看用法。",
        )

        # 导出
        self.fmt_picker = SegmentPicker(
            [(v, label, detail) for v, label, detail in FORMATS], settings.output_format, height=30
        )
        self.fmt_picker.changed.connect(self._on_format)
        self.fmt_detail = QLabel(FORMATS[0][2] if settings.output_format == "jpg" else FORMATS[1][2])
        self.fmt_detail.setObjectName("Hint")
        self.overwrite_warning = QLabel("⚠ 同名成片将被直接替换，无法撤销")
        self.overwrite_warning.setObjectName("Warning")
        self.overwrite_warning.setVisible(settings.overwrite_existing)
        self.overwrite_row = self._toggle_row("覆盖同名成片", settings.overwrite_existing,
                                              HELP_TEXT["overwrite"])
        self._section(
            "导出",
            [self.fmt_picker, self._gap(), self.fmt_detail, self.overwrite_warning,
             self._gap(), self.overwrite_row[0]],
        )

        # 恢复默认
        reset = QPushButton("恢复默认")
        reset.setObjectName("Link")
        reset.setCursor(Qt.PointingHandCursor)
        reset.clicked.connect(self._on_reset)
        wrap = QHBoxLayout()
        wrap.addStretch(1)
        wrap.addWidget(reset)
        wrap.addStretch(1)
        self.body_layout.addSpacing(12)
        self.body_layout.addLayout(wrap)
        self.body_layout.addStretch(1)

    # ---------- 构建辅助 ----------

    def _gap(self, h=10):
        w = QWidget()
        w.setFixedHeight(h)
        return w

    def _section(self, title, children, help_text=None):
        divider = QFrame()
        divider.setFixedHeight(1)
        divider.setObjectName("Divider")
        self.body_layout.addSpacing(14)
        self.body_layout.addWidget(divider)
        self.body_layout.addSpacing(12)

        label = QLabel(title.upper() if False else title)
        label.setObjectName("SectionTitle")
        if help_text:
            label.setToolTip(help_text)
        self.body_layout.addWidget(label)
        self.body_layout.addSpacing(10)
        for child in children:
            if isinstance(child, QWidget):
                self.body_layout.addWidget(child)
            else:
                self.body_layout.addLayout(child)

    def _toggle_row(self, title, checked, help_text):
        row = QWidget()
        lay = QHBoxLayout(row)
        lay.setContentsMargins(0, 0, 0, 0)
        label = QLabel(title)
        label.setObjectName("SettingLabel")
        label.setToolTip(help_text)
        sw = ToggleSwitch(checked)
        sw.toggled.connect(lambda _v: self._emit())
        lay.addWidget(label)
        lay.addStretch(1)
        lay.addWidget(sw)
        row.setFixedHeight(24)
        return row, sw

    # ---------- 事件 ----------

    def _emit(self):
        self.settings_changed.emit()

    def _on_resolution(self, value):
        self.settings.max_side = int(value)
        self.res_hint.setText(RESOLUTION_HINT.get(int(value), ""))
        self._emit()

    def _on_format(self, value):
        self.settings.output_format = str(value)
        detail = {v: d for v, _l, d in FORMATS}.get(str(value), "")
        self.fmt_detail.setText(detail)
        self._emit()

    def _on_slider(self, _value):
        self.settings.edge_shrink = self.edge_shrink.value()
        self.settings.fur_boost = round(self.fur_boost.value(), 2)
        self.settings.contrast_boost = self.contrast_boost.value()
        self._emit()

    def sync_from_toggles(self):
        """把开关状态写回 settings（开关是独立控件，需显式同步）。"""
        self.settings.decontaminate = self.decontaminate[1].isChecked()
        self.settings.keep_sku_note = self.keep_sku_note[1].isChecked()
        self.settings.edge_sharpen = self.edge_sharpen[1].isChecked()
        self.settings.overwrite_existing = self.overwrite_row[1].isChecked()
        self.overwrite_warning.setVisible(self.settings.overwrite_existing)

    def _on_reset(self):
        self.settings.reset()
        self.res_picker.set_value(self.settings.max_side)
        self.res_hint.setText(RESOLUTION_HINT[self.settings.max_side])
        self.edge_shrink.set_value(self.settings.edge_shrink)
        self.fur_boost.set_value(self.settings.fur_boost)
        self.contrast_boost.set_value(self.settings.contrast_boost)
        self.decontaminate[1].setChecked(self.settings.decontaminate)
        self.keep_sku_note[1].setChecked(self.settings.keep_sku_note)
        self.edge_sharpen[1].setChecked(self.settings.edge_sharpen)
        self.overwrite_row[1].setChecked(self.settings.overwrite_existing)
        self.fmt_picker.set_value(self.settings.output_format)
        self.fmt_detail.setText({v: d for v, _l, d in FORMATS}[self.settings.output_format])
        self.overwrite_warning.setVisible(False)
        self._emit()

    def set_locked(self, locked: bool):
        self._locked = locked
        self.lock_label.setVisible(locked)
        for w in (self.res_picker, self.fmt_picker, self.edge_shrink,
                  self.fur_boost, self.contrast_boost):
            w.setEnabled(not locked)
        for _row, sw in (self.decontaminate, self.keep_sku_note,
                         self.edge_sharpen, self.overwrite_row):
            sw.setEnabled(not locked)

    # ---------- 主题 ----------

    def apply_palette(self, p: Palette):
        for w in self.findChildren(QLabel):
            if w.objectName() == "Hint":
                w.setStyleSheet(f"color: {p.subtle_text}; font-size: 11px;")
            elif w.objectName() == "SectionTitle":
                w.setStyleSheet(
                    f"color: {p.subtle_text}; font-size: 11px; font-weight: 600;"
                )
            elif w.objectName() == "SettingLabel":
                w.setStyleSheet(f"color: {p.primary_text}; font-size: 12px;")
            elif w.objectName() == "Value":
                w.setStyleSheet(f"color: {p.primary_text}; font-size: 12px; font-weight: 600;")
            elif w.objectName() == "Warning":
                w.setStyleSheet(
                    f"color: {p.warning}; background: {p.warning}1F;"
                    "border-radius: 6px; padding: 6px 8px; font-size: 11px;"
                )
        for f in self.findChildren(QFrame):
            if f.objectName() == "Divider":
                f.setStyleSheet(f"background: {p.hairline}; border: none;")
        for cls in (SegmentPicker, LabeledSlider, ToggleSwitch):
            for w in self.findChildren(cls):
                w.set_palette(p)
        for btn in self.findChildren(QPushButton):
            btn.setStyleSheet(f"color: {p.subtle_text}; font-size: 11px;")
