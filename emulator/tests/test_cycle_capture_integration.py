"""Compile a small DPI producer and read its output with the real replay code."""

import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from cycle_recording import CycleReader


SOURCE = r'''
module cycle_capture_fixture;
    import emu_cycle_capture_pkg::*;
    logic [8191: 0] state;
    logic [7: 0] vram [0: 3];
    string output_path;
    int ok;
    initial begin
        if (!$value$plusargs("OUTPUT=%s", output_path)) $fatal(1, "missing output path");
        state = '0;
        state[31: 0] = 32'h1234_5678;
        state[111: 32] = 80'h1234_5678_9abc_def0_1234;
        vram[0] = 8'h41;
        vram[1] = 8'h42;
        vram[2] = 8'h43;
        vram[3] = 8'h44;
        ok = emu_cycle_begin_vga(output_path, "vga.mode:1\ncpu.st0:3\n", state, vram);
        if (!ok) $fatal(1, "begin failed");
        vram[1] = 8'h5a;
        ok = emu_cycle_write(1, 1, 1, 32'h5a);
        if (!ok) $fatal(1, "write failed");
        state[31: 0] = 32'h89ab_cdef;
        ok = emu_cycle_advance(1, state);
        if (!ok) $fatal(1, "cycle 1 failed");
        vram[0] = 8'h51;
        vram[3] = 8'h52;
        ok = emu_cycle_replace_vram(vram);
        if (!ok) $fatal(1, "replace failed");
        ok = emu_cycle_advance(2, state);
        if (!ok) $fatal(1, "cycle 2 failed");
        ok = emu_cycle_advance(3, state);
        if (!ok) $fatal(1, "cycle 3 failed");
        ok = emu_cycle_end();
        if (!ok) $fatal(1, "end failed");
        $display("PASS cycle_capture_fixture");
        $finish;
    end
endmodule
'''

SOC_SOURCE = r'''
module cycle_capture_soc_fixture;
    import emu_cycle_capture_pkg::*;
    logic [8191: 0] state;
    logic [31: 0] ram [0: 3];
    logic [7: 0] vram [0: 3];
    logic [7: 0] rom [0: 131071];
    logic [7: 0] shadow [0: 131071];
    logic [131071: 0] valid;
    string output_path;
    int ok;
    initial begin
        if (!$value$plusargs("OUTPUT=%s", output_path)) $fatal(1, "missing output path");
        state = '0;
        state[31: 0] = 32'h1234_5678;
        ram[0] = 32'h4433_2211;
        ram[1] = 32'h8877_6655;
        ram[2] = 32'h0000_0000;
        ram[3] = 32'h0000_0000;
        vram[0] = 8'h41;
        vram[1] = 8'h42;
        vram[2] = 8'h43;
        vram[3] = 8'h44;
        for (int i = 0; i < 131072; i++) begin
            rom[i] = 8'hff;
            shadow[i] = 8'h00;
        end
        shadow[7] = 8'h33;
        valid = '0;
        valid[7] = 1'b1;
        ok = emu_cycle_begin_soc(output_path, "cpu.eax:1\n", state, ram, vram, rom, shadow, valid, 1'b1);
        if (!ok) $fatal(1, "begin failed");
        ok = emu_cycle_write(0, 0, 4, 32'haabb_ccdd);
        if (!ok) $fatal(1, "ram write failed");
        ok = emu_cycle_write(1, 1, 1, 32'h5a);
        if (!ok) $fatal(1, "vram write failed");
        ok = emu_cycle_write(2, 131070, 4, 32'h8877_6655);
        if (!ok) $fatal(1, "bios write failed");
        ok = emu_cycle_advance(1, state);
        if (!ok) $fatal(1, "cycle 1 failed");
        ok = emu_cycle_reset_bios();
        if (!ok) $fatal(1, "bios reset failed");
        ok = emu_cycle_advance(2, state);
        if (!ok) $fatal(1, "cycle 2 failed");
        ok = emu_cycle_end();
        if (!ok) $fatal(1, "end failed");
        $display("PASS cycle_capture_soc_fixture");
        $finish;
    end
endmodule
'''


