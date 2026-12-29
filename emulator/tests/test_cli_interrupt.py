"""Verify Ctrl+C stops forwarded command-line simulations cleanly."""

import io
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
NATIVE_DIR = ROOT / "emulator"
if str(NATIVE_DIR) not in sys.path:
    sys.path.insert(0, str(NATIVE_DIR))
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

import emulator_cli  # noqa: E402
from emulator import emulator as app  # noqa: E402


class CliInterruptTests(unittest.TestCase):
    def test_ctrl_c_cancels_running_job_and_returns_interrupt_code(self):
        cancelled: list[str] = []

        class FakeJob:
            job_id = "job-test"
            req = {"tb": "tb.sv", "top": "tb"}

            def snapshot(self):
                return {
                    "stage": "Compile",
                    "elapsed_seconds": 0.0,
                    "log_tail": [],
                    "status": "running",
                    "stage_index": 1,
                }

        class FakeRunner:
            def start_job(self, _request):
                return FakeJob()

            def cancel_job(self, job_id):
                cancelled.append(job_id)
                return True

        stderr = io.StringIO()
        with tempfile.TemporaryDirectory() as _directory:
            with patch.object(app.core, "Settings"), \
                    patch.object(app, "_native_cli", return_value=emulator_cli), \
                    patch.object(emulator_cli, "_build_run_request", return_value={}), \
                    patch.object(emulator_cli.backend, "Runner", return_value=FakeRunner()), \
                    patch.object(emulator_cli.time, "sleep", side_effect=KeyboardInterrupt), \
                    redirect_stdout(io.StringIO()), redirect_stderr(stderr):
                result = app.main(["run", "--tb", "tb.sv"])
        self.assertEqual(result, 130)
        self.assertEqual(cancelled, ["job-test"])
        self.assertIn("interrupted", stderr.getvalue())


if __name__ == "__main__":
    unittest.main()
