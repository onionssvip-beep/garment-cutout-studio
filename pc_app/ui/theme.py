"""主题与样式：配色取自 macOS 版 ThemePalette，保证两端观感一致。"""

from dataclasses import dataclass


@dataclass(frozen=True)
class Palette:
    window_bg: str
    canvas_bg: str
    sidebar_bg: str
    card_bg: str
    elevated_bg: str
    border: str
    hairline: str
    subtle_text: str
    primary_text: str
    accent: str
    accent_hover: str
    accent_soft: str
    success: str
    danger: str
    warning: str
    track_bg: str
    is_dark: bool


LIGHT = Palette(
    window_bg="#FAFAFB", canvas_bg="#E3E6EA", sidebar_bg="#F4F5F7",
    card_bg="#FFFFFF", elevated_bg="#FFFFFF", border="#DDE1E6",
    hairline="#0F000000", subtle_text="#6B7280", primary_text="#111827",
    accent="#2563EB", accent_hover="#1D4ED8", accent_soft="#EFF6FF",
    success="#15803D", danger="#B91C1C", warning="#B45309",
    track_bg="#D5D9DF", is_dark=False,
)

NEUTRAL = Palette(
    window_bg="#26272B", canvas_bg="#151618", sidebar_bg="#2B2C31",
    card_bg="#33353A", elevated_bg="#3B3D43", border="#43454C",
    hairline="#12FFFFFF", subtle_text="#9CA3AF", primary_text="#F3F4F6",
    accent="#3B82F6", accent_hover="#60A5FA", accent_soft="#1E3A5F",
    success="#4ADE80", danger="#F87171", warning="#FBBF24",
    track_bg="#1C1D20", is_dark=True,
)

DARK = Palette(
    window_bg="#121316", canvas_bg="#08090A", sidebar_bg="#18191D",
    card_bg="#202126", elevated_bg="#2A2C32", border="#2E3036",
    hairline="#0FFFFFFF", subtle_text="#9CA3AF", primary_text="#F9FAFB",
    accent="#3B82F6", accent_hover="#60A5FA", accent_soft="#172554",
    success="#4ADE80", danger="#F87171", warning="#FBBF24",
    track_bg="#0D0E10", is_dark=True,
)

THEMES = {"light": LIGHT, "neutral": NEUTRAL, "dark": DARK}
THEME_LABELS = {"light": "纯净浅灰", "neutral": "中性灰暗室", "dark": "深邃暗黑"}

FONT_FAMILY = '"Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Segoe UI", sans-serif'


