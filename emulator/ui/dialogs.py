#!/usr/bin/env python3
"""Native dialogs: testbench launcher, rebuild, preferences, shortcuts, environment doctor."""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

from PyQt5 import QtWidgets
from PyQt5.QtCore import Qt, pyqtSignal

from .. import core
from .theme import apply_dialog_theme


class RunTestbenchDialog(QtWidgets.QDialog):
    """Collect a simulation request for the background queue."""

    run_requested = pyqtSignal(object)

    def __init__(self, runner, settings: core.Settings, parent=None):
        super().__init__(parent)
        self.backend = core.backend
        self.runner = runner
        self.settings = settings
        self.registry = self.backend.load_registry()
        self.setWindowTitle("Run Testbench · OpenX86 Emulator")
        apply_dialog_theme(self, settings)
        self.resize(880, 800)
        self.setMinimumSize(720, 620)
        self._build()
        self._load_preset(0)

    def _build(self) -> None:
        root = QtWidgets.QVBoxLayout(self)
        root.setSpacing(10)
        self.stack = QtWidgets.QStackedWidget()
        root.addWidget(self.stack, 1)
        self.stack.addWidget(self._build_form())

    def _build_form(self) -> QtWidgets.QWidget:
        page = QtWidgets.QWidget()
        form = QtWidgets.QFormLayout(page)
        form.setSpacing(9)
        form.setLabelAlignment(Qt.AlignRight | Qt.AlignVCenter)

        title = QtWidgets.QLabel("Launch New Simulation")
        title.setObjectName("SectionTitle")
        form.addRow(title)
        hint = QtWidgets.QLabel("Select a preset or custom testbench; simulation and recording use the built-in Verilator backend pipeline.")
        hint.setObjectName("Hint")
        form.addRow(hint)

        self.preset_combo = QtWidgets.QComboBox()
        for entry in self.registry:
            self.preset_combo.addItem(f"{entry['name']}  ({entry['id']})", entry["id"])
        self.preset_combo.addItem("Custom Testbench Path…", "__custom__")
        self.preset_combo.currentIndexChanged.connect(self._on_preset_changed)
        form.addRow("Preset", self.preset_combo)

        self.desc_label = QtWidgets.QLabel("")
        self.desc_label.setObjectName("Hint")
        self.desc_label.setWordWrap(True)
        form.addRow("", self.desc_label)

        tb_row = QtWidgets.QHBoxLayout()
        self.tb_edit = QtWidgets.QLineEdit()
        self.tb_edit.setPlaceholderText("tb/device/vga/vga_testcard_emulator_tb.sv")
        tb_browse = QtWidgets.QPushButton("Browse…")
        tb_browse.clicked.connect(self._browse_tb)
        tb_row.addWidget(self.tb_edit, 1)
        tb_row.addWidget(tb_browse)
        form.addRow("Testbench", self._wrap(tb_row))

        top_row = QtWidgets.QHBoxLayout()
        self.top_edit = QtWidgets.QLineEdit()
        self.top_edit.setPlaceholderText("Defaults to filename stem")
        self.name_edit = QtWidgets.QLineEdit()
        self.name_edit.setPlaceholderText("Recording ID")
        top_row.addWidget(QtWidgets.QLabel("Top"), 0)
        top_row.addWidget(self.top_edit, 1)
        top_row.addWidget(QtWidgets.QLabel("Recording"), 0)
        top_row.addWidget(self.name_edit, 1)
        form.addRow("Identifiers", self._wrap(top_row))

        num_row = QtWidgets.QHBoxLayout()
        self.cps_spin = QtWidgets.QSpinBox()
        self.cps_spin.setRange(1, 1_000_000_000)
        self.cps_spin.setValue(1_000_000)
        self.cps_spin.setGroupSeparatorShown(True)
        self.fps_spin = QtWidgets.QSpinBox()
        self.fps_spin.setRange(1, 60)
        self.fps_spin.setValue(12)
        num_row.addWidget(QtWidgets.QLabel("Cycles / Second"), 0)
        num_row.addWidget(self.cps_spin, 1)
        num_row.addWidget(QtWidgets.QLabel("MP4 FPS"), 0)
        num_row.addWidget(self.fps_spin, 1)
        form.addRow("Timebase", self._wrap(num_row))

        pa_head = QtWidgets.QHBoxLayout()
        pa_label = QtWidgets.QLabel("Plusargs")
        pa_label.setObjectName("SectionTitle")
        pa_head.addWidget(pa_label)
        pa_head.addStretch(1)
        add_pa = QtWidgets.QPushButton("+ Add")
        add_pa.setObjectName("Flat")
        add_pa.clicked.connect(lambda: self._add_plusarg("", "", ""))
        del_pa = QtWidgets.QPushButton("− Remove")
        del_pa.setObjectName("Flat")
        del_pa.clicked.connect(self._remove_plusarg)
        pa_head.addWidget(add_pa)
        pa_head.addWidget(del_pa)
        form.addRow(self._wrap(pa_head))

        self.pa_table = QtWidgets.QTableWidget(0, 3)
        self.pa_table.setAlternatingRowColors(True)
        self.pa_table.setShowGrid(True)
        self.pa_table.setHorizontalHeaderLabels(["Name", "Value", "Description"])
        self.pa_table.horizontalHeader().setStretchLastSection(True)
        self.pa_table.horizontalHeader().setSectionResizeMode(0, QtWidgets.QHeaderView.ResizeToContents)
        self.pa_table.horizontalHeader().setSectionResizeMode(1, QtWidgets.QHeaderView.ResizeToContents)
        self.pa_table.verticalHeader().setVisible(False)
        self.pa_table.setMinimumHeight(136)
        self.pa_table.setMaximumHeight(220)
        self.pa_table.setSelectionBehavior(QtWidgets.QAbstractItemView.SelectRows)
        form.addRow(self.pa_table)

        self.overwrite_check = QtWidgets.QCheckBox("Overwrite existing recording with same ID")
        opts = QtWidgets.QHBoxLayout()
        opts.addWidget(self.overwrite_check)
        opts.addStretch(1)
        form.addRow(self._wrap(opts))

        self.form_error = QtWidgets.QLabel("")
        self.form_error.setObjectName("ErrorText")
        self.form_error.setWordWrap(True)
        form.addRow(self.form_error)

        buttons = QtWidgets.QHBoxLayout()
        buttons.addStretch(1)
        cancel = QtWidgets.QPushButton("Cancel")
        cancel.clicked.connect(self.reject)
        self.launch_btn = QtWidgets.QPushButton("Start Simulation")
        self.launch_btn.setObjectName("Primary")
        self.launch_btn.clicked.connect(self._start)
        buttons.addWidget(cancel)
        buttons.addWidget(self.launch_btn)
        form.addRow(self._wrap(buttons))
        return page

    @staticmethod
    def _wrap(layout: QtWidgets.QLayout) -> QtWidgets.QWidget:
        w = QtWidgets.QWidget()
        w.setLayout(layout)
        return w

    def _load_preset(self, index: int) -> None:
        preset_id = self.preset_combo.itemData(index)
        entry = next((e for e in self.registry if e["id"] == preset_id), None)
        if entry is None:
            self.desc_label.setText("Enter a repository-relative .sv path and top module to record any testbench using emu_trace_pkg.")
            self.tb_edit.setText("")
            self.top_edit.setText("")
            self.name_edit.setText("")
            self.cps_spin.setValue(1_000_000)
            self.fps_spin.setValue(12)
            self.pa_table.setRowCount(0)
            return
        defaults = entry.get("defaults", {})
        self.desc_label.setText(entry.get("description") or entry.get("tagline", ""))
        self.tb_edit.setText(entry.get("tb", ""))
        self.top_edit.setText(entry.get("top", ""))
        self.name_edit.setText(entry.get("id", ""))
        self.cps_spin.setValue(int(defaults.get("cycles_per_second", 1_000_000)))
        self.fps_spin.setValue(int(defaults.get("video_fps", 12)))
        self.pa_table.setRowCount(0)
        for spec in entry.get("plusargs", []):
            self._add_plusarg(spec.get("name", ""), str(spec.get("default", "")), spec.get("hint", ""))

    def _on_preset_changed(self, index: int) -> None:
        self._load_preset(index)

    def _add_plusarg(self, name: str, value: str, hint: str = "") -> None:
        row = self.pa_table.rowCount()
        self.pa_table.insertRow(row)
        self.pa_table.setItem(row, 0, QtWidgets.QTableWidgetItem(name))
        self.pa_table.setItem(row, 1, QtWidgets.QTableWidgetItem(value))
        item = QtWidgets.QTableWidgetItem(hint)
        item.setToolTip(hint)
        self.pa_table.setItem(row, 2, item)

    def _remove_plusarg(self) -> None:
        rows = sorted({idx.row() for idx in self.pa_table.selectedIndexes()}, reverse=True)
        for row in rows:
            self.pa_table.removeRow(row)

    def _browse_tb(self) -> None:
        start = str(core.ROOT)
        path, _ = QtWidgets.QFileDialog.getOpenFileName(
            self, "Select Testbench", start, "SystemVerilog Testbench (*.sv)"
        )
        if not path:
            return
        try:
            rel = Path(path).resolve().relative_to(core.ROOT).as_posix()
        except ValueError:
            QtWidgets.QMessageBox.warning(self, "Invalid Path", "The testbench must be inside the repository.")
            return
        self.preset_combo.setCurrentIndex(self.preset_combo.count() - 1)
        self.tb_edit.setText(rel)
        self.top_edit.setText(Path(rel).stem)
        if not self.name_edit.text():
            self.name_edit.setText(Path(rel).stem)

    def _collect_request(self) -> dict[str, Any]:
        plusargs: dict[str, str] = {}
        for row in range(self.pa_table.rowCount()):
            key_item = self.pa_table.item(row, 0)
            val_item = self.pa_table.item(row, 1)
            key = key_item.text().strip() if key_item else ""
            if not key:
                continue
            plusargs[key] = val_item.text().strip() if val_item else ""
        return {
            "tb": self.tb_edit.text().strip(),
            "top": self.top_edit.text().strip() or None,
            "name": self.name_edit.text().strip() or None,
            "cycles_per_second": self.cps_spin.value(),
            "video_fps": self.fps_spin.value(),
            "plusargs": plusargs,
            "overwrite": self.overwrite_check.isChecked(),
        }

    def _start(self) -> None:
        self.form_error.setText("")
        req = self._collect_request()
        if not req["tb"]:
            self.form_error.setText("Select a testbench.")
            return
        self.run_requested.emit(req)
        self.accept()


