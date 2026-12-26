#!/usr/bin/env python3
"""Native dialogs: testbench launcher, rebuild, preferences, shortcuts, environment doctor."""

from __future__ import annotations

import json
import time
from pathlib import Path
from typing import Any

from PyQt5 import QtCore, QtGui, QtWidgets
from PyQt5.QtCore import Qt, pyqtSignal

from .. import core
from .theme import apply_dialog_theme, current_theme, palette
from .widgets import LogHighlighter


class RunTestbenchDialog(QtWidgets.QDialog):
    """Launch a Verilator testbench with live progress, log tail and VGA preview."""

    job_finished = pyqtSignal(dict)
    recording_ready = pyqtSignal(str)

    def __init__(self, runner, settings: core.Settings, parent=None):
        super().__init__(parent)
        self.backend = core.backend
        self.runner = runner
        self.settings = settings
        self.registry = self.backend.load_registry()
        self._job = None
        self._last_frame_key = ""
        self._last_frame_check = 0.0
        self._last_log_lines: list[str] = []
        self._timer = QtCore.QTimer(self)
        self._timer.setInterval(350)
        self._timer.timeout.connect(self._poll)
        self.setWindowTitle("运行测试台 · OpenX86 Emulator Native")
        apply_dialog_theme(self, settings)
        self.resize(880, 800)
        self.setMinimumSize(720, 620)
        self._build()
        self._load_preset(0)

    def done(self, result: int) -> None:
        if hasattr(self, "_timer"):
            self._timer.stop()
        super().done(result)

    def _build(self) -> None:
        root = QtWidgets.QVBoxLayout(self)
        root.setSpacing(10)
        self.stack = QtWidgets.QStackedWidget()
        root.addWidget(self.stack, 1)
        self.stack.addWidget(self._build_form())
        self.stack.addWidget(self._build_progress())

    def _build_form(self) -> QtWidgets.QWidget:
        page = QtWidgets.QWidget()
        form = QtWidgets.QFormLayout(page)
        form.setSpacing(9)
        form.setLabelAlignment(Qt.AlignRight | Qt.AlignVCenter)

        title = QtWidgets.QLabel("启动新仿真")
        title.setObjectName("SectionTitle")
        form.addRow(title)
        hint = QtWidgets.QLabel("选择预设或自定义 testbench；仿真与录像生成使用内置 Verilator 后端流水线。")
        hint.setObjectName("Hint")
        form.addRow(hint)

        self.preset_combo = QtWidgets.QComboBox()
        for entry in self.registry:
            self.preset_combo.addItem(f"{entry['name']}  ({entry['id']})", entry["id"])
        self.preset_combo.addItem("自定义 Testbench 路径…", "__custom__")
        self.preset_combo.currentIndexChanged.connect(self._on_preset_changed)
        form.addRow("预设", self.preset_combo)

        self.desc_label = QtWidgets.QLabel("")
        self.desc_label.setObjectName("Hint")
        self.desc_label.setWordWrap(True)
        form.addRow("", self.desc_label)

        tb_row = QtWidgets.QHBoxLayout()
        self.tb_edit = QtWidgets.QLineEdit()
        self.tb_edit.setPlaceholderText("emulator_native/tbs/vga_testcard_emulator_tb.sv")
        tb_browse = QtWidgets.QPushButton("浏览…")
        tb_browse.clicked.connect(self._browse_tb)
        tb_row.addWidget(self.tb_edit, 1)
        tb_row.addWidget(tb_browse)
        form.addRow("Testbench", self._wrap(tb_row))

        top_row = QtWidgets.QHBoxLayout()
        self.top_edit = QtWidgets.QLineEdit()
        self.top_edit.setPlaceholderText("留空则取文件名")
        self.name_edit = QtWidgets.QLineEdit()
        self.name_edit.setPlaceholderText("录像 ID")
        top_row.addWidget(QtWidgets.QLabel("Top"), 0)
        top_row.addWidget(self.top_edit, 1)
        top_row.addWidget(QtWidgets.QLabel("录像名"), 0)
        top_row.addWidget(self.name_edit, 1)
        form.addRow("标识", self._wrap(top_row))

        num_row = QtWidgets.QHBoxLayout()
        self.cps_spin = QtWidgets.QSpinBox()
        self.cps_spin.setRange(1, 1_000_000_000)
        self.cps_spin.setValue(1_000_000)
        self.cps_spin.setGroupSeparatorShown(True)
        self.fps_spin = QtWidgets.QSpinBox()
        self.fps_spin.setRange(1, 60)
        self.fps_spin.setValue(12)
        num_row.addWidget(QtWidgets.QLabel("cycles / 秒"), 0)
        num_row.addWidget(self.cps_spin, 1)
        num_row.addWidget(QtWidgets.QLabel("MP4 FPS"), 0)
        num_row.addWidget(self.fps_spin, 1)
        form.addRow("时间基准", self._wrap(num_row))

        pa_head = QtWidgets.QHBoxLayout()
        pa_label = QtWidgets.QLabel("Plusargs")
        pa_label.setObjectName("SectionTitle")
        pa_head.addWidget(pa_label)
        pa_head.addStretch(1)
        add_pa = QtWidgets.QPushButton("+ 添加")
        add_pa.setObjectName("Flat")
        add_pa.clicked.connect(lambda: self._add_plusarg("", "", ""))
        del_pa = QtWidgets.QPushButton("− 删除")
        del_pa.setObjectName("Flat")
        del_pa.clicked.connect(self._remove_plusarg)
        pa_head.addWidget(add_pa)
        pa_head.addWidget(del_pa)
        form.addRow(self._wrap(pa_head))

        self.pa_table = QtWidgets.QTableWidget(0, 3)
        self.pa_table.setAlternatingRowColors(True)
        self.pa_table.setShowGrid(True)
        self.pa_table.setHorizontalHeaderLabels(["参数名", "值", "说明"])
        self.pa_table.horizontalHeader().setStretchLastSection(True)
        self.pa_table.horizontalHeader().setSectionResizeMode(0, QtWidgets.QHeaderView.ResizeToContents)
        self.pa_table.horizontalHeader().setSectionResizeMode(1, QtWidgets.QHeaderView.ResizeToContents)
        self.pa_table.verticalHeader().setVisible(False)
        self.pa_table.setMinimumHeight(136)
        self.pa_table.setMaximumHeight(220)
        self.pa_table.setSelectionBehavior(QtWidgets.QAbstractItemView.SelectRows)
        form.addRow(self.pa_table)

        self.overwrite_check = QtWidgets.QCheckBox("覆盖同名录像")
        self.bg_check = QtWidgets.QCheckBox("后台运行（关闭对话框后继续）")
        self.bg_check.setChecked(True)
        opts = QtWidgets.QHBoxLayout()
        opts.addWidget(self.overwrite_check)
        opts.addWidget(self.bg_check)
        opts.addStretch(1)
        form.addRow(self._wrap(opts))

        self.form_error = QtWidgets.QLabel("")
        self.form_error.setObjectName("ErrorText")
        self.form_error.setWordWrap(True)
        form.addRow(self.form_error)

        buttons = QtWidgets.QHBoxLayout()
        buttons.addStretch(1)
        cancel = QtWidgets.QPushButton("取消")
        cancel.clicked.connect(self.reject)
        self.launch_btn = QtWidgets.QPushButton("开始仿真")
        self.launch_btn.setObjectName("Primary")
        self.launch_btn.clicked.connect(self._start)
        buttons.addWidget(cancel)
        buttons.addWidget(self.launch_btn)
        form.addRow(self._wrap(buttons))
        return page

    def _build_progress(self) -> QtWidgets.QWidget:
        page = QtWidgets.QWidget()
        layout = QtWidgets.QVBoxLayout(page)
        layout.setSpacing(9)
        head = QtWidgets.QHBoxLayout()
        self.stage_label = QtWidgets.QLabel("准备中…")
        self.stage_label.setObjectName("SectionTitle")
        self.elapsed_label = QtWidgets.QLabel("0.0 s")
        self.elapsed_label.setObjectName("Muted")
        head.addWidget(self.stage_label, 1)
        head.addWidget(self.elapsed_label)
        layout.addLayout(head)
        self.progress = QtWidgets.QProgressBar()
        self.progress.setRange(0, 100)
        self.progress.setTextVisible(True)
        layout.addWidget(self.progress)
        stages = QtWidgets.QLabel("Prepare → Compile → Simulate → Generate Recording → Complete")
        stages.setObjectName("Hint")
        layout.addWidget(stages)

        split = QtWidgets.QSplitter(Qt.Horizontal)
        self.log_view = QtWidgets.QPlainTextEdit()
        self.log_view.setReadOnly(True)
        self.log_view.setMaximumBlockCount(500)
        self.highlighter = LogHighlighter(self.log_view.document())
        split.addWidget(self.log_view)
        preview_box = QtWidgets.QWidget()
        pv = QtWidgets.QVBoxLayout(preview_box)
        pv.setContentsMargins(0, 0, 0, 0)
        pv.addWidget(QtWidgets.QLabel("最新 VGA 帧"))
        self.live_frame = QtWidgets.QLabel("等待仿真输出…")
        self.live_frame.setAlignment(Qt.AlignCenter)
        self.live_frame.setMinimumSize(280, 210)
        c = palette(current_theme())
        self.live_frame.setStyleSheet(
            f"background: {c['monitor']}; border: 1px solid {c['border_strong']}; color: {c['dim']};"
        )
        pv.addWidget(self.live_frame, 1)
        split.addWidget(preview_box)
        split.setStretchFactor(0, 3)
        split.setStretchFactor(1, 1)
        layout.addWidget(split, 1)

        self.progress_error = QtWidgets.QLabel("")
        self.progress_error.setObjectName("ErrorText")
        self.progress_error.setWordWrap(True)
        layout.addWidget(self.progress_error)

        buttons = QtWidgets.QHBoxLayout()
        buttons.addStretch(1)
        self.back_btn = QtWidgets.QPushButton("返回修改")
        self.back_btn.clicked.connect(self._back_to_form)
        self.bg_close_btn = QtWidgets.QPushButton("后台运行")
        self.bg_close_btn.clicked.connect(self.accept)
        self.open_rec_btn = QtWidgets.QPushButton("打开回放")
        self.open_rec_btn.setObjectName("Primary")
        self.open_rec_btn.setVisible(False)
        self.open_rec_btn.clicked.connect(self._open_recording)
        buttons.addWidget(self.back_btn)
        buttons.addWidget(self.bg_close_btn)
        buttons.addWidget(self.open_rec_btn)
        layout.addLayout(buttons)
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
            self.desc_label.setText("填写仓库内的 .sv 路径与 Top 模块即可录制任意接入 emu_trace_pkg 的 testbench。")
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
            self, "选择 Testbench", start, "SystemVerilog Testbench (*.sv)"
        )
        if not path:
            return
        try:
            rel = Path(path).resolve().relative_to(core.ROOT).as_posix()
        except ValueError:
            QtWidgets.QMessageBox.warning(self, "路径无效", "Testbench 必须位于仓库目录内。")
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
        try:
            normalized = self.backend.prepare_run_request(req)
        except core.EmulatorError as exc:
            self.form_error.setText(str(exc))
            return
        try:
            self._job = self.runner.start_job(req)
        except core.EmulatorError as exc:
            self.form_error.setText(str(exc))
            return
        self.live_frame.setText("等待仿真输出…")
        self.log_view.clear()
        self._last_log_lines = []
        self._last_frame_key = ""
        self._last_frame_check = 0.0
        self.progress_error.setText("")
        self.stack.setCurrentIndex(1)
        self._timer.stop()
        self._timer.start(350)
        self._poll()

    def attach_job(self, job) -> None:
        """Attach to an already-running background job and show its live progress."""
        if job is None:
            return
        self._job = job
        self._last_log_lines = []
        self._last_frame_key = ""
        self._last_frame_check = 0.0
        self.stack.setCurrentIndex(1)
        self.log_view.clear()
        self.progress_error.setText("")
        self.open_rec_btn.setVisible(False)
        self.bg_close_btn.setText("后台关闭")
        self.bg_check.setChecked(True)
        self._timer.stop()
        self._timer.start(350)
        self._poll()

    def _poll(self) -> None:
        if self._job is None:
            return
        snap = self._job.snapshot()
        stage = snap["stage"]
        progress = snap.get("progress") or {}
        label = progress.get("label") or stage
        self.stage_label.setText(f"{label}  ·  {snap['request']['tb']}")
        self.stage_label.setToolTip(str(progress.get("detail", "")))
        self.elapsed_label.setText(f"{snap['elapsed_seconds']:.1f} s")
        self.progress.setValue(int(progress.get("percent", min(100, snap["stage_index"] * 25))))
        tail = snap["log_tail"]
        if tail:
            if tail[:len(self._last_log_lines)] == self._last_log_lines and len(tail) > len(self._last_log_lines):
                new_lines = tail[len(self._last_log_lines):]
            else:
                new_lines = tail
            if new_lines:
                self.log_view.appendPlainText("\n".join(new_lines))
                self.log_view.verticalScrollBar().setValue(self.log_view.verticalScrollBar().maximum())
            self._last_log_lines = list(tail)
        self._update_live_frame(snap)
        if snap["status"] in ("success", "failed"):
            self._timer.stop()
            self.job_finished.emit(snap)
            if snap["status"] == "success":
                rec_id = snap["recording"]["id"]
                self.progress.setValue(100)
                self.stage_label.setText(f"完成 · {rec_id}")
                self.open_rec_btn.setVisible(True)
                self.bg_close_btn.setText("关闭")
                self.recording_ready.emit(rec_id)
                if not self.bg_check.isChecked():
                    self.accept()
            else:
                self.progress_error.setText(snap.get("error") or "仿真失败")
                self.open_rec_btn.setVisible(False)
                self.bg_close_btn.setText("后台关闭")

    def _update_live_frame(self, snap: dict[str, Any]) -> None:
        if snap["stage_index"] < 2:
            return
        now = time.time()
        if now - self._last_frame_check < 0.9:
            return
        self._last_frame_check = now
        run_dir = self._job.run_dir
        frames_log = run_dir / "frames.log"
        if not frames_log.is_file():
            return
        key = f"{frames_log.stat().st_size}:{frames_log.stat().st_mtime_ns}"
        if key == self._last_frame_key:
            return
        self._last_frame_key = key
        try:
            frames = self.backend.parse_frames_log(run_dir)
            frame = next((item for item in reversed(frames) if item["changed"]), None)
            if frame is None:
                return
            source = self.backend._resolve_frame_file(run_dir, frame["raw_file"])
            if not source.is_file():
                return
            pixels = self.backend.read_hex_frame(source, 640, 480)
            image = core.frame_image_bytes_to_qimage(pixels, 640, 480)
            pixmap = QtGui.QPixmap.fromImage(image).scaled(
                max(1, self.live_frame.width() - 8), max(1, self.live_frame.height() - 8),
                Qt.KeepAspectRatio, Qt.FastTransformation,
            )
            self.live_frame.setPixmap(pixmap)
        except (OSError, ValueError, core.EmulatorError):
            pass

    def _back_to_form(self) -> None:
        if self._job and self._job.snapshot()["status"] in ("queued", "running"):
            self.accept()
            return
        self.stack.setCurrentIndex(0)

    def _open_recording(self) -> None:
        if self._job:
            snap = self._job.snapshot()
            if snap.get("recording"):
                self.accept()


