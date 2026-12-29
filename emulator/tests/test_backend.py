"""Unit tests for the self-contained Emulator backend."""

import sys
import subprocess
import tempfile
import unittest
import json
from pathlib import Path
from unittest.mock import Mock, patch

NATIVE_DIR = Path(__file__).resolve().parent.parent
if str(NATIVE_DIR) not in sys.path:
    sys.path.insert(0, str(NATIVE_DIR))

import backend  # noqa: E402
from cycle_recording import CycleReader, CycleWriter  # noqa: E402


class TraceReplayTest(unittest.TestCase):
    def test_only_new_recording_format_is_listed_and_loaded(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            old = root / "old"
            new = root / "new"
            old.mkdir()
            new.mkdir()
            (old / "manifest.json").write_text(json.dumps({"id": "old", "schema": 1}), encoding="utf-8")
            (new / "manifest.json").write_text(json.dumps({"id": "new", "schema": 2,
                "outputs": {"cycle_recording": "cycles.dat"}}), encoding="utf-8")
            (new / "cycles.dat").write_bytes(b"test")
            with patch.object(backend, "RECORDINGS_DIR", root):
                self.assertEqual([item["id"] for item in backend.list_recordings()], ["new"])
                self.assertEqual(backend.load_manifest("new")["schema"], 2)
                with self.assertRaises(backend.EmulatorError):
                    backend.load_manifest("old")

    def test_cycle_recording_requires_contiguous_complete_timeline(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "cycles.dat"
            with CycleWriter(path, 0, {"cpu.eax": "0"}, {}) as writer:
                writer.append(1, {"cpu.eax": "1"})
            self.assertEqual(backend._validate_cycle_recording(path, 1).blocks[-1][1], 1)
            with self.assertRaises(backend.EmulatorError):
                backend._validate_cycle_recording(path, 2)

    def test_live_memory_response_requires_complete_matching_window(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "memory_response.txt"
            rows = ["--"] * 256
            rows[1:4] = ["41", "42", "43"]
            path.write_text("00000002 00001000 42\n" + "\n".join(rows) + "\nEND\n", encoding="ascii")
            self.assertIsNone(backend.read_live_memory_response(path, 1, 0x1000))
            cycle, regions = backend.read_live_memory_response(path, 2, 0x1000)
            self.assertEqual(cycle, 42)
            self.assertEqual(regions, {"00001001:live": b"ABC"})
            path.write_text("00000002 00001000 42\n41\n", encoding="ascii")
            self.assertIsNone(backend.read_live_memory_response(path, 2, 0x1000))

    def test_cycle_recording_is_copied_and_corruption_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "run"
            target = root / "recording"
            source.mkdir()
            target.mkdir()
            self.assertFalse(backend._copy_cycle_recording(source, target))
            with CycleWriter(source / "cycles.dat", 0, {"cpu.eax": "00"}, {"0:RAM": b"A"}) as writer:
                writer.append(1, {"cpu.eax": "01"}, [("0:RAM", 0, b"B")])
            self.assertTrue(backend._copy_cycle_recording(source, target))
            self.assertEqual(CycleReader(target / "cycles.dat").snapshot(1)[1]["0:RAM"], b"B")
            (source / "cycles.dat").write_bytes(b"truncated")
            with self.assertRaises(backend.EmulatorError):
                backend._copy_cycle_recording(source, target)

    def test_live_state_tail_only_exposes_complete_snapshots(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "trace.log"
            path.write_text("INFO\t1\tcpu.eax\t00000001\nINFO\t1\tcapture.com", encoding="utf-8")
            tail = backend.LiveStateTail(path)
            self.assertIsNone(tail.poll())
            with path.open("a", encoding="utf-8") as file:
                file.write("plete\t1\nINFO\t2\tcpu.eax\t00000002\n")
            cycle, fields = tail.poll()
            self.assertEqual(cycle, 1)
            self.assertEqual(fields["cpu.eax"], "00000001")
            with path.open("a", encoding="utf-8") as file:
                file.write("INFO\t2\tcapture.complete\t1\n")
            self.assertEqual(tail.poll()[0], 2)
            self.assertIsNone(tail.poll())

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

    def test_cancel_job_requests_cancellation_and_terminates_process(self):
        request = {"recording_id": "sample", "tb": "tb.sv", "top": "tb",
                   "cycles_per_second": 1, "video_fps": 1, "plusargs": {}}
        runner = backend.Runner()
        job = backend.Job("job", Path("run"), request)
        proc = Mock()
        runner._jobs[job.job_id] = job
        runner._processes[job.job_id] = proc
        with patch.object(backend, "_terminate_process") as terminate:
            self.assertTrue(runner.cancel_job(job.job_id))
        self.assertTrue(job.cancel_requested.is_set())
        terminate.assert_called_once_with(proc)
        self.assertFalse(runner.cancel_job("missing"))

    def test_process_termination_escalates_after_timeout(self):
        proc = Mock()
        proc.pid = 42
        proc.poll.return_value = None
        proc.wait.side_effect = [subprocess.TimeoutExpired("sim", 3), 0]
        with patch.object(backend.os, "name", "posix"), patch.object(backend.os, "killpg") as killpg:
            backend._terminate_process(proc)
        self.assertEqual(
            [call.args for call in killpg.call_args_list],
            [(42, backend.signal.SIGTERM), (42, backend.signal.SIGKILL)],
        )


if __name__ == "__main__":
    unittest.main()
