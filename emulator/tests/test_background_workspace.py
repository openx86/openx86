"""Check the playback workspace and background queue behavior."""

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


class QueueTests(unittest.TestCase):
    def test_slow_launch_does_not_hold_queue_lock(self):
        entered = threading.Event()
        release = threading.Event()

        class Runner:
            def start_job(self, request):
                entered.set()
                release.wait(3)
                return type("Job", (), {"status": "success", "job_id": "job", "run_dir": Path(".")})()

        normalized = {"recording_id": "example", "tb": "example.sv"}
        with patch.object(core.backend, "prepare_run_request", return_value=normalized):
            queue = core.JobQueue(Runner())
            try:
                job = queue.start_job({"tb": "example.sv"})
                self.assertTrue(entered.wait(2))
                self.assertIs(queue.active_job(), job)
                self.assertEqual(job.snapshot()["stage"], "Prepare")
                self.assertFalse(queue.cancel_or_dismiss(job.queue_id))
            finally:
                release.set()


@unittest.skipIf(QApplication is None, "PyQt5 is not installed")
class WorkspaceTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication([])

    def test_splitters_and_completion_preserve_current_playback(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            records = root / "records"
            records.mkdir()
            runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None,
                                         "acknowledge": lambda self, key: True})()
            settings = core.Settings(root / "settings.ini")
            with patch.object(core.backend, "RECORDINGS_DIR", records):
                window = MainWindow(settings, runner,
                                    {"python": "test", "toolchain_ok": True})
                try:
                    self.assertIs(window.review_splitter.widget(1), window.info_panel)
                    self.assertIs(window.workspace_splitter.widget(1), window.tabs)
                    window.show()
                    self.app.processEvents()
                    window.resize(1600, 1100)
                    self.app.processEvents()
                    window.workspace_splitter.setSizes([500, 300])
                    self.app.processEvents()
                    before = window.workspace_splitter.sizes()[1]
                    window.workspace_splitter.setSizes([650, 150])
                    self.app.processEvents()
                    self.assertLess(window.workspace_splitter.sizes()[1], before)
                    self.assertEqual(window.info_panel.height(), window.library_panel.height())
                    window.rec_id = "current"
                    window.cycle = 42
                    window.playing = True
                    with patch.object(window, "refresh_recordings") as refresh, \
                         patch.object(window, "load_recording") as load:
                        window._apply_job_snapshots([{
                            "queue_id": "q0001", "status": "success",
                            "recording": {"id": "new"},
                        }])
                        refresh.assert_called_once_with(auto_select=False)
                        load.assert_not_called()
                    self.assertEqual((window.rec_id, window.cycle, window.playing), ("current", 42, True))
                finally:
                    window.close()


if __name__ == "__main__":
    unittest.main()
