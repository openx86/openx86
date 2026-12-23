import tempfile
import threading
import urllib.request
import unittest
from pathlib import Path

from emulator import backend, server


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


class LiveFrameTest(unittest.TestCase):
    def test_complete_frame_is_served_while_job_runs(self):
        with tempfile.TemporaryDirectory() as directory:
            run_dir = Path(directory)
            (run_dir / "frames").mkdir()
            job = type("Job", (), {"run_dir": run_dir})()
            runner = type("Runner", (), {"get_job": lambda self, name: job if name == "job" else None})()
            httpd = server.EmulatorServer(("127.0.0.1", 0), runner, {})
            thread = threading.Thread(target=httpd.serve_forever, daemon=True)
            thread.start()
            try:
                url = f"http://127.0.0.1:{httpd.server_port}/api/jobs/job/frame"
                with urllib.request.urlopen(url) as response:
                    self.assertEqual(response.status, 204)
                frame = run_dir / "frames" / "vga_0000.hex"
                frame.write_text("000\n" * (640 * 480), encoding="ascii")
                (run_dir / "frames.log").write_text(
                    f"FRAME\t0\t420000\tchanged\t{frame}\t525\t1\t307200\t420000\n", encoding="utf-8")
                with urllib.request.urlopen(url) as response:
                    self.assertEqual(response.status, 200)
                    self.assertTrue(response.read().startswith(b"\x89PNG\r\n\x1a\n"))
            finally:
                httpd.shutdown()
                httpd.server_close()
                thread.join()


if __name__ == "__main__":
    unittest.main()