@unittest.skipUnless(os.environ.get("OPENX86_RUN_DPI_TESTS") == "1", "DPI integration is opt-in")
class CycleCaptureIntegrationTests(unittest.TestCase):
    def _compile(self, root, source, top):
        emulator = Path(__file__).resolve().parents[1]
        fixture = root / "fixture.sv"
        fixture.write_text(source, encoding="utf-8")
        obj = root / "obj"
        compile_result = subprocess.run(
            ["verilator", "--binary", "--timing", "-Wno-fatal", "--top-module", top,
             "--Mdir", str(obj), str(emulator / "rtl" / "emu_cycle_capture_pkg.sv"), str(fixture),
             str(emulator / "capture" / "emu_cycle_capture.cpp"), "-LDFLAGS", "-lz"],
            capture_output=True, text=True, check=False,
        )
        self.assertEqual(compile_result.returncode, 0, compile_result.stdout + compile_result.stderr)
        return obj / f"V{top}"

    def test_verilator_producer_and_python_reader(self):
        with tempfile.TemporaryDirectory(prefix="openx86_cycle_dpi_") as directory:
            root = Path(directory)
            executable = self._compile(root, SOURCE, "cycle_capture_fixture")
            path = root / "cycles.dat"
            env = dict(os.environ, OPENX86_CAPTURE_CHECKPOINT_CYCLES="2")
            run = subprocess.run([str(executable), f"+OUTPUT={path}"],
                                 capture_output=True, text=True, env=env, check=False)
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            self.assertIn("PASS cycle_capture_fixture", run.stdout)
            reader = CycleReader(path)
            fields0, memory0 = reader.snapshot(0)
            fields1, memory1 = reader.snapshot(1)
            fields2, memory2 = reader.snapshot(2)
            fields3, memory3 = reader.snapshot(3)
            self.assertEqual(fields0["cpu.st0"], "123456789abcdef01234")
            self.assertEqual(fields1["vga.mode"], "89abcdef")
            self.assertEqual(memory0["000A0000:VRAM"], b"ABCD")
            self.assertEqual(memory1["000A0000:VRAM"], b"AZCD")
            self.assertEqual(memory2["000A0000:VRAM"], b"QZCR")
            self.assertEqual((fields2, memory2), (fields3, memory3))
            if Path("/dev/full").exists():
                failed = subprocess.run([str(executable), "+OUTPUT=/dev/full"], cwd=root,
                                        capture_output=True, text=True, env=env, check=False)
                self.assertNotEqual(failed.returncode, 0)
                self.assertIn("cannot write cycle", failed.stderr)

    def test_soc_ram_vram_bios_aliases_and_reset(self):
        with tempfile.TemporaryDirectory(prefix="openx86_cycle_soc_") as directory:
            root = Path(directory)
            source = SOC_SOURCE.replace("logic [31: 0] ram [0: 3]", "logic [31: 0] ram [0: 4194303]")
            executable = self._compile(root, source, "cycle_capture_soc_fixture")
            path = root / "cycles.dat"
            run = subprocess.run([str(executable), f"+OUTPUT={path}"],
                                 capture_output=True, text=True, check=False)
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            reader = CycleReader(path)
            self.assertEqual(len(reader.blocks), 1)
            _, initial = reader.snapshot(0)
            _, changed = reader.snapshot(1)
            _, reset = reader.snapshot(2)
            self.assertEqual(initial["00000000:RAM"][:4], bytes.fromhex("11223344"))
            self.assertEqual(changed["01000000:RAM"][:4], bytes.fromhex("ddccbbaa"))
            self.assertEqual(changed["000A0000:VRAM"], b"AZCD")
            self.assertEqual(initial["000C0000:BIOS"][7], 0x33)
            self.assertEqual(changed["000E0000:BIOS"][:2], bytes.fromhex("7788"))
            self.assertEqual(changed["FFFE0000:BIOS"][-2:], bytes.fromhex("5566"))
            self.assertEqual(reset["000C0000:BIOS"][7], 0xff)
            self.assertEqual(reset["000E0000:BIOS"][:2], b"\xff\xff")


if __name__ == "__main__":
    unittest.main()