class RebuildDialog(QtWidgets.QDialog):
    """Rebuild PNG/GIF/MP4/manifest from an existing simulation run directory."""

    rebuild_requested = pyqtSignal(object)

    def __init__(self, settings: core.Settings, parent=None):
        super().__init__(parent)
        self.settings = settings
        self.setWindowTitle("Rebuild Recording from Run Directory")
        apply_dialog_theme(self, settings)
        self.resize(640, 320)
        layout = QtWidgets.QFormLayout(self)
        layout.addRow(QtWidgets.QLabel("Regenerate a compressed recording from trace.log and frames.log in emulator/runs/."))
        self.dir_edit = QtWidgets.QLineEdit(settings.get("recent_run_dir", ""))
        browse = QtWidgets.QPushButton("Browse…")
        browse.clicked.connect(self._browse)
        row = QtWidgets.QHBoxLayout()
        row.addWidget(self.dir_edit, 1)
        row.addWidget(browse)
        layout.addRow("Run Directory", self._wrap(row))
        self.name_edit = QtWidgets.QLineEdit()
        self.name_edit.setPlaceholderText("Defaults to directory name")
        layout.addRow("Recording ID", self.name_edit)
        num = QtWidgets.QHBoxLayout()
        self.cps_spin = QtWidgets.QSpinBox()
        self.cps_spin.setRange(1, 1_000_000_000)
        self.cps_spin.setValue(1_000_000)
        self.fps_spin = QtWidgets.QSpinBox()
        self.fps_spin.setRange(1, 60)
        self.fps_spin.setValue(12)
        num.addWidget(self.cps_spin, 1)
        num.addWidget(self.fps_spin, 1)
        layout.addRow("Cycles / Second · FPS", self._wrap(num))
        self.error_label = QtWidgets.QLabel("")
        self.error_label.setObjectName("ErrorText")
        self.error_label.setWordWrap(True)
        layout.addRow(self.error_label)
        buttons = QtWidgets.QHBoxLayout()
        buttons.addStretch(1)
        cancel = QtWidgets.QPushButton("Cancel")
        cancel.clicked.connect(self.reject)
        self.go_btn = QtWidgets.QPushButton("Rebuild")
        self.go_btn.setObjectName("Primary")
        self.go_btn.clicked.connect(self._run)
        buttons.addWidget(cancel)
        buttons.addWidget(self.go_btn)
        layout.addRow(self._wrap(buttons))

    @staticmethod
    def _wrap(layout: QtWidgets.QLayout) -> QtWidgets.QWidget:
        w = QtWidgets.QWidget()
        w.setLayout(layout)
        return w

    def _browse(self) -> None:
        path = QtWidgets.QFileDialog.getExistingDirectory(
            self, "Select Run Directory", str(core.backend.RUNS_DIR if core.backend.RUNS_DIR.is_dir() else core.ROOT)
        )
        if path:
            self.dir_edit.setText(path)
            if not self.name_edit.text():
                self.name_edit.setText(Path(path).name)

    def _run(self) -> None:
        raw = self.dir_edit.text().strip()
        if not raw:
            self.error_label.setText("Select a run directory.")
            return
        run_dir = Path(raw)
        if not run_dir.is_absolute():
            run_dir = core.ROOT / run_dir
        rec_id = self.name_edit.text().strip() or run_dir.name
        self.settings.set("recent_run_dir", str(run_dir))
        self.rebuild_requested.emit((run_dir, rec_id, self.cps_spin.value(), self.fps_spin.value()))
        self.accept()


