#!/usr/bin/env python3
"""Professional EDA-style classic light / dark theme (native Fusion controls + scoped QSS)."""

from __future__ import annotations

from functools import lru_cache

UI_FONT_FAMILIES = [
    "Noto Sans CJK SC",
    "Noto Sans",
    "DejaVu Sans",
    "Segoe UI",
    "Microsoft YaHei",
    "PingFang SC",
]
MONO_FONT_FAMILIES = [
    "Noto Sans Mono CJK SC",
    "DejaVu Sans Mono",
    "JetBrains Mono",
    "Consolas",
    "Liberation Mono",
]
MONO_FONT_STACK = '"Noto Sans Mono CJK SC", "DejaVu Sans Mono", "JetBrains Mono", "Consolas", monospace'

PALETTES: dict[str, dict[str, str]] = {
    "light": {
        "bg0": "#dfe3e8",
        "bg1": "#ffffff",
        "bg2": "#d5dbe3",
        "bg3": "#c3ccd7",
        "alt": "#f1f4f7",
        "border": "#aab4c0",
        "border_strong": "#7e8a99",
        "text": "#151c25",
        "muted": "#4d5a69",
        "dim": "#7c8795",
        "accent": "#1a5c96",
        "accent_hover": "#2270b5",
        "accent_soft": "#d3e4f5",
        "accent_text": "#ffffff",
        "ok": "#1b6e34",
        "ok_soft": "#e2f1e5",
        "warn": "#8a5a00",
        "warn_soft": "#fbf0d8",
        "err": "#ad241b",
        "err_soft": "#fbe6e4",
        "purple": "#59358f",
        "job_compile": "#a45f00",
        "job_compile_soft": "#fdf1dc",
        "job_run": "#1565a8",
        "job_run_soft": "#dfeefb",
        "job_gen": "#5d3a9b",
        "job_gen_soft": "#ece4f8",
        "monitor": "#070a0e",
        "selection": "#c6dbf0",
        "grid": "#d3dae2",
        "playhead": "#b03a2e",
        "bit_zero": "#c62828",
        "bit_one": "#1b8a3d",
    },
    "dark": {
        "bg0": "#1d2126",
        "bg1": "#252a31",
        "bg2": "#2d333b",
        "bg3": "#3a424d",
        "alt": "#2a3038",
        "border": "#414b57",
        "border_strong": "#596575",
        "text": "#e4e9ef",
        "muted": "#a0abb8",
        "dim": "#76818f",
        "accent": "#5aa5e6",
        "accent_hover": "#7bb8ee",
        "accent_soft": "#223a52",
        "accent_text": "#0b1520",
        "ok": "#5dbb72",
        "ok_soft": "#203627",
        "warn": "#dba63c",
        "warn_soft": "#3a3018",
        "err": "#e8736a",
        "err_soft": "#3d2224",
        "purple": "#b395e6",
        "job_compile": "#e6b25a",
        "job_compile_soft": "#3a2e16",
        "job_run": "#6fb7f5",
        "job_run_soft": "#1d3549",
        "job_gen": "#b79aee",
        "job_gen_soft": "#32264a",
        "monitor": "#070a0e",
        "selection": "#2f4f6d",
        "grid": "#39424d",
        "playhead": "#e8736a",
        "bit_zero": "#f97066",
        "bit_one": "#32d583",
    },
}

EVENT_COLORS = {
    "milestone": ("#1a5c96", "#5aa5e6"),
    "checkpoint": ("#1b6e34", "#5dbb72"),
    "system": ("#59358f", "#b395e6"),
    "frame": ("#9a6200", "#dba63c"),
    "vga_frame": ("#9a6200", "#dba63c"),
    "vga_frame_update": ("#9a6200", "#dba63c"),
    "uart_rx": ("#b3460f", "#f08a4b"),
    "ps2_key": ("#9c2b62", "#e07aa8"),
    "note": ("#65707d", "#9aa6b3"),
}


