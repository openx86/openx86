"""Exercise recorded memory display without a visible desktop."""

import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

try:
    from PyQt5.QtWidgets import QApplication
    from emulator.ui.memory_widget import MemoryWidget, _segment
    from emulator.ui.main_window import MainWindow
    from emulator import core
    from emulator.cycle_recording import CycleReader, CycleWriter
except ImportError:
    QApplication = None


@unittest.skipIf(QApplication is None, "PyQt5 is not installed")
class MemoryWidgetTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication([])

    def test_recorded_cycle_shows_hex_ascii_binary_and_absent(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "cycles.dat"
            with CycleWriter(path, 0, {}, {"00001000:RAM": b"ABC"}) as writer:
                writer.append(1, {}, [("00001000:RAM", 1, b"Z")])
            widget = MemoryWidget()
            widget.address.setText("1000")
            widget._jump()
            widget.set_snapshot(1, *CycleReader(path).snapshot(1))
            self.assertEqual(widget.table.item(0, 1).text(), "41")
            self.assertEqual(widget.table.item(0, 2).text(), "5A")
            self.assertTrue(widget.table.item(0, 17).text().startswith("AZC"))
            self.assertEqual(widget.table.item(0, 4).text(), "??")
            widget._select(0, 2)
            self.assertIn("01011010b", widget.selected.text())
            widget.binary.setChecked(True)
            self.assertEqual(widget.table.item(0, 2).text(), "01011010")
            widget.close()

    def test_internal_segment_descriptor_decode(self):
        descriptor = (0x5678 << 48) | (0xABCD << 32) | (0x12 << 24) | (1 << 23) | (1 << 22) | (3 << 16) | (1 << 15) | 0x34
        segment = _segment({"cpu.ds.descriptor": f"{descriptor:016x}"}, "DS")
        self.assertEqual(segment.base, 0x12345678)
        self.assertEqual(segment.limit, 0x3ABCDFFF)
        self.assertTrue(segment.valid)
        self.assertTrue(segment.default_32)

    def test_live_window_requests_and_shows_matching_response(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            records = root / "records"
            records.mkdir()
            run = root / "run"
            run.mkdir()
            job = type("Job", (), {"job_id": "test-job", "run_dir": run})()
            runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: job})()
            with patch.object(core.backend, "RECORDINGS_DIR", records):
                window = MainWindow(core.Settings(root / "settings.ini"), runner,
                                    {"python": "test", "toolchain_ok": True})
                window.tabs.setCurrentWidget(window.memory_widget)
                window._show_live_state(job)
                self.assertTrue((run / "memory_request.txt").is_file())
                rows = ["41", "42"] + ["--"] * 254
                (run / "memory_response.txt").write_text(
                    "00000001 00000000 123\n" + "\n".join(rows) + "\nEND\n", encoding="ascii")
                window._show_live_state(job)
                self.assertEqual(window.memory_widget.table.item(0, 1).text(), "41")
                self.assertIn("123", window.memory_widget.status.text())
                window.memory_widget.space.setCurrentIndex(window.memory_widget.space.findData("CS"))
                window._show_live_state(job)
                self.assertEqual((run / "memory_request.txt").read_text(encoding="ascii").split()[-1], "2")
                (run / "memory_response.txt").write_text(
                    "00000002 00000000 124\n" + "\n".join(rows) + "\nEND\n", encoding="ascii")
                window._show_live_state(job)
                self.assertEqual(window.memory_widget.table.item(0, 1).text(), "41")
                self.assertIn("124", window.memory_widget.status.text())
                window._stop_live_monitor()
                self.assertEqual(window.memory_widget.table.item(0, 1).text(), "??")
                window.close()

    def test_recorded_real_mode_segment_uses_selector(self):
        widget = MemoryWidget()
        widget.set_snapshot(1, {"cpu.cr0": "00000000", "cpu.cr3": "0", "cpu.cr4": "0",
                                "cpu.cs.selector": "1000"}, {"00010000:RAM": b"X"})
        widget.space.setCurrentIndex(widget.space.findData("CS"))
        self.assertEqual(widget.table.item(0, 1).text(), "58")
        widget.close()

    def test_window_reads_matching_recorded_cycle(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            records = root / "records"
            records.mkdir()
            path = root / "cycles.dat"
            with CycleWriter(path, 0, {"cpu.eax": "00"}, {"00000000:RAM": b"A"}) as writer:
                writer.append(1, {"cpu.eax": "42"}, [("00000000:RAM", 0, b"B")])
            runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})()
            with patch.object(core.backend, "RECORDINGS_DIR", records):
                window = MainWindow(core.Settings(root / "settings.ini"), runner,
                                    {"python": "test", "toolchain_ok": True})
                window.tabs.setCurrentWidget(window.memory_widget)
                window._cycle_reader = CycleReader(path)
                window._refresh_state(1)
                self.assertEqual(window._state_fields["cpu.eax"], "42")
                self.assertEqual(window.memory_widget.table.item(0, 1).text(), "42")
                window.close()


if __name__ == "__main__":
    unittest.main()