class RenameRecordingDialog(QtWidgets.QDialog):
    """Rename a recording's display title and optionally its archive id."""

    def __init__(self, rec_id: str, title: str, settings: core.Settings, parent=None):
        super().__init__(parent)
        self.settings = settings
        self._original_id = rec_id
        self._title = title
        self._id = rec_id
        self.setWindowTitle("Rename Recording")
        apply_dialog_theme(self, settings)
        self.resize(560, 248)
        self.setMinimumWidth(500)
        layout = QtWidgets.QVBoxLayout(self)
        layout.setSpacing(10)
        form = QtWidgets.QFormLayout()
        form.setSpacing(9)
        self.title_edit = QtWidgets.QLineEdit(title)
        self.title_edit.setPlaceholderText("Title shown in the recording library")
        self.id_edit = QtWidgets.QLineEdit(rec_id)
        self.id_edit.setPlaceholderText("Letters, digits, _ . -")
        form.addRow("Title", self.title_edit)
        form.addRow("Recording ID", self.id_edit)
        layout.addLayout(form)
        hint = QtWidgets.QLabel("The recording ID is also the archive name; changing it renames the archive and updates favorites and recent playback.")
        hint.setObjectName("Hint")
        hint.setWordWrap(True)
        layout.addWidget(hint)
        self.error_label = QtWidgets.QLabel("")
        self.error_label.setObjectName("ErrorText")
        self.error_label.setWordWrap(True)
        layout.addWidget(self.error_label)
        layout.addStretch(1)
        buttons = QtWidgets.QHBoxLayout()
        buttons.addStretch(1)
        cancel = QtWidgets.QPushButton("Cancel")
        cancel.clicked.connect(self.reject)
        confirm = QtWidgets.QPushButton("Save")
        confirm.setObjectName("Primary")
        confirm.setDefault(True)
        confirm.clicked.connect(self._accept)
        buttons.addWidget(cancel)
        buttons.addWidget(confirm)
        layout.addLayout(buttons)

    def _accept(self) -> None:
        title = self.title_edit.text().strip()
        if not title:
            self.error_label.setText("Title must not be empty.")
            return
        try:
            new_id = core.validate_recording_id(self.id_edit.text())
        except core.EmulatorError as exc:
            self.error_label.setText(str(exc))
            return
        if new_id != self._original_id and core.backend.recording_exists(new_id):
            self.error_label.setText(f"Target recording ID already exists: {new_id}")
            return
        self._title = title
        self._id = new_id
        self.accept()

    def values(self) -> tuple[str, str]:
        return self._title, self._id