def palette(theme: str) -> dict[str, str]:
    return PALETTES.get(theme, PALETTES["light"])


def event_color(kind: str, theme: str = "light") -> str:
    """Return a legible event color for the active theme."""
    key = EVENT_COLORS.get(kind, EVENT_COLORS["note"])
    return key[1] if theme == "dark" else key[0]


@lru_cache(maxsize=2)
def _font_family(mono: bool) -> str:
    try:
        from PyQt5 import QtGui
    except ImportError:
        return (MONO_FONT_FAMILIES if mono else UI_FONT_FAMILIES)[0]
    available = set(QtGui.QFontDatabase().families())
    for name in (MONO_FONT_FAMILIES if mono else UI_FONT_FAMILIES):
        if name in available:
            return name
    return (MONO_FONT_FAMILIES if mono else UI_FONT_FAMILIES)[0]


@lru_cache(maxsize=64)
def ui_font(font_size: int = 13, bold: bool = False, mono: bool = False):
    """Return a cached application UI or mono font at the configured point size."""
    from PyQt5 import QtGui
    font = QtGui.QFont(_font_family(mono))
    font.setPointSize(max(8, int(font_size)))
    font.setStyleStrategy(QtGui.QFont.PreferAntialias)
    if bold:
        font.setBold(True)
    return font


def build_qt_palette(theme: str):
    """Native Fusion palette for classic menus, dialogs, buttons and scrollbars."""
    from PyQt5 import QtGui
    c = palette(theme)
    p = QtGui.QPalette()
    p.setColor(QtGui.QPalette.Window, QtGui.QColor(c["bg0"]))
    p.setColor(QtGui.QPalette.WindowText, QtGui.QColor(c["text"]))
    p.setColor(QtGui.QPalette.Base, QtGui.QColor(c["bg1"]))
    p.setColor(QtGui.QPalette.AlternateBase, QtGui.QColor(c["alt"]))
    p.setColor(QtGui.QPalette.ToolTipBase, QtGui.QColor(c["bg1"]))
    p.setColor(QtGui.QPalette.ToolTipText, QtGui.QColor(c["text"]))
    p.setColor(QtGui.QPalette.Text, QtGui.QColor(c["text"]))
    p.setColor(QtGui.QPalette.Button, QtGui.QColor(c["bg2"]))
    p.setColor(QtGui.QPalette.ButtonText, QtGui.QColor(c["text"]))
    p.setColor(QtGui.QPalette.BrightText, QtGui.QColor(c["accent_text"]))
    p.setColor(QtGui.QPalette.Link, QtGui.QColor(c["accent"]))
    p.setColor(QtGui.QPalette.Highlight, QtGui.QColor(c["selection"]))
    p.setColor(QtGui.QPalette.HighlightedText, QtGui.QColor(c["text"]))
    p.setColor(QtGui.QPalette.Disabled, QtGui.QPalette.WindowText, QtGui.QColor(c["dim"]))
    p.setColor(QtGui.QPalette.Disabled, QtGui.QPalette.Text, QtGui.QColor(c["dim"]))
    p.setColor(QtGui.QPalette.Disabled, QtGui.QPalette.ButtonText, QtGui.QColor(c["dim"]))
    return p


def apply_qt_theme(app, settings=None) -> None:
    """Set native Fusion style, application font, classic palette and scoped QSS."""
    theme = settings.get("theme", "light") if settings is not None else "light"
    font_size = int(settings.get("font_size", 13)) if settings is not None else 13
    app.setStyle("Fusion")
    app.setFont(ui_font(font_size))
    app.setPalette(build_qt_palette(theme))
    app.setStyleSheet(stylesheet(theme, font_size))
    app.setProperty("openx86_theme", theme)
    app.setProperty("openx86_font_size", font_size)


def current_theme() -> str:
    try:
        from PyQt5 import QtWidgets
    except ImportError:
        return "light"
    app = QtWidgets.QApplication.instance()
    if app is not None:
        theme = app.property("openx86_theme")
        if theme in PALETTES:
            return str(theme)
    return "light"


