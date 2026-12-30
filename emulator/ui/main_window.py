#!/usr/bin/env python3
"""Main native desktop window for OpenX86 Emulator (PyQt5)."""

from __future__ import annotations

import bisect
import os
import time
from pathlib import Path
from typing import Any, Callable

from PyQt5 import QtCore, QtGui, QtWidgets
from PyQt5.QtCore import Qt

from .. import core
from ..cycle_recording import CycleReader, RecordingError
from ..register_fields import BIT_LAYOUTS, bit_columns, register_value
from . import dialogs
from .memory_widget import MemoryWidget
from .theme import apply_qt_theme, current_theme, palette
from .widgets import (
    ElidedLabel,
    FilmStrip,
    LogHighlighter,
    RecordingDelegate,
    TimelineWidget,
    ToastHost,
    VgaMonitor,
)

TAB_NAMES = ["Overview", "Event Timeline", "UART Terminal", "State Snapshot", "Simulation Log", "Outputs & Details"]
SORT_OPTIONS = [
    ("created", "Newest First"),
    ("title", "Title"),
    ("duration", "Duration"),
    ("cycles", "Cycles"),
    ("frames", "Frames"),
    ("size", "Disk Size"),
    ("verdict", "Verdict"),
]
_NO_FRAME = object()


def _fmt_cycles(value: int) -> str:
    return core.format_cycles(value)


def _make_table(headers: list[str], stretch_col: int | None = None, mono: bool = False) -> QtWidgets.QTableWidget:
    table = QtWidgets.QTableWidget(0, len(headers))
    table.setHorizontalHeaderLabels(headers)
    table.horizontalHeader().setStretchLastSection(stretch_col is None)
    table.horizontalHeader().setHighlightSections(False)
    if stretch_col is not None:
        table.horizontalHeader().setSectionResizeMode(stretch_col, QtWidgets.QHeaderView.Stretch)
    table.verticalHeader().setVisible(False)
    table.verticalHeader().setDefaultSectionSize(30)
    table.setEditTriggers(QtWidgets.QAbstractItemView.NoEditTriggers)
    table.setSelectionBehavior(QtWidgets.QAbstractItemView.SelectRows)
    table.setAlternatingRowColors(True)
    table.setShowGrid(True)
    table.setWordWrap(False)
    if mono:
        table.setObjectName("MonoTable")
    return table


class _FlowLayout(QtWidgets.QLayout):
    """Lay out fixed-size register cards left-to-right, wrapping to new rows."""

    def __init__(self, parent=None, horizontal_spacing: int = 4, vertical_spacing: int = 4):
        super().__init__(parent)
        self._items: list[QtWidgets.QLayoutItem] = []
        self._horizontal_spacing = horizontal_spacing
        self._vertical_spacing = vertical_spacing

    def addItem(self, item: QtWidgets.QLayoutItem) -> None:
        self._items.append(item)

    def count(self) -> int:
        return len(self._items)

    def itemAt(self, index: int) -> QtWidgets.QLayoutItem | None:
        return self._items[index] if 0 <= index < len(self._items) else None

    def takeAt(self, index: int) -> QtWidgets.QLayoutItem | None:
        return self._items.pop(index) if 0 <= index < len(self._items) else None

    def expandingDirections(self):
        return Qt.Orientations(Qt.Horizontal)

    def hasHeightForWidth(self) -> bool:
        return True

    def heightForWidth(self, width: int) -> int:
        return self._do_layout(QtCore.QRect(0, 0, width, 0), True)

    def setGeometry(self, rect: QtCore.QRect) -> None:
        super().setGeometry(rect)
        self._do_layout(rect, False)

    def sizeHint(self) -> QtCore.QSize:
        return self.minimumSize()

    def minimumSize(self) -> QtCore.QSize:
        size = QtCore.QSize()
        for item in self._items:
            size = size.expandedTo(item.minimumSize())
        margins = self.contentsMargins()
        return size + QtCore.QSize(margins.left() + margins.right(), margins.top() + margins.bottom())

    def _do_layout(self, rect: QtCore.QRect, test_only: bool) -> int:
        margins = self.contentsMargins()
        effective = rect.adjusted(
            margins.left(), margins.top(), -margins.right(), -margins.bottom()
        )
        x = effective.x()
        y = effective.y()
        row_height = 0
        for item in self._items:
            size = item.sizeHint()
            next_x = x + size.width() + self._horizontal_spacing
            if row_height and next_x - self._horizontal_spacing > effective.right() + 1:
                x = effective.x()
                y += row_height + self._vertical_spacing
                next_x = x + size.width() + self._horizontal_spacing
                row_height = 0
            if not test_only:
                item.setGeometry(QtCore.QRect(QtCore.QPoint(x, y), size))
            x = next_x
            row_height = max(row_height, size.height())
        return y + row_height - rect.y() + margins.bottom()


class _BackgroundTaskSignals(QtCore.QObject):
    succeeded = QtCore.pyqtSignal(int, object)
    failed = QtCore.pyqtSignal(int, str)
    finished = QtCore.pyqtSignal(int)


class _BackgroundTask(QtCore.QRunnable):
    def __init__(self, task_id: int, operation: Callable[[], Any]):
        super().__init__()
        self.task_id = task_id
        self.operation = operation
        self.signals = _BackgroundTaskSignals()
        self.setAutoDelete(False)

    def run(self) -> None:
        try:
            self.signals.succeeded.emit(self.task_id, self.operation())
        except Exception as exc:
            self.signals.failed.emit(self.task_id, f"{type(exc).__name__}: {exc}")
        finally:
            self.signals.finished.emit(self.task_id)


