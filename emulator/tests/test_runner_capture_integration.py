"""Run the desktop backend, then open and inspect the recording in the GUI."""

import os
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
sys.path.insert(1, str(ROOT / "emulator"))

try:
    from PyQt5.QtWidgets import QApplication
    from emulator import core
    from emulator.ui.main_window import MainWindow
except ImportError:
    QApplication = None


@unittest.skipUnless(os.environ.get("OPENX86_RUN_GUI_CAPTURE_TESTS") == "1" and QApplication,
                     "GUI capture integration is opt-in and requires PyQt5")
class RunnerCaptureIntegrationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication([])

    def _wait_for_recording(self, window, rec_id):
        deadline = time.monotonic() + 10
        while window.rec_id != rec_id and time.monotonic() < deadline:
            self.app.processEvents()
            time.sleep(0.01)
        self.assertEqual(window.rec_id, rec_id, "recording did not finish loading")

    def _wait_for_state(self, window, key, value):
        deadline = time.monotonic() + 5
        while (window._state_fields.get(key) != value or window._state_read_pending) and time.monotonic() < deadline:
            self.app.processEvents()
            time.sleep(0.01)
        self.assertEqual(window._state_fields.get(key), value, "state snapshot did not finish loading")

    def test_vga_job_builds_and_opens_cycle_recording(self):
        backend = core.backend
        workspace = ROOT / "emulator" / "runs"
        workspace.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="capture_e2e_", dir=workspace) as directory:
            root = Path(directory)
            records = root / "records"
            runs = root / "jobs"
            records.mkdir()
            runs.mkdir()
            with patch.object(backend, "RECORDINGS_DIR", records), patch.object(backend, "RUNS_DIR", runs):
                runner = backend.Runner()
                job = runner.start_job({
                    "tb": "tb/device/vga/vga_testcard_emulator_tb.sv",
                    "top": "vga_testcard_emulator_tb",
                    "name": "cycle_capture_e2e",
                    "cycles_per_second": 300000,
                    "video_fps": 2,
                    "plusargs": {"MAX_CYCLES": "840000"},
                })
                result = backend.wait_for_job(runner, job, poll_interval=0.1)
                self.assertEqual(result["status"], "success", result.get("error"))
                manifest = backend.load_manifest("cycle_capture_e2e")
                self.assertEqual(manifest["schema"], 2)
                self.assertEqual(manifest["outputs"]["cycle_recording"], "cycles.dat")
                self.assertEqual(manifest["timebase"]["total_cycles"], 840000)
                settings_path = root / "settings.ini"
                settings_path.write_text(f"[paths]\nrecords_dir = {records}\n", encoding="utf-8")
                settings = core.Settings(settings_path)
                gui_runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})()
                window = MainWindow(settings, gui_runner, {"python": "test", "toolchain_ok": True},
                                    initial_recording="cycle_capture_e2e")
                self._wait_for_recording(window, "cycle_capture_e2e")
                window.tabs.setCurrentWidget(window.memory_widget)
                window.memory_widget.address.setText("A0000")
                window.memory_widget._jump()
                window.set_cycle(420000)
                self._wait_for_state(window, "vga.frames", "00000001")
                self.assertEqual(window.memory_widget.table.item(0, 1).text(), "FC")
                window.set_cycle(0)
                self._wait_for_state(window, "vga.frames", "00000000")
                self.assertEqual(window.memory_widget.table.item(0, 1).text(), "1F")
                self.assertTrue(backend.archive_path("cycle_capture_e2e").is_file())
                self.assertIsNotNone(backend.cached_record_dir("cycle_capture_e2e"))
                window.close()

    def test_soc_job_opens_cpu_and_bios_at_the_same_cycle(self):
        backend = core.backend
        workspace = ROOT / "emulator" / "runs"
        workspace.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="soc_capture_e2e_", dir=workspace) as directory:
            root = Path(directory)
            records = root / "records"
            runs = root / "jobs"
            records.mkdir()
            runs.mkdir()
            with patch.object(backend, "RECORDINGS_DIR", records), patch.object(backend, "RUNS_DIR", runs):
                runner = backend.Runner()
                job = runner.start_job({
                    "tb": "emulator/tb/seabios_post_tb.sv",
                    "top": "seabios_post_tb",
                    "name": "soc_capture_e2e",
                    "cycles_per_second": 1000000,
                    "video_fps": 2,
                    "plusargs": {"MAX_CYCLES": "500000"},
                })
                result = backend.wait_for_job(runner, job, poll_interval=0.1)
                self.assertEqual(result["status"], "success", result.get("error"))
                manifest = backend.load_manifest("soc_capture_e2e")
                self.assertEqual(manifest["schema"], 2)
                self.assertEqual(manifest["outputs"]["cycle_recording"], "cycles.dat")
                settings_path = root / "settings.ini"
                settings_path.write_text(f"[paths]\nrecords_dir = {records}\n", encoding="utf-8")
                settings = core.Settings(settings_path)
                gui_runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})()
                window = MainWindow(settings, gui_runner, {"python": "test", "toolchain_ok": True},
                                    initial_recording="soc_capture_e2e")
                self._wait_for_recording(window, "soc_capture_e2e")
                window.tabs.setCurrentWidget(window.memory_widget)
                window.memory_widget.address.setText("FFFF0")
                window.memory_widget._jump()
                window.set_cycle(65536)
                self._wait_for_state(window, "cpu.eax", "00001235")
                self.assertIn("cpu.st0", window._state_fields)
                self.assertIn("pic.m.imr", window._state_fields)
                self.assertEqual(window.memory_widget.table.item(0, 1).text(), "66")
                self.assertEqual(window.memory_widget.table.item(0, 2).text(), "B8")
                self.assertTrue(backend.archive_path("soc_capture_e2e").is_file())
                self.assertIsNotNone(backend.cached_record_dir("soc_capture_e2e"))
                window.close()


if __name__ == "__main__":
    unittest.main()
