#!/usr/bin/env python3
"""Exercise FAT12 expansion with an independent mtools filesystem reader."""

from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from scripts.prepare_de2_115_floppy import to_1440k


@unittest.skipUnless(shutil.which("mformat") and shutil.which("mcopy"), "mtools is required")
class FloppyExpansionTest(unittest.TestCase):
    def test_files_survive_and_new_capacity_can_be_used(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            original = root / "original.img"
            expanded = root / "expanded.img"
            source_file = root / "source.bin"
            extra_file = root / "extra.bin"
            extracted = root / "extracted.bin"
            source_data = bytes(range(256)) * 3600
            extra_data = bytes(reversed(range(256))) * 1600
            source_file.write_bytes(source_data)
            extra_file.write_bytes(extra_data)
            subprocess.run(["mformat", "-C", "-f", "1200", "-i", str(original), "::"], check=True)
            subprocess.run(["mcopy", "-i", str(original), str(source_file), "::SOURCE.BIN"], check=True)
            expanded.write_bytes(to_1440k(original.read_bytes()))
            subprocess.run(["mcopy", "-i", str(expanded), "::SOURCE.BIN", str(extracted)], check=True)
            self.assertEqual(extracted.read_bytes(), source_data)
            subprocess.run(["mcopy", "-i", str(expanded), str(extra_file), "::EXTRA.BIN"], check=True)
            extracted.unlink()
            subprocess.run(["mcopy", "-i", str(expanded), "::EXTRA.BIN", str(extracted)], check=True)
            self.assertEqual(extracted.read_bytes(), extra_data)
            self.assertEqual(len(expanded.read_bytes()), 2880 * 512)

    def test_rejects_unknown_or_truncated_image(self):
        with self.assertRaises(ValueError):
            to_1440k(b"\x00" * 512)


if __name__ == "__main__":
    unittest.main()