class RebuildDialog(QtWidgets.QDialog):
    """Rebuild PNG/GIF/MP4/manifest from an existing simulation run directory."""

    rebuild_done = pyqtSignal(str)

    def __init__(self, settings: core.Settings, parent=None):
        super().__init__(parent)
        self.settings = settings
        self.setWindowTitle("从运行目录重建录像")
        apply_dialog_theme(self, settings)
        self.resize(640, 320)
        layout = QtWidgets.QFormLayout(self)
        layout.addRow(QtWidgets.QLabel("从 emulator_native/runs/ 中的 trace.log 与 frames.log 重新生成录像。"))
        self.dir_edit = QtWidgets.QLineEdit(settings.get("recent_run_dir", ""))
        browse = QtWidgets.QPushButton("浏览…")
        browse.clicked.connect(self._browse)
        row = QtWidgets.QHBoxLayout()
        row.addWidget(self.dir_edit, 1)
        row.addWidget(browse)
        layout.addRow("运行目录", self._wrap(row))
        self.name_edit = QtWidgets.QLineEdit()
        self.name_edit.setPlaceholderText("留空则取目录名")
        layout.addRow("录像名", self.name_edit)
        num = QtWidgets.QHBoxLayout()
        self.cps_spin = QtWidgets.QSpinBox()
        self.cps_spin.setRange(1, 1_000_000_000)
        self.cps_spin.setValue(1_000_000)
        self.fps_spin = QtWidgets.QSpinBox()
        self.fps_spin.setRange(1, 60)
        self.fps_spin.setValue(12)
        num.addWidget(self.cps_spin, 1)
        num.addWidget(self.fps_spin, 1)
        layout.addRow("cycles / 秒 · FPS", self._wrap(num))
        self.error_label = QtWidgets.QLabel("")
        self.error_label.setObjectName("ErrorText")
        self.error_label.setWordWrap(True)
        layout.addRow(self.error_label)
        buttons = QtWidgets.QHBoxLayout()
        buttons.addStretch(1)
        cancel = QtWidgets.QPushButton("取消")
        cancel.clicked.connect(self.reject)
        self.go_btn = QtWidgets.QPushButton("重建")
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
            self, "选择运行目录", str(core.backend.RUNS_DIR if core.backend.RUNS_DIR.is_dir() else core.ROOT)
        )
        if path:
            self.dir_edit.setText(path)
            if not self.name_edit.text():
                self.name_edit.setText(Path(path).name)

    def _is_running(self) -> bool:
        thread = getattr(self, "_thread", None)
        return bool(thread is not None and thread.isRunning())

    def reject(self) -> None:
        if self._is_running():
            self.error_label.setText("正在重建 PNG / GIF / MP4，请等待完成…")
            return
        super().reject()

    def closeEvent(self, event) -> None:
        if self._is_running():
            self.error_label.setText("正在重建 PNG / GIF / MP4，请等待完成…")
            event.ignore()
            return
        super().closeEvent(event)

    def _run(self) -> None:
        if self._is_running():
            return
        raw = self.dir_edit.text().strip()
        if not raw:
            self.error_label.setText("请选择运行目录。")
            return
        run_dir = Path(raw)
        if not run_dir.is_absolute():
            run_dir = core.ROOT / run_dir
        rec_id = self.name_edit.text().strip() or run_dir.name
        self.settings.set("recent_run_dir", str(run_dir))
        self.go_btn.setEnabled(False)
        self.error_label.setText("正在重建 PNG / GIF / MP4 …")
        self._thread = QtCore.QThread(self)
        self._worker = _RebuildWorker(run_dir, rec_id, self.cps_spin.value(), self.fps_spin.value())
        self._worker.moveToThread(self._thread)
        self._thread.started.connect(self._worker.run)
        self._worker.result.connect(self._on_done)
        self._thread.finished.connect(self._worker.deleteLater)
        self._thread.start()

    def _on_done(self, ok: bool, message: str) -> None:
        self._thread.quit()
        self._thread.wait(2000)
        self.go_btn.setEnabled(True)
        if ok:
            self.accept()
            self.rebuild_done.emit(message)
        else:
            self.error_label.setText(message)


