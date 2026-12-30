"""Bit-field tables and segment pairing in the replay register inspector."""

import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from emulator import core
from emulator.register_fields import EFLAGS, BIT_LAYOUTS, bit_columns

try:
    from PyQt5.QtWidgets import QApplication
    from emulator.ui.main_window import MainWindow
    from emulator.ui.theme import palette
except ImportError:
    QApplication = None


class RegisterFieldTests(unittest.TestCase):
    def test_eflags_bit_columns_and_tooltips(self):
        columns = bit_columns(EFLAGS)
        self.assertEqual(len(columns), 32)
        self.assertEqual(columns[0][0], "—")
        self.assertEqual(columns[-1][0], "CF")
        self.assertIn("Carry Flag", columns[-1][1])
        self.assertEqual(columns[18][0], "IOPL1")
        self.assertEqual(columns[19][0], "IOPL0")
        self.assertIn("I/O Privilege Level", columns[18][1])
        self.assertEqual(set(BIT_LAYOUTS), {"cpu.eflags", "cpu.cr0", "cpu.cr4", "cpu.fcw", "cpu.fsw"})
        self.assertEqual(len(bit_columns(BIT_LAYOUTS["cpu.fcw"])), 16)
        self.assertEqual(len(bit_columns(BIT_LAYOUTS["cpu.fsw"])), 16)


@unittest.skipIf(QApplication is None, "PyQt5 is not installed")
class InspectorTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication([])

    def _window(self, root):
        records = root / "records"
        records.mkdir()
        runner = type("Runner", (), {"snapshots": lambda self: [], "active_job": lambda self: None})()
        settings = core.Settings(root / "settings.ini")
        with patch.object(core.backend, "RECORDINGS_DIR", records):
            window = MainWindow(settings, runner, {"python": "test", "toolchain_ok": True})
        window.job_timer.stop()
        return window

    def test_eflags_bit_table_and_segment_rows(self):
        with tempfile.TemporaryDirectory() as directory:
            window = self._window(Path(directory))
            try:
                colors = palette("light")
                fields = {
                    "cpu.eax": "00000001",
                    "cpu.eflags": "00000001",  # CF=1, ZF=0
                    "cpu.cr0": "00000001",     # PE=1
                    "cpu.cs.descriptor": "0000ffff00009b0f",
                    "cpu.cs.selector": "0000f000",
                    "cpu.ds.descriptor": "0000000000000000",
                    "cpu.ds.selector": "00000000",
                }
                window._fill_state_table(fields)

                bit_cards = [
                    window.register_groups_layout.itemAt(i).widget()
                    for i in range(window.register_groups_layout.count())
                    if window.register_groups_layout.itemAt(i).widget() is not None
                    and window.register_groups_layout.itemAt(i).widget().objectName() == "BitFieldCard"
                ]
                self.assertEqual(len(bit_cards), 2)
                self.assertEqual(bit_cards[0].layout().itemAt(0).layout().itemAt(0).widget().text(), "EFLAGS")
                table = bit_cards[0].findChild(type(window.state_full))
                self.assertIsNotNone(table)
                self.assertEqual(table.rowCount(), 2)
                self.assertEqual(table.columnCount(), 32)
                self.assertEqual(table.item(0, 31).text(), "CF")
                self.assertIn("Carry Flag", table.item(0, 31).toolTip())
                self.assertEqual(table.item(1, 31).text(), "1")
                self.assertEqual(table.item(1, 31).foreground().color().name().lower(), colors["bit_one"].lower())
                self.assertEqual(table.item(1, 25).text(), "0")
                self.assertEqual(table.item(1, 25).foreground().color().name().lower(), colors["bit_zero"].lower())

                cs_desc_row = window._register_value_labels["cpu.cs.descriptor"].parentWidget().parentWidget()
                cs_sel_row = window._register_value_labels["cpu.cs.selector"].parentWidget().parentWidget()
                ds_desc_row = window._register_value_labels["cpu.ds.descriptor"].parentWidget().parentWidget()
                self.assertEqual(cs_desc_row, cs_sel_row)
                self.assertNotEqual(cs_desc_row, ds_desc_row)

                # Update only the bits that changed.
                fields["cpu.eflags"] = "00000046"  # PF=1, ZF=1, CF=0
                window._fill_state_table(fields)
                self.assertEqual(table.item(1, 31).text(), "0")
                self.assertEqual(table.item(1, 31).foreground().color().name().lower(), colors["bit_zero"].lower())
                self.assertEqual(table.item(1, 25).text(), "1")
                self.assertEqual(table.item(1, 25).foreground().color().name().lower(), colors["bit_one"].lower())
                self.assertEqual(window._register_value_labels["cpu.eflags"].text(), "00 00 00 46")
            finally:
                window.close()


if __name__ == "__main__":
    unittest.main()
