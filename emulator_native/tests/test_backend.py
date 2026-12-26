"""Unit tests for the self-contained Emulator Native backend."""

import sys
import tempfile
import unittest
from pathlib import Path

NATIVE_DIR = Path(__file__).resolve().parent.parent
if str(NATIVE_DIR) not in sys.path:
    sys.path.insert(0, str(NATIVE_DIR))

import backend  # noqa: E402


class TraceReplayTest(unittest.TestCase):
    def test_cycle_order_and_input_events(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "trace.log"
            path.write_text("META\ttb\tboot\nUART\t10\t41\nKEY\t11\t23\nUART_RX\t12\t42\nUART\t15\t0a\n", encoding="utf-8")
            trace = backend.parse_trace(path)
        self.assertEqual(trace["uart"]["chunks"], [{"cycle": 10, "text": "A"}, {"cycle": 15, "text": "\n"}])
        self.assertEqual([(e["kind"], e["cycle"], e["byte"]) for e in trace["io_events"]],
                         [("ps2_key", 11, 0x23), ("uart_rx", 12, 0x42)])
        self.assertEqual([m["cycle"] for m in trace["marks"]], [11, 12])

    def test_old_trace_has_empty_inputs(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "trace.log"
            path.write_text("UART\t1\t41\n", encoding="utf-8")
            trace = backend.parse_trace(path)
        self.assertEqual(trace["io_events"], [])
        self.assertEqual(trace["uart"]["total_chars"], 1)


class JobStageTest(unittest.TestCase):
    def test_capture_file_marks_simulation_start(self):
        request = {"recording_id": "sample", "tb": "tb.sv", "top": "tb",
                   "cycles_per_second": 1, "video_fps": 1, "plusargs": {}}
        with tempfile.TemporaryDirectory() as directory:
            run_dir = Path(directory)
            job = backend.Job("job", run_dir, request)
            job.set(status="running", stage="Compile", stage_index=1)
            self.assertEqual(job.snapshot()["stage_index"], 1)
            (run_dir / "frames.log").touch()
            self.assertEqual(job.snapshot()["stage_index"], 2)
            self.assertEqual(job.snapshot()["stage"], "Simulate")


if __name__ == "__main__":
    unittest.main()