class _RebuildWorker(QtCore.QObject):
    result = pyqtSignal(bool, str)

    def __init__(self, run_dir: Path, rec_id: str, cps: int, fps: int):
        super().__init__()
        self.run_dir, self.rec_id, self.cps, self.fps = run_dir, rec_id, cps, fps

    def run(self) -> None:
        try:
            manifest = core.backend.rebuild_recording(self.run_dir, self.rec_id, self.cps, self.fps)
            self.result.emit(True, manifest["id"])
        except Exception as exc:
            self.result.emit(False, str(exc))


class RenameRecordingDialog(QtWidgets.QDialog):
    """Rename a recording's display title and optionally its directory id."""

    def __init__(self, rec_id: str, title: str, settings: core.Settings, parent=None):
        super().__init__(parent)
        self.settings = settings
        self._original_id = rec_id
        self._title = title
        self._id = rec_id
        self.setWindowTitle("重命名录像")
        apply_dialog_theme(self, settings)
        self.resize(560, 248)
        self.setMinimumWidth(500)
        layout = QtWidgets.QVBoxLayout(self)
        layout.setSpacing(10)
        form = QtWidgets.QFormLayout()
        form.setSpacing(9)
        self.title_edit = QtWidgets.QLineEdit(title)
        self.title_edit.setPlaceholderText("显示在录像库中的标题")
        self.id_edit = QtWidgets.QLineEdit(rec_id)
        self.id_edit.setPlaceholderText("字母、数字、_ . -")
        form.addRow("标题", self.title_edit)
        form.addRow("录像 ID", self.id_edit)
        layout.addLayout(form)
        hint = QtWidgets.QLabel("录像 ID 同时是录像目录名；修改后会重命名目录，并同步更新收藏与最近打开记录。")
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
        cancel = QtWidgets.QPushButton("取消")
        cancel.clicked.connect(self.reject)
        confirm = QtWidgets.QPushButton("保存")
        confirm.setObjectName("Primary")
        confirm.setDefault(True)
        confirm.clicked.connect(self._accept)
        buttons.addWidget(cancel)
        buttons.addWidget(confirm)
        layout.addLayout(buttons)

    def _accept(self) -> None:
        title = self.title_edit.text().strip()
        if not title:
            self.error_label.setText("标题不能为空。")
            return
        try:
            new_id = core.validate_recording_id(self.id_edit.text())
        except core.EmulatorError as exc:
            self.error_label.setText(str(exc))
            return
        if new_id != self._original_id and (core.backend.RECORDINGS_DIR / new_id).exists():
            self.error_label.setText(f"目标录像 ID 已存在：{new_id}")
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
        self.setWindowTitle("偏好设置")
        apply_dialog_theme(self, settings)
        self.resize(520, 480)
        layout = QtWidgets.QFormLayout(self)
        self.theme = QtWidgets.QComboBox()
        self.theme.addItems(["浅色经典（默认）", "深色经典"])
        self.theme.setCurrentIndex(1 if settings.get("theme", "light") == "dark" else 0)
        layout.addRow("主题", self.theme)
        self.scanlines = QtWidgets.QCheckBox("VGA 扫描线与暗角")
        self.scanlines.setChecked(bool(settings.get("scanlines", True)))
        layout.addRow("监视器", self.scanlines)
        records_row = QtWidgets.QHBoxLayout()
        records_row.setSpacing(6)
        self.records_edit = QtWidgets.QLineEdit(str(settings.get("records_dir", "records")))
        self.records_edit.setPlaceholderText("records")
        self.records_edit.setToolTip("录像保存目录（相对路径基于 emulator_native/，写入 config.ini）")
        browse = QtWidgets.QPushButton("浏览…")
        browse.clicked.connect(self._browse_records)
        records_row.addWidget(self.records_edit, 1)
        records_row.addWidget(browse)
        layout.addRow("录像保存目录", self._wrap(records_row))
        self.zoom = QtWidgets.QComboBox()
        self.zoom.addItem("自适应窗口", "fit")
        self.zoom.addItem("1:1 原始像素", "1x")
        self.zoom.addItem("2× 像素", "2x")
        idx = self.zoom.findData(settings.get("monitor_zoom", "fit"))
        self.zoom.setCurrentIndex(max(0, idx))
        layout.addRow("缩放", self.zoom)
        self.snap = QtWidgets.QCheckBox("点击时间轴吸附整秒（拖动连续定位）")
        self.snap.setChecked(bool(settings.get("snap_to_second", True)))
        layout.addRow("时间轴", self.snap)
        self.auto_open = QtWidgets.QCheckBox("仿真成功后自动打开回放")
        self.auto_open.setChecked(bool(settings.get("auto_open_recording", True)))
        layout.addRow("仿真", self.auto_open)
        self.win_apps = QtWidgets.QCheckBox("在 WSL 中用 Windows 默认程序打开 MP4 / GIF / 目录")
        self.win_apps.setChecked(bool(settings.get("open_outputs_with_windows_apps", True)))
        self.win_apps.setEnabled(core.is_wsl())
        layout.addRow("WSL 集成", self.win_apps)
        self.font_spin = QtWidgets.QSpinBox()
        self.font_spin.setRange(9, 18)
        self.font_spin.setValue(int(settings.get("font_size", 13)))
        layout.addRow("字体大小 (pt)", self.font_spin)
        buttons = QtWidgets.QHBoxLayout()
        buttons.addStretch(1)
        cancel = QtWidgets.QPushButton("取消")
        cancel.clicked.connect(self.reject)
        save = QtWidgets.QPushButton("保存")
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
        chosen = QtWidgets.QFileDialog.getExistingDirectory(self, "选择录像保存目录", str(start))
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
            auto_open_recording=self.auto_open.isChecked(),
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
        ("Space / K", "播放 / 暂停"),
        ("← / →", "上一秒 / 下一秒"),
        ("Shift + ← / →", "上一帧 / 下一帧"),
        ("Ctrl + ← / →", "后退 / 前进 10 秒"),
        ("Home / End", "跳到起点 / 终点"),
        ("0 – 9", "直接跳到第 N 秒"),
        ("J / L", "快退 / 快进 1 秒"),
        ("↑ / ↓", "播放速度切换"),
        ("F11", "VGA 监视器全屏"),
        ("Ctrl + R", "运行新测试台"),
        ("Ctrl + B", "从运行目录重建录像"),
        ("Ctrl + F", "搜索当前标签内容"),
        ("Ctrl + 1…6", "切换详情标签"),
        ("Ctrl + ,", "偏好设置"),
        ("F2", "重命名所选录像（录像库）"),
        ("Del / Backspace", "删除所选录像或移除任务记录"),
        ("Ctrl + A", "全选录像库条目"),
        ("Ctrl / Shift + 点击", "多选录像库条目"),
        ("F1", "显示本快捷键列表"),
        ("Esc", "退出全屏 / 关闭弹窗"),
    ]

    def __init__(self, parent=None):
        super().__init__(parent)
        self.setWindowTitle("键盘快捷键")
        apply_dialog_theme(self)
        self.resize(520, 620)
        layout = QtWidgets.QVBoxLayout(self)
        table = QtWidgets.QTableWidget(len(self.ROWS), 2)
        table.setHorizontalHeaderLabels(["按键", "功能"])
        table.horizontalHeader().setStretchLastSection(True)
        table.horizontalHeader().setSectionResizeMode(0, QtWidgets.QHeaderView.ResizeToContents)
        table.verticalHeader().setVisible(False)
        table.setEditTriggers(QtWidgets.QAbstractItemView.NoEditTriggers)
        for row, (key, desc) in enumerate(self.ROWS):
            table.setItem(row, 0, QtWidgets.QTableWidgetItem(key))
            table.setItem(row, 1, QtWidgets.QTableWidgetItem(desc))
        layout.addWidget(table)
        close = QtWidgets.QPushButton("知道了")
        close.setObjectName("Primary")
        close.clicked.connect(self.accept)
        layout.addWidget(close, alignment=Qt.AlignRight)