def qss(p: Palette) -> str:
    """生成全局样式表。控件大多自绘，QSS 只负责容器、文字与基础控件。"""
    return f"""
* {{
    font-family: {FONT_FAMILY};
    font-size: 13px;
    color: {p.primary_text};
    outline: none;
}}
QWidget#Root {{ background: {p.window_bg}; }}

/* 顶栏 */
QWidget#TitleBar {{ background: {p.sidebar_bg}; border-bottom: 1px solid {p.hairline}; }}
QLabel#AppName {{ font-size: 14px; font-weight: 600; }}
QLabel#AppSub  {{ font-size: 11px; color: {p.subtle_text}; }}

/* 模式切换 */
QWidget#Sidebar {{ background: {p.sidebar_bg}; border-right: 1px solid {p.hairline}; }}
QPushButton#ModeButton {{
    text-align: left; padding: 9px 12px; border: none; border-radius: 8px;
    color: {p.subtle_text}; background: transparent; font-size: 13px;
}}
QPushButton#ModeButton:hover {{ background: {p.card_bg}; color: {p.primary_text}; }}
QPushButton#ModeButton:checked {{
    background: {p.card_bg}; color: {p.primary_text}; font-weight: 600;
    border: 1px solid {p.border};
}}

/* 画布 */
QWidget#Canvas {{ background: {p.canvas_bg}; }}
QWidget#Card {{ background: {p.card_bg}; border: 1px solid {p.border}; border-radius: 12px; }}
QLabel#CardTitle {{ font-size: 14px; font-weight: 600; }}
QLabel#Hint {{ font-size: 11px; color: {p.subtle_text}; }}
QLabel#Value {{ font-size: 12px; font-weight: 600; }}

/* 检查器 */
QWidget#Inspector {{ background: {p.sidebar_bg}; border-left: 1px solid {p.hairline}; }}
QLabel#SectionTitle {{ font-size: 11px; font-weight: 600; color: {p.subtle_text}; }}
QLabel#SettingLabel {{ font-size: 12px; }}
QScrollArea, QScrollArea > QWidget > QWidget {{ background: transparent; border: none; }}
QScrollBar:vertical {{ background: transparent; width: 8px; margin: 2px; }}
QScrollBar::handle:vertical {{ background: {p.border}; border-radius: 4px; min-height: 28px; }}
QScrollBar::add-line:vertical, QScrollBar::sub-line:vertical {{ height: 0; }}
QScrollBar::add-page:vertical, QScrollBar::sub-page:vertical {{ background: none; }}

/* 主/次按钮 */
QPushButton#Primary {{
    background: {p.accent}; color: #FFFFFF; border: none; border-radius: 8px;
    padding: 0 16px; font-size: 13px; font-weight: 600; min-height: 34px;
}}
QPushButton#Primary:hover {{ background: {p.accent_hover}; }}
QPushButton#Primary:disabled {{ background: {p.border}; color: {p.subtle_text}; }}
QPushButton#Secondary {{
    background: {p.card_bg}; color: {p.primary_text}; border: 1px solid {p.border};
    border-radius: 8px; padding: 0 14px; font-size: 12px; min-height: 32px;
}}
QPushButton#Secondary:hover {{ background: {p.elevated_bg}; }}
QPushButton#Secondary:disabled {{ color: {p.subtle_text}; }}
QPushButton#Danger {{
    background: transparent; color: {p.danger}; border: 1px solid {p.danger};
    border-radius: 8px; padding: 0 14px; font-size: 12px; min-height: 32px;
}}
QPushButton#Danger:hover {{ background: rgba(220, 60, 60, 0.12); }}
QPushButton#Link {{
    background: transparent; border: none; color: {p.subtle_text}; font-size: 11px;
    padding: 4px 0;
}}
QPushButton#Link:hover {{ color: {p.primary_text}; }}

/* 进度条 */
QProgressBar {{
    background: {p.track_bg}; border: none; border-radius: 4px;
    height: 8px; text-align: center; color: transparent;
}}
QProgressBar::chunk {{ background: {p.accent}; border-radius: 4px; }}

/* 表格 */
QTableWidget {{
    background: {p.card_bg}; border: 1px solid {p.border}; border-radius: 10px;
    gridline-color: transparent; selection-background-color: {p.accent_soft};
    selection-color: {p.primary_text};
}}
QTableWidget::item {{ padding: 6px 8px; border-bottom: 1px solid {p.hairline}; }}
QHeaderView::section {{
    background: {p.sidebar_bg}; color: {p.subtle_text}; border: none;
    border-bottom: 1px solid {p.border}; padding: 7px 8px; font-size: 11px; font-weight: 600;
}}
QTableCornerButton::section {{ background: {p.sidebar_bg}; border: none; }}

/* 列表 / 输入 */
QLineEdit {{
    background: {p.card_bg}; border: 1px solid {p.border}; border-radius: 8px;
    padding: 6px 10px; font-size: 12px;
}}
QLineEdit:focus {{ border: 1px solid {p.accent}; }}
QLabel#PathBox {{
    background: {p.card_bg}; border: 1px solid {p.border}; border-radius: 8px;
    padding: 7px 10px; font-size: 12px; color: {p.subtle_text};
}}

/* 提示条 */
QLabel#Warning {{
    background: rgba(180, 83, 9, 0.12); color: {p.warning};
    border-radius: 6px; padding: 6px 8px; font-size: 11px;
}}
QLabel#Error {{ color: {p.danger}; font-size: 12px; }}
QLabel#Success {{ color: {p.success}; font-size: 12px; }}
QLabel#DropHint {{ color: {p.subtle_text}; font-size: 13px; }}
QToolTip {{
    background: {p.elevated_bg}; color: {p.primary_text};
    border: 1px solid {p.border}; padding: 6px 8px; font-size: 12px;
}}
"""