class PreferencesDialog(QtWidgets.QDialog):
    settings_changed = pyqtSignal()

    def __init__(self, settings: core.Settings, parent=None):
        super().__init__(parent)
        self.settings = settings
        self.setWindowTitle("Preferences")
        apply_dialog_theme(self, settings)
        self.resize(520, 480)
        layout = QtWidgets.QFormLayout(self)
        self.theme = QtWidgets.QComboBox()
        self.theme.addItems(["Classic Light (Default)", "Classic Dark"])
        self.theme.setCurrentIndex(1 if settings.get("theme", "light") == "dark" else 0)
        layout.addRow("Theme", self.theme)
        self.scanlines = QtWidgets.QCheckBox("VGA scanlines and vignette")
        self.scanlines.setChecked(bool(settings.get("scanlines", True)))
        layout.addRow("Monitor", self.scanlines)
        records_row = QtWidgets.QHBoxLayout()
        records_row.setSpacing(6)
        self.records_edit = QtWidgets.QLineEdit(str(settings.get("records_dir", "records")))
        self.records_edit.setPlaceholderText("records")
        self.records_edit.setToolTip("Archive storage directory (relative paths are based on emulator/ and saved in config.ini)")
        browse = QtWidgets.QPushButton("Browse…")
        browse.clicked.connect(self._browse_records)
        records_row.addWidget(self.records_edit, 1)
        records_row.addWidget(browse)
        layout.addRow("Records Directory", self._wrap(records_row))
        self.zoom = QtWidgets.QComboBox()
        self.zoom.addItem("Fit to Window", "fit")
        self.zoom.addItem("1:1 Native Pixels", "1x")
        self.zoom.addItem("2× Pixels", "2x")
        idx = self.zoom.findData(settings.get("monitor_zoom", "fit"))
        self.zoom.setCurrentIndex(max(0, idx))
        layout.addRow("Zoom", self.zoom)
        self.snap = QtWidgets.QCheckBox("Snap timeline clicks to whole seconds (drag for continuous positioning)")
        self.snap.setChecked(bool(settings.get("snap_to_second", True)))
        layout.addRow("Timeline", self.snap)
        self.win_apps = QtWidgets.QCheckBox("Open MP4 / GIF / directories with Windows default apps in WSL")
        self.win_apps.setChecked(bool(settings.get("open_outputs_with_windows_apps", True)))
        self.win_apps.setEnabled(core.is_wsl())
        layout.addRow("WSL Integration", self.win_apps)
        self.font_spin = QtWidgets.QSpinBox()
        self.font_spin.setRange(9, 18)
        self.font_spin.setValue(int(settings.get("font_size", 13)))
        layout.addRow("Font Size (pt)", self.font_spin)
        buttons = QtWidgets.QHBoxLayout()
        buttons.addStretch(1)
        cancel = QtWidgets.QPushButton("Cancel")
        cancel.clicked.connect(self.reject)
        save = QtWidgets.QPushButton("Save")
        save.setObjectName("Primary")
        save.clicked.connect(self._save)
        buttons.addWidget(cancel)
        buttons.addWidget(save)
        layout.addRow(self._wrap(buttons))

    @staticmethod
    def _wrap(layout: QtWidgets.QLayout) -> QtWidgets.QWidget:
        w = QtWidgets.QWidget()
        w.setLayout(layout)
        return w

    def _browse_records(self) -> None:
        start = self.settings.records_dir_path()
        chosen = QtWidgets.QFileDialog.getExistingDirectory(self, "Select Records Directory", str(start))
        if not chosen:
            return
        path = Path(chosen)
        try:
            path = path.resolve().relative_to(core.NATIVE_DIR)
            self.records_edit.setText(str(path))
        except (OSError, ValueError):
            self.records_edit.setText(str(chosen))

    def _save(self) -> None:
        records_raw = self.records_edit.text().strip() or "records"
        self.settings.update(
            theme="dark" if self.theme.currentIndex() == 1 else "light",
            scanlines=self.scanlines.isChecked(),
            monitor_zoom=self.zoom.currentData(),
            snap_to_second=self.snap.isChecked(),
            open_outputs_with_windows_apps=self.win_apps.isChecked(),
            font_size=self.font_spin.value(),
            records_dir=records_raw,
        )
        self.settings.save()
        self.settings.apply_backend_paths()
        self.settings_changed.emit()
        self.accept()