class DoctorDialog(QtWidgets.QDialog):
    def __init__(self, env: dict[str, Any], parent=None):
        super().__init__(parent)
        self.env = env
        self.setWindowTitle("环境与 WSL 诊断")
        apply_dialog_theme(self)
        self.resize(680, 480)
        layout = QtWidgets.QVBoxLayout(self)
        report = json.dumps({k: v for k, v in env.items() if k != "toolchain"}, ensure_ascii=False, indent=2)
        text = QtWidgets.QPlainTextEdit()
        text.setReadOnly(True)
        text.setPlainText(report)
        layout.addWidget(text)
        notes = QtWidgets.QLabel(
            "原生 GUI 需要 Linux 桌面或 WSLg（Windows 11）。\n"
            "若缺少 PyQt5 / Pillow，可在 WSL 内执行：./emulator_native/scripts/install_deps.sh\n"
            "若缺少 Verilator，请执行：sudo apt-get install verilator build-essential python3"
        )
        notes.setObjectName("Hint")
        notes.setWordWrap(True)
        layout.addWidget(notes)
        buttons = QtWidgets.QHBoxLayout()
        buttons.addStretch(1)
        copy = QtWidgets.QPushButton("复制报告")
        copy.clicked.connect(lambda: QtWidgets.QApplication.clipboard().setText(text.toPlainText()))
        close = QtWidgets.QPushButton("关闭")
        close.clicked.connect(self.accept)
        buttons.addWidget(copy)
        buttons.addWidget(close)
        layout.addLayout(buttons)
