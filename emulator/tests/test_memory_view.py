"""Address translation must use captured bytes and never perform bus reads."""

import unittest
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from memory_view import MemoryUnavailable, MemoryView, Region, Segment


class MemoryViewTests(unittest.TestCase):
    def test_paged_cross_page_and_absent_page(self):
        memory = bytearray(0x6000)
        memory[0x1000:0x1004] = (0x2001).to_bytes(4, "little")
        memory[0x2000:0x2004] = (0x3001).to_bytes(4, "little")
        memory[0x2004:0x2008] = (0x4001).to_bytes(4, "little")
        memory[0x3FFF] = 0x41
        memory[0x4000] = 0x42
        view = MemoryView([Region(0, bytes(memory))])
        self.assertEqual(view.read_linear(0xFFF, 2, cr0=1 << 31, cr3=0x1000), b"AB")
        with self.assertRaises(MemoryUnavailable):
            view.read_linear(0x2000, 1, cr0=1 << 31, cr3=0x1000)

    def test_segment_limit_and_unmapped_memory(self):
        view = MemoryView([Region(0x100, b"abcd")])
        self.assertEqual(view.read_segmented(Segment(0x100, 3), 1, 2, cr0=0, cr3=0), b"bc")
        with self.assertRaises(MemoryUnavailable):
            view.read_segmented(Segment(0x100, 1), 1, 2, cr0=0, cr3=0)
        with self.assertRaises(MemoryUnavailable):
            view.read_physical(0x104, 1)

    def test_page_size_bit_matches_rtl_and_a20(self):
        directory = bytearray(4096)
        directory[:4] = (0x400081).to_bytes(4, "little")
        page_table = (0x500001).to_bytes(4, "little")
        view = MemoryView([Region(0x1000, bytes(directory)), Region(0x400000, page_table)])
        self.assertEqual(view.linear_to_physical(0x123, cr0=1 << 31, cr3=0x1000, cr4=1 << 4), 0x500123)
        self.assertEqual(view.linear_to_physical(0x123, cr0=1 << 31, cr3=0x1000), 0x500123)
        self.assertEqual(MemoryView([Region(0, b"x")], a20_enabled=False).read_physical(0x100000, 1), b"x")


if __name__ == "__main__":
    unittest.main()
