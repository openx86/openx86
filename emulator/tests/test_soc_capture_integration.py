"""Compare cycle replay with actual SoC backing-store writes under Verilator."""

import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from cycle_recording import CycleReader


@unittest.skipUnless(os.environ.get("OPENX86_RUN_SOC_CAPTURE_TESTS") == "1", "SoC capture integration is opt-in")
class SocCaptureIntegrationTests(unittest.TestCase):
    def test_actual_writes_and_reset_match_cycle_replay(self):
        root = Path(__file__).resolve().parents[2]
        with tempfile.TemporaryDirectory(prefix="openx86_soc_capture_") as directory:
            run_dir = Path(directory)
            (run_dir / "frames").mkdir()
            env = dict(os.environ, OPENX86_CAPTURE_CHECKPOINT_CYCLES="4096")
            run = subprocess.run(
                ["./scripts/sim_tb_verilator.sh", "--tb", "emulator/tb/emu_soc_platform_tb.sv",
                 "--top", "emu_soc_platform_tb", "--", f"+EMU_RUN_DIR={run_dir}", "+EMU_CYCLE_RECORD=1"],
                cwd=root, capture_output=True, text=True, env=env, check=False,
            )
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            self.assertIn("PASS emu_soc_platform_tb", run.stdout)
            match = re.search(r"CAPTURE_MARK vga_bios=(\d+) ram=(\d+) dma=(\d+) reset=(\d+)", run.stdout)
            self.assertIsNotNone(match, run.stdout)
            vga_cycle, ram_cycle, dma_cycle, reset_cycle = map(int, match.groups())
            reader = CycleReader(run_dir / "cycles.dat")
            self.assertEqual(reader.blocks[0][0], 0)
            self.assertGreaterEqual(reader.blocks[-1][1], reset_cycle)
            _, before = reader.snapshot(0)
            _, vga = reader.snapshot(vga_cycle)
            _, ram = reader.snapshot(ram_cycle)
            _, dma = reader.snapshot(dma_cycle)
            reset_fields, reset = reader.snapshot(reset_cycle)
            self.assertEqual((before["000A0000:VRAM"][0x12], before["000A0000:VRAM"][0x34]), (0, 0))
            self.assertEqual((vga["000A0000:VRAM"][0x12], vga["000A0000:VRAM"][0x34]), (0x5a, 0xa5))
            self.assertEqual(vga["000C0000:BIOS"][-2:] + vga["000C0000:BIOS"][:2], bytes.fromhex("55667788"))
            _, partial_bios = reader.snapshot(vga_cycle + 1)
            self.assertEqual(partial_bios["000C0000:BIOS"][:2], bytes.fromhex("ef88"))
            self.assertEqual(ram["00000000:RAM"][0x100:0x108], bytes.fromhex("0000bbaaddcc0000"))
            self.assertEqual(ram["01000000:RAM"][0x100:0x108], bytes.fromhex("0000bbaaddcc0000"))
            self.assertEqual(dma["00000000:RAM"][0x200:0x204], bytes.fromhex("00c70000"))
            self.assertEqual(reset["000E0000:BIOS"][-2:] + reset["000E0000:BIOS"][:2], bytes.fromhex("11223344"))
            self.assertEqual(reset_fields["cpu.reset_n"], "00000000")
            oracle = re.findall(r"CAPTURE_ORACLE ram (\d+) ([0-9a-f]+) ([0-9a-f]+)", run.stdout)
            self.assertEqual(len(oracle), 3, run.stdout)
            for cycle_text, offset_text, value_text in oracle:
                cycle = int(cycle_text)
                offset = int(offset_text, 16)
                expected = int(value_text, 16).to_bytes(4, "little")
                actual = reader.snapshot(cycle)[1]["00000000:RAM"][offset:offset + 4]
                self.assertEqual(actual, expected, f"RAM mismatch at cycle {cycle}")
                previous = reader.snapshot(cycle - 1)[1]["00000000:RAM"][offset:offset + 4]
                self.assertNotEqual(previous, expected, f"RAM change appeared too early at cycle {cycle}")


if __name__ == "__main__":
    unittest.main()
