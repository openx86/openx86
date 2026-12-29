"""Cycle recording checkpoints and exact memory reconstruction."""

import tempfile
import unittest
import sys
import random
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from cycle_recording import CycleReader, CycleWriter, RecordingError


class CycleRecordingTests(unittest.TestCase):
    def test_incremental_seek_undoes_overlapping_writes_and_new_fields(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "cycles.dat"
            with CycleWriter(path, 0, {"cpu.eax": "0"}, {"00000000:RAM": b"abcd"}) as writer:
                writer.append(1, {"cpu.new": "1"}, [("00000000:RAM", 0, b"XY"),
                                                    ("00000000:RAM", 1, b"Z")])
                writer.append(2, {"cpu.eax": "2"}, [("00000000:RAM", 3, b"Q")])
            reader = CycleReader(path)
            self.assertEqual(reader.snapshot(2)[1]["00000000:RAM"], b"XZcQ")
            self.assertEqual(reader.snapshot(1)[1]["00000000:RAM"], b"XZcd")
            fields, regions = reader.snapshot_view(0)
            self.assertNotIn("cpu.new", fields)
            self.assertEqual(bytes(regions["00000000:RAM"]), b"abcd")
            self.assertTrue(regions["00000000:RAM"].readonly)
            self.assertEqual(reader.fields_at(2)["cpu.eax"], "2")

    def test_memory_alias_follows_changes_without_duplicate_storage(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "cycles.dat"
            with CycleWriter(path, 0, {}, {"00000000:RAM": b"AB"},
                             aliases={"01000000:RAM": "00000000:RAM"}) as writer:
                writer.append(1, {}, [("00000000:RAM", 1, b"Z")])
            _, regions = CycleReader(path).snapshot(1)
            self.assertEqual(regions["00000000:RAM"], b"AZ")
            self.assertIs(regions["00000000:RAM"], regions["01000000:RAM"])

    def test_matches_reference_at_every_cycle(self):
        rng = random.Random(19086)
        expected = []
        memory = bytearray(256)
        eax = "0"
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "cycles.dat"
            with CycleWriter(path, 0, {"eax": eax}, {"ram": bytes(memory)}, 17) as writer:
                expected.append((eax, bytes(memory)))
                for cycle in range(1, 100):
                    offset = rng.randrange(len(memory) - 3)
                    data = rng.randbytes(3)
                    memory[offset:offset + 3] = data
                    eax = str(rng.randrange(256))
                    writer.append(cycle, {"eax": eax}, [("ram", offset, data)])
                    expected.append((eax, bytes(memory)))
            reader = CycleReader(path)
            order = list(range(len(expected)))
            rng.shuffle(order)
            for cycle in order:
                fields, regions = reader.snapshot(cycle)
                self.assertEqual((fields["eax"], regions["ram"]), expected[cycle])

    def test_reconstructs_random_cycles_across_checkpoints(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "cycles.dat"
            with CycleWriter(path, 0, {"eax": "00"}, {"ram": bytes(8)}, 3) as writer:
                writer.append(1, {"eax": "01"}, [("ram", 2, b"AB")])
                writer.append(2, {})
                writer.append(3, {"eax": "03"}, [("ram", 3, b"C")])
                writer.append(5, {}, [("ram", 0, b"Z")])
            reader = CycleReader(path)
            for cycle, eax, memory in [
                (5, "03", b"Z\0AC\0\0\0\0"),
                (1, "01", b"\0\0AB\0\0\0\0"),
                (3, "03", b"\0\0AC\0\0\0\0"),
                (4, "03", b"\0\0AC\0\0\0\0"),
                (0, "00", bytes(8)),
            ]:
                fields, regions = reader.snapshot(cycle)
                self.assertEqual(fields["eax"], eax)
                self.assertEqual(regions["ram"], memory)
            with self.assertRaises(RecordingError):
                reader.snapshot(6)

    def test_invalid_write_is_atomic(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "cycles.dat"
            with CycleWriter(path, 0, {"eax": "00"}, {"ram": bytes(2)}) as writer:
                with self.assertRaises(ValueError):
                    writer.append(1, {"eax": "01"}, [("ram", 1, b"AB")])
                writer.append(1, {})
            self.assertEqual(CycleReader(path).snapshot(1)[0]["eax"], "00")

    def test_truncated_block_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "cycles.dat"
            with CycleWriter(path, 0, {}, {"ram": bytes(8)}):
                pass
            path.write_bytes(path.read_bytes()[:-1])
            with self.assertRaises(RecordingError):
                CycleReader(path)


if __name__ == "__main__":
    unittest.main()
