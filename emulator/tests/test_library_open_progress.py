"""Library open gestures (double-click / bold context-menu Open) and extraction progress."""

import json
import os
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from emulator import core

# core.py imports backend as a top-level module; patch and instantiate against that same module.
backend = core.backend
RecordCache = backend.RecordCache
compress_directory = backend.compress_directory
from emulator.cycle_recording import CycleWriter  # noqa: E402

try:
    from PyQt5 import QtCore, QtWidgets
    from emulator.ui.main_window import MainWindow
except ImportError:
    QtWidgets = None


@unittest.skipIf(QtWidgets is None, "PyQt5 is not installed")
class LibraryOpenAndProgressTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QtWidgets.QApplication.instance() or QtWidgets.QApplication([])

    def _make_window(self, root: Path, rows: list[dict]):
        runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})()
        settings = core.Settings(root / "settings.ini")
        settings.set("records_dir", str(root / "records"))
        settings.save()
        window = MainWindow(settings, runner, {"python": "test", "toolchain_ok": True})
        window.job_timer.stop()
        rows_by_id = {row["id"]: row for row in rows}
        window._all_recordings = rows
        for row in rows:
            item = QtWidgets.QListWidgetItem()
            item.setData(QtCore.Qt.UserRole, dict(row, _kind="recording"))
            window._rec_items[row["id"]] = item
        # Populate synchronously for gesture unit tests.
        window.lib_list.blockSignals(True)
        window.lib_list.clear()
        for row in rows:
            window.lib_list.addItem(window._rec_items[row["id"]])
        window.lib_list.blockSignals(False)
        return window, rows_by_id

    def _close_window(self, window) -> None:
        # Let in-flight background tasks finish and deferred close callbacks run before teardown.
        deadline = time.monotonic() + 8
        while (window._background_tasks or window._closing_when_idle) and time.monotonic() < deadline:
            self.app.processEvents()
            time.sleep(0.01)
            if not window._background_tasks and window._closing_when_idle:
                window.close()
        window.close()
        self.app.processEvents()
        window.deleteLater()
        self.app.sendPostedEvents(None, QtCore.QEvent.DeferredDelete)
        self.app.processEvents()

    @staticmethod
    def _row(rec_id: str, title: str = "Demo") -> dict:
        return {
            "id": rec_id,
            "title": title,
            "created_at": "2026-12-30T00:00:00+00:00",
            "duration_seconds": 1.0,
            "total_cycles": 1000,
            "frames": 1,
            "frames_changed": 1,
            "size_bytes": 1024,
            "verdict": "PASS",
            "tb": "tb/example.sv",
        }

    def test_single_click_selects_only_and_double_click_opens(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "records").mkdir()
            with patch.object(core.backend, "RECORDINGS_DIR", root / "records"):
                window, _ = self._make_window(root, [self._row("rec_a"), self._row("rec_b")])
            try:
                with patch.object(window, "load_recording") as load:
                    item = window._rec_items["rec_a"]
                    window.lib_list.setCurrentItem(item)
                    window._on_recording_selected(item, None)
                    self.assertIsNone(item.data(QtCore.Qt.UserRole).get("_opened"))
                    load.assert_not_called()

                    window._on_library_double_click(item)
                    load.assert_called_once_with("rec_a")
            finally:
                self._close_window(window)

    def test_context_menu_first_item_is_bold_open_and_right_click_does_not_open(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "records").mkdir()
            with patch.object(core.backend, "RECORDINGS_DIR", root / "records"):
                window, _ = self._make_window(root, [self._row("rec_a"), self._row("rec_b")])
            try:
                target = window._rec_items["rec_b"]
                menus = []
                with patch.object(window, "load_recording") as load, \
                     patch.object(type(window.lib_list), "itemAt", return_value=target), \
                     patch.object(QtWidgets.QMenu, "exec_", lambda menu, *args: menus.append(menu)):
                    window._library_menu(QtCore.QPoint(10, 10))
                self.assertEqual(len(menus), 1)
                with patch.object(window, "load_recording") as load:
                    # Right-clicking an unselected item must not open it by itself.
                    load.assert_not_called()
                actions = menus[0].actions()
                self.assertTrue(actions)
                open_action = actions[0]
                self.assertTrue(open_action.text().startswith("Open Recording"))
                self.assertTrue(open_action.font().bold())
                with patch.object(window, "load_recording") as load:
                    open_action.trigger()
                    load.assert_called_once_with("rec_b")
            finally:
                self._close_window(window)

    def test_extraction_progress_updates_status_bar_and_ignores_stale_requests(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "records").mkdir()
            with patch.object(core.backend, "RECORDINGS_DIR", root / "records"):
                window, _ = self._make_window(root, [])
            try:
                window._recording_load_id = 7
                window._pending_recording_id = "rec_a"
                self.assertTrue(window.extract_bar.isHidden())
                self.assertTrue(window.extract_label.isHidden())

                # Stale request id is ignored.
                window.extraction_progress.emit(6, "rec_a", 50, 100, "cycles.dat")
                self.app.processEvents()
                self.assertTrue(window.extract_bar.isHidden())

                window.extraction_progress.emit(7, "rec_a", 25 * 1024 * 1024, 100 * 1024 * 1024, "cycles.dat")
                self.app.processEvents()
                self.assertFalse(window.extract_bar.isHidden())
                self.assertFalse(window.extract_label.isHidden())
                self.assertEqual(window.extract_bar.value(), 250)
                self.assertEqual(window.extract_label.text(), "Extracting 25%")
                self.assertIn("25.0 MB / 100.0 MB", window.extract_label.toolTip())
                self.assertIn("cycles.dat", window.extract_label.toolTip())

                window._hide_extract_progress()
                self.assertTrue(window.extract_bar.isHidden())
                self.assertTrue(window.extract_label.isHidden())
            finally:
                self._close_window(window)

    def test_double_click_extracts_archive_with_progress_then_cache_hit_is_silent(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            records = root / "records"
            records.mkdir()
            rec_id = "progress_e2e"
            stage = root / ".building" / rec_id
            (stage / "frames").mkdir(parents=True)
            manifest = {
                "id": rec_id,
                "schema": 2,
                "title": "Progress E2E",
                "testbench": {"tb": "tb/example.sv", "top": "example"},
                "run": {"verdict": "PASS"},
                "hardware": {"width": 64, "height": 48, "pixel_format": "rgb444"},
                "timebase": {"cycles_per_second": 1000, "total_cycles": 2000, "duration_seconds": 2.0},
                "stats": {"frames_completed": 2, "frames_changed": 1, "uart_chars": 0,
                          "event_count": 0, "state_snapshots": 1},
                "outputs": {"cycle_recording": "cycles.dat"},
                "warnings": [], "frames": [], "events": [],
                "uart": {"lines": [], "chunks": []}, "states": [],
            }
            (stage / "manifest.json").write_text(json.dumps(manifest), encoding="utf-8")
            (stage / "frames" / "vga_0000.png").write_bytes(b"\x89PNG\r\n\x1a\n" + b"\x00" * 4096)
            fields = {"cpu.eflags": "00000046"}
            with CycleWriter(stage / "cycles.dat", 0, fields, {"00000000:RAM": b"A"}) as writer:
                writer.append(2000, fields)
            compress_directory(stage, records / f"{rec_id}.ox86")

            isolated_cache = RecordCache(root / "tmp-cache", max_bytes=10**9, min_tmp_free=0, min_mem_available=0)
            with patch.object(core.backend, "RECORDINGS_DIR", records), \
                 patch.object(backend, "record_cache", isolated_cache):
                settings_path = root / "settings.ini"
                settings_path.write_text(
                    f"[paths]\nrecords_dir = {records}\n", encoding="utf-8"
                )
                window = MainWindow(
                    core.Settings(settings_path),
                    type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})(),
                    {"python": "test", "toolchain_ok": True},
                )
                window.job_timer.stop()
                # Prevent any startup auto-load from racing the explicit double-click.
                window._pending_recording_id = "hold"
                events = []
                window.extraction_progress.connect(
                    lambda rid, rec, done, total, name: events.append((rid, rec, done, total, name))
                )
                try:
                    window._all_recordings = [self._row(rec_id, "Progress E2E")]
                    item = QtWidgets.QListWidgetItem()
                    item.setData(QtCore.Qt.UserRole, dict(window._all_recordings[0], _kind="recording"))
                    window.lib_list.addItem(item)
                    window._rec_items[rec_id] = item
                    window._pending_recording_id = ""

                    window._on_library_double_click(item)
                    deadline = time.monotonic() + 10
                    while window.rec_id != rec_id and time.monotonic() < deadline:
                        self.app.processEvents()
                        time.sleep(0.01)
                    self.assertEqual(window.rec_id, rec_id)
                    self.assertTrue(events, "expected decompression progress signals on cache miss")
                    self.assertEqual(events[-1][2], events[-1][3])
                    self.assertTrue(
                        (isolated_cache.root / backend.cache_key(rec_id) / "cycles.dat").is_file(),
                        f"cache root={isolated_cache.root} entries={list(isolated_cache.root.iterdir())} "
                        f"loaded_dir={window._loaded_record_dir} key={backend.cache_key(rec_id)} "
                        f"rec_dir={backend.RECORDINGS_DIR}",
                    )
                    self.assertTrue(window.extract_bar.isHidden())

                    # A second explicit open from cache hit does no decompression and emits no progress.
                    window.rec_id = ""
                    window.manifest = None
                    events.clear()
                    window._on_library_double_click(item)
                    deadline = time.monotonic() + 10
                    while window.rec_id != rec_id and time.monotonic() < deadline:
                        self.app.processEvents()
                        time.sleep(0.01)
                    self.assertEqual(window.rec_id, rec_id)
                    self.assertEqual(events, [])
                    self.assertTrue(window.extract_bar.isHidden())
                finally:
                    window.close()


if __name__ == "__main__":
    unittest.main()