class ShortcutsDialog(QtWidgets.QDialog):
    ROWS = [
        ("Space / K", "Play / Pause"),
        ("← / →", "Previous / Next second"),
        ("Shift + ← / →", "Previous / Next VGA frame"),
        ("Ctrl + ← / →", "Seek backward / forward 10 seconds"),
        ("Home / End", "Jump to start / end"),
        ("0 – 9", "Jump directly to second N"),
        ("J / L", "Seek backward / forward 1 second"),
        ("↑ / ↓", "Change playback speed"),
        ("F11", "VGA monitor fullscreen"),
        ("Ctrl + R", "Run a new testbench"),
        ("Ctrl + B", "Rebuild recording from run directory"),
        ("Ctrl + F", "Search current tab"),
        ("Ctrl + 1…6", "Switch detail tabs"),
        ("Ctrl + ,", "Preferences"),
        ("Double-Click / Enter", "Open recording in library (jobs: view progress and log)"),
        ("F2", "Rename selected recording (library)"),
        ("Del / Backspace", "Delete selected recordings or dismiss job records"),
        ("Ctrl + A", "Select all library entries"),
        ("Ctrl / Shift + Click", "Multi-select library entries"),
        ("F1", "Show this shortcut list"),
        ("Esc", "Exit fullscreen / close dialog"),
    ]

    def __init__(self, parent=None):
        super().__init__(parent)
        self.setWindowTitle("Keyboard Shortcuts")
        apply_dialog_theme(self)
        self.resize(520, 620)
        layout = QtWidgets.QVBoxLayout(self)
        table = QtWidgets.QTableWidget(len(self.ROWS), 2)
        table.setHorizontalHeaderLabels(["Key", "Function"])
        table.horizontalHeader().setStretchLastSection(True)
        table.horizontalHeader().setSectionResizeMode(0, QtWidgets.QHeaderView.ResizeToContents)
        table.verticalHeader().setVisible(False)
        table.setEditTriggers(QtWidgets.QAbstractItemView.NoEditTriggers)
        for row, (key, desc) in enumerate(self.ROWS):
            table.setItem(row, 0, QtWidgets.QTableWidgetItem(key))
            table.setItem(row, 1, QtWidgets.QTableWidgetItem(desc))
        layout.addWidget(table)
        close = QtWidgets.QPushButton("Got It")
        close.setObjectName("Primary")
        close.clicked.connect(self.accept)
        layout.addWidget(close, alignment=Qt.AlignRight)


