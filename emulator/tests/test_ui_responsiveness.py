"""UI/logic separation: background library filtering and batched UI updates."""

import os
import sys
import tempfile
import threading
import time
import unittest
from pathlib import Path
from unittest.mock import patch

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from emulator import core

try:
    from PyQt5.QtWidgets import QApplication
    from emulator.ui.main_window import MainWindow
except ImportError:
    QApplication = None


@unittest.skipIf(QApplication is None, "PyQt5 is not installed")
class ResponsivenessTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication([])

    def wait_for_ui(self, predicate, timeout=5):
        deadline = time.monotonic() + timeout
        while not predicate() and time.monotonic() < deadline:
            self.app.processEvents()
            time.sleep(0.005)
        self.assertTrue(predicate())

    def test_library_filtering_runs_off_ui_thread_and_batches_updates(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            records = root / "records"
            records.mkdir()
            rows = []
            for index in range(300):
                rec_id = f"rec_{index:04d}"
                rows.append({
                    "id": rec_id,
                    "title": f"Recording {index}",
                    "created_at": f"2026-12-30T00:{index // 60:02d}:{index % 60:02d}+00:00",
                    "duration_seconds": 1.0,
                    "total_cycles": 1000,
                    "frames": 10,
                    "frames_changed": 2,
                    "size_bytes": 1024,
                    "verdict": "PASS",
                    "tb": "tb/example.sv",
                })
            runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})()
            settings = core.Settings(root / "settings.ini")
            with patch.object(core.backend, "RECORDINGS_DIR", records):
                window = MainWindow(settings, runner, {"python": "test", "toolchain_ok": True})
            window.job_timer.stop()
            worker_threads = []
            ui_thread = threading.get_ident()
            original_key = window._recording_sort_key

            def tracked_key(row, sort_key=None):
                worker_threads.append(threading.get_ident())
                return original_key(row, sort_key)

            try:
                window._all_recordings = rows
                with patch.object(window, "_recording_sort_key", side_effect=tracked_key):
                    window._filter_library()
                    self.wait_for_ui(lambda: len(window._rec_items) == 300)
                    self.assertTrue(worker_threads)
                    self.assertNotIn(ui_thread, worker_threads)
                    self.assertEqual(window.lib_list.count(), 300)
                    self.assertIn("300 / 300", window.lib_count.text())
                    # Filtering with a query also stays off the UI thread.
                    worker_threads.clear()
                    window.lib_search.setText("Recording 12")
                    self.wait_for_ui(lambda: len(window._rec_items) == 11, timeout=5)
                    self.assertTrue(worker_threads)
                    self.assertNotIn(ui_thread, worker_threads)
            finally:
                window.close()

    def test_background_table_grows_in_batches(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            records = root / "records"
            records.mkdir()
            runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})()
            settings = core.Settings(root / "settings.ini")
            with patch.object(core.backend, "RECORDINGS_DIR", records):
                window = MainWindow(settings, runner, {"python": "test", "toolchain_ok": True})
            window.job_timer.stop()
            try:
                manifest = {
                    "id": "batch-frames",
                    "testbench": {}, "run": {}, "hardware": {},
                    "timebase": {"cycles_per_second": 1, "total_cycles": 400, "duration_seconds": 400},
                    "stats": {"frames_completed": 250, "frames_changed": 250, "uart_chars": 0,
                              "event_count": 0, "state_snapshots": 0},
                    "outputs": {}, "warnings": [], "frames": [], "events": [],
                    "uart": {"lines": [], "chunks": []}, "states": [],
                }
                manifest["frames"] = [
                    {"no": i, "end_cycle": i, "start_cycle": i, "changed": True,
                     "image": f"frames/vga_{i:04d}.png", "period": 1}
                    for i in range(250)
                ]
                window._populate_tabs(manifest)
                self.assertLessEqual(window.frame_table.rowCount(), 100)
                self.wait_for_ui(lambda: window.frame_table.rowCount() == 250)
                self.assertEqual(window.frame_table.item(249, 0).text(), "#249")
            finally:
                window.close()


if __name__ == "__main__":
    unittest.main()
