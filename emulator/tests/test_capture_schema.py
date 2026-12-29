"""Keep cycle capture fields synchronized with the live SoC field list."""

import re
import unittest
from pathlib import Path


class CaptureSchemaTests(unittest.TestCase):
    def test_cycle_schema_contains_all_live_fields_in_order(self):
        root = Path(__file__).resolve().parents[1] / "tb"
        monitor = (root / "emu_soc_platform.sv").read_text(encoding="utf-8")
        schema = (root / "emu_soc_capture_schema.svh").read_text(encoding="utf-8")
        entries = re.findall(r'emu_info\(capture_cycle, "([^"]+)", \$sformatf\("([^"]+)", ([^)]+)\)\);', monitor)
        expected = [(name, 3 if fmt == "%020h" else 2 if fmt == "%016h" else 1)
                    for name, fmt, _ in entries]
        expected.append(("cpu.reset_n", 1))
        actual = [(name, int(width)) for name, width in re.findall(r'"([^"\n]+):([1-3])\\n"', schema)]
        self.assertEqual(actual, expected)
        self.assertLessEqual(sum(width for _, width in actual), 256)


if __name__ == "__main__":
    unittest.main()