class MainWindow(QtWidgets.QMainWindow):
    """Single-window playback studio and simulation launcher."""

    # (load_request_id, rec_id, done_bytes, total_bytes, current_member) from workers.
    extraction_progress = QtCore.pyqtSignal(int, str, int, int, str)

    def __init__(
        self,
        settings: core.Settings,
        runner,
        env: dict[str, Any],
        initial_recording: str | None = None,
        parent=None,
    ):
        super().__init__(parent)
        self.settings = settings
        if not hasattr(runner, "snapshots"):
            runner = core.JobQueue(runner)
        self.runner = runner
        self.env = env
        self.cache = core.FrameCache()
        self._colors = palette(settings.get("theme", "light"))
        self.manifest: dict[str, Any] | None = None
        self.rec_id = ""
        self._loaded_record_dir: Path | None = None
        self.cycle = 0.0
        self.playing = False
        self.speed = float(settings.get("speed", 1.0))
        self._last_tick = 0.0
        self._state_cycles: list[int] = []
        self._uart_cycles: list[int] = []
        self._follow_live = True
        self._live_frame_key = ""
        self._live_frame_time = 0.0
        self._live_state_job = ""
        self._live_state_tail = None
        self._live_memory_key = None
        self._live_memory_request_id = 0
        self._live_memory_response_key = None
        self._monitor_live = False
        self._all_recordings: list[dict[str, Any]] = []
        self._job_snaps: list[dict[str, Any]] = []
        self._job_items: dict[str, QtWidgets.QListWidgetItem] = {}
        self._rec_items: dict[str, QtWidgets.QListWidgetItem] = {}
        self._job_done: set[str] = set()
        self._fullscreen_host: QtWidgets.QWidget | None = None
        self.dialog: QtWidgets.QDialog | None = None
        # Hot-path caches: playback ticks only touch widgets whose content changed.
        self._frames: list[dict[str, Any]] = []
        self._frame_starts: list[int] = []
        self._changed_starts: list[int] = []
        self._last_frame: Any = _NO_FRAME
        self._last_state_idx = -2
        self._state_full_dirty = False
        self._state_fields: dict[str, Any] = {}
        self._register_card_keys: tuple[str, ...] | None = None
        self._register_value_labels: dict[str, QtWidgets.QLabel] = {}
        self._register_group_flows: dict[str, Any] = {}
        self._register_key_groups: dict[str, str] = {}
        self._bit_table_cells: dict[str, dict[int, QtWidgets.QTableWidgetItem]] = {}
        self._bit_table_header_cells: dict[str, list[QtWidgets.QTableWidgetItem]] = {}
        self._bit_table_values: dict[str, dict[int, int]] = {}
        self._snapshot_tree_keys: tuple[str, ...] | None = None
        self._snapshot_tree_values: dict[str, QtWidgets.QTreeWidgetItem] = {}
        self._background_pool = QtCore.QThreadPool(self)
        self._background_pool.setMaxThreadCount(2)
        self._playback_pool = QtCore.QThreadPool(self)
        self._playback_pool.setMaxThreadCount(2)
        self._live_pool = QtCore.QThreadPool(self)
        self._live_pool.setMaxThreadCount(2)
        self._submit_pool = QtCore.QThreadPool(self)
        self._submit_pool.setMaxThreadCount(1)
        self._rebuild_pool = QtCore.QThreadPool(self)
        self._rebuild_pool.setMaxThreadCount(1)
        self._rebuild_count = 0
        self._closing_when_idle = False
        self._job_poll_pending = False
        self._inspected_job_key = ""
        self._recorded_log_text = ""
        self._log_render_id = 0
        self._frame_read_pending = False
        self._frame_target = None
        self._state_read_pending = False
        self._state_read_target = None
        self._state_read_epoch = 0
        self._state_read_memory = False
        self._live_state_read_pending = False
        self._live_frame_read_pending = False
        self._live_memory_read_pending = False
        self._live_memory_written_key = None
        self._background_tasks: dict[int, _BackgroundTask] = {}
        self._background_callbacks: dict[
            int, tuple[Callable[[Any], None], Callable[[str], None]]
        ] = {}
        self._background_task_id = 0
        self._recordings_refresh_id = 0
        self._library_filter_id = 0
        self._library_batch_id = 0
        self._library_batches = None
        self._recording_load_id = 0
        self._pending_recording_id = ""
        self._ui_batch_id = 0
        self._ui_batches: list[tuple[list[Any], Callable[[int, Any], None]]] = []
        self._event_batch_id = 0
        self._event_filter_id = 0
        self._library_filter_timer = QtCore.QTimer(self)
        self._library_filter_timer.setSingleShot(True)
        self._library_filter_timer.setInterval(100)
        self._library_filter_timer.timeout.connect(self._filter_library)
        self._cycle_reader: CycleReader | None = None
        self._cycle_snapshot: tuple[dict, dict] | None = None
        self._cycle_snapshot_cycle = -1
        self._uart_chunk_cycles: list[int] = []
        self._uart_render_count = -1
        self._uart_text_cache = ""
        self._uart_line_cycles: list[int] = []
        self._uart_lines_active = -1
        self._event_cycles: list[int] = []
        self._event_past_count = -1

        self.setWindowTitle("OpenX86 Emulator — VGA Playback & Simulation Workbench")
        self.setMinimumSize(1200, 1010)
        screen = QtWidgets.QApplication.primaryScreen()
        avail = screen.availableGeometry() if screen is not None else QtCore.QRect(0, 0, 1700, 1100)
        self.resize(
            max(1200, min(1720, avail.width() - 80)),
            max(1010, min(1100, avail.height() - 60)),
        )
        self._build_menus()
        self._build_central()
        self._build_shortcuts()
        self._build_statusbar()
        self.apply_theme()
        self._restore_geometry()

        self.toast = ToastHost(self)
        self.toast.setAttribute(Qt.WA_TransparentForMouseEvents, True)

        self.play_timer = QtCore.QTimer(self)
        self.play_timer.setInterval(16)
        self.play_timer.timeout.connect(self._on_play_tick)
        self._event_filter_timer = QtCore.QTimer(self)
        self._event_filter_timer.setSingleShot(True)
        self._event_filter_timer.setInterval(80)
        self._event_filter_timer.timeout.connect(self._start_event_filter)
        self.job_timer = QtCore.QTimer(self)
        self.job_timer.setInterval(1000)
        self.job_timer.timeout.connect(self._poll_job)
        self.job_timer.start()
        self.anim_timer = QtCore.QTimer(self)
        self.anim_timer.setInterval(80)
        self.anim_timer.timeout.connect(self._tick_animation)
        self.extraction_progress.connect(self._on_extraction_progress, Qt.QueuedConnection)

        self.refresh_recordings(prefer=initial_recording or settings.get("recording"))
        if not self.env.get("toolchain_ok"):
            QtCore.QTimer.singleShot(
                400,
                lambda: self.toast.show_message(
                    "Verilator was not detected: existing recordings can still be replayed; "
                    "install the toolchain before running simulations.", "warning", 6000
                ),
            )

    # ------------------------------------------------------------------ build
    def _build_menus(self) -> None:
        bar = self.menuBar()
        file_menu = bar.addMenu("File(&F)")
        file_menu.addAction("Run Testbench…", self.open_run_dialog, "Ctrl+R")
        file_menu.addAction("Rebuild Recording from Run Directory…", self.open_rebuild_dialog, "Ctrl+B")
        file_menu.addSeparator()
        file_menu.addAction("Rename Selected Recording…", self.rename_selected)
        file_menu.addAction("Delete Selected Recordings…", self.delete_selected)
        file_menu.addAction("Open Recording Directory", self._open_recording_dir)
        file_menu.addAction("Environment Diagnostics…", self.open_doctor)
        file_menu.addSeparator()
        file_menu.addAction("Exit", self.close, "Ctrl+Q")

        play_menu = bar.addMenu("Playback(&P)")
        self.act_play = play_menu.addAction("Play / Pause", self.toggle_play, "Space")
        play_menu.addAction("Previous Cycle", lambda: self.set_cycle(int(self.cycle) - 1), "[")
        play_menu.addAction("Next Cycle", lambda: self.set_cycle(int(self.cycle) + 1), "]")
        play_menu.addAction("Previous Second", lambda: self.step_second(-1), "Left")
        play_menu.addAction("Next Second", lambda: self.step_second(1), "Right")
        play_menu.addAction("Previous Frame", lambda: self.step_frame(-1), "Shift+Left")
        play_menu.addAction("Next Frame", lambda: self.step_frame(1), "Shift+Right")
        play_menu.addSeparator()
        play_menu.addAction("Jump to Start", lambda: self.set_cycle(0), "Home")
        play_menu.addAction("Jump to End", lambda: self.set_cycle(self._total_cycles()), "End")
        speed_menu = play_menu.addMenu("Playback Speed")
        for speed in (0.25, 0.5, 1.0, 2.0, 4.0):
            speed_menu.addAction(f"{speed:g}×", lambda s=speed: self.set_speed(s))

        view_menu = bar.addMenu("View(&V)")
        self.act_theme = view_menu.addAction("Toggle Dark / Light Theme", self.toggle_theme)
        self.act_scanlines = view_menu.addAction(
            "CRT Scanlines", lambda: self._toggle_scanlines(not self.settings.get("scanlines", True))
        )
        self.act_scanlines.setCheckable(True)
        self.act_scanlines.setChecked(bool(self.settings.get("scanlines", True)))
        zoom_menu = view_menu.addMenu("Monitor Zoom")
        self.zoom_actions = {}
        for label, key in (("Fit to Window", "fit"), ("1:1 Native Pixels", "1x"), ("2× Pixels", "2x")):
            act = zoom_menu.addAction(label)
            act.setCheckable(True)
            act.triggered.connect(lambda _checked=False, k=key: self.set_zoom(k))
            self.zoom_actions[key] = act
        self.act_sidebar = view_menu.addAction("Show Recording Library", self._toggle_sidebar)
        self.act_sidebar.setCheckable(True)
        self.act_sidebar.setChecked(True)
        view_menu.addSeparator()
        view_menu.addAction("Monitor Fullscreen", self.toggle_fullscreen, "F11")
        view_menu.addAction("Preferences…", self.open_preferences, "Ctrl+,")

        run_menu = bar.addMenu("Run(&R)")
        run_menu.addAction("Run Testbench…", self.open_run_dialog, "Ctrl+R")
        run_menu.addAction("Rebuild Recording from Run Directory…", self.open_rebuild_dialog, "Ctrl+B")

        help_menu = bar.addMenu("Help(&H)")
        help_menu.addAction("Keyboard Shortcuts", self.open_shortcuts, "F1")
        help_menu.addAction("Environment & WSL Diagnostics", self.open_doctor)
        help_menu.addAction("About", self._about)

    def _make_panel(self, title: str, meta_text: str = ""):
        panel = QtWidgets.QFrame()
        panel.setObjectName("Panel")
        outer = QtWidgets.QVBoxLayout(panel)
        outer.setContentsMargins(0, 0, 0, 0)
        outer.setSpacing(0)
        header = QtWidgets.QFrame()
        header.setObjectName("PanelHeader")
        header.setFixedHeight(36)
        head = QtWidgets.QHBoxLayout(header)
        head.setContentsMargins(10, 0, 8, 0)
        head.setSpacing(6)
        label = QtWidgets.QLabel(title)
        label.setObjectName("PanelTitle")
        head.addWidget(label)
        head.addStretch(1)
        meta = QtWidgets.QLabel(meta_text)
        meta.setObjectName("PanelMeta")
        head.addWidget(meta)
        outer.addWidget(header)
        body = QtWidgets.QWidget()
        body.setObjectName("PanelBody")
        body_layout = QtWidgets.QVBoxLayout(body)
        body_layout.setContentsMargins(8, 8, 8, 8)
        body_layout.setSpacing(6)
        outer.addWidget(body, 1)
        return panel, body_layout, head, meta

    @staticmethod
    def _section_label(text: str) -> QtWidgets.QLabel:
        label = QtWidgets.QLabel(text)
        label.setObjectName("SectionLabel")
        return label

    @staticmethod
    def _hsep() -> QtWidgets.QFrame:
        line = QtWidgets.QFrame()
        line.setObjectName("HSep")
        line.setFrameShape(QtWidgets.QFrame.HLine)
        line.setFixedHeight(1)
        return line

    def _build_central(self) -> None:
        root = QtWidgets.QWidget()
        root.setObjectName("CentralRoot")
        root_layout = QtWidgets.QHBoxLayout(root)
        root_layout.setContentsMargins(6, 6, 6, 4)
        root_layout.setSpacing(6)

        # Left dock: simulation actions, library tools, search, library + live job rows.
        self.library_panel, lib, lib_head, self.lib_count = self._make_panel("Recording Library", "0 / 0")
        self.library_panel.setFixedWidth(320)
        refresh = QtWidgets.QPushButton("↻")
        refresh.setObjectName("Flat")
        refresh.setToolTip("Refresh recording list")
        refresh.setFixedWidth(32)
        refresh.setFocusPolicy(Qt.NoFocus)
        refresh.clicked.connect(lambda: self.refresh_recordings())
        lib_head.addWidget(refresh)

        actions = QtWidgets.QHBoxLayout()
        actions.setSpacing(6)
        self.run_button = QtWidgets.QPushButton("▶ Run Testbench")
        self.run_button.setObjectName("RunAction")
        self.run_button.setToolTip("Run a preset or custom testbench (multiple jobs can be queued) (Ctrl+R)")
        self.run_button.setMinimumHeight(32)
        self.run_button.setFocusPolicy(Qt.NoFocus)
        self.run_button.clicked.connect(self.open_run_dialog)
        self.rebuild_button = QtWidgets.QPushButton("Rebuild Recording…")
        self.rebuild_button.setObjectName("SecondaryAction")
        self.rebuild_button.setToolTip("Rebuild a recording from a run directory (Ctrl+B)")
        self.rebuild_button.setMinimumHeight(32)
        self.rebuild_button.setFocusPolicy(Qt.NoFocus)
        self.rebuild_button.clicked.connect(self.open_rebuild_dialog)
        actions.addWidget(self.run_button, 1)
        actions.addWidget(self.rebuild_button, 1)
        lib.addLayout(actions)

        self.lib_search = QtWidgets.QLineEdit()
        self.lib_search.setPlaceholderText("Search title / ID / testbench…")
        self.lib_search.setClearButtonEnabled(True)
        self.lib_search.textChanged.connect(lambda _text: self._library_filter_timer.start())
        lib.addWidget(self.lib_search)

        tools = QtWidgets.QHBoxLayout()
        tools.setSpacing(3)
        self.sort_combo = QtWidgets.QComboBox()
        self.sort_combo.setObjectName("LibSort")
        self.sort_combo.setToolTip("Recording sort order")
        for key, label in SORT_OPTIONS:
            self.sort_combo.addItem(label, key)
        sort_idx = self.sort_combo.findData(self.settings.get("library_sort", "created"))
        self.sort_combo.blockSignals(True)
        self.sort_combo.setCurrentIndex(max(0, sort_idx))
        self.sort_combo.blockSignals(False)
        self.sort_combo.currentIndexChanged.connect(self._on_sort_changed)
        tools.addWidget(self.sort_combo, 1)
        descending = bool(self.settings.get("library_sort_desc", True))
        self.sort_dir_btn = QtWidgets.QPushButton("↓" if descending else "↑")
        self.sort_dir_btn.setObjectName("LibTool")
        self.sort_dir_btn.setFixedWidth(28)
        self.sort_dir_btn.setToolTip("Descending (click for ascending)" if descending else "Ascending (click for descending)")
        self.sort_dir_btn.setFocusPolicy(Qt.NoFocus)
        self.sort_dir_btn.clicked.connect(self._toggle_sort_dir)
        tools.addWidget(self.sort_dir_btn)
        self.rename_btn = QtWidgets.QPushButton("Rename")
        self.rename_btn.setObjectName("LibTool")
        self.rename_btn.setToolTip("Rename the selected recording (F2)")
        self.rename_btn.setFocusPolicy(Qt.NoFocus)
        self.rename_btn.setEnabled(False)
        self.rename_btn.clicked.connect(self.rename_selected)
        tools.addWidget(self.rename_btn)
        self.delete_btn = QtWidgets.QPushButton("Delete")
        self.delete_btn.setObjectName("LibToolDanger")
        self.delete_btn.setToolTip("Delete selected recordings or cancel queued / dismiss failed jobs (Del)")
        self.delete_btn.setFocusPolicy(Qt.NoFocus)
        self.delete_btn.setEnabled(False)
        self.delete_btn.clicked.connect(self.delete_selected)
        tools.addWidget(self.delete_btn)
        lib.addLayout(tools)

        self.lib_list = QtWidgets.QListWidget()
        self.lib_list.setItemDelegate(RecordingDelegate())
        self.lib_list.setSelectionMode(QtWidgets.QAbstractItemView.ExtendedSelection)
        self.lib_list.setUniformItemSizes(False)
        self.lib_list.setMouseTracking(True)
        self.lib_list.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        self.lib_list.currentItemChanged.connect(self._on_recording_selected)
        self.lib_list.itemSelectionChanged.connect(self._update_library_actions)
        self.lib_list.itemDoubleClicked.connect(self._on_library_double_click)
        self.lib_list.setContextMenuPolicy(Qt.CustomContextMenu)
        self.lib_list.customContextMenuRequested.connect(self._library_menu)
        self.lib_list.setToolTip(
            "Double-click or press Enter (or right-click Open Recording) to open a recording"
        )
        lib.addWidget(self.lib_list, 1)
        for key, slot in (
            (Qt.Key_F2, self.rename_selected),
            (Qt.Key_Delete, self.delete_selected),
            (Qt.Key_Backspace, self.delete_selected),
            (Qt.Key_Return, self._open_current_library_item),
            (Qt.Key_Enter, self._open_current_library_item),
        ):
            shortcut = QtWidgets.QShortcut(QtGui.QKeySequence(key), self.lib_list)
            shortcut.setContext(Qt.WidgetWithChildrenShortcut)
            shortcut.activated.connect(slot)
        select_all = QtWidgets.QShortcut(QtGui.QKeySequence("Ctrl+A"), self.lib_list)
        select_all.setContext(Qt.WidgetWithChildrenShortcut)
        select_all.activated.connect(self.lib_list.selectAll)

        ver = self.env.get("verilator") or "Verilator N/A"
        short_ver = ver.split(" rev ")[0] if " rev " in ver else ver
        mode = "WSLg" if self.env.get("wslg") else "Linux" if core.is_wsl() else "Native"
        self.env_chip = QtWidgets.QLabel(f"{mode} · {short_ver}")
        self.env_chip.setObjectName("EnvChip")
        self.env_chip.setToolTip(f"DISPLAY={self.env.get('display') or 'unset'}\nPython {self.env['python']}")
        lib.addWidget(self.env_chip)
        root_layout.addWidget(self.library_panel)

        # The inspector spans the full height beside the playback workspace.
        self.review_splitter = QtWidgets.QSplitter(Qt.Horizontal)
        self.review_splitter.setObjectName("ReviewSplitter")
        self.review_splitter.setChildrenCollapsible(False)

        self.monitor_host, mbody, mhead, self.monitor_meta = self._make_panel("VGA Monitor", "—")
        self.monitor_host.setMinimumHeight(180)
        mbody.setContentsMargins(6, 6, 6, 6)
        self.monitor = VgaMonitor(
            scanlines=bool(self.settings.get("scanlines", True)),
            zoom=self.settings.get("monitor_zoom", "fit"),
        )
        self.monitor.double_clicked.connect(self.toggle_fullscreen)
        mbody.addWidget(self.monitor, 1)
        self.monitor_body_layout = mbody

        self.info_panel, iv, ihead, self.info_meta = self._make_panel("Replay Inspector", "")
        self.info_panel.setMinimumWidth(300)
        iv.setContentsMargins(10, 6, 10, 6)
        iv.setSpacing(3)
        rec_head = QtWidgets.QHBoxLayout()
        rec_head.setSpacing(8)
        self.rec_title = QtWidgets.QLabel("No Recording Selected")
        self.rec_title.setObjectName("SectionTitle")
        self.rec_title.setSizePolicy(QtWidgets.QSizePolicy.Expanding, QtWidgets.QSizePolicy.Fixed)
        self.live_badge = QtWidgets.QLabel("LIVE")
        self.live_badge.setObjectName("BadgeLive")
        self.live_badge.setVisible(False)
        self.verdict_badge = QtWidgets.QLabel("")
        self.verdict_badge.setObjectName("BadgePass")
        self.verdict_badge.setVisible(False)
        rec_head.addWidget(self.rec_title, 1)
        rec_head.addWidget(self.live_badge)
        rec_head.addWidget(self.verdict_badge)
        iv.addLayout(rec_head)
        self.rec_subtitle = QtWidgets.QLabel("")
        self.rec_subtitle.setObjectName("MonoLabel")
        iv.addWidget(self.rec_subtitle)
        iv.addWidget(self._hsep())

        time_row = QtWidgets.QHBoxLayout()
        time_row.setSpacing(6)
        time_row.addWidget(self._section_label("PLAYBACK TIMEBASE"))
        time_row.addStretch(1)
        self.sec_big = QtWidgets.QLabel("Second 0")
        self.sec_big.setObjectName("BigNumber")
        self.sec_big.setAlignment(Qt.AlignRight | Qt.AlignVCenter)
        time_row.addWidget(self.sec_big)
        iv.addLayout(time_row)
        self.moment_lines: dict[str, QtWidgets.QLabel] = {}
        for key in ("range",):
            lbl = QtWidgets.QLabel("—")
            lbl.setObjectName("DataRow")
            self.moment_lines[key] = lbl
            iv.addWidget(lbl)
        iv.addWidget(self._hsep())
        self.inspector_splitter = QtWidgets.QSplitter(Qt.Vertical)
        self.inspector_splitter.setObjectName("InspectorSplitter")
        self.inspector_splitter.setChildrenCollapsible(False)
        self.inspector_splitter.setHandleWidth(7)
        registers_panel = QtWidgets.QWidget()
        registers_layout = QtWidgets.QVBoxLayout(registers_panel)
        registers_layout.setContentsMargins(0, 0, 0, 0)
        registers_layout.setSpacing(3)
        registers_layout.addWidget(self._section_label("CPU REGISTERS"))
        self.register_scroll = QtWidgets.QScrollArea()
        self.register_scroll.setWidgetResizable(True)
        self.register_scroll.setFrameShape(QtWidgets.QFrame.NoFrame)
        self.register_scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarAsNeeded)
        self.register_scroll.setMinimumHeight(48)
        self.register_grid_host = QtWidgets.QWidget()
        self.register_groups_layout = QtWidgets.QVBoxLayout(self.register_grid_host)
        self.register_groups_layout.setContentsMargins(2, 2, 2, 2)
        self.register_groups_layout.setSpacing(4)
        self.register_groups_layout.setAlignment(Qt.AlignTop)
        self.register_scroll.setWidget(self.register_grid_host)
        registers_layout.addWidget(self.register_scroll, 1)
        state_panel = QtWidgets.QWidget()
        state_layout = QtWidgets.QVBoxLayout(state_panel)
        state_layout.setContentsMargins(0, 0, 0, 0)
        state_layout.setSpacing(3)
        state_layout.addWidget(self._section_label("OTHER SNAPSHOT FIELDS"))
        self.state_tree = QtWidgets.QTreeWidget()
        self.state_tree.setObjectName("MonoTree")
        self.state_tree.setHeaderLabels(["Field", "Value"])
        self.state_tree.header().setSectionResizeMode(0, QtWidgets.QHeaderView.ResizeToContents)
        self.state_tree.header().setSectionResizeMode(1, QtWidgets.QHeaderView.Stretch)
        self.state_tree.setUniformRowHeights(True)
        self.state_tree.setAlternatingRowColors(True)
        state_layout.addWidget(self.state_tree, 1)
        self.inspector_splitter.addWidget(registers_panel)
        self.inspector_splitter.addWidget(state_panel)
        self.inspector_splitter.setStretchFactor(0, 1)
        self.inspector_splitter.setStretchFactor(1, 3)
        iv.addWidget(self.inspector_splitter, 1)

        # Timeline panel: transport controls in the header directly above the cursor track.
        self.timeline_panel = QtWidgets.QFrame()
        self.timeline_panel.setObjectName("Panel")
        tl_outer = QtWidgets.QVBoxLayout(self.timeline_panel)
        tl_outer.setContentsMargins(0, 0, 0, 0)
        tl_outer.setSpacing(0)
        tl_header = QtWidgets.QFrame()
        tl_header.setObjectName("PanelHeader")
        tl_header.setFixedHeight(42)
        tl_outer.addWidget(tl_header)
        tl_row = QtWidgets.QHBoxLayout(tl_header)
        tl_row.setContentsMargins(10, 0, 10, 0)
        tl_row.setSpacing(3)
        tl_title = QtWidgets.QLabel("Timeline")
        tl_title.setObjectName("PanelTitle")
        tl_row.addWidget(tl_title)
        sep0 = QtWidgets.QLabel("│")
        sep0.setObjectName("StatusSeparator")
        tl_row.addWidget(sep0)
        self._add_transport_controls(tl_row)
        tl_row.addStretch(1)
        self.timeline_meta = QtWidgets.QLabel("T+0.000 s")
        self.timeline_meta.setObjectName("PanelMeta")
        self.timeline_meta.setSizePolicy(QtWidgets.QSizePolicy.Preferred, QtWidgets.QSizePolicy.Preferred)
        self.timeline_meta.setMinimumWidth(0)
        self.timeline_meta.setAlignment(Qt.AlignRight | Qt.AlignVCenter)
        tl_row.addWidget(self.timeline_meta)
        tl_body = QtWidgets.QWidget()
        tl_body.setObjectName("PanelBody")
        tl_body_layout = QtWidgets.QVBoxLayout(tl_body)
        tl_body_layout.setContentsMargins(0, 0, 0, 0)
        tl_body_layout.setSpacing(0)
        self.timeline = TimelineWidget(self.settings.get("theme", "light"), bool(self.settings.get("snap_to_second", True)))
        self.timeline.scrub_requested.connect(self.set_cycle)
        self.timeline.step_requested.connect(self.step_second)
        self.timeline.frame_step_requested.connect(self._jump_frame_delta)
        tl_body_layout.addWidget(self.timeline)
        tl_outer.addWidget(tl_body, 1)
        self.timeline_panel.setFixedHeight(42 + 92)

        self.filmstrip_panel, fbody, fhead, self.filmstrip_meta = self._make_panel(
            "Unique Screens — VGA FRAME BROWSER", "0 frames"
        )
        fbody.setContentsMargins(0, 0, 0, 0)
        fbody.setSpacing(0)
        self.filmstrip = FilmStrip(self.cache, self.settings.get("theme", "light"))
        self.filmstrip.set_thumbnail_loader(self._load_thumbnails)
        self.filmstrip.frame_selected.connect(self.set_cycle)
        fbody.addWidget(self.filmstrip)
        self.filmstrip_panel.setFixedHeight(36 + 112)

        self.tabs = QtWidgets.QTabWidget()
        self.tabs.setMinimumHeight(120)
        self.tabs.addTab(self._build_overview_tab(), TAB_NAMES[0])
        self.tabs.addTab(self._build_events_tab(), TAB_NAMES[1])
        self.tabs.addTab(self._build_uart_tab(), TAB_NAMES[2])
        self.tabs.addTab(self._build_state_tab(), TAB_NAMES[3])
        self.tabs.addTab(self._build_log_tab(), TAB_NAMES[4])
        self.tabs.addTab(self._build_outputs_tab(), TAB_NAMES[5])
        self.memory_widget = MemoryWidget()
        self.tabs.addTab(self.memory_widget, "Memory")
        self.tabs.currentChanged.connect(self._on_tab_changed)

        playback_workspace = QtWidgets.QWidget()
        playback_layout = QtWidgets.QVBoxLayout(playback_workspace)
        playback_layout.setContentsMargins(0, 0, 0, 0)
        playback_layout.setSpacing(4)
        playback_layout.addWidget(self.monitor_host, 1)
        playback_layout.addWidget(self.timeline_panel)
        playback_layout.addWidget(self.filmstrip_panel)

        self.workspace_splitter = QtWidgets.QSplitter(Qt.Vertical)
        self.workspace_splitter.setObjectName("WorkspaceSplitter")
        self.workspace_splitter.setChildrenCollapsible(False)
        self.workspace_splitter.addWidget(playback_workspace)
        self.workspace_splitter.addWidget(self.tabs)
        self.workspace_splitter.setStretchFactor(0, 4)
        self.workspace_splitter.setStretchFactor(1, 1)
        self.workspace_splitter.setSizes([670, 270])
        self.review_splitter.addWidget(self.workspace_splitter)
        self.review_splitter.addWidget(self.info_panel)
        self.review_splitter.setStretchFactor(0, 1)
        self.review_splitter.setStretchFactor(1, 0)
        root_layout.addWidget(self.review_splitter, 1)
        self.setCentralWidget(root)

    def _transport_button(self, text: str, tip: str, slot) -> QtWidgets.QPushButton:
        btn = QtWidgets.QPushButton(text)
        btn.setObjectName("TransportBtn")
        btn.setToolTip(tip)
        btn.setFocusPolicy(Qt.NoFocus)
        btn.setMinimumHeight(30)
        btn.setSizePolicy(QtWidgets.QSizePolicy.Fixed, QtWidgets.QSizePolicy.Fixed)
        btn.clicked.connect(slot)
        return btn

    def _transport_toggle(self, text: str, tip: str) -> QtWidgets.QPushButton:
        btn = QtWidgets.QPushButton(text)
        btn.setObjectName("TransportToggle")
        btn.setToolTip(tip)
        btn.setFocusPolicy(Qt.NoFocus)
        btn.setCheckable(True)
        btn.setMinimumHeight(30)
        btn.setSizePolicy(QtWidgets.QSizePolicy.Fixed, QtWidgets.QSizePolicy.Fixed)
        return btn

    def showEvent(self, event) -> None:
        super().showEvent(event)
        if not getattr(self, "_split_ready", False):
            self._split_ready = True
            QtCore.QTimer.singleShot(0, self._balance_workspace)

    def _balance_workspace(self) -> None:
        for splitter, key, default in (
            (self.review_splitter, "review_split_sizes", [750, 404]),
            (self.workspace_splitter, "workspace_split_sizes", [670, 270]),
            (self.inspector_splitter, "inspector_split_sizes", [180, 500]),
        ):
            sizes = self.settings.get(key)
            splitter.setSizes(sizes if isinstance(sizes, list) and len(sizes) == 2
                              and all(isinstance(n, int) and n > 0 for n in sizes) else default)
        self._update_timeline_meta_visibility()

    def _add_transport_controls(self, row: QtWidgets.QHBoxLayout) -> None:
        self.play_button = QtWidgets.QPushButton("▶ Play")
        self.play_button.setObjectName("TransportPrimary")
        self.play_button.setToolTip("Play / Pause (Space)")
        self.play_button.setFocusPolicy(Qt.NoFocus)
        self.play_button.setMinimumHeight(30)
        self.play_button.setMinimumWidth(92)
        self.play_button.setSizePolicy(QtWidgets.QSizePolicy.Fixed, QtWidgets.QSizePolicy.Fixed)
        self.play_button.clicked.connect(self.toggle_play)
        row.addWidget(self.play_button)
        row.addWidget(self._transport_button("|◀", "Jump to Start (Home)", lambda: self.set_cycle(0)))
        row.addWidget(self._transport_button("◀1s", "Previous Second (←)", lambda: self.step_second(-1)))
        row.addWidget(self._transport_button("1s▶", "Next Second (→)", lambda: self.step_second(1)))
        row.addWidget(self._transport_button("▶|", "Jump to End (End)", lambda: self.set_cycle(self._total_cycles())))
        row.addWidget(self._transport_button("◀F", "Previous Frame (Shift+←)", lambda: self.step_frame(-1)))
        row.addWidget(self._transport_button("F▶", "Next Frame (Shift+→)", lambda: self.step_frame(1)))
        sep = QtWidgets.QLabel("│")
        sep.setObjectName("StatusSeparator")
        row.addWidget(sep)
        speed_label = QtWidgets.QLabel("Rate")
        speed_label.setObjectName("TransportLabel")
        row.addWidget(speed_label)
        self.speed_combo = QtWidgets.QComboBox()
        for speed in (0.25, 0.5, 1.0, 2.0, 4.0):
            self.speed_combo.addItem(f"{speed:g}×", speed)
        self.speed_combo.setCurrentIndex(max(0, self.speed_combo.findData(self.speed)))
        self.speed_combo.currentIndexChanged.connect(
            lambda idx: self.set_speed(float(self.speed_combo.itemData(idx)))
        )
        self.speed_combo.setFixedWidth(84)
        self.speed_combo.setToolTip("Playback speed")
        self.speed_combo.setFocusPolicy(Qt.StrongFocus)
        row.addWidget(self.speed_combo)
        sep2 = QtWidgets.QLabel("│")
        sep2.setObjectName("StatusSeparator")
        row.addWidget(sep2)
        self.follow_act = self._transport_toggle("Follow", "Show the latest captured VGA frame during a live simulation")
        self.follow_act.setChecked(True)
        self.follow_act.toggled.connect(self._set_follow_live)
        row.addWidget(self.follow_act)
        self.act_live_scan = self._transport_toggle("Scanlines", "CRT scanlines and vignette")
        self.act_live_scan.setChecked(bool(self.settings.get("scanlines", True)))
        self.act_live_scan.toggled.connect(self._toggle_scanlines)
        row.addWidget(self.act_live_scan)
        row.addWidget(self._transport_button("Fullscreen", "VGA Monitor Fullscreen (F11)", self.toggle_fullscreen))

    def _build_overview_tab(self) -> QtWidgets.QWidget:
        page = QtWidgets.QWidget()
        layout = QtWidgets.QHBoxLayout(page)
        layout.setContentsMargins(8, 8, 8, 8)
        layout.setSpacing(8)
        left = QtWidgets.QVBoxLayout()
        left.setSpacing(4)
        left.addWidget(self._section_label("RUN SUMMARY"))
        self.overview_text = QtWidgets.QTextEdit()
        self.overview_text.setObjectName("MonoText")
        self.overview_text.setReadOnly(True)
        self.overview_text.setMinimumHeight(48)
        left.addWidget(self.overview_text, 1)
        left.addWidget(self._section_label("KEY MILESTONES (DOUBLE-CLICK TO JUMP)"))
        self.milestone_list = QtWidgets.QListWidget()
        self.milestone_list.setObjectName("MonoList")
        self.milestone_list.setMinimumHeight(46)
        self.milestone_list.setMaximumHeight(70)
        self.milestone_list.itemDoubleClicked.connect(self._jump_from_item)
        left.addWidget(self.milestone_list)
        right = QtWidgets.QVBoxLayout()
        right.setSpacing(4)
        right.addWidget(self._section_label("VGA COMPLETE FRAMES (DOUBLE-CLICK TO JUMP)"))
        self.frame_table = _make_table(["Frame", "End Cycle", "Changed", "Image"], mono=True)
        self.frame_table.setColumnWidth(0, 64)
        self.frame_table.setColumnWidth(1, 132)
        self.frame_table.setColumnWidth(2, 70)
        self.frame_table.setMinimumHeight(54)
        self.frame_table.doubleClicked.connect(self._jump_from_table(self.frame_table, 1))
        right.addWidget(self.frame_table, 1)
        right.addWidget(self._section_label("WARNINGS / TIMING CHECKS"))
        self.warning_list = QtWidgets.QListWidget()
        self.warning_list.setObjectName("MonoList")
        self.warning_list.setMinimumHeight(46)
        self.warning_list.setMaximumHeight(70)
        right.addWidget(self.warning_list)
        layout.addLayout(left, 1)
        layout.addLayout(right, 1)
        return page

    def _build_events_tab(self) -> QtWidgets.QWidget:
        page = QtWidgets.QWidget()
        layout = QtWidgets.QVBoxLayout(page)
        layout.setContentsMargins(8, 8, 8, 8)
        bar = QtWidgets.QHBoxLayout()
        self.event_search = QtWidgets.QLineEdit()
        self.event_search.setPlaceholderText("Filter by title or detail…")
        self.event_search.textChanged.connect(self._filter_events)
        self.event_kind = QtWidgets.QComboBox()
        self.event_kind.addItem("All Types", "")
        self.event_count = QtWidgets.QLabel("0 events")
        self.event_count.setObjectName("MonoLabel")
        bar.addWidget(self.event_search, 1)
        bar.addWidget(self.event_kind)
        bar.addWidget(self.event_count)
        layout.addLayout(bar)
        self.event_table = _make_table(["Cycle", "Second", "Kind", "Title", "Detail"], stretch_col=4, mono=True)
        self.event_table.setColumnWidth(0, 130)
        self.event_table.setColumnWidth(1, 64)
        self.event_table.setColumnWidth(2, 126)
        self.event_table.setColumnWidth(3, 240)
        self.event_table.doubleClicked.connect(self._jump_from_table(self.event_table, 0))
        layout.addWidget(self.event_table, 1)
        return page

    def _build_uart_tab(self) -> QtWidgets.QWidget:
        page = QtWidgets.QWidget()
        layout = QtWidgets.QVBoxLayout(page)
        layout.setContentsMargins(8, 8, 8, 8)
        bar = QtWidgets.QHBoxLayout()
        bar.addWidget(self._section_label("UART OUTPUT — REPLAYED UP TO THE CURRENT CYCLE"))
        bar.addStretch(1)
        copy = QtWidgets.QPushButton("Copy Text")
        copy.setObjectName("Flat")
        copy.clicked.connect(lambda: QtWidgets.QApplication.clipboard().setText(self.uart_view.toPlainText()))
        save = QtWidgets.QPushButton("Export TXT")
        save.setObjectName("Flat")
        save.clicked.connect(self._save_uart)
        bar.addWidget(copy)
        bar.addWidget(save)
        layout.addLayout(bar)
        split = QtWidgets.QSplitter(Qt.Horizontal)
        self.uart_view = QtWidgets.QPlainTextEdit()
        self.uart_view.setObjectName("MonoText")
        self.uart_view.setReadOnly(True)
        self.uart_view.setPlaceholderText("This testbench produced no UART output.")
        split.addWidget(self.uart_view)
        self.uart_lines = QtWidgets.QListWidget()
        self.uart_lines.setObjectName("MonoList")
        self.uart_lines.setFixedWidth(290)
        self.uart_lines.setToolTip("Double-click a line to jump to the cycle when it was emitted")
        self.uart_lines.itemDoubleClicked.connect(self._jump_from_item)
        split.addWidget(self.uart_lines)
        split.setStretchFactor(0, 3)
        split.setStretchFactor(1, 1)
        layout.addWidget(split, 1)
        return page

    def _build_state_tab(self) -> QtWidgets.QWidget:
        page = QtWidgets.QWidget()
        layout = QtWidgets.QHBoxLayout(page)
        layout.setContentsMargins(8, 8, 8, 8)
        left = QtWidgets.QVBoxLayout()
        left.setSpacing(4)
        left.addWidget(self._section_label("SNAPSHOT FIELDS AT THE CURRENT CYCLE"))
        self.state_full = _make_table(["Field", "Value"], stretch_col=1, mono=True)
        self.state_full.setColumnWidth(0, 168)
        left.addWidget(self.state_full, 1)
        right = QtWidgets.QVBoxLayout()
        right.setSpacing(4)
        right.addWidget(self._section_label("ALL SNAPSHOTS (DOUBLE-CLICK TO JUMP)"))
        self.state_list = QtWidgets.QListWidget()
        self.state_list.setObjectName("MonoList")
        self.state_list.itemDoubleClicked.connect(self._jump_from_item)
        right.addWidget(self.state_list, 1)
        layout.addLayout(left, 2)
        layout.addLayout(right, 1)
        return page

    def _build_log_tab(self) -> QtWidgets.QWidget:
        page = QtWidgets.QWidget()
        layout = QtWidgets.QVBoxLayout(page)
        layout.setContentsMargins(8, 8, 8, 8)
        bar = QtWidgets.QHBoxLayout()
        self.log_search = QtWidgets.QLineEdit()
        self.log_search.setPlaceholderText("Find in simulation log…")
        self.log_search.returnPressed.connect(self._log_find_next)
        prev = QtWidgets.QPushButton("Previous")
        prev.setObjectName("Flat")
        prev.clicked.connect(self._log_find_prev)
        nxt = QtWidgets.QPushButton("Next")
        nxt.setObjectName("Flat")
        nxt.clicked.connect(self._log_find_next)
        copy = QtWidgets.QPushButton("Copy")
        copy.setObjectName("Flat")
        copy.clicked.connect(lambda: QtWidgets.QApplication.clipboard().setText(self.log_view.toPlainText()))
        bar.addWidget(self.log_search, 1)
        bar.addWidget(prev)
        bar.addWidget(nxt)
        bar.addWidget(copy)
        layout.addLayout(bar)
        self.log_view = QtWidgets.QPlainTextEdit()
        self.log_view.setObjectName("MonoText")
        self.log_view.setReadOnly(True)
        self.log_view.setLineWrapMode(QtWidgets.QPlainTextEdit.NoWrap)
        self.log_highlighter = LogHighlighter(self.log_view.document())
        layout.addWidget(self.log_view, 1)
        return page

    def _build_outputs_tab(self) -> QtWidgets.QWidget:
        page = QtWidgets.QWidget()
        layout = QtWidgets.QHBoxLayout(page)
        layout.setContentsMargins(8, 8, 8, 8)
        layout.setSpacing(8)
        left = QtWidgets.QVBoxLayout()
        left.setSpacing(4)
        self.poster_label = QtWidgets.QLabel("No Poster")
        self.poster_label.setAlignment(Qt.AlignCenter)
        self.poster_label.setFixedSize(208, 156)
        self._poster_default_style()
        left.addWidget(self.poster_label)
        right = QtWidgets.QVBoxLayout()
        right.setSpacing(4)
        right.addWidget(self._section_label("OUTPUT FILES — OPEN WITH DESKTOP DEFAULT OR COPY PATH"))
        self.output_buttons = QtWidgets.QGridLayout()
        self.output_buttons.setSpacing(4)
        right.addLayout(self.output_buttons)
        right.addWidget(self._section_label("RUN DETAILS"))
        self.meta_table = _make_table(["Item", "Value"], stretch_col=1, mono=True)
        self.meta_table.setColumnWidth(0, 170)
        right.addWidget(self.meta_table, 1)
        layout.addLayout(left, 0)
        layout.addLayout(right, 1)
        return page

    def _poster_default_style(self) -> None:
        c = palette(current_theme())
        self.poster_label.setStyleSheet(
            f"background: {c['monitor']}; border: 1px solid {c['border_strong']}; color: {c['dim']};"
        )

    def _build_shortcuts(self) -> None:
        def guard(fn):
            def wrapped(*args, **kwargs):
                focus = QtWidgets.QApplication.focusWidget()
                if isinstance(
                    focus,
                    (
                        QtWidgets.QLineEdit,
                        QtWidgets.QPlainTextEdit,
                        QtWidgets.QTextEdit,
                        QtWidgets.QAbstractSpinBox,
                        QtWidgets.QComboBox,
                        QtWidgets.QAbstractButton,
                    ),
                ):
                    return
                fn(*args, **kwargs)
            return wrapped

        def add(key, fn, context=Qt.ApplicationShortcut):
            sc = QtWidgets.QShortcut(QtGui.QKeySequence(key), self)
            sc.setContext(context)
            sc.activated.connect(guard(fn))
            return sc

        add("Space", self.toggle_play)
        add("K", self.toggle_play)
        add("Left", lambda: self.step_second(-1))
        add("Right", lambda: self.step_second(1))
        add("Shift+Left", lambda: self.step_frame(-1))
        add("Shift+Right", lambda: self.step_frame(1))
        add("Ctrl+Left", lambda: self.step_second(-10))
        add("Ctrl+Right", lambda: self.step_second(10))
        add("J", lambda: self.step_second(-1))
        add("L", lambda: self.step_second(1))
        add("Home", lambda: self.set_cycle(0))
        add("End", lambda: self.set_cycle(self._total_cycles()))
        add("Up", lambda: self.set_speed(min(4.0, self.speed * 2)))
        add("Down", lambda: self.set_speed(max(0.25, self.speed / 2)))
        add("F11", self.toggle_fullscreen)
        add("F1", self.open_shortcuts)
        add("Ctrl+R", self.open_run_dialog)
        add("Ctrl+B", self.open_rebuild_dialog)
        add("Ctrl+,", self.open_preferences)
        add("Ctrl+F", self._focus_search)
        for idx in range(1, 7):
            add(f"Ctrl+{idx}", lambda i=idx - 1: self.tabs.setCurrentIndex(i))
        for digit in range(10):
            add(str(digit), lambda d=digit: self.set_cycle(d * self._cps()))

    def _build_statusbar(self) -> None:
        sb = self.statusBar()
        sb.setSizeGripEnabled(True)
        self.status_left = ElidedLabel("Ready")
        self.status_left.setObjectName("MonoLabel")
        sb.addWidget(self.status_left, 1)
        self.extract_label = QtWidgets.QLabel("")
        self.extract_label.setObjectName("StatusSegment")
        self.extract_label.setAlignment(Qt.AlignLeft | Qt.AlignVCenter)
        self.extract_label.setFixedWidth(136)
        self.extract_bar = QtWidgets.QProgressBar()
        self.extract_bar.setObjectName("ExtractProgress")
        self.extract_bar.setRange(0, 1000)
        self.extract_bar.setValue(0)
        self.extract_bar.setTextVisible(False)
        self.extract_bar.setFixedSize(160, 12)
        self.extract_bar.setToolTip("Decompressing recording into the system tmp cache")
        self.extract_label.setVisible(False)
        self.extract_bar.setVisible(False)
        sb.addWidget(self.extract_label)
        sb.addWidget(self.extract_bar)
        self.status_state = QtWidgets.QLabel("READY")
        self.status_rec = QtWidgets.QLabel("REC —")
        self.status_time = QtWidgets.QLabel("TIME 0.000 / 0.000 s")
        self.status_cycle = QtWidgets.QLabel("CYCLE 0 / 0")
        self.status_rate = QtWidgets.QLabel("RATE 1×")
        self.status_vga = QtWidgets.QLabel("VGA —")
        self.status_sim = QtWidgets.QLabel("SIM IDLE")
        widths = {
            self.status_rec: 140,
            self.status_time: 170,
            self.status_cycle: 160,
            self.status_rate: 66,
            self.status_vga: 160,
            self.status_sim: 86,
        }
        for label in (
            self.status_state,
            self.status_rec,
            self.status_time,
            self.status_cycle,
            self.status_rate,
            self.status_vga,
            self.status_sim,
        ):
            label.setObjectName("StatusSegment")
            if label in widths:
                label.setMinimumWidth(widths[label])
            sep = QtWidgets.QLabel("│")
            sep.setObjectName("StatusSeparator")
            sep.setAlignment(Qt.AlignCenter)
            sep.setFixedWidth(9)
            sb.addPermanentWidget(sep)
            sb.addPermanentWidget(label)

    # ------------------------------------------------------------------ theme
    def apply_theme(self) -> None:
        theme = self.settings.get("theme", "light")
        self._colors = palette(theme)
        app = QtWidgets.QApplication.instance()
        if app is not None:
            apply_qt_theme(app, self.settings)
        self.monitor.set_theme(theme)
        self.timeline.set_theme(theme)
        self.filmstrip.set_theme(theme)
        self.log_highlighter.set_theme(theme)
        self._poster_default_style()
        scanlines = bool(self.settings.get("scanlines", True))
        self.act_scanlines.setChecked(scanlines)
        self.act_live_scan.blockSignals(True)
        self.act_live_scan.setChecked(scanlines)
        self.act_live_scan.blockSignals(False)
        self.monitor.set_scanlines(scanlines)
        self.monitor.set_zoom(self.settings.get("monitor_zoom", "fit"))
        self.timeline.set_snap(bool(self.settings.get("snap_to_second", True)))
        zoom = self.settings.get("monitor_zoom", "fit")
        for key, act in self.zoom_actions.items():
            act.setChecked(key == zoom)
        if self.manifest:
            self._event_past_count = -1
            self._refresh_event_past(int(self.cycle))
            self._uart_lines_active = -1
            self._set_uart_lines_active(bisect.bisect_right(self._uart_line_cycles, int(self.cycle)))
        if hasattr(self.lib_list, "doItemsLayout"):
            self.lib_list.doItemsLayout()
        self._update_timeline_meta_visibility()
        self._refresh_library_visuals()
        self._refresh_bit_table_colors()

    def toggle_theme(self) -> None:
        self.settings.set("theme", "light" if self.settings.get("theme") == "dark" else "dark")
        self.settings.save()
        self.apply_theme()

    def _toggle_scanlines(self, checked: bool) -> None:
        checked = bool(checked)
        self.settings.set("scanlines", checked)
        self.settings.save()
        self.monitor.set_scanlines(checked)
        self.act_scanlines.setChecked(checked)
        self.act_live_scan.blockSignals(True)
        self.act_live_scan.setChecked(checked)
        self.act_live_scan.blockSignals(False)

    def set_zoom(self, mode: str) -> None:
        self.settings.set("monitor_zoom", mode)
        self.settings.save()
        self.monitor.set_zoom(mode)
        for key, act in self.zoom_actions.items():
            act.setChecked(key == mode)

    def _toggle_sidebar(self, checked: bool) -> None:
        self.library_panel.setVisible(bool(checked))

    def _update_timeline_meta_visibility(self) -> None:
        """Hide the timeline header readout when the transport bar needs the width."""
        meta = getattr(self, "timeline_meta", None)
        if meta is None:
            return
        header = meta.parentWidget()
        if header is None or header.layout() is None:
            return
        layout = header.layout()
        margins = layout.contentsMargins()
        needed = margins.left() + margins.right() + meta.sizeHint().width() + 12
        for i in range(layout.count()):
            item = layout.itemAt(i)
            widget = item.widget()
            if widget is None or widget is meta:
                continue
            needed += widget.sizeHint().width() + layout.spacing()
        meta.setVisible(header.width() >= needed)

    def resizeEvent(self, event) -> None:
        super().resizeEvent(event)
        if hasattr(self, "toast") and self.toast.geometry() != self.rect():
            self.toast.setGeometry(self.rect())
        self._update_timeline_meta_visibility()

    def _restore_geometry(self) -> None:
        geo = self.settings.get("geometry")
        restored = False
        if isinstance(geo, (list, tuple)) and len(geo) == 4:
            restored = self.restoreGeometry(QtCore.QByteArray(bytes(geo)))
        if restored:
            screen = QtWidgets.QApplication.primaryScreen()
            if screen is not None:
                avail = screen.availableGeometry()
                frame = self.frameGeometry()
                if (
                    not avail.intersects(frame)
                    or frame.width() > avail.width() + 8
                    or frame.height() > avail.height() + 8
                ):
                    self.resize(min(1660, avail.width() - 40), min(1020, avail.height() - 40))
                    self.move(avail.center() - self.rect().center())
        if self.settings.get("window_maximized"):
            self.showMaximized()

    def closeEvent(self, event) -> None:
        self.pause()
        self.job_timer.stop()
        self.anim_timer.stop()
        self._library_filter_timer.stop()
        self._event_filter_timer.stop()
        if self._background_tasks:
            self._closing_when_idle = True
            self.centralWidget().setEnabled(False)
            self.statusBar().showMessage("Finishing background tasks before closing")
            event.ignore()
            return
        self.settings.update(
            geometry=list(bytes(self.saveGeometry())),
            window_maximized=self.isMaximized(),
            speed=self.speed,
            recording=self.rec_id,
            cycle=int(self.cycle),
            review_split_sizes=self.review_splitter.sizes(),
            workspace_split_sizes=self.workspace_splitter.sizes(),
            inspector_split_sizes=self.inspector_splitter.sizes(),
        )
        self.settings.save()
        super().closeEvent(event)

    # ------------------------------------------------------------------ library
    def refresh_recordings(self, prefer: str | None = None, *, auto_select: bool = True) -> None:
        self._recordings_refresh_id += 1
        request_id = self._recordings_refresh_id
        self._run_background(
            core.backend.list_recordings,
            lambda rows: self._finish_recordings_refresh(request_id, prefer, rows, auto_select),
            lambda error: self._fail_recordings_refresh(request_id, error),
        )

    def _run_background(
        self,
        operation: Callable[[], Any],
        on_success: Callable[[Any], None],
        on_error: Callable[[str], None],
        pool: QtCore.QThreadPool | None = None,
    ) -> None:
        self._background_task_id += 1
        task_id = self._background_task_id
        task = _BackgroundTask(task_id, operation)
        self._background_tasks[task_id] = task
        self._background_callbacks[task_id] = (on_success, on_error)
        task.signals.succeeded.connect(self._receive_background_result, Qt.QueuedConnection)
        task.signals.failed.connect(self._receive_background_error, Qt.QueuedConnection)
        task.signals.finished.connect(self._receive_background_finished, Qt.QueuedConnection)
        (pool if pool is not None else self._background_pool).start(task)

    @QtCore.pyqtSlot(int, object)
    def _receive_background_result(self, task_id: int, result: Any) -> None:
        callbacks = self._background_callbacks.pop(task_id, None)
        if callbacks is not None:
            callbacks[0](result)

    @QtCore.pyqtSlot(int, str)
    def _receive_background_error(self, task_id: int, error: str) -> None:
        callbacks = self._background_callbacks.pop(task_id, None)
        if callbacks is not None:
            callbacks[1](error)

    @QtCore.pyqtSlot(int)
    def _receive_background_finished(self, task_id: int) -> None:
        self._background_tasks.pop(task_id, None)
        if self._closing_when_idle and not self._background_tasks:
            QtCore.QTimer.singleShot(0, self.close)

    def _finish_recordings_refresh(
        self, request_id: int, prefer: str | None, rows: list[dict[str, Any]], auto_select: bool = True
    ) -> None:
        if request_id != self._recordings_refresh_id:
            return
        self._all_recordings = rows
        self._filter_library(prefer=prefer, auto_select=auto_select)

    def _fail_recordings_refresh(self, request_id: int, error: str) -> None:
        if request_id == self._recordings_refresh_id:
            self.toast.show_message(f"Cannot refresh recording library: {error}", "error")

    def _recording_sort_key(self, row: dict[str, Any], sort_key: str | None = None):
        key = sort_key or self.settings.get("library_sort", "created")
        if key == "title":
            return (str(row.get("title") or row.get("id") or "").lower(), str(row.get("created_at", "")))
        if key == "duration":
            return float(row.get("duration_seconds", 0.0) or 0.0)
        if key == "cycles":
            return int(row.get("total_cycles", 0) or 0)
        if key == "frames":
            return int(row.get("frames_changed", 0) or 0)
        if key == "size":
            return int(row.get("size_bytes", 0) or 0)
        if key == "verdict":
            return (str(row.get("verdict", "")), str(row.get("created_at", "")))
        return str(row.get("created_at", ""))

    def _filtered_sorted_recordings(self) -> list[dict[str, Any]]:
        query = self.lib_search.text().strip().lower()
        favs = set(self.settings.get("favorites", []))
        rows = [
            dict(row, favorite=row["id"] in favs)
            for row in getattr(self, "_all_recordings", [])
            if not query or query in f"{row['id']} {row.get('title', '')} {row.get('tb', '')}".lower()
        ]
        rows.sort(key=self._recording_sort_key, reverse=bool(self.settings.get("library_sort_desc", True)))
        return rows

    def _filtered_job_snaps(
        self, snaps: list[dict[str, Any]] | None = None, query: str | None = None
    ) -> list[dict[str, Any]]:
        source = self._job_snaps if snaps is None else snaps
        query = self.lib_search.text().strip().lower() if query is None else query
        rows: list[dict[str, Any]] = []
        for snap in source:
            if snap.get("status") == "success":
                continue
            request = snap.get("request") or {}
            title = snap.get("title") or request.get("title") or snap.get("recording_id") or ""
            haystack = " ".join(
                [
                    str(title),
                    str(snap.get("recording_id", "")),
                    str(snap.get("requested_recording_id", "")),
                    str(request.get("tb", "")),
                ]
            ).lower()
            if query and query not in haystack:
                continue
            rows.append(snap)
        return rows

    @staticmethod
    def _job_key(snap: dict[str, Any]) -> str:
        return str(snap.get("queue_id") or snap.get("job_id") or "")

    def _job_item_data(self, snap: dict[str, Any]) -> dict[str, Any]:
        return {
            "_kind": "job",
            "queue_id": self._job_key(snap),
            "snapshot": snap,
            "progress": snap.get("progress") or {},
        }

    def _job_tooltip(self, snap: dict[str, Any]) -> str:
        request = snap.get("request") or {}
        progress = snap.get("progress") or {}
        lines = [
            f"Job {self._job_key(snap)} · {progress.get('label', snap.get('stage', ''))}  {progress.get('percent', 0)}%",
            f"Title: {snap.get('title') or request.get('title') or snap.get('recording_id', '')}",
            f"Testbench: {request.get('tb', '')}  top={request.get('top', '')}",
            f"Detail: {progress.get('detail', '')}",
        ]
        if snap.get("recording_id"):
            lines.append(f"Target recording: {snap.get('recording_id')}")
        if snap.get("error"):
            lines.append(f"Error: {snap['error']}")
        lines.append("Double-click to view full progress and log")
        return "\n".join(lines)

    @staticmethod
    def _recording_tooltip(row: dict[str, Any]) -> str:
        return (
            f"{row['title']} ({row['id']})\n{row['duration_seconds']:.3f}s · "
            f"{row['total_cycles']:,} cycles · {row['frames']} frames / {row['frames_changed']} unique screens\n"
            f"TB: {row['tb']}  ·  {core.format_bytes(int(row.get('size_bytes', 0)))}\n"
            "Double-click or right-click Open Recording (Enter) to open"
        )

    def _selection_partition(self):
        rec_rows: list[dict[str, Any]] = []
        job_snaps: list[dict[str, Any]] = []
        seen: set[str] = set()
        for item in self.lib_list.selectedItems():
            data = item.data(Qt.UserRole) or {}
            if data.get("_kind") == "job":
                snap = data.get("snapshot") or {}
                key = self._job_key(snap)
                if key and key not in seen:
                    seen.add(key)
                    job_snaps.append(snap)
            else:
                rec_id = str(data.get("id") or "")
                if rec_id and rec_id not in seen:
                    seen.add(rec_id)
                    rec_rows.append(data)
        return rec_rows, job_snaps

    def _selected_library_ids(self) -> set[str]:
        rec_rows, job_snaps = self._selection_partition()
        return {str(row["id"]) for row in rec_rows} | {self._job_key(snap) for snap in job_snaps}

    @staticmethod
    def _rec_item_id(item) -> str:
        data = item.data(Qt.UserRole) or {}
        return "" if data.get("_kind") == "job" else str(data.get("id") or "")

    @staticmethod
    def _job_item_key(item) -> str:
        data = item.data(Qt.UserRole) or {}
        if data.get("_kind") != "job":
            return ""
        snap = data.get("snapshot") or {}
        return str(data.get("queue_id") or snap.get("queue_id") or snap.get("job_id") or "")

    def _update_library_actions(self) -> None:
        if not hasattr(self, "rename_btn"):
            return
        rec_rows, job_snaps = self._selection_partition()
        removable = [snap for snap in job_snaps if snap.get("status") in ("queued", "failed")]
        running_only = bool(job_snaps) and not removable and not rec_rows
        self.rename_btn.setEnabled(len(rec_rows) == 1 and not job_snaps)
        self.delete_btn.setEnabled(bool(rec_rows) or bool(removable))
        if running_only:
            self.delete_btn.setToolTip("Running jobs cannot be cancelled; double-click to view progress and log")
        else:
            self.delete_btn.setToolTip("Delete selected recordings or cancel queued / dismiss failed jobs (Del)")

    def _filter_library(self, prefer: str | None = None, *, auto_select: bool = False) -> None:
        """Compute the library view model off the UI thread, then populate in batches."""
        self._library_filter_id += 1
        generation = self._library_filter_id
        query = self.lib_search.text().strip().lower()
        favs = set(self.settings.get("favorites", []))
        sort_key = str(self.settings.get("library_sort", "created"))
        sort_desc = bool(self.settings.get("library_sort_desc", True))
        source = list(getattr(self, "_all_recordings", []))
        snaps = list(self._job_snaps)
        selected_ids = self._selected_library_ids()
        current = self.lib_list.currentItem()
        current_id = prefer or (
            self._rec_item_id(current) or self._job_item_key(current)
            if current is not None else None
        ) or self.rec_id

        def compute():
            rows = [
                dict(row, favorite=row["id"] in favs)
                for row in source
                if not query or query in f"{row['id']} {row.get('title', '')} {row.get('tb', '')}".lower()
            ]
            rows.sort(key=lambda row: self._recording_sort_key(row, sort_key), reverse=sort_desc)
            jobs = self._filtered_job_snaps(snaps, query)
            return rows, jobs

        self._run_background(
            compute,
            lambda result: self._apply_library_entries(
                generation, result[0], result[1], prefer, auto_select, selected_ids, current_id
            ),
            lambda _error: None,
        )

    def _apply_library_entries(
        self,
        generation: int,
        rows: list[dict[str, Any]],
        jobs: list[dict[str, Any]],
        prefer: str | None,
        auto_select: bool,
        selected_ids: set[str],
        current_id: str | None,
    ) -> None:
        if generation != self._library_filter_id:
            return
        if prefer and self.lib_search.text().strip() and not any(row["id"] == prefer for row in rows):
            self.lib_search.blockSignals(True)
            self.lib_search.clear()
            self.lib_search.blockSignals(False)
            favs = set(self.settings.get("favorites", []))
            rows = [dict(row, favorite=row["id"] in favs) for row in getattr(self, "_all_recordings", [])]
            rows.sort(key=self._recording_sort_key, reverse=bool(self.settings.get("library_sort_desc", True)))
        entries = [("job", self._job_key(snap), snap) for snap in jobs]
        entries.extend(("recording", str(row["id"]), row) for row in rows)
        wanted = {(kind, key) for kind, key, _ in entries}
        self.lib_list.blockSignals(True)
        try:
            for index in range(self.lib_list.count() - 1, -1, -1):
                item = self.lib_list.item(index)
                key = ("job", self._job_item_key(item)) if self._job_item_key(item) else ("recording", self._rec_item_id(item))
                if key not in wanted:
                    self.lib_list.takeItem(index)
        finally:
            self.lib_list.blockSignals(False)
        old_jobs, old_recs = self._job_items, self._rec_items
        self._job_items, self._rec_items = {}, {}
        self._library_batch_id += 1
        self._library_batches = (
            generation, entries, old_jobs, old_recs, prefer, auto_select, selected_ids,
            current_id, len(rows), len(jobs),
        )
        self._apply_library_batch(self._library_batch_id, 0)

    def _apply_library_batch(self, token: int, start: int) -> None:
        batch = self._library_batches
        if batch is None or token != self._library_batch_id:
            return
        (generation, entries, old_jobs, old_recs, prefer, auto_select, selected_ids,
         current_id, row_count, job_count) = batch
        if generation != self._library_filter_id:
            return
        stop = min(start + 60, len(entries))
        for index in range(start, stop):
            kind, key, data = entries[index]
            item = (old_jobs if kind == "job" else old_recs).get(key)
            is_new = item is None
            if item is None:
                item = QtWidgets.QListWidgetItem()
            if kind == "job":
                payload = self._job_item_data(data)
                tooltip = self._job_tooltip(data)
                self._job_items[key] = item
            else:
                payload = dict(data, _kind="recording")
                tooltip = self._recording_tooltip(data)
                self._rec_items[key] = item
            if item.data(Qt.UserRole) != payload:
                item.setData(Qt.UserRole, payload)
            if item.toolTip() != tooltip:
                item.setToolTip(tooltip)
            if self.lib_list.item(index) is not item:
                old_index = -1 if is_new else self.lib_list.row(item)
                if old_index >= 0:
                    self.lib_list.takeItem(old_index)
                self.lib_list.insertItem(index, item)
        if stop < len(entries):
            QtCore.QTimer.singleShot(0, lambda: self._apply_library_batch(token, stop))
            return
        self._library_batches = None
        self.lib_list.blockSignals(True)
        try:
            current_item = self._rec_items.get(current_id) or self._job_items.get(current_id)
            if (current_item is None and auto_select and not self.manifest
                    and not self._pending_recording_id and row_count):
                first = entries[-1][2] if entries and entries[-1][0] == "recording" else None
                if first is not None:
                    current_item = self._rec_items.get(str(first["id"]))
            self.lib_list.clearSelection()
            if current_item is not None:
                self.lib_list.setCurrentItem(current_item)
                if prefer or not selected_ids:
                    current_item.setSelected(True)
                else:
                    for key in selected_ids:
                        item = self._rec_items.get(key) or self._job_items.get(key)
                        if item is not None:
                            item.setSelected(True)
            else:
                self.lib_list.setCurrentRow(-1)
        finally:
            self.lib_list.blockSignals(False)
        self.lib_count.setText(
            f"{row_count} / {len(self._all_recordings)}" + (f" +{job_count}" if job_count else "")
        )
        self._update_library_actions()
        if prefer and prefer in self._rec_items:
            self.load_recording(prefer)
        elif auto_select and current_item is not None and not self.manifest and not self._pending_recording_id:
            rec_id = self._rec_item_id(current_item)
            if rec_id:
                self.load_recording(rec_id)
        if prefer or not self.manifest:
            QtCore.QTimer.singleShot(0, self._scroll_library_to_current)

    def _on_sort_changed(self, _index: int = -1) -> None:
        key = str(self.sort_combo.currentData() or "created")
        if self.settings.get("library_sort") == key:
            return
        self.settings.set("library_sort", key)
        self.settings.save()
        self._filter_library()

    def _toggle_sort_dir(self) -> None:
        descending = not bool(self.settings.get("library_sort_desc", True))
        self.settings.set("library_sort_desc", descending)
        self.settings.save()
        self.sort_dir_btn.setText("↓" if descending else "↑")
        self.sort_dir_btn.setToolTip(
            "Descending (click for ascending)" if descending else "Ascending (click for descending)"
        )
        self._filter_library()

    def _refresh_library_visuals(self) -> None:
        self.lib_list.viewport().update()

    def _scroll_library_to_current(self) -> None:
        item = self.lib_list.currentItem()
        if item is not None:
            self.lib_list.scrollToItem(item, QtWidgets.QAbstractItemView.PositionAtCenter)

    def _on_recording_selected(self, current, _previous=None) -> None:
        # Single click only selects; opening requires double-click, Enter, or the menu.
        if current is None:
            return
        row = current.data(Qt.UserRole) or {}
        if row.get("_kind") == "job":
            return
        if self._inspected_job_key:
            self._inspected_job_key = ""
            self._render_recorded_log()

    def _open_library_item(self, item) -> None:
        if item is None:
            return
        data = item.data(Qt.UserRole) or {}
        if data.get("_kind") == "job":
            self._show_job_log(data.get("snapshot") or {})
            return
        rec_id = str(data.get("id") or "")
        if rec_id:
            self.load_recording(rec_id)

    def _open_current_library_item(self) -> None:
        self._open_library_item(self.lib_list.currentItem())

    def _on_library_double_click(self, item) -> None:
        self._open_library_item(item)

    @staticmethod
    def _bold_menu_action(menu: QtWidgets.QMenu, text: str) -> QtWidgets.QAction:
        action = menu.addAction(text)
        font = action.font()
        font.setBold(True)
        action.setFont(font)
        return action

    def _library_menu(self, pos) -> None:
        viewport = self.lib_list.viewport()
        item = self.lib_list.itemAt(pos)
        menu = QtWidgets.QMenu(self)
        if item is None:
            menu.addAction("Refresh List", lambda: self.refresh_recordings())
            menu.addAction("Select All", self.lib_list.selectAll)
            menu.exec_(viewport.mapToGlobal(pos))
            return
        if not item.isSelected():
            self.lib_list.blockSignals(True)
            self.lib_list.clearSelection()
            self.lib_list.setCurrentItem(item)
            item.setSelected(True)
            self.lib_list.blockSignals(False)
            self._update_library_actions()
            data = item.data(Qt.UserRole) or {}
            if data.get("_kind") != "job" and self._inspected_job_key:
                self._inspected_job_key = ""
                self._render_recorded_log()
        clicked_data = item.data(Qt.UserRole) or {}
        rec_rows, job_snaps = self._selection_partition()
        favs = set(self.settings.get("favorites", []))
        if clicked_data.get("_kind") == "job":
            snap = clicked_data.get("snapshot") or {}
            self._bold_menu_action(menu, "View Progress / Log").triggered.connect(
                lambda _checked=False, s=snap: self._show_job_log(s)
            )
            if len(job_snaps) > 1 or rec_rows:
                menu.addSeparator()
        else:
            clicked_rec_id = str(clicked_data.get("id") or "")
            if clicked_rec_id:
                self._bold_menu_action(menu, "Open Recording\tEnter").triggered.connect(
                    lambda _checked=False, rid=clicked_rec_id: self.load_recording(rid)
                )
                if rec_rows or job_snaps:
                    menu.addSeparator()
        if rec_rows:
            if len(rec_rows) == 1 and not job_snaps:
                rec = rec_rows[0]
                rec_id = str(rec["id"])
                menu.addAction("Rename…\tF2", self.rename_selected)
                menu.addAction("Remove from Favorites" if rec_id in favs else "Add to Favorites",
                               lambda rid=rec_id: self._toggle_favorite(rid))
                menu.addAction("Copy Recording ID", lambda rid=rec_id: QtWidgets.QApplication.clipboard().setText(rid))
                menu.addAction(
                    "Open Recording Directory",
                    lambda rid=rec_id: core.open_path(
                        self._record_dir(rid) or core.backend.RECORDINGS_DIR
                    ),
                )
                menu.addSeparator()
                menu.addAction("Delete Recording…\tDel", self.delete_selected)
            else:
                all_fav = all(str(row["id"]) in favs for row in rec_rows)
                menu.addAction(
                    "Remove Selected from Favorites" if all_fav else "Add Selected to Favorites",
                    lambda rows=rec_rows, add=not all_fav: self._set_favorites(rows, add),
                )
                menu.addSeparator()
                menu.addAction(f"Delete {len(rec_rows)} Selected Recordings…\tDel", self.delete_selected)
        if job_snaps:
            if rec_rows:
                menu.addSeparator()
            if len(job_snaps) == 1 and clicked_data.get("_kind") != "job":
                key = self._job_key(job_snaps[0])
                menu.addAction(
                    "View Progress / Log",
                    lambda k=key: self._show_job_log(next((s for s in self._job_snaps if self._job_key(s) == k), {})),
                )
            queued = [snap for snap in job_snaps if snap.get("status") == "queued"]
            failed = [snap for snap in job_snaps if snap.get("status") == "failed"]
            if queued:
                menu.addAction(f"Cancel Queued ({len(queued)})", lambda snaps=queued: self._remove_jobs(snaps))
            if failed:
                menu.addAction(f"Dismiss Failed ({len(failed)})", lambda snaps=failed: self._remove_jobs(snaps))
        if menu.actions():
            menu.exec_(viewport.mapToGlobal(pos))

    def _set_favorites(self, rows, add: bool) -> None:
        favs = list(self.settings.get("favorites", []))
        for row in rows:
            rec_id = str(row["id"])
            if add and rec_id not in favs:
                favs.append(rec_id)
            elif not add and rec_id in favs:
                favs.remove(rec_id)
        self.settings.set("favorites", favs)
        self.settings.save()
        self._filter_library()

    def _toggle_favorite(self, rec_id: str) -> None:
        favs = list(self.settings.get("favorites", []))
        favs.remove(rec_id) if rec_id in favs else favs.append(rec_id)
        self.settings.set("favorites", favs)
        self.settings.save()
        self._filter_library()

    def _remove_jobs(self, snaps) -> None:
        if not hasattr(self.runner, "cancel_or_dismiss"):
            return
        removed = 0
        for snap in snaps:
            key = self._job_key(snap)
            if key and self.runner.cancel_or_dismiss(key):
                removed += 1
        if removed:
            self._job_done.difference_update(self._job_key(snap) for snap in snaps)
            self._poll_job()

    def rename_selected(self) -> None:
        rec_rows, job_snaps = self._selection_partition()
        if len(rec_rows) != 1 or job_snaps:
            return
        old_id = str(rec_rows[0]["id"])
        old_title = str(rec_rows[0].get("title") or old_id)
        dlg = dialogs.RenameRecordingDialog(old_id, old_title, self.settings, self)
        if dlg.exec_() != QtWidgets.QDialog.Accepted:
            return
        title, new_id = dlg.values()
        if title == old_title and new_id == old_id:
            return
        def renamed(manifest) -> None:
            renamed_id = str(manifest["id"])
            if renamed_id != old_id:
                favs = [renamed_id if item == old_id else item for item in self.settings.get("favorites", [])]
                self.settings.set("favorites", favs)
            reload_current = self.rec_id == old_id
            if reload_current:
                self.pause()
                self.settings.set("cycle", int(self.cycle))
                self.settings.set("recording", renamed_id)
                self.rec_id = ""
                self.manifest = None
            self.settings.save()
            self.refresh_recordings(prefer=renamed_id if reload_current else None)
            self.toast.show_message(f"Recording updated: {renamed_id}", "success")

        self._run_background(
            lambda: core.rename_recording(old_id, title, new_id), renamed,
            lambda error: self.toast.show_message(f"Rename failed: {error}", "error", 6000),
        )

    def delete_selected(self) -> None:
        rec_rows, job_snaps = self._selection_partition()
        removable = [snap for snap in job_snaps if snap.get("status") in ("queued", "failed")]
        if not rec_rows and not removable:
            return
        names = [f"{row.get('title') or row['id']}  ({row['id']})" for row in rec_rows]
        names += [
            f"[Job {'Queued' if snap.get('status') == 'queued' else 'Failed'}] "
            f"{snap.get('title') or snap.get('recording_id')}  ({self._job_key(snap)})"
            for snap in removable
        ]
        total = len(rec_rows) + len(removable)
        only_jobs = not rec_rows
        box = QtWidgets.QMessageBox(self)
        box.setIcon(QtWidgets.QMessageBox.Warning)
        box.setWindowTitle("Dismiss Jobs" if only_jobs else "Confirm Deletion")
        box.setText(f"Remove {total} selected item(s)?")
        lines = []
        if rec_rows:
            lines.append(
                f"Permanently delete {len(rec_rows)} compressed recording archive(s) "
                "and their cached extracted files; this cannot be undone."
            )
        if removable:
            lines.append(f"Cancel or dismiss {len(removable)} queued or failed job record(s).")
        box.setInformativeText("\n".join(lines))
        preview = "\n".join(names[:12]) + (f"\n… and {len(names) - 12} more" if len(names) > 12 else "")
        box.setDetailedText(preview)
        delete_label = f"Dismiss ({total})" if only_jobs else f"Delete Permanently ({total})"
        delete_button = box.addButton(delete_label, QtWidgets.QMessageBox.DestructiveRole)
        cancel_button = box.addButton("Cancel", QtWidgets.QMessageBox.RejectRole)
        box.setDefaultButton(cancel_button)
        box.exec_()
        if box.clickedButton() is not delete_button:
            return
        removed_jobs = 0
        if removable and hasattr(self.runner, "cancel_or_dismiss"):
            for snap in removable:
                if self.runner.cancel_or_dismiss(self._job_key(snap)):
                    removed_jobs += 1
            if removed_jobs:
                self._job_done.difference_update(self._job_key(snap) for snap in removable)
        if rec_rows:
            ids = [str(row["id"]) for row in rec_rows]
            self._run_background(
                lambda: core.delete_recordings(ids),
                lambda result: self._finish_delete(*result, removed_jobs),
                lambda error: self.toast.show_message(f"Deletion failed: {error}", "error", 8000),
            )
        else:
            self._finish_delete([], {}, removed_jobs)

    def _finish_delete(self, deleted: list[str], errors: dict[str, str], removed_jobs: int) -> None:
        if deleted:
            deleted_set = set(deleted)
            favs = [item for item in self.settings.get("favorites", []) if item not in deleted_set]
            self.settings.set("favorites", favs)
            self.settings.save()
            if self.rec_id in deleted_set:
                self._clear_loaded_recording()
            self.refresh_recordings()
        elif removed_jobs:
            self._poll_job()
        if errors:
            detail = "; ".join(f"{rid}: {msg}" for rid, msg in list(errors.items())[:3])
            self.toast.show_message(f"Some deletions failed: {detail}", "error", 8000)
        if deleted or removed_jobs:
            parts = []
            if deleted:
                parts.append(f"Deleted {len(deleted)} recording(s)")
            if removed_jobs:
                parts.append(f"Dismissed {removed_jobs} job(s)")
            self.toast.show_message(", ".join(parts), "success")

    def _open_recording_dir(self) -> None:
        path = self._record_dir(self.rec_id) or core.backend.RECORDINGS_DIR
        if not core.open_path(path):
            self.toast.show_message(f"Cannot open directory: {path}", "error")

    def _clear_loaded_recording(self) -> None:
        """Reset playback state after the currently loaded recording is deleted."""
        self.pause()
        self._recording_load_id += 1
        self._pending_recording_id = ""
        self._ui_batch_id += 1
        self._ui_batches = []
        self._event_batch_id += 1
        self._event_filter_id += 1
        self._event_filter_timer.stop()
        self.manifest = None
        self.rec_id = ""
        self._loaded_record_dir = None
        self.cycle = 0.0
        self._frames = []
        self._frame_starts = []
        self._changed_starts = []
        self._last_frame = _NO_FRAME
        self._state_cycles = []
        self._last_state_idx = -2
        self._state_full_dirty = False
        self._state_fields = {}
        self._cycle_reader = None
        self._cycle_snapshot = None
        self._cycle_snapshot_cycle = -1
        self.memory_widget.clear_snapshot()
        self._uart_chunk_cycles = []
        self._uart_render_count = -1
        self._uart_text_cache = ""
        self._uart_line_cycles = []
        self._uart_lines_active = -1
        self._event_cycles = []
        self._event_past_count = -1
        self._live_frame_key = ""
        self._monitor_live = False
        self.cache.clear()
        self.monitor.set_live(False)
        self.monitor.set_frame(None)
        self.live_badge.setVisible(False)
        self.timeline.set_manifest(None)
        self.filmstrip.set_manifest(None)
        self.rec_title.setText("No Recording Selected")
        self.rec_subtitle.setText("")
        self.verdict_badge.setVisible(False)
        self.sec_big.setText("Second 0")
        for label in self.moment_lines.values():
            label.setText("—")
        self._fill_state_table({})
        self.state_full.setRowCount(0)
        self.overview_text.clear()
        self.milestone_list.clear()
        self.frame_table.setRowCount(0)
        self.warning_list.clear()
        self.event_kind.blockSignals(True)
        self.event_kind.clear()
        self.event_kind.addItem("All Types", "")
        self.event_kind.blockSignals(False)
        self.event_table.setRowCount(0)
        self.event_count.setText("0 / 0 events")
        self.uart_view.clear()
        self.uart_lines.clear()
        self.state_list.clear()
        self._log_render_id += 1
        self._recorded_log_text = ""
        self.log_view.clear()
        self.poster_label.setPixmap(QtGui.QPixmap())
        self.poster_label.setText("No Poster")
        while self.output_buttons.count():
            item = self.output_buttons.takeAt(0)
            if item.widget():
                item.widget().deleteLater()
        self.meta_table.setRowCount(0)
        self._set_label(self.status_rec, "REC —")
        self._set_label(self.status_vga, "VGA —")
        self._set_label(self.status_time, "TIME 0.000 / 0.000 s")
        self._set_label(self.status_cycle, "CYCLE 0 / 0")
        self._set_label(self.status_left, "Ready")
        self._hide_extract_progress()
        self._set_label(self.monitor_meta, "—")
        self._set_label(self.filmstrip_meta, "0 frames")
        self._set_label(self.timeline_meta, "T+0.000 s")
        self.settings.set("recording", "")
        self.settings.save()

    # ------------------------------------------------------------------ recording
    @QtCore.pyqtSlot(int, str, int, int, str)
    def _on_extraction_progress(
        self, request_id: int, rec_id: str, done: int, total: int, member: str
    ) -> None:
        if request_id != self._recording_load_id or rec_id != self._pending_recording_id:
            return
        total = max(0, int(total))
        done = max(0, int(done))
        value = min(1000, max(0, int(done * 1000 / total))) if total else 0
        percent = min(100, int(value / 10))
        if self.extract_bar.value() != value:
            self.extract_bar.setValue(value)
        self.extract_label.setText(f"Extracting {percent}%")
        bytes_text = (
            f"{core.format_bytes(done)} / {core.format_bytes(total)}"
            if total else "Preparing…"
        )
        self.extract_label.setToolTip(
            f"Extracting '{rec_id}' to the system tmp cache\n"
            f"Unpacked: {bytes_text}\n"
            + (f"Current file: {member}" if member else "Finalizing…")
        )
        self.extract_bar.setToolTip(self.extract_label.toolTip())
        self.extract_label.setVisible(True)
        self.extract_bar.setVisible(True)

    def _hide_extract_progress(self) -> None:
        if hasattr(self, "extract_label"):
            self.extract_label.setVisible(False)
            self.extract_bar.setVisible(False)

    def load_recording(self, rec_id: str) -> None:
        if self._pending_recording_id == rec_id or (self.rec_id == rec_id and self.manifest is not None):
            return
        self._recording_load_id += 1
        request_id = self._recording_load_id
        self._pending_recording_id = rec_id
        self._hide_extract_progress()

        def on_extract_progress(done: int, total: int, member: str) -> None:
            # Runs on the worker thread; queued signal keeps Qt widgets on the UI thread.
            self.extraction_progress.emit(request_id, rec_id, done, total, member)

        def read_recording() -> tuple[dict[str, Any], CycleReader | None, str | None, str, QtGui.QImage, Path]:
            # Decompression and extraction happen on a worker thread, once per recording.
            manifest = core.backend.load_manifest(rec_id)
            recording_dir = (
                core.backend.ensure_record_extracted(rec_id, progress=on_extract_progress)
                if core.backend.record_source(rec_id) is not None
                else (core.backend.cached_record_dir(rec_id) or core.backend.RECORDINGS_DIR / rec_id)
            )
            cycle_reader = None
            cycle_error = None
            if manifest.get("outputs", {}).get("cycle_recording") == "cycles.dat":
                try:
                    cycle_reader = CycleReader(recording_dir / "cycles.dat")
                except (OSError, RecordingError) as exc:
                    cycle_error = str(exc)
            outputs = manifest.get("outputs", {})
            log_path = recording_dir / "sim.log" if outputs.get("sim_log") else None
            log_text = (
                log_path.read_text(encoding="utf-8", errors="replace")
                if log_path and log_path.is_file()
                else ""
            )
            poster_path = recording_dir / outputs["poster"] if outputs.get("poster") else None
            poster_image = QtGui.QImage()
            if poster_path and poster_path.is_file():
                source_image = QtGui.QImage(str(poster_path))
                if not source_image.isNull():
                    poster_image = source_image.scaled(
                        198, 148, Qt.KeepAspectRatio, Qt.FastTransformation
                    )
            return manifest, cycle_reader, cycle_error, log_text, poster_image, recording_dir

        def on_loaded(
            data: tuple[dict[str, Any], CycleReader | None, str | None, str, QtGui.QImage, Path]
        ) -> None:
            if request_id != self._recording_load_id:
                return
            self._pending_recording_id = ""
            self._hide_extract_progress()
            self._apply_loaded_recording(rec_id, *data)

        def on_error(error: str) -> None:
            if request_id != self._recording_load_id:
                return
            self._pending_recording_id = ""
            self._hide_extract_progress()
            self.toast.show_message(f"Cannot load recording: {error}", "error")

        self._run_background(read_recording, on_loaded, on_error)

    def _apply_loaded_recording(
        self,
        rec_id: str,
        manifest: dict[str, Any],
        cycle_reader: CycleReader | None,
        cycle_error: str | None,
        log_text: str,
        poster_image: QtGui.QImage,
        recording_dir: Path | None = None,
    ) -> None:
        self.pause()
        self.manifest = manifest
        self.rec_id = rec_id
        self._loaded_record_dir = recording_dir
        self._cycle_reader = cycle_reader
        self._cycle_snapshot = None
        self._cycle_snapshot_cycle = -1
        self.memory_widget.clear_snapshot()
        if cycle_error:
            self.toast.show_message(f"Cannot read cycle recording: {cycle_error}", "error")
        self.cache.clear()
        frames = manifest.get("frames", [])
        self._frames = frames
        self._frame_starts = [int(frame["start_cycle"]) for frame in frames]
        self._changed_starts = sorted({int(f["start_cycle"]) for f in frames if f.get("changed")})
        self._last_frame = _NO_FRAME
        self._state_cycles = [int(s["cycle"]) for s in manifest.get("states", [])]
        self._last_state_idx = -2
        self._state_full_dirty = False
        chunks = manifest.get("uart", {}).get("chunks", [])
        self._uart_chunk_cycles = [int(chunk["cycle"]) for chunk in chunks]
        self._uart_render_count = -1
        self._uart_text_cache = ""
        self._uart_lines_active = -1
        self._event_past_count = -1
        self._live_frame_key = ""
        self.live_badge.setVisible(False)

        title = manifest.get("title") or rec_id
        self.rec_title.setToolTip(title)
        self.rec_title.setText(
            self.rec_title.fontMetrics().elidedText(title, Qt.ElideRight, 250)
        )
        tb = manifest.get("testbench", {})
        subtitle = f"{rec_id} · {tb.get('top') or tb.get('tb') or ''}"
        self.rec_subtitle.setToolTip(subtitle)
        self.rec_subtitle.setText(
            self.rec_subtitle.fontMetrics().elidedText(subtitle, Qt.ElideMiddle, 330)
        )
        verdict = manifest.get("run", {}).get("verdict", "UNKNOWN")
        self.verdict_badge.setText(verdict)
        self.verdict_badge.setObjectName("BadgePass" if verdict == "PASS" else "BadgeFail")
        self.verdict_badge.setVisible(True)
        self.verdict_badge.style().unpolish(self.verdict_badge)
        self.verdict_badge.style().polish(self.verdict_badge)

        width = manifest.get("hardware", {}).get("width", 640)
        height = manifest.get("hardware", {}).get("height", 480)
        self.monitor.set_live(False)
        self.monitor.set_source_size(int(width), int(height))
        self.timeline.set_manifest(manifest)
        self.filmstrip.set_manifest(manifest)
        self._populate_tabs(manifest, log_text, poster_image)
        saved_cycle = int(self.settings.get("cycle", 0)) if self.settings.get("recording") == rec_id else 0
        self.set_cycle(max(0, min(self._total_cycles(), saved_cycle)))
        self.settings.set("recording", rec_id)
        self.settings.save()
        fmt = str(manifest.get("hardware", {}).get("pixel_format", "rgb444")).upper()
        self._set_label(self.status_rec, f"REC {rec_id}")
        self._set_label(self.status_vga, f"VGA {width}×{height} {fmt}")
        self._set_label(
            self.filmstrip_meta,
            f"{manifest['stats']['frames_changed']} unique / {manifest['stats']['frames_completed']} complete frames",
        )
        self._set_label(
            self.status_left,
            f"{rec_id} · {manifest['timebase']['duration_seconds']:.3f}s · "
            f"{manifest['stats']['frames_changed']} screens",
        )

    def _populate_tabs(
        self, m: dict[str, Any], log_text: str = "", poster_image: QtGui.QImage | None = None
    ) -> None:
        tb = m.get("testbench", {})
        run = m.get("run", {})
        hw = m.get("hardware", {})
        timebase = m.get("timebase", {})
        stats = m.get("stats", {})
        outputs = m.get("outputs", {})

        # Overview.
        summary_lines = [
            f"Verdict: {run.get('verdict', 'UNKNOWN')}   {run.get('pass_line', '')}",
            f"Summary: {run.get('summary', '') or '—'}",
            f"Testbench: {tb.get('tb', '')}  (top: {tb.get('top', '')})",
            f"Total Cycles: {_fmt_cycles(timebase.get('total_cycles', 0))}   Timebase: "
            f"{_fmt_cycles(timebase.get('cycles_per_second', 0))} cycles/s   Duration: "
            f"{timebase.get('duration_seconds', 0):.3f} s",
            f"VGA: {hw.get('width', 0)}×{hw.get('height', 0)} {hw.get('pixel_format', '')} · "
            f"Frame period {_fmt_cycles(hw.get('frame_period_cycles', 0))} · "
            f"{hw.get('frame_rate_hz', 0)} Hz · Complete frames {stats.get('frames_completed', 0)} / "
            f"Unique screens {stats.get('frames_changed', 0)}",
            f"UART chars: {stats.get('uart_chars', 0)}   Events: {stats.get('event_count', 0)}   "
            f"State snapshots: {stats.get('state_snapshots', 0)}",
        ]
        if run.get("sim_wall_seconds"):
            summary_lines.append(f"Simulation wall time: {run['sim_wall_seconds']:.2f} s ({run.get('sim_speed_ms_per_s', 0):.2f} ms/s)")
        if m.get("description"):
            summary_lines.append(f"Description: {m['description']}")
        self.overview_text.setPlainText("\n".join(summary_lines))

        milestone_rows = [
            (
                f"T+{ev['cycle'] / max(1, timebase.get('cycles_per_second', 1)):.3f}s · "
                f"{ev.get('title', '')}  [{ev.get('kind', '')}]",
                ev.get("cycle", 0),
                ev.get("detail", ""),
            )
            for ev in m.get("events", [])
            if not (ev.get("source") == "vga" and ev.get("kind") == "vga_frame")
        ]
        self.milestone_list.clear()

        frames = m.get("frames", [])
        self.frame_table.setRowCount(0)

        self.warning_list.clear()
        warning_rows = list(m.get("warnings", []))

        # Events.
        kinds = sorted({str(e.get("kind", "note")) for e in m.get("events", [])})
        self.event_kind.blockSignals(True)
        self.event_kind.clear()
        self.event_kind.addItem("All Types", "")
        for kind in kinds:
            self.event_kind.addItem(kind, kind)
        self.event_kind.blockSignals(False)
        self.event_table.setRowCount(0)
        self._event_cycles = []
        self.event_count.setText(f"0 / {len(m.get('events', []))} events")
        self._filter_events()

        # UART lines.
        self.uart_lines.clear()
        cps = max(1, timebase.get("cycles_per_second", 1))
        line_cycles: list[int] = []
        uart_rows = []
        for line in m.get("uart", {}).get("lines", []):
            cycle = int(line.get("cycle", 0))
            line_cycles.append(cycle)
            uart_rows.append((f"T+{cycle / cps:.3f}s · {line.get('text', '')[:80]}", cycle))
        self._uart_line_cycles = sorted(line_cycles)
        self._uart_lines_active = -1

        # State list.
        self.state_list.clear()
        state_rows = []
        for state in m.get("states", []):
            fields = state.get("fields", {})
            reason = fields.get("reason") or ",".join(list(fields.keys())[:2]) or "sample"
            state_rows.append((
                f"cycle {_fmt_cycles(state['cycle'])} · T+{state['cycle'] / cps:.3f}s · {reason}",
                state["cycle"],
            ))

        # Log.
        self._inspected_job_key = ""
        self._recorded_log_text = log_text
        self._render_recorded_log()

        # Outputs & poster.
        if poster_image is not None and not poster_image.isNull():
            self.poster_label.setPixmap(QtGui.QPixmap.fromImage(poster_image))
            self.poster_label.setText("")
        else:
            self.poster_label.setPixmap(QtGui.QPixmap())
            self.poster_label.setText("No Poster")
        self._build_output_buttons(m)

        meta_rows = [
            ("Recording ID", m["id"]),
            ("Testbench", tb.get("tb", "")),
            ("Top Module", tb.get("top", "")),
            ("Cycles / Second", _fmt_cycles(timebase.get("cycles_per_second", 0))),
            ("MP4 FPS", m.get("playback", {}).get("video_fps", "")),
            ("Clock Frequency", f"{hw.get('clock_hz', 0):,} Hz"),
            ("Resolution / Format", f"{hw.get('width')}×{hw.get('height')} {hw.get('pixel_format', '')}"),
            ("Frame Period / Refresh", f"{_fmt_cycles(hw.get('frame_period_cycles', 0))} cyc / {hw.get('frame_rate_hz', 0)} Hz"),
            ("Expected VGA Timing", json_dumps(hw.get("vga_timing"))),
            ("Plusargs", json_dumps(tb.get("plusargs"))),
            ("Toolchain", self.env.get("verilator") or "Unknown"),
            ("Warnings", "\n".join(m.get("warnings", [])) or "None"),
        ]
        self.meta_table.setRowCount(0)
        self.meta_table.setRowCount(len(meta_rows))
        self._start_ui_batches([
            (milestone_rows, self._add_milestone_row),
            (frames, self._add_frame_row),
            (warning_rows, self._add_warning_row),
            (uart_rows, self._add_uart_row),
            (state_rows, self._add_state_row),
            (meta_rows, self._add_meta_row),
        ])

    def _start_ui_batches(
        self, batches: list[tuple[list[Any], Callable[[int, Any], None]]]
    ) -> None:
        self._ui_batch_id += 1
        self._ui_batches = [batch for batch in batches if batch[0]]
        if self._ui_batches:
            self._fill_ui_batch(self._ui_batch_id, 0, 0)

    def _render_recorded_log(self) -> None:
        self._log_render_id += 1
        generation = self._log_render_id
        text = self._recorded_log_text
        self.log_view.clear()

        def append(offset: int = 0) -> None:
            if generation != self._log_render_id or self._inspected_job_key:
                return
            end = min(len(text), offset + 32768)
            cursor = self.log_view.textCursor()
            cursor.movePosition(QtGui.QTextCursor.End)
            cursor.insertText(text[offset:end])
            if end < len(text):
                QtCore.QTimer.singleShot(0, lambda: append(end))

        if text:
            append()

    def _fill_ui_batch(self, generation: int, batch_index: int, item_index: int) -> None:
        if generation != self._ui_batch_id:
            return
        remaining = 100
        while batch_index < len(self._ui_batches) and remaining:
            rows, add_row = self._ui_batches[batch_index]
            stop = min(item_index + remaining, len(rows))
            for index in range(item_index, stop):
                add_row(index, rows[index])
            remaining -= stop - item_index
            item_index = stop
            if item_index == len(rows):
                batch_index += 1
                item_index = 0
        if batch_index < len(self._ui_batches):
            QtCore.QTimer.singleShot(
                0, lambda: self._fill_ui_batch(generation, batch_index, item_index)
            )
        else:
            self._ui_batches = []

    def _add_milestone_row(self, _index: int, row: tuple[str, int, str]) -> None:
        item = QtWidgets.QListWidgetItem(row[0])
        item.setData(Qt.UserRole, row[1])
        item.setToolTip(row[2])
        self.milestone_list.addItem(item)

    def _add_frame_row(self, row: int, frame: dict[str, Any]) -> None:
        if row >= self.frame_table.rowCount():
            self.frame_table.setRowCount(row + 1)
        self.frame_table.setItem(row, 0, QtWidgets.QTableWidgetItem(f"#{frame['no']}"))
        self.frame_table.setItem(row, 1, QtWidgets.QTableWidgetItem(_fmt_cycles(frame["end_cycle"])))
        self.frame_table.setItem(row, 2, QtWidgets.QTableWidgetItem("Changed" if frame["changed"] else "Repeat"))
        self.frame_table.setItem(row, 3, QtWidgets.QTableWidgetItem(frame["image"]))
        self.frame_table.item(row, 1).setData(Qt.UserRole, frame["start_cycle"])

    def _add_warning_row(self, _index: int, warning: str) -> None:
        self.warning_list.addItem(warning)

    def _add_uart_row(self, _index: int, row: tuple[str, int]) -> None:
        item = QtWidgets.QListWidgetItem(row[0])
        item.setData(Qt.UserRole, row[1])
        self.uart_lines.addItem(item)

    def _add_state_row(self, _index: int, row: tuple[str, int]) -> None:
        item = QtWidgets.QListWidgetItem(row[0])
        item.setData(Qt.UserRole, row[1])
        self.state_list.addItem(item)

    def _add_meta_row(self, row: int, item: tuple[str, Any]) -> None:
        self.meta_table.setItem(row, 0, QtWidgets.QTableWidgetItem(item[0]))
        self.meta_table.setItem(row, 1, QtWidgets.QTableWidgetItem(str(item[1])))

    def _record_dir(self, rec_id: str) -> Path | None:
        """Return the extracted tmp directory for a recording without decompressing."""
        if rec_id and rec_id == self.rec_id and self._loaded_record_dir is not None:
            return self._loaded_record_dir
        return core.backend.cached_record_dir(rec_id) if rec_id else None

    def _build_output_buttons(self, m: dict[str, Any]) -> None:
        while self.output_buttons.count():
            item = self.output_buttons.takeAt(0)
            if item.widget():
                item.widget().deleteLater()
        outputs = m.get("outputs", {})
        labels = {"mp4": "MP4 Video", "gif": "GIF Preview", "poster": "PNG Poster", "sim_log": "Simulation Log"}
        base = self._record_dir(m["id"])
        for idx, (key, label) in enumerate(labels.items()):
            rel = outputs.get(key)
            path = base / rel if rel else None
            exists = bool(path and path.is_file())
            open_btn = QtWidgets.QPushButton(f"Open {label}")
            open_btn.setEnabled(exists)
            open_btn.setToolTip(str(path) if exists else "This output was not generated")
            open_btn.clicked.connect(lambda _checked=False, p=path: self._open_output(p))
            copy_btn = QtWidgets.QPushButton("Path")
            copy_btn.setObjectName("Flat")
            copy_btn.setEnabled(exists)
            copy_btn.clicked.connect(
                lambda _checked=False, p=path: QtWidgets.QApplication.clipboard().setText(str(p))
            )
            row, col = divmod(idx, 2)
            self.output_buttons.addWidget(open_btn, row, col * 2)
            self.output_buttons.addWidget(copy_btn, row, col * 2 + 1)

    def _open_output(self, path) -> None:
        if not path:
            return
        use_win = self.settings.get("open_outputs_with_windows_apps", True)
        if not core.open_path(Path(path), windows_apps=bool(use_win)):
            self.toast.show_message(f"Cannot open file: {path}", "error")

    # ------------------------------------------------------------------ playback
    def _total_cycles(self) -> int:
        return int(self.manifest.get("timebase", {}).get("total_cycles", 0)) if self.manifest else 0

    def _cps(self) -> int:
        return max(1, int(self.manifest.get("timebase", {}).get("cycles_per_second", 1_000_000))) if self.manifest else 1_000_000

    def toggle_play(self) -> None:
        if self.playing:
            self.pause()
        else:
            self.play()

    def play(self) -> None:
        if not self.manifest:
            return
        if self.cycle >= self._total_cycles():
            self.cycle = 0.0
        self.playing = True
        self._last_tick = time.monotonic()
        self.play_timer.start()
        self._update_play_button()

    def pause(self) -> None:
        if self.playing:
            self.playing = False
            self.play_timer.stop()
            self._update_play_button()

    def _set_label(self, label: QtWidgets.QLabel, text: str) -> None:
        """Update a label only when its text changes (avoids needless relayouts)."""
        if label.text() != text:
            label.setText(text)

    def _update_play_button(self) -> None:
        text = "‖ Pause" if self.playing else "▶ Play"
        if hasattr(self, "play_button"):
            self.play_button.setText(text)
        self.act_play.setText(text)
        if hasattr(self, "status_state"):
            self.status_state.setText("RUN ▶" if self.playing else "READY")

    def _on_play_tick(self) -> None:
        now = time.monotonic()
        dt = max(0.0, min(0.1, now - self._last_tick))
        self._last_tick = now
        total = self._total_cycles()
        self.cycle = min(total, self.cycle + dt * self._cps() * self.speed)
        self._refresh_current()
        if self.cycle >= total:
            self.pause()

    def set_speed(self, speed: float) -> None:
        self.speed = max(0.25, min(4.0, float(speed)))
        idx = self.speed_combo.findData(self.speed)
        if idx >= 0:
            self.speed_combo.blockSignals(True)
            self.speed_combo.setCurrentIndex(idx)
            self.speed_combo.blockSignals(False)
        self.settings.set("speed", self.speed)
        self.settings.save()
        self._set_label(self.status_rate, f"RATE {self.speed:g}×")
        self._set_label(self.status_left, f"Playback speed {self.speed:g}×")

    def step_second(self, delta: int) -> None:
        self.set_cycle(round(self.cycle / self._cps()) * self._cps() + delta * self._cps())

    def step_frame(self, delta: int) -> None:
        self._jump_frame_delta(delta)

    def _jump_frame_delta(self, delta: int) -> None:
        starts = self._changed_starts
        if not starts:
            return
        idx = bisect.bisect_left(starts, self.cycle) + delta
        idx = max(0, min(len(starts) - 1, idx))
        self.set_cycle(starts[idx])

    def set_cycle(self, cycle: float) -> None:
        if not self.manifest:
            return
        self._state_read_epoch += 1
        self._state_read_target = None
        self.cycle = max(0.0, min(float(self._total_cycles()), float(cycle)))
        self._refresh_current()

    def _refresh_current(self) -> None:
        m = self.manifest
        if not m:
            return
        cps = self._cps()
        total = self._total_cycles()
        cycle = int(self.cycle)
        second = min(int(m["timebase"].get("max_second", 0)), cycle // cps)
        end_cycle = min(total, (second + 1) * cps - 1)
        hw = m["hardware"]
        width, height = int(hw.get("width", 640)), int(hw.get("height", 480))
        fmt = str(hw.get("pixel_format", "rgb444")).upper()

        # Binary-search the active frame; skip the image swap when the frame is unchanged.
        f_idx = bisect.bisect_right(self._frame_starts, cycle) - 1
        frame = self._frames[f_idx] if f_idx >= 0 else None
        if frame is not self._last_frame or (self._frame_target and self._frame_target[2] != self._state_read_epoch):
            self._last_frame = frame
            self._request_frame(m, frame)
        frame_no = frame["no"] if frame else 0
        time_sec = self.cycle / cps
        self._set_label(self.monitor_meta, f"{width}×{height} {fmt}  ·  FRAME {frame_no:04d}")
        self._set_label(self.timeline_meta, f"T+{time_sec:.3f} s  ·  {cycle:,} / {total:,} cyc")
        self._set_label(self.sec_big, f"Second {second}")
        self._set_label(
            self.moment_lines["range"],
            f"SEC RANGE  {_fmt_cycles(second * cps)} – {_fmt_cycles(end_cycle)}",
        )
        self.moment_lines["range"].setToolTip(
            f"Second {second} range: {_fmt_cycles(second * cps)} .. {_fmt_cycles(end_cycle)}"
        )
        self.timeline.set_cycle(self.cycle)
        self.filmstrip.set_active_cycle(cycle)
        if not self._live_state_job:
            self._refresh_state(cycle)
        self._refresh_uart(cycle, cps)
        self._refresh_event_past(cycle)
        self._set_label(
            self.status_time,
            f"TIME {time_sec:.3f} / {m['timebase']['duration_seconds']:.3f} s",
        )
        self._set_label(self.status_cycle, f"CYCLE {cycle:,} / {total:,}")

    def _load_thumbnails(self, manifest, frames, done) -> None:
        size = QtCore.QSize(self.filmstrip.THUMB_W, self.filmstrip.THUMB_H)

        def read():
            root = core.backend.ensure_record_extracted(manifest["id"])
            images = []
            for frame in frames:
                image = QtGui.QImage(str(root / frame["image"]))
                images.append(image.scaled(size, Qt.KeepAspectRatio, Qt.SmoothTransformation))
            return images

        self._run_background(read, done, lambda _error: done([]))

    def _request_frame(self, manifest, frame) -> None:
        self._frame_target = (manifest, frame, self._state_read_epoch)
        if frame is None:
            self.monitor.set_frame(None)
            return
        image = self.cache.cached_image(manifest["id"], frame["image"])
        if image is not None:
            self.monitor.set_frame(image)
            return
        self._start_frame_read()

    def _start_frame_read(self) -> None:
        target = self._frame_target
        if self._frame_read_pending or not target:
            return
        manifest, frame, epoch = target
        if frame is None or manifest is not self.manifest:
            return
        rel = frame["image"]
        image = self.cache.cached_image(manifest["id"], rel)
        if image is not None:
            self.monitor.set_frame(image)
            return
        root = self._record_dir(manifest["id"])
        self._frame_read_pending = True

        def read():
            current = self._frame_target
            if current is None or current[2] != epoch:
                return None
            target_root = root if root is not None else core.backend.ensure_record_extracted(manifest["id"])
            image = QtGui.QImage(str(target_root / rel))
            return image.copy() if not image.isNull() else QtGui.QImage()

        def finish(image) -> None:
            self._frame_read_pending = False
            current = self._frame_target
            if self.manifest is manifest and current and current[2] == epoch and image is not None:
                self.cache.store_image(manifest["id"], rel, image)
                if current[1] is frame or self.playing:
                    self.monitor.set_frame(image if not image.isNull() else None)
            if current is not target:
                self._start_frame_read()

        self._run_background(read, finish, lambda _error: finish(None), pool=self._playback_pool)

    def _start_state_read(self) -> None:
        target = self._state_read_target
        if self._state_read_pending or not target:
            return
        reader, cycle, memory, epoch = target
        self._state_read_pending = True

        def read():
            # Skip obsolete reads before decompressing any recording blocks.
            current = self._state_read_target
            if current is None or current[3] != epoch:
                return None
            # Copy memory for the UI because the reader may advance after this call.
            return reader.snapshot(cycle) if memory else (reader.fields_at(cycle), {})

        def finish(snapshot=None, error=None) -> None:
            self._state_read_pending = False
            current = self._state_read_target
            valid = (reader is self._cycle_reader and current and current[0] is reader
                     and current[2] == memory and current[3] == epoch)
            if valid and (current[1] == cycle or self.playing):
                self._cycle_snapshot_cycle = cycle
                self._state_read_memory = memory
                self._cycle_snapshot = snapshot
                self._state_fields = snapshot[0] if snapshot else {}
                self._fill_state_table(self._state_fields)
                if memory:
                    if snapshot:
                        self.memory_widget.set_snapshot(cycle, *snapshot)
                    else:
                        self.memory_widget.clear_snapshot()
                        self.memory_widget.status.setText(f"Data unavailable for cycle {cycle}: {error}")
            if current != target:
                self._start_state_read()

        self._run_background(read, finish, lambda error: finish(error=error), pool=self._playback_pool)

    def _refresh_state(self, cycle: int) -> None:
        if self._cycle_reader is not None:
            memory = self.tabs.currentWidget() is self.memory_widget
            if cycle == self._cycle_snapshot_cycle and (not memory or self._state_read_memory):
                self._state_read_target = None
                return
            self._state_read_target = (self._cycle_reader, cycle, memory, self._state_read_epoch)
            self._start_state_read()
            return
        if not self._state_cycles:
            if self._last_state_idx != -1:
                self._last_state_idx = -1
                self._state_fields = {}
                self._fill_state_table({})
            return
        idx = bisect.bisect_right(self._state_cycles, cycle) - 1
        key = idx if idx >= 0 else -1
        if key == self._last_state_idx:
            return
        self._last_state_idx = key
        fields = dict(self.manifest["states"][idx].get("fields", {})) if idx >= 0 else {}
        if idx >= 0:
            fields["capture.sample_cycle"] = str(self._state_cycles[idx])
            fields["capture.precision"] = "Periodic sample, not cycle-accurate recording"
        self._state_fields = fields
        self._fill_state_table(fields)

    def _fill_table(self, table: QtWidgets.QTableWidget, fields: dict[str, Any]) -> None:
        table.setRowCount(0)
        table.setRowCount(len(fields))
        for row, (key, value) in enumerate(fields.items()):
            text = str(value)
            if len(text) > 240:
                text = text[:237] + "..."
            table.setItem(row, 0, QtWidgets.QTableWidgetItem(str(key)))
            table.setItem(row, 1, QtWidgets.QTableWidgetItem(text))

    def _fill_state_table(self, fields: dict[str, Any]) -> None:
        self._fill_register_cards(fields)
        self._fill_snapshot_tree(fields)
        # The full snapshot table only renders when its tab is visible.
        if self.tabs.currentIndex() == 3:
            self._fill_table(self.state_full, fields)
            self._state_full_dirty = False
        else:
            self._state_full_dirty = True

    def _make_register_card(self, key: str, value: Any, group: str) -> QtWidgets.QFrame:
        card = QtWidgets.QFrame()
        card.setObjectName("CPURegisterCard")
        card_layout = QtWidgets.QHBoxLayout(card)
        card_layout.setContentsMargins(5, 2, 5, 2)
        card_layout.setSpacing(6)
        name = QtWidgets.QLabel(key[4:].upper())
        name.setObjectName("CPURegisterName")
        label = QtWidgets.QLabel()
        label.setObjectName("CPURegisterValue")
        label.setAlignment(Qt.AlignRight | Qt.AlignVCenter)
        text = self._format_register_value(value)
        label.setText(text)
        label.setFixedWidth(label.fontMetrics().horizontalAdvance(text) + 2)
        label.setToolTip(f"{key}: {text}")
        card.setToolTip(key)
        card_layout.addWidget(name)
        card_layout.addWidget(label)
        card.adjustSize()
        card.setFixedWidth(card.sizeHint().width())
        self._register_value_labels[key] = label
        self._register_key_groups[key] = group
        return card

    def _make_bit_field_card(self, key: str, value: Any) -> QtWidgets.QFrame:
        """Build a dedicated full-width row with a two-row bit-meaning / bit-value table."""
        layout = BIT_LAYOUTS[key]
        columns = bit_columns(layout)
        card = QtWidgets.QFrame()
        card.setObjectName("BitFieldCard")
        card_layout = QtWidgets.QVBoxLayout(card)
        card_layout.setContentsMargins(5, 3, 5, 3)
        card_layout.setSpacing(2)
        header = QtWidgets.QHBoxLayout()
        header.setSpacing(6)
        title = QtWidgets.QLabel(layout.title)
        title.setObjectName("CPURegisterName")
        title.setToolTip(f"{layout.title} — architectural bit-field layout")
        raw = QtWidgets.QLabel()
        raw.setObjectName("CPURegisterValue")
        raw.setAlignment(Qt.AlignRight | Qt.AlignVCenter)
        raw_text = self._format_register_value(value)
        raw.setText(raw_text)
        raw.setToolTip(f"{key}: {raw_text}")
        header.addWidget(title)
        header.addStretch(1)
        header.addWidget(raw)
        card_layout.addLayout(header)
        card.setToolTip(f"{key} — hover a bit name for its architectural definition")

        table = QtWidgets.QTableWidget(2, len(columns))
        table.setObjectName("BitFieldTable")
        table.verticalHeader().setVisible(False)
        table.horizontalHeader().setVisible(False)
        table.setEditTriggers(QtWidgets.QAbstractItemView.NoEditTriggers)
        table.setSelectionMode(QtWidgets.QAbstractItemView.NoSelection)
        table.setFocusPolicy(Qt.NoFocus)
        table.setAlternatingRowColors(False)
        table.setWordWrap(False)
        table.setVerticalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        table.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        column_width = 32
        table.setRowHeight(0, 20)
        table.setRowHeight(1, 20)
        for col in range(len(columns)):
            table.setColumnWidth(col, column_width)
        table.setFixedHeight(56)
        table.setFixedWidth(len(columns) * column_width + 2)

        bg_header = QtGui.QBrush(QtGui.QColor(self._colors["bg2"]))
        fg_header = QtGui.QBrush(QtGui.QColor(self._colors["text"]))
        header_cells: list[QtWidgets.QTableWidgetItem] = []
        for col, (name, tooltip) in enumerate(columns):
            header_cell = QtWidgets.QTableWidgetItem(name)
            header_cell.setTextAlignment(Qt.AlignCenter)
            header_cell.setToolTip(tooltip)
            header_cell.setBackground(bg_header)
            header_cell.setForeground(fg_header)
            table.setItem(0, col, header_cell)
            header_cells.append(header_cell)
        self._bit_table_header_cells[key] = header_cells
        self._bit_table_cells[key] = {}
        self._bit_table_values[key] = {}
        for bit in range(layout.width):
            col = layout.width - 1 - bit
            cell = QtWidgets.QTableWidgetItem("0")
            cell.setTextAlignment(Qt.AlignCenter)
            cell.setToolTip(columns[col][1])
            table.setItem(1, col, cell)
            self._bit_table_cells[key][bit] = cell
        scroller = QtWidgets.QScrollArea()
        scroller.setObjectName("BitFieldScroller")
        scroller.setWidgetResizable(False)
        scroller.setFrameShape(QtWidgets.QFrame.NoFrame)
        scroller.setHorizontalScrollBarPolicy(Qt.ScrollBarAsNeeded)
        scroller.setVerticalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        scroller.setFixedHeight(54)
        scroller.setWidget(table)
        card_layout.addWidget(scroller)
        self._register_value_labels[key] = raw
        self._register_key_groups[key] = self._register_group(key)[0]
        self._update_bit_table(key, register_value(value))
        return card

    def _update_bit_table(self, key: str, value: int) -> None:
        layout = BIT_LAYOUTS[key]
        cells = self._bit_table_cells.get(key)
        if not cells:
            return
        previous = self._bit_table_values.get(key)
        if previous is None:
            previous = {}
            self._bit_table_values[key] = previous
        zero = QtGui.QColor(self._colors.get("bit_zero", self._colors["err"]))
        one = QtGui.QColor(self._colors.get("bit_one", self._colors["ok"]))
        for bit in range(layout.width):
            bit_value = (value >> bit) & 1
            if previous.get(bit) == bit_value:
                continue
            cell = cells[bit]
            cell.setText(str(bit_value))
            cell.setForeground(QtGui.QBrush(one if bit_value else zero))
            previous[bit] = bit_value

    def _refresh_bit_table_colors(self) -> None:
        bg_header = QtGui.QBrush(QtGui.QColor(self._colors["bg2"]))
        fg_header = QtGui.QBrush(QtGui.QColor(self._colors["text"]))
        for key, cells in self._bit_table_header_cells.items():
            for cell in cells:
                cell.setBackground(bg_header)
                cell.setForeground(fg_header)
        for key in list(self._bit_table_values):
            self._bit_table_values.pop(key, None)
            try:
                self._update_bit_table(key, register_value(self._state_fields.get(key)))
            except ValueError:
                pass

    def _fill_register_cards(self, fields: dict[str, Any]) -> None:
        registers = {key: value for key, value in fields.items() if key.startswith("cpu.")}
        keys = tuple(sorted(registers, key=self._register_sort_key))
        if keys != self._register_card_keys:
            while self.register_groups_layout.count():
                item = self.register_groups_layout.takeAt(0)
                widget = item.widget()
                if widget is not None:
                    widget.setParent(None)
                    widget.deleteLater()
            self._register_value_labels.clear()
            self._register_group_flows.clear()
            self._register_key_groups.clear()
            self._bit_table_cells.clear()
            self._bit_table_header_cells.clear()
            self._bit_table_values.clear()
            self._register_card_keys = keys
            if not keys:
                empty = QtWidgets.QLabel("No CPU state sample available")
                empty.setObjectName("Hint")
                self.register_groups_layout.addWidget(empty)
            else:
                grouped: dict[str, list[str]] = {}
                for key in keys:
                    group, _ = self._register_group(key)
                    grouped.setdefault(group, []).append(key)
                for group, group_keys in grouped.items():
                    group_widget = QtWidgets.QWidget()
                    group_layout = QtWidgets.QVBoxLayout(group_widget)
                    group_layout.setContentsMargins(0, 0, 0, 0)
                    group_layout.setSpacing(2)
                    _, group_title = self._register_group(group_keys[0])
                    group_layout.addWidget(self._section_label(group_title))
                    if group == "segment":
                        # One row per segment register: Descriptor and Selector stay together.
                        rows = QtWidgets.QVBoxLayout()
                        rows.setContentsMargins(0, 0, 0, 0)
                        rows.setSpacing(4)
                        group_layout.addLayout(rows)
                        self._register_group_flows[group] = rows
                        segment_order = ("cs", "ds", "es", "fs", "gs", "ss")
                        by_segment: dict[str, list[str]] = {}
                        for key in group_keys:
                            by_segment.setdefault(key[4:].split(".")[0], []).append(key)
                        ordered_segments = sorted(
                            by_segment,
                            key=lambda seg: (segment_order.index(seg) if seg in segment_order else 99, seg),
                        )
                        for seg in ordered_segments:
                            row_widget = QtWidgets.QWidget()
                            row_layout = QtWidgets.QHBoxLayout(row_widget)
                            row_layout.setContentsMargins(0, 0, 0, 0)
                            row_layout.setSpacing(4)
                            seg_keys = sorted(
                                by_segment[seg],
                                key=lambda key: 0 if key.endswith(".descriptor") else 1,
                            )
                            for key in seg_keys:
                                row_layout.addWidget(self._make_register_card(key, registers[key], group))
                            row_layout.addStretch(1)
                            rows.addWidget(row_widget)
                    else:
                        flow = _FlowLayout(horizontal_spacing=4, vertical_spacing=4)
                        group_layout.addLayout(flow)
                        self._register_group_flows[group] = flow
                        for key in group_keys:
                            if key in BIT_LAYOUTS:
                                continue
                            flow.addWidget(self._make_register_card(key, registers[key], group))
                    self.register_groups_layout.addWidget(group_widget)
                    # Bit-field registers are placed on their own full-width row.
                    for key in group_keys:
                        if key in BIT_LAYOUTS:
                            self.register_groups_layout.addWidget(
                                self._make_bit_field_card(key, registers[key])
                            )
            self.register_groups_layout.addStretch(1)
        for key, value in registers.items():
            label = self._register_value_labels.get(key)
            if label is not None:
                text = self._format_register_value(value)
                if label.text() != text:
                    label.setText(text)
                    label.setFixedWidth(label.fontMetrics().horizontalAdvance(text) + 2)
                    label.setToolTip(f"{key}: {text}")
                    card = label.parentWidget()
                    if card is not None and card.objectName() == "CPURegisterCard":
                        old_width = card.width()
                        card.adjustSize()
                        card.setFixedWidth(card.sizeHint().width())
                        if card.width() != old_width:
                            flow = self._register_group_flows.get(self._register_key_groups[key])
                            if flow is not None and hasattr(flow, "invalidate"):
                                flow.invalidate()
                            self.register_grid_host.updateGeometry()
            if key in BIT_LAYOUTS:
                try:
                    self._update_bit_table(key, register_value(value))
                except ValueError:
                    pass

    @staticmethod
    def _register_group(key: str) -> tuple[str, str]:
        name = key[4:].lower()
        if name in ("eax", "ebx", "ecx", "edx", "esi", "edi", "ebp", "esp", "eip", "eflags"):
            return "general", "GENERAL REGISTERS"
        if name.startswith(("cs.", "ds.", "es.", "fs.", "gs.", "ss.")):
            return "segment", "SEGMENT REGISTERS"
        if name.startswith("cr"):
            return "control", "CONTROL & SYSTEM REGISTERS"
        if name.startswith("dr"):
            return "debug", "DEBUG REGISTERS"
        if name.startswith("tr"):
            return "test", "TEST REGISTERS"
        if name.startswith(("gdtr.", "idtr.")) or name == "a20":
            return "control", "CONTROL & SYSTEM REGISTERS"
        if name.startswith("st") or name in ("fcw", "fsw"):
            return "fpu", "X87 FPU REGISTERS"
        return "other", "OTHER CPU STATE"

    @staticmethod
    def _register_sort_key(key: str) -> tuple[int, str]:
        name = key[4:].lower()
        group_order = {
            "general": 0,
            "segment": 1,
            "control": 2,
            "debug": 3,
            "test": 4,
            "fpu": 5,
            "other": 6,
        }
        group, _ = MainWindow._register_group(key)
        if group == "general":
            core_registers = (
                "eax", "ebx", "ecx", "edx", "esi", "edi", "ebp", "esp", "eip", "eflags",
            )
            return group_order[group], f"{core_registers.index(name):02d}" if name in core_registers else f"99_{name}"
        return group_order[group], name

    @staticmethod
    def _format_register_value(value: Any) -> str:
        text = str(value).strip().removeprefix("0x").removeprefix("0X").upper()
        groups = [text[max(0, index - 2):index] for index in range(len(text), 0, -2)]
        return " ".join(reversed(groups))

    def _fill_snapshot_tree(self, fields: dict[str, Any]) -> None:
        other_fields = {key: value for key, value in fields.items() if not key.startswith("cpu.")}
        keys = tuple(sorted(other_fields))
        if keys != self._snapshot_tree_keys:
            self.state_tree.clear()
            self._snapshot_tree_values.clear()
            self._snapshot_tree_keys = keys
            if not keys:
                self.state_tree.addTopLevelItem(QtWidgets.QTreeWidgetItem(["No other state fields", ""]))
                return
            nodes: dict[tuple[str, ...], QtWidgets.QTreeWidgetItem] = {}
            for key in keys:
                parts = tuple(key.split("."))
                for depth, part in enumerate(parts):
                    path = parts[: depth + 1]
                    item = nodes.get(path)
                    if item is None:
                        item = QtWidgets.QTreeWidgetItem([part, ""])
                        parent = nodes.get(path[:-1])
                        if parent is None:
                            self.state_tree.addTopLevelItem(item)
                        else:
                            parent.addChild(item)
                        nodes[path] = item
                self._snapshot_tree_values[key] = nodes[parts]
            self.state_tree.expandToDepth(0)
        for key, value in other_fields.items():
            item = self._snapshot_tree_values.get(key)
            if item is not None:
                text = str(value)
                item.setText(1, text if len(text) <= 240 else text[:237] + "...")

    def _on_tab_changed(self, index: int) -> None:
        if index == 3 and self._state_full_dirty:
            self._fill_table(self.state_full, self._state_fields)
            self._state_full_dirty = False
        if self._cycle_reader is not None and not self._live_state_job:
            self._refresh_state(int(self.cycle))

    def _refresh_uart(self, cycle: int, cps: int) -> None:
        m = self.manifest
        chunks = m.get("uart", {}).get("chunks", []) if m else []
        if not chunks:
            if self._uart_render_count != 0:
                self._uart_render_count = 0
                self._uart_text_cache = ""
                if self.uart_view.toPlainText():
                    self.uart_view.clear()
            self._set_uart_lines_active(0)
            return
        count = bisect.bisect_right(self._uart_chunk_cycles, cycle)
        if count != self._uart_render_count:
            if count > self._uart_render_count >= 0:
                extra = "".join(chunk["text"] for chunk in chunks[self._uart_render_count:count])
                text = self._uart_text_cache + extra
            else:
                text = "".join(chunk["text"] for chunk in chunks[:count])
            self._uart_render_count = count
            self._uart_text_cache = text
            self.uart_view.setPlainText(text)
            bar = self.uart_view.verticalScrollBar()
            bar.setValue(bar.maximum())
        self._set_uart_lines_active(bisect.bisect_right(self._uart_line_cycles, cycle))

    def _set_uart_lines_active(self, active: int) -> None:
        total = self.uart_lines.count()
        active = max(0, min(total, active))
        old = self._uart_lines_active
        if active == old:
            return
        if old < 0:
            rows = range(total)
        elif active > old:
            rows = range(old, active)
        else:
            rows = range(active, min(old, total))
        bg_active = QtGui.QColor(self._colors["bg1"])
        bg_inactive = QtGui.QColor(self._colors["bg0"])
        fg_active = QtGui.QColor(self._colors["text"])
        fg_inactive = QtGui.QColor(self._colors["dim"])
        for i in rows:
            item = self.uart_lines.item(i)
            if item is None:
                continue
            on = i < active
            item.setBackground(bg_active if on else bg_inactive)
            item.setForeground(fg_active if on else fg_inactive)
        self._uart_lines_active = active

    # ------------------------------------------------------------------ tab helpers
    def _filter_events(self) -> None:
        self._event_filter_id += 1
        if not self.manifest:
            self._event_filter_timer.stop()
            return
        self._event_filter_timer.start()

    def _start_event_filter(self) -> None:
        m = self.manifest
        if not m:
            return
        request_id = self._event_filter_id
        events = m.get("events", [])
        query = self.event_search.text().strip().lower()
        kind = self.event_kind.currentData()

        def filter_rows() -> list[dict[str, Any]]:
            rows = [
                ev for ev in events
                if (not kind or ev.get("kind") == kind)
                and (not query or query in f"{ev.get('title', '')} {ev.get('detail', '')}".lower())
            ]
            rows.sort(key=lambda ev: int(ev.get("cycle", 0)))
            return rows

        self._run_background(
            filter_rows,
            lambda rows: self._apply_event_filter(request_id, len(events), rows),
            lambda error: self._fail_event_filter(request_id, error),
        )

    def _fail_event_filter(self, request_id: int, error: str) -> None:
        if request_id == self._event_filter_id and self.manifest is not None:
            self.toast.show_message(f"Cannot filter events: {error}", "error")

    def _apply_event_filter(
        self, request_id: int, total_events: int, rows: list[dict[str, Any]]
    ) -> None:
        if request_id != self._event_filter_id or self.manifest is None:
            return
        self.event_table.setRowCount(0)
        self._event_batch_id += 1
        generation = self._event_batch_id
        self._event_cycles = [int(ev["cycle"]) for ev in rows]
        self._event_past_count = -1
        if rows:
            self._fill_event_batch(generation, rows, 0)
        else:
            self._refresh_event_past(int(self.cycle))
        self.event_count.setText(f"{len(rows)} / {total_events} events")

    def _fill_event_batch(self, generation: int, rows: list[dict[str, Any]], start: int) -> None:
        if generation != self._event_batch_id:
            return
        stop = min(start + 100, len(rows))
        for row in range(start, stop):
            if row >= self.event_table.rowCount():
                self.event_table.setRowCount(row + 1)
            ev = rows[row]
            self.event_table.setItem(row, 0, QtWidgets.QTableWidgetItem(_fmt_cycles(ev["cycle"])))
            self.event_table.setItem(row, 1, QtWidgets.QTableWidgetItem(f"{ev.get('second', 0)}"))
            self.event_table.setItem(row, 2, QtWidgets.QTableWidgetItem(str(ev.get("kind", ""))))
            self.event_table.setItem(row, 3, QtWidgets.QTableWidgetItem(str(ev.get("title", ""))))
            self.event_table.setItem(row, 4, QtWidgets.QTableWidgetItem(str(ev.get("detail", ""))))
            self.event_table.item(row, 0).setData(Qt.UserRole, ev["cycle"])
        if stop < len(rows):
            QtCore.QTimer.singleShot(
                0, lambda: self._fill_event_batch(generation, rows, stop)
            )
        else:
            self._event_past_count = -1
            self._refresh_event_past(int(self.cycle))

    def _refresh_event_past(self, cycle: int) -> None:
        rows = self.event_table.rowCount()
        if not self._event_cycles:
            self._event_past_count = 0
            return
        past = bisect.bisect_right(self._event_cycles, cycle)
        old = self._event_past_count
        if past == old:
            return
        if old < 0:
            targets = range(rows)
        elif past > old:
            targets = range(old, min(past, rows))
        else:
            targets = range(past, min(old, rows))
        color_past = QtGui.QColor(self._colors["text"])
        color_future = QtGui.QColor(self._colors["dim"])
        for row in targets:
            color = color_past if row < past else color_future
            for col in range(5):
                item = self.event_table.item(row, col)
                if item is not None:
                    item.setForeground(color)
        self._event_past_count = past

    def _jump_from_item(self, item) -> None:
        value = item.data(Qt.UserRole)
        if isinstance(value, (int, float)):
            self.set_cycle(float(value))

    def _jump_from_table(self, table, col: int):
        def handler(*_args):
            row = table.currentRow()
            if row >= 0 and table.item(row, col):
                value = table.item(row, col).data(Qt.UserRole)
                if value is None:
                    try:
                        value = int(table.item(row, col).text().replace(",", ""))
                    except ValueError:
                        return
                self.set_cycle(float(value))
        return handler

    def _log_find(self, backwards: bool = False) -> None:
        needle = self.log_search.text()
        if not needle:
            return
        cursor = self.log_view.textCursor()
        flags = QtGui.QTextDocument.FindBackward if backwards else QtGui.QTextDocument.FindFlags(0)
        found = self.log_view.find(needle, flags)
        if not found:
            cursor.movePosition(
                QtGui.QTextCursor.End if backwards else QtGui.QTextCursor.Start
            )
            self.log_view.setTextCursor(cursor)
            self.log_view.find(needle, flags)

    def _log_find_next(self) -> None:
        self._log_find(False)

    def _log_find_prev(self) -> None:
        self._log_find(True)

    def _focus_search(self) -> None:
        index = self.tabs.currentIndex()
        targets = {0: None, 1: self.event_search, 2: None, 3: None, 4: self.log_search, 5: None}
        target = targets.get(index)
        if target is not None:
            target.setFocus()
            target.selectAll()
        else:
            self.lib_search.setFocus()
            self.lib_search.selectAll()

    def _save_uart(self) -> None:
        text = self.uart_view.toPlainText()
        if not text:
            return
        path, _ = QtWidgets.QFileDialog.getSaveFileName(
            self, "Export UART Text", f"{self.rec_id}_uart.txt", "Text Files (*.txt)"
        )
        if path:
            try:
                Path(path).write_text(text, encoding="utf-8", newline="\n")
                self.toast.show_message("UART text exported", "success")
            except OSError as exc:
                self.toast.show_message(str(exc), "error")

    # ------------------------------------------------------------------ fullscreen
    def toggle_fullscreen(self) -> None:
        if self._fullscreen_host is None:
            host = QtWidgets.QWidget(None, Qt.Window)
            host.setWindowTitle(f"VGA Fullscreen Monitor · {self.rec_id or 'OpenX86'}")
            host.setStyleSheet(f"background: {palette(current_theme())['monitor']};")
            layout = QtWidgets.QVBoxLayout(host)
            layout.setContentsMargins(0, 0, 0, 0)
            host.setLayout(layout)
            layout.addWidget(self.monitor)
            QtWidgets.QShortcut(QtGui.QKeySequence("Esc"), host, activated=self.toggle_fullscreen)
            host.showFullScreen()
            self._fullscreen_host = host
        else:
            host = self._fullscreen_host
            self._fullscreen_host = None
            self.monitor_body_layout.addWidget(self.monitor, 1)
            self.monitor.show()
            host.close()
            host.deleteLater()
            self.show()
            self.activateWindow()

    # ------------------------------------------------------------------ jobs & dialogs
    def _poll_job(self) -> None:
        if self._job_poll_pending or not hasattr(self.runner, "snapshots"):
            return
        self._job_poll_pending = True
        self._run_background(self.runner.snapshots, self._apply_job_snapshots, self._job_poll_failed,
                             pool=self._live_pool)

    def _job_poll_failed(self, _error: str) -> None:
        self._job_poll_pending = False

    def _apply_job_snapshots(self, snaps: list[dict[str, Any]]) -> None:
        self._job_poll_pending = False
        running = [snap for snap in snaps if snap.get("status") == "running"]
        queued = [snap for snap in snaps if snap.get("status") == "queued"]
        interval = 250 if running or queued else 1000
        if self.job_timer.interval() != interval:
            self.job_timer.setInterval(interval)
        if running:
            snap = running[0]
            self._set_label(
                self.status_sim,
                f"SIM {snap.get('stage', 'Run')} {float(snap.get('elapsed_seconds', 0.0)):.0f}s",
            )
        elif queued:
            self._set_label(self.status_sim, f"QUEUE {len(queued)}")
        else:
            self._set_label(self.status_sim, "SIM IDLE")
        # Handle terminal transitions once per job before touching the list model.
        self._job_snaps = snaps
        for snap in snaps:
            key = self._job_key(snap)
            if not key:
                continue
            status = snap.get("status")
            if status == "success" and key not in self._job_done:
                self._job_done.add(key)
                self._stop_live_monitor()
                rec = snap.get("recording") or {}
                rec_id = str(rec.get("id") or snap.get("recording_id") or "")
                if hasattr(self.runner, "acknowledge"):
                    self.runner.acknowledge(key)
                self.refresh_recordings(auto_select=False)
                if rec_id:
                    self.toast.show_message(f"Simulation complete: {rec_id}", "success", 5000)
            elif status == "failed" and key not in self._job_done:
                self._job_done.add(key)
                self._stop_live_monitor()
                self.toast.show_message(f"Simulation failed: {snap.get('error') or 'see log'}", "error", 8000)
        # Live VGA preview follows the active running job.
        active = self.runner.active_job() if hasattr(self.runner, "active_job") else None
        live_now = False
        if active is not None and self._follow_live:
            active_key = str(getattr(active, "queue_id", getattr(active, "job_id", "")))
            active_snap = next((s for s in snaps if self._job_key(s) == active_key), {})
            if active_snap.get("status") == "running" and int(active_snap.get("stage_index", 0) or 0) >= 2:
                live_now = True
                self._show_live_frame(active)
                self._show_live_state(active)
        if not live_now:
            self._stop_live_monitor()
        # Sync task rows pinned at the top of the library.
        visible = self._filtered_job_snaps(snaps)
        ids = tuple(self._job_key(snap) for snap in visible)
        if ids != tuple(self._job_items.keys()):
            self._filter_library()
        else:
            for snap in visible:
                key = self._job_key(snap)
                item = self._job_items.get(key)
                if item is None:
                    continue
                data = self._job_item_data(snap)
                old = item.data(Qt.UserRole) or {}
                old_prog = old.get("progress") or {}
                new_prog = data.get("progress") or {}
                if (
                    old_prog.get("percent") == new_prog.get("percent")
                    and old_prog.get("detail") == new_prog.get("detail")
                    and old_prog.get("label") == new_prog.get("label")
                ):
                    continue
                item.setData(Qt.UserRole, data)
                item.setToolTip(self._job_tooltip(snap))
                rect = self.lib_list.visualItemRect(item)
                if rect.isValid():
                    self.lib_list.viewport().update(rect)
        any_active = any(snap.get("status") in ("queued", "running") for snap in visible)
        if any_active and not self.anim_timer.isActive():
            self.anim_timer.start()
        elif not any_active and self.anim_timer.isActive():
            self.anim_timer.stop()
        alive = {self._job_key(snap) for snap in snaps}
        self._job_done.intersection_update(alive)
        if self._inspected_job_key:
            snap = next((s for s in snaps if self._job_key(s) == self._inspected_job_key), None)
            if snap is not None:
                self._update_job_log(snap)
            else:
                self._inspected_job_key = ""
                self._render_recorded_log()

    def _tick_animation(self) -> None:
        if not self._job_items:
            return
        viewport = self.lib_list.viewport()
        visible_rect = viewport.rect()
        for item in self._job_items.values():
            data = item.data(Qt.UserRole) or {}
            state = (data.get("progress") or {}).get("state")
            if state not in ("queued", "compile", "run", "generate"):
                continue
            rect = self.lib_list.visualItemRect(item)
            if rect.isValid() and rect.intersects(visible_rect):
                viewport.update(rect)

    def _stop_live_monitor(self) -> None:
        if not self._monitor_live and not self._live_state_job:
            return
        if self._live_memory_key is not None and hasattr(self.runner, "active_job"):
            active = self.runner.active_job()
            if active is not None and active.job_id == self._live_memory_key[0]:
                path = active.run_dir / "memory_request.txt"
                self._run_background(lambda: path.unlink(missing_ok=True),
                                     lambda _result: None, lambda _error: None)
        self._monitor_live = False
        self._live_state_job = ""
        self._live_state_tail = None
        self._live_memory_key = None
        self._live_memory_response_key = None
        self.monitor.set_live(False)
        self.live_badge.setVisible(False)
        self._last_frame = _NO_FRAME
        self._live_frame_key = ""
        self.memory_widget.clear_snapshot()
        if self.manifest:
            self._last_state_idx = -2
            self._cycle_snapshot_cycle = -1
            self._refresh_current()
        else:
            self._state_fields = {}
            self._fill_state_table({})

    def _set_follow_live(self, enabled: bool) -> None:
        self._follow_live = bool(enabled)
        if not enabled:
            self._stop_live_monitor()

    def _show_live_state(self, job) -> None:
        if self._live_state_job != job.job_id:
            self._live_state_job = job.job_id
            self._live_state_tail = core.backend.LiveStateTail(job.run_dir / "trace.log")
            self._state_fields = {"capture.status": "Waiting for state samples from the active target; targets without samples are shown as unavailable"}
            self._fill_state_table(self._state_fields)
            self.memory_widget.clear_snapshot()
        self._show_live_memory(job)
        if self._live_state_read_pending:
            return
        tail = self._live_state_tail
        key = job.job_id
        self._live_state_read_pending = True

        def finish(snapshot=None) -> None:
            self._live_state_read_pending = False
            if snapshot is None or self._live_state_job != key:
                return
            cycle, fields = snapshot
            fields["capture.cycle"] = str(cycle)
            fields["capture.precision"] = "Live periodic sample, not cycle-accurate recording"
            self._state_fields = fields
            self._fill_state_table(fields)

        self._run_background(tail.poll, finish, lambda _error: finish(), pool=self._live_pool)

    def _show_live_memory(self, job) -> None:
        if self.tabs.currentWidget() is not self.memory_widget:
            if self._live_memory_key is not None:
                self._live_memory_key = None
                self._live_memory_written_key = None
                self._run_background(
                    lambda: (job.run_dir / "memory_request.txt").unlink(missing_ok=True),
                    lambda _result: None, lambda _error: None,
                )
            return
        start = self.memory_widget.base
        mode = self.memory_widget.space.currentData()
        mode_number = {"physical": 0, "linear": 1, "CS": 2, "DS": 3,
                       "ES": 4, "FS": 5, "GS": 6, "SS": 7}[mode]
        key = (job.job_id, mode, start)
        if key != self._live_memory_key:
            self._live_memory_request_id = (self._live_memory_request_id + 1) & 0xFFFFFFFF
            self._live_memory_key = key
            self._live_memory_written_key = None
            self._live_memory_response_key = None
            self.memory_widget.clear_snapshot()
            self.memory_widget.status.setText("Waiting for live memory sample")
        if self._live_memory_read_pending:
            return
        request_id = self._live_memory_request_id
        write_request = self._live_memory_written_key != key
        previous = self._live_memory_response_key
        run_dir = job.run_dir
        self._live_memory_read_pending = True

        def read():
            if write_request:
                temporary = run_dir / "memory_request.tmp"
                temporary.write_text(f"{request_id:08X} {start:08X} {mode_number:X}\n", encoding="ascii")
                os.replace(temporary, run_dir / "memory_request.txt")
            response = run_dir / "memory_response.txt"
            try:
                stat = response.stat()
            except OSError:
                return None, None
            response_key = (stat.st_mtime_ns, stat.st_size)
            if response_key == previous:
                return response_key, None
            return response_key, core.backend.read_live_memory_response(response, request_id, start)

        def finish(result=None, error=None) -> None:
            try:
                if self._live_memory_key != key:
                    if self._live_memory_key is None or self._live_memory_key[0] != key[0]:
                        self._run_background(lambda: (run_dir / "memory_request.txt").unlink(missing_ok=True),
                                             lambda _result: None, lambda _error: None)
                    return
                if error:
                    self.memory_widget.status.setText(f"Live memory request failed: {error}")
                    return
                self._live_memory_written_key = key
                response_key, sample = result
                if sample is not None:
                    cycle, regions = sample
                    self.memory_widget.set_resolved_window(cycle, mode, regions)
                    label = self.memory_widget.space.currentText()
                    self.memory_widget.status.setText(f"Live {label} · cycle {cycle:,}")
                    self._live_memory_response_key = response_key
            finally:
                self._live_memory_read_pending = False

        self._run_background(read, finish, lambda error: finish(error=error), pool=self._live_pool)

    def _show_live_frame(self, job) -> None:
        now = time.time()
        if self._live_frame_read_pending or now - self._live_frame_time < 1.0:
            return
        self._live_frame_time = now
        run_dir, job_id = job.run_dir, job.job_id
        previous = self._live_frame_key
        self._live_frame_read_pending = True

        def read():
            stat = (run_dir / "frames.log").stat()
            key = f"{job_id}:{stat.st_size}:{stat.st_mtime_ns}"
            if key == previous:
                return None
            frames = core.backend.parse_frames_log(run_dir)
            frame = next((item for item in reversed(frames) if item["changed"]), None)
            if frame is None:
                return None
            source = core.backend._resolve_frame_file(run_dir, frame["raw_file"])
            pixels = core.backend.read_hex_frame(source, 640, 480)
            image = core.frame_image_bytes_to_qimage(pixels, 640, 480)
            return key, frame["no"], image

        def finish(result=None) -> None:
            self._live_frame_read_pending = False
            active = self.runner.active_job() if hasattr(self.runner, "active_job") else None
            if result is None or not self._follow_live or active is None or active.job_id != job_id:
                return
            key, number, image = result
            self._live_frame_key = key
            self._last_frame = _NO_FRAME
            self._monitor_live = True
            self.monitor.set_frame(image)
            self.monitor.set_live(True)
            self.live_badge.setVisible(True)
            self._set_label(self.monitor_meta, f"640×480 RGB444  ·  LIVE FRAME {number:04d}")

        self._run_background(read, finish, lambda _error: finish(), pool=self._live_pool)

    def _show_job_log(self, snap: dict[str, Any]) -> None:
        key = self._job_key(snap)
        if not key:
            return
        self._inspected_job_key = key
        self._update_job_log(snap)
        self.tabs.setCurrentIndex(4)

    def _update_job_log(self, snap: dict[str, Any]) -> None:
        lines = list(snap.get("log_tail") or [])
        if snap.get("error"):
            lines.append(str(snap["error"]))
        text = "\n".join(lines) or "Waiting for job output…"
        if self.log_view.toPlainText() != text:
            self._log_render_id += 1
            self.log_view.setPlainText(text)
            bar = self.log_view.verticalScrollBar()
            bar.setValue(bar.maximum())

    def _submit_run(self, req: dict[str, Any]) -> None:
        def submitted(_job) -> None:
            self.toast.show_message("Job submitted to background queue", "success")
            self._poll_job()

        self._run_background(
            lambda: self.runner.start_job(req), submitted,
            lambda error: self.toast.show_message(f"Job submission failed: {error}", "error", 8000),
            pool=self._submit_pool,
        )

    def open_run_dialog(self) -> None:
        dlg = dialogs.RunTestbenchDialog(self.runner, self.settings, self)
        dlg.run_requested.connect(self._submit_run)
        self.dialog = dlg
        dlg.exec_()
        self.dialog = None
        self._poll_job()

    def open_rebuild_dialog(self) -> None:
        dlg = dialogs.RebuildDialog(self.settings, self)
        dlg.rebuild_requested.connect(self._submit_rebuild)
        self.dialog = dlg
        dlg.exec_()
        self.dialog = None

    def _submit_rebuild(self, request) -> None:
        self._rebuild_count += 1
        self.statusBar().showMessage(f"Background rebuild jobs: {self._rebuild_count}")

        def finished(message, failed=False) -> None:
            self._rebuild_count -= 1
            if self._rebuild_count:
                self.statusBar().showMessage(f"Background rebuild jobs: {self._rebuild_count}")
            else:
                self.statusBar().clearMessage()
            if failed:
                self.toast.show_message(f"Rebuild failed: {message}", "error", 8000)
            else:
                self.refresh_recordings()
                self.toast.show_message(f"Recording rebuilt: {message}", "success")

        self._run_background(
            lambda: core.backend.rebuild_recording(*request)["id"], finished,
            lambda error: finished(error, True), pool=self._rebuild_pool,
        )

    def open_preferences(self) -> None:
        before = self.settings.records_dir_path()
        dlg = dialogs.PreferencesDialog(self.settings, self)
        dlg.settings_changed.connect(self.apply_theme)
        self.dialog = dlg
        dlg.exec_()
        self.dialog = None
        if self.settings.records_dir_path() != before:
            self.refresh_recordings(prefer=self.rec_id or None)

    def open_shortcuts(self) -> None:
        dlg = dialogs.ShortcutsDialog(self)
        self.dialog = dlg
        dlg.exec_()
        self.dialog = None

    def open_doctor(self) -> None:
        dlg = dialogs.DoctorDialog(self.env, self)
        self.dialog = dlg
        dlg.exec_()
        self.dialog = None

    def _about(self) -> None:
        QtWidgets.QMessageBox.about(
            self,
            "About OpenX86 Emulator",
            "Native Linux / WSLg desktop workbench with an integrated Verilator simulation "
            "and VGA recording backend.\n"
            "Provides timeline playback, live VGA monitoring, UART/log/event inspection, "
            "and one-click testbench execution.",
        )


def json_dumps(value: Any) -> str:
    import json
    if not value:
        return "—"
    return json.dumps(value, ensure_ascii=False, indent=2)
