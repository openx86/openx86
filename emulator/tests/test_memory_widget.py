"""Exercise recorded memory display without a visible desktop."""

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

try:
    from PyQt5 import QtCore
    from PyQt5.QtWidgets import QApplication
    from emulator.ui.memory_widget import MemoryWidget, _segment
    from emulator.ui.main_window import MainWindow
    from emulator.ui.dialogs import RunTestbenchDialog
    from emulator import core
    from emulator.cycle_recording import CycleReader, CycleWriter
except ImportError:
    QApplication = None


@unittest.skipIf(QApplication is None, "PyQt5 is not installed")
class MemoryWidgetTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication([])

    def wait_for_ui(self, predicate):
        deadline = time.monotonic() + 3
        while not predicate() and time.monotonic() < deadline:
            self.app.processEvents()
            time.sleep(0.01)
        self.assertTrue(predicate())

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
            settings = core.Settings(root / "settings.ini")
            with patch.object(core.backend, "RECORDINGS_DIR", records):
                window = MainWindow(settings, runner,
                                    {"python": "test", "toolchain_ok": True})
                window.job_timer.stop()
                window.tabs.setCurrentWidget(window.memory_widget)
                window._show_live_state(job)
                self.wait_for_ui(lambda: not window._live_memory_read_pending)
                self.assertTrue((run / "memory_request.txt").is_file(), window.memory_widget.status.text())
                rows = ["41", "42"] + ["--"] * 254
                (run / "memory_response.txt").write_text(
                    "00000001 00000000 123\n" + "\n".join(rows) + "\nEND\n", encoding="ascii")
                window._show_live_state(job)
                self.wait_for_ui(lambda: not window._live_memory_read_pending)
                self.assertEqual(window.memory_widget.table.item(0, 1).text(), "41", window.memory_widget.status.text())
                self.assertIn("123", window.memory_widget.status.text())
                window.memory_widget.space.setCurrentIndex(window.memory_widget.space.findData("CS"))
                window._show_live_state(job)
                self.wait_for_ui(lambda: not window._live_memory_read_pending)
                self.assertEqual((run / "memory_request.txt").read_text(encoding="ascii").split()[-1], "2")
                (run / "memory_response.txt").write_text(
                    "00000002 00000000 124\n" + "\n".join(rows) + "\nEND\n", encoding="ascii")
                window._show_live_state(job)
                self.wait_for_ui(lambda: not window._live_memory_read_pending)
                self.assertEqual(window.memory_widget.table.item(0, 1).text(), "41")
                self.assertIn("124", window.memory_widget.status.text())
                window._stop_live_monitor()
                self.assertEqual(window.memory_widget.table.item(0, 1).text(), "??")
                window.close()

    def test_background_result_returns_on_ui_thread(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            records = root / "records"
            records.mkdir()
            runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})()
            settings = core.Settings(root / "settings.ini")
            with patch.object(core.backend, "RECORDINGS_DIR", records):
                window = MainWindow(settings, runner,
                                    {"python": "test", "toolchain_ok": True})
                started = threading.Event()
                release = threading.Event()
                worker_threads = []
                callback_threads = []

                def operation():
                    worker_threads.append(threading.get_ident())
                    started.set()
                    release.wait(2)
                    return "done"

                window._run_background(
                    operation,
                    lambda _result: callback_threads.append(threading.get_ident()),
                    lambda _error: self.fail("background operation unexpectedly failed"),
                )
                try:
                    self.assertTrue(started.wait(1))
                    self.assertNotEqual(worker_threads[0], threading.get_ident())
                    release.set()
                    deadline = time.monotonic() + 2
                    while not callback_threads and time.monotonic() < deadline:
                        self.app.processEvents()
                        time.sleep(0.01)
                    self.assertEqual(callback_threads, [threading.get_ident()])
                finally:
                    release.set()
                    window.close()

    def test_large_tab_lists_are_populated_in_ui_batches(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            records = root / "records"
            records.mkdir()
            runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})()
            settings = core.Settings(root / "settings.ini")
            with patch.object(core.backend, "RECORDINGS_DIR", records):
                window = MainWindow(settings, runner,
                                    {"python": "test", "toolchain_ok": True})
                manifest = {
                    "id": "batch-test",
                    "testbench": {},
                    "run": {},
                    "hardware": {},
                    "timebase": {},
                    "stats": {},
                    "outputs": {},
                    "warnings": [f"warning-{index}" for index in range(250)],
                }
                window._populate_tabs(manifest)
                self.assertEqual(window.warning_list.count(), 100)
                deadline = time.monotonic() + 2
                while window._ui_batches and time.monotonic() < deadline:
                    self.app.processEvents()
                    time.sleep(0.01)
                self.assertEqual(window.warning_list.count(), 250)
                window.close()

    def test_recording_manifest_is_loaded_off_the_ui_thread(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            records = root / "records"
            records.mkdir()
            runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})()
            manifest = {
                "id": "async-test",
                "testbench": {},
                "run": {},
                "hardware": {},
                "timebase": {"duration_seconds": 0, "total_cycles": 0, "cycles_per_second": 1},
                "stats": {"frames_changed": 0, "frames_completed": 0},
                "outputs": {},
                "warnings": [],
                "frames": [],
                "events": [{"cycle": 0, "second": 0, "kind": "note", "title": "loaded",
                            "detail": "", "source": "test"}],
                "uart": {"lines": [], "chunks": []},
                "states": [],
            }
            settings = core.Settings(root / "settings.ini")
            with patch.object(core.backend, "RECORDINGS_DIR", records):
                window = MainWindow(settings, runner,
                                    {"python": "test", "toolchain_ok": True})
                with patch.object(core.backend, "load_manifest", return_value=manifest):
                    window.load_recording("async-test")
                    deadline = time.monotonic() + 2
                    while window.rec_id != "async-test" and time.monotonic() < deadline:
                        self.app.processEvents()
                        time.sleep(0.01)
                self.assertEqual(window.rec_id, "async-test")
                self.assertIs(window.manifest, manifest)
                deadline = time.monotonic() + 2
                while window.event_table.item(0, 3) is None and time.monotonic() < deadline:
                    self.app.processEvents()
                    time.sleep(0.01)
                self.assertIsNotNone(window.event_table.item(0, 3))
                self.assertEqual(window.event_table.item(0, 3).text(), "loaded")
                window.close()

    def test_run_dialog_closes_after_submitting_background_job(self):
        with tempfile.TemporaryDirectory() as directory:
            settings = core.Settings(Path(directory) / "settings.ini")
            job = object()
            runner = type("Runner", (), {"start_job": lambda self, request: job})()
            dialog = RunTestbenchDialog(runner, settings)
            requests = []
            dialog.run_requested.connect(requests.append)
            dialog._collect_request = lambda: {"tb": "tb/example.sv"}
            dialog._start()
            self.assertEqual(requests, [{"tb": "tb/example.sv"}])
            self.assertEqual(dialog.result(), dialog.Accepted)
            self.assertEqual(dialog.stack.currentIndex(), 0)
            dialog.close()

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
            settings = core.Settings(root / "settings.ini")
            with patch.object(core.backend, "RECORDINGS_DIR", records):
                window = MainWindow(settings, runner,
                                    {"python": "test", "toolchain_ok": True})
                window.tabs.setCurrentWidget(window.memory_widget)
                window._cycle_reader = CycleReader(path)
                window._refresh_state(1)
                deadline = time.monotonic() + 3
                while window._state_read_pending and time.monotonic() < deadline:
                    self.app.processEvents()
                    time.sleep(0.01)
                self.assertEqual(window._state_fields["cpu.eax"], "42")
                self.assertEqual(window.memory_widget.table.item(0, 1).text(), "42")
                window.close()

    def test_overview_separates_cpu_registers_from_nested_snapshot_tree(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            records = root / "records"
            records.mkdir()
            runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})()
            settings = core.Settings(root / "settings.ini")
            with patch.object(core.backend, "RECORDINGS_DIR", records):
                window = MainWindow(settings, runner,
                                    {"python": "test", "toolchain_ok": True})
                window._fill_state_table({
                    "cpu.eax": "00001235",
                    "cpu.ebx": "00000001",
                    "cpu.cs.selector": "00000010",
                    "cpu.cr0": "00000001",
                    "cpu.dr0": "00000000",
                    "cpu.tr0": "00000000",
                    "cpu.st0": "123456789abcdef01234",
                    "pic.master.imr": "ff",
                    "capture.cycle": "65536",
                })
                eax = window._register_value_labels["cpu.eax"]
                self.assertEqual(eax.text(), "00 00 12 35")
                self.assertEqual(window._register_value_labels["cpu.cs.selector"].text(), "00 00 00 10")
                eax_card = eax.parentWidget()
                self.assertEqual(eax_card.width(), eax_card.sizeHint().width())
                self.assertEqual(
                    set(window._register_group_flows),
                    {"general", "segment", "control", "debug", "test", "fpu"},
                )
                general_flow = window._register_group_flows["general"]
                first_card_width = general_flow.itemAt(0).widget().width()
                general_flow.setGeometry(QtCore.QRect(0, 0, first_card_width + 1, 200))
                self.assertLess(
                    general_flow.itemAt(0).geometry().top(),
                    general_flow.itemAt(1).geometry().top(),
                )
                original_width = eax_card.width()
                window._fill_state_table({
                    "cpu.eax": "0000123500000000",
                    "cpu.ebx": "00000001",
                    "cpu.cs.selector": "00000010",
                    "cpu.cr0": "00000001",
                    "cpu.dr0": "00000000",
                    "cpu.tr0": "00000000",
                    "cpu.st0": "123456789abcdef01234",
                    "pic.master.imr": "ff",
                    "capture.cycle": "65536",
                })
                self.assertEqual(eax.text(), "00 00 12 35 00 00 00 00")
                self.assertGreater(eax_card.width(), original_width)
                self.assertNotIn("cpu.eax", window._snapshot_tree_values)
                pic = window.state_tree.topLevelItem(1)
                self.assertEqual(pic.text(0), "pic")
                self.assertEqual(pic.child(0).child(0).text(1), "ff")
                self.assertEqual(window.state_tree.topLevelItem(0).child(0).text(1), "65536")
                window.close()


if __name__ == "__main__":
    unittest.main()