class DoctorDialog(QtWidgets.QDialog):
    def __init__(self, env: dict[str, Any], parent=None):
        super().__init__(parent)
        self.env = env
        self.setWindowTitle("Environment & WSL Diagnostics")
        apply_dialog_theme(self)
        self.resize(680, 480)
        layout = QtWidgets.QVBoxLayout(self)
        report = json.dumps({k: v for k, v in env.items() if k != "toolchain"}, ensure_ascii=False, indent=2)
        text = QtWidgets.QPlainTextEdit()
        text.setReadOnly(True)
        text.setPlainText(report)
        layout.addWidget(text)
        notes = QtWidgets.QLabel(
            "The native GUI requires a Linux desktop or WSLg (Windows 11).\n"
            "If PyQt5 / Pillow is missing, run inside WSL: ./emulator/scripts/install_deps.sh\n"
            "If Verilator is missing, run: sudo apt-get install verilator build-essential python3"
        )
        notes.setObjectName("Hint")
        notes.setWordWrap(True)
        layout.addWidget(notes)
        buttons = QtWidgets.QHBoxLayout()
        buttons.addStretch(1)
        copy = QtWidgets.QPushButton("Copy Report")
        copy.clicked.connect(lambda: QtWidgets.QApplication.clipboard().setText(text.toPlainText()))
        close = QtWidgets.QPushButton("Close")
        close.clicked.connect(self.accept)
        buttons.addWidget(copy)
        buttons.addWidget(close)
        layout.addLayout(buttons)