def current_font_size() -> int:
    try:
        from PyQt5 import QtWidgets
    except ImportError:
        return 13
    app = QtWidgets.QApplication.instance()
    if app is not None:
        value = app.property("openx86_font_size")
        if value:
            return int(value)
    return 13


def apply_dialog_theme(widget, settings=None) -> None:
    """Apply the application stylesheet explicitly for standalone dialog use."""
    from PyQt5 import QtWidgets
    theme = settings.get("theme", "light") if settings is not None else "light"
    font_size = int(settings.get("font_size", 13)) if settings is not None else 13
    widget.setStyleSheet(stylesheet(theme, font_size))
    widget.setFont(ui_font(font_size))
    for spinbox_type in (QtWidgets.QSpinBox, QtWidgets.QDoubleSpinBox):
        for spinbox in widget.findChildren(spinbox_type):
            spinbox.setFont(ui_font(font_size, mono=True))


def stylesheet(theme: str = "light", font_size: int = 13) -> str:
    """Scoped classic EDA-workstation QSS.

    Intentionally does NOT style QMenu / QMenuBar / QMenu::item: custom subcontrol
    padding/radius on popups causes disappearing menu labels on WSLg. Native Fusion
    menus inherit the palette and application font instead.
    """
    c = palette(theme)
    fs = max(9, min(20, int(font_size)))
    return f"""
    QMainWindow, QDialog {{ background: {c['bg0']}; }}
    QWidget#CentralRoot {{ background: {c['bg0']}; }}
    QFrame#Panel, QFrame#Card, QGroupBox {{
        background: {c['bg1']};
        border: 1px solid {c['border_strong']};
    }}
    QFrame#PanelHeader {{
        background: {c['bg2']};
        border: none;
        border-bottom: 1px solid {c['border_strong']};
    }}
    QWidget#PanelBody {{ background: {c['bg1']}; }}
    QFrame#HSep {{
        background: {c['grid']};
        border: none;
        max-height: 1px;
        min-height: 1px;
    }}
    QLabel#SectionTitle {{
        color: {c['text']};
        font-size: {fs + 1}pt;
        font-weight: 700;
        background: transparent;
    }}
    QLabel#MonoSectionTitle {{
        color: {c['text']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs + 1}pt;
        font-weight: 700;
        background: transparent;
    }}
    QLabel#PanelTitle {{
        color: {c['text']};
        font-size: {fs}pt;
        font-weight: 700;
        background: transparent;
    }}
    QLabel#PanelMeta {{
        color: {c['muted']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 1}pt;
        background: transparent;
    }}
    QLabel#SectionLabel {{
        color: {c['accent']};
        font-size: {fs - 1}pt;
        font-weight: 700;
        padding: 0 0 1px 0;
        background: transparent;
    }}
    QLabel#Muted {{ color: {c['muted']}; }}
    QLabel#Hint {{ color: {c['muted']}; font-size: {fs - 1}pt; }}
    QLabel#DataRow {{
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 1}pt;
        color: {c['text']};
        padding: 0;
    }}
    QFrame#CPURegisterCard {{
        background: {c['alt']};
        border: 1px solid {c['border']};
        border-left: 2px solid {c['accent']};
    }}
    QLabel#CPURegisterName {{
        color: {c['muted']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 3}pt;
        font-weight: 700;
        background: transparent;
    }}
    QLabel#CPURegisterValue {{
        color: {c['accent']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 2}pt;
        font-weight: 700;
        background: transparent;
    }}
    QFrame#BitFieldCard {{
        background: {c['alt']};
        border: 1px solid {c['border']};
        border-left: 2px solid {c['accent']};
    }}
    QScrollArea#BitFieldScroller {{
        background: transparent;
        border: none;
    }}
    QTableWidget#BitFieldTable {{
        background: {c['bg1']};
        border: 1px solid {c['border']};
        gridline-color: {c['grid']};
        padding: 0;
        font-family: {MONO_FONT_STACK};
        font-size: {max(7, fs - 4)}pt;
    }}
    QTableWidget#BitFieldTable QHeaderView::section {{
        background: {c['bg2']};
        color: {c['text']};
        font-family: {MONO_FONT_STACK};
        font-size: {max(7, fs - 5)}pt;
        font-weight: 700;
        padding: 1px 0;
    }}
    QTableWidget#BitFieldTable::item {{
        padding: 1px 0;
        font-family: {MONO_FONT_STACK};
        font-size: {max(7, fs - 3)}pt;
        font-weight: 700;
    }}
    QLabel#BigNumber {{
        font-family: {MONO_FONT_STACK};
        font-size: {fs + 8}pt;
        font-weight: 800;
        color: {c['accent']};
        min-height: 36px;
        padding: 0;
        background: transparent;
    }}
    QLabel#Value {{ font-weight: 600; }}
    QLabel#BadgePass {{
        background: {c['ok_soft']};
        color: {c['ok']};
        border: 1px solid {c['ok']};
        padding: 1px 8px;
        font-family: {MONO_FONT_STACK};
        font-weight: 700;
        font-size: {fs - 2}pt;
    }}
    QLabel#BadgeFail {{
        background: {c['err_soft']};
        color: {c['err']};
        border: 1px solid {c['err']};
        padding: 1px 8px;
        font-family: {MONO_FONT_STACK};
        font-weight: 700;
        font-size: {fs - 2}pt;
    }}
    QLabel#BadgeLive {{
        background: {c['warn_soft']};
        color: {c['warn']};
        border: 1px solid {c['warn']};
        padding: 1px 8px;
        font-family: {MONO_FONT_STACK};
        font-weight: 700;
        font-size: {fs - 2}pt;
    }}
    QLabel#StatusSegment {{
        color: {c['text']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 1}pt;
        padding: 0 2px;
        background: transparent;
    }}
    QLabel#StatusSeparator {{
        color: {c['border_strong']};
        font-size: {fs - 2}pt;
        background: transparent;
        padding: 0;
    }}
    QLabel#ToolbarMeta {{
        color: {c['muted']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 2}pt;
        padding: 0 5px;
        background: transparent;
    }}
    QLabel#TransportLabel {{
        color: {c['muted']};
        font-size: {fs - 2}pt;
        padding: 0 3px;
        background: transparent;
    }}
    QLabel#TransportHint {{
        color: {c['dim']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 3}pt;
        padding: 0 2px;
        background: transparent;
    }}
    QLabel#EnvChip {{
        color: {c['muted']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 3}pt;
        background: transparent;
    }}
    QLabel#ErrorText {{
        color: {c['err']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 1}pt;
        background: transparent;
    }}
    QFrame#TransportBar {{
        background: {c['bg2']};
        border: none;
        border-bottom: 1px solid {c['border_strong']};
    }}
    QFrame#VgaStatus {{
        background: {c['alt']};
        border: 1px solid {c['border']};
        border-left: 3px solid {c['accent']};
    }}
    QLabel#VgaStatusTitle {{
        color: {c['accent']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 1}pt;
        font-weight: 700;
        background: transparent;
    }}
    QLabel#VgaStatusLine {{
        color: {c['text']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 1}pt;
        background: transparent;
    }}
    QLabel#VgaStatusSub {{
        color: {c['muted']};
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 2}pt;
        background: transparent;
    }}
    QPushButton#TransportBtn, QPushButton#TransportToggle {{
        background: transparent;
        border: 1px solid transparent;
        padding: 4px 7px;
        color: {c['text']};
        font-weight: 600;
        min-height: 18px;
    }}
    QPushButton#TransportBtn:hover, QPushButton#TransportToggle:hover {{
        background: {c['bg1']};
        border-color: {c['border_strong']};
    }}
    QPushButton#TransportBtn:pressed {{ background: {c['bg3']}; }}
    QPushButton#TransportBtn:disabled, QPushButton#TransportToggle:disabled {{ color: {c['dim']}; }}
    QPushButton#TransportToggle:checked {{
        background: {c['accent_soft']};
        border-color: {c['accent']};
        color: {c['accent']};
    }}
    QPushButton#TransportPrimary {{
        background: {c['accent']};
        color: {c['accent_text']};
        border: 1px solid {c['accent']};
        padding: 4px 12px;
        font-weight: 700;
        min-height: 18px;
    }}
    QPushButton#TransportPrimary:hover {{
        background: {c['accent_hover']};
        border-color: {c['accent_hover']};
    }}
    QPushButton#TransportPrimary:pressed {{ background: {c['accent']}; }}
    QPushButton#RunAction {{
        background: {c['accent']};
        color: {c['accent_text']};
        border: 1px solid {c['accent']};
        padding: 5px 10px;
        font-weight: 700;
    }}
    QPushButton#RunAction:hover {{ background: {c['accent_hover']}; border-color: {c['accent_hover']}; }}
    QPushButton#SecondaryAction {{
        background: {c['alt']};
        color: {c['text']};
        border: 1px solid {c['border_strong']};
        padding: 5px 10px;
        font-weight: 600;
    }}
    QPushButton#SecondaryAction:hover {{ background: {c['accent_soft']}; border-color: {c['accent']}; }}
    QPushButton {{
        background: qlineargradient(x1:0, y1:0, x2:0, y2:1,
                                    stop:0 {c['bg1']}, stop:0.52 {c['alt']}, stop:1 {c['bg2']});
        color: {c['text']};
        border: 1px solid {c['border_strong']};
        padding: 5px 13px;
        font-weight: 600;
        min-height: 20px;
    }}
    QPushButton:hover {{ border-color: {c['accent']}; background: {c['accent_soft']}; }}
    QPushButton:pressed {{ background: {c['bg3']}; }}
    QPushButton:disabled {{ color: {c['dim']}; border-color: {c['border']}; background: {c['alt']}; }}
    QPushButton#Primary {{
        background: {c['accent']};
        color: {c['accent_text']};
        border-color: {c['accent']};
    }}
    QPushButton#Primary:hover {{ background: {c['accent_hover']}; border-color: {c['accent_hover']}; }}
    QPushButton#Danger {{ color: {c['err']}; border-color: {c['err']}; }}
    QPushButton#Flat {{
        background: transparent;
        border-color: transparent;
        padding: 4px 9px;
        color: {c['muted']};
        font-weight: 600;
        min-height: 0;
    }}
    QPushButton#Flat:hover {{ color: {c['text']}; background: {c['bg3']}; border-color: {c['border']}; }}
    QPushButton#LibTool, QPushButton#LibToolDanger {{
        background: transparent;
        border: 1px solid transparent;
        padding: 2px 6px;
        color: {c['muted']};
        font-size: {fs - 2}pt;
        font-weight: 600;
        min-height: 16px;
    }}
    QPushButton#LibTool:hover {{
        color: {c['text']};
        background: {c['bg3']};
        border-color: {c['border']};
    }}
    QPushButton#LibToolDanger:hover {{
        color: {c['err']};
        background: {c['err_soft']};
        border-color: {c['err']};
    }}
    QPushButton#LibTool:disabled, QPushButton#LibToolDanger:disabled {{
        color: {c['dim']};
        background: transparent;
        border-color: transparent;
    }}
    QComboBox#LibSort {{
        font-size: {fs - 2}pt;
        padding: 2px 6px;
        min-height: 16px;
    }}
    QLineEdit, QComboBox, QTextEdit, QPlainTextEdit,
    QListWidget, QTreeWidget, QTableWidget {{
        background: {c['bg1']};
        color: {c['text']};
        border: 1px solid {c['border_strong']};
        padding: 4px 6px;
        font-family: {MONO_FONT_STACK};
        selection-background-color: {c['selection']};
        selection-color: {c['text']};
    }}
    /* QSpinBox / QDoubleSpinBox are intentionally left to native Fusion rendering:
       any scoped QSS on them replaces the up/down subcontrols and hides the arrows. */
    QComboBox {{ padding: 4px 8px; }}
    QLineEdit:focus, QComboBox:focus, QTextEdit:focus, QPlainTextEdit:focus {{
        border-color: {c['accent']};
    }}
    QListWidget, QTreeWidget, QTableWidget {{ padding: 0; }}
    QTableWidget {{
        gridline-color: {c['grid']};
        alternate-background-color: {c['alt']};
    }}
    QTableWidget::item {{ padding: 3px 6px; }}
    QListWidget::item {{ padding: 4px 6px; border-bottom: 1px solid {c['grid']}; }}
    QListWidget::item:selected, QTreeWidget::item:selected, QTableWidget::item:selected {{
        background: {c['selection']};
        color: {c['text']};
    }}
    QHeaderView::section {{
        background: {c['bg2']};
        color: {c['text']};
        border: none;
        border-right: 1px solid {c['border']};
        border-bottom: 1px solid {c['border_strong']};
        padding: 5px 8px;
        font-weight: 700;
        font-size: {fs - 1}pt;
    }}
    QTabWidget::pane {{
        background: {c['bg1']};
        border: 1px solid {c['border_strong']};
        top: -1px;
    }}
    QTabBar::tab {{
        background: {c['bg2']};
        color: {c['text']};
        border: 1px solid {c['border_strong']};
        border-bottom: none;
        padding: 6px 16px;
        margin-right: 1px;
        font-weight: 600;
        font-size: {fs - 1}pt;
    }}
    QTabBar::tab:hover {{ background: {c['accent_soft']}; }}
    QTabBar::tab:selected {{
        background: {c['bg1']};
        color: {c['accent']};
        border-top: 2px solid {c['accent']};
        padding-bottom: 7px;
    }}
    QProgressBar {{
        background: {c['bg1']};
        border: 1px solid {c['border_strong']};
        height: 10px;
        text-align: center;
        font-family: {MONO_FONT_STACK};
    }}
    QProgressBar::chunk {{ background: {c['accent']}; }}
    QSlider::groove:horizontal {{ background: {c['bg3']}; height: 5px; border: 1px solid {c['border']}; }}
    QSlider::handle:horizontal {{
        background: {c['accent']};
        border: 1px solid {c['border_strong']};
        width: 13px;
        height: 13px;
        margin: -6px 0;
    }}
    QStatusBar {{
        background: {c['bg2']};
        border-top: 1px solid {c['border_strong']};
        color: {c['text']};
        font-size: {fs - 1}pt;
    }}
    QStatusBar::item {{ border: none; }}
    QSplitter::handle {{ background: {c['bg0']}; }}
    QSplitter::handle:hover {{ background: {c['accent']}; }}
    QSplitter::handle:horizontal {{ width: 4px; }}
    QSplitter::handle:vertical {{ height: 8px; }}
    QSplitter#InspectorSplitter::handle:vertical {{ background: {c['border_strong']}; height: 7px; }}
    QSplitter#InspectorSplitter::handle:vertical:hover {{ background: {c['accent']}; }}
    QDockWidget::title {{
        background: {c['bg2']};
        padding: 5px 8px;
        font-weight: 600;
    }}
    QPlainTextEdit#MonoText, QTextEdit#MonoText, QLabel#MonoLabel {{
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 1}pt;
    }}
    QListWidget#MonoList {{
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 2}pt;
    }}
    QTableWidget#MonoTable {{
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 1}pt;
    }}
    QTableWidget#MonoTable QHeaderView::section {{
        font-family: {MONO_FONT_STACK};
        font-size: {fs - 2}pt;
    }}
    """
