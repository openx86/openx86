"""Compressed record archives and system-tmp LRU cache behavior."""

import json
import os
import sys
import tempfile
import unittest
import zlib
from pathlib import Path
from unittest.mock import patch

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from emulator import backend
from emulator.backend import archive_path, ensure_record_extracted, list_recordings, load_manifest
from emulator.cycle_recording import CycleWriter
from emulator.record_archive import (
    COMPRESS_LEVEL,
    ArchiveError,
    RecordArchive,
    RecordCache,
    compress_directory,
)


class ArchiveTests(unittest.TestCase):
    def test_members_use_highest_compression_level_and_round_trip(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            stage = root / "stage"
            (stage / "frames").mkdir(parents=True)
            payload = json.dumps({"frames": [{"cycle": index} for index in range(500)]}).encode("utf-8")
            (stage / "manifest.json").write_bytes(payload)
            (stage / "frames" / "vga_0000.png").write_bytes(b"\x89PNG" + bytes(range(256)) * 4)
            archive_file = root / "sample.ox86"
            info = compress_directory(stage, archive_file)

            self.assertEqual(COMPRESS_LEVEL, 9)
            archive = RecordArchive(archive_file)
            self.assertEqual(set(archive.names()), {"manifest.json", "frames/vga_0000.png"})
            self.assertEqual(archive.read("manifest.json"), payload)
            self.assertEqual(archive.read("frames/vga_0000.png"), (stage / "frames" / "vga_0000.png").read_bytes())
            self.assertEqual(info["archive_bytes"], archive_file.stat().st_size)
            with archive_file.open("rb") as handle:
                handle.seek(archive.members["manifest.json"]["offset"])
                packed = handle.read(archive.members["manifest.json"]["packed_size"])
            self.assertEqual(packed, zlib.compress(payload, level=9))

            out = root / "extracted"
            archive.extract_to(out)
            self.assertEqual((out / "manifest.json").read_bytes(), payload)
            self.assertEqual(
                (out / "frames" / "vga_0000.png").read_bytes(),
                (stage / "frames" / "vga_0000.png").read_bytes(),
            )

    def test_corrupt_member_is_rejected(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            stage = root / "stage"
            stage.mkdir()
            (stage / "a.txt").write_bytes(b"hello world")
            archive_file = root / "sample.ox86"
            compress_directory(stage, archive_file)
            archive = RecordArchive(archive_file)
            with archive_file.open("r+b") as handle:
                handle.seek(archive.members["a.txt"]["offset"])
                data = bytearray(handle.read(archive.members["a.txt"]["packed_size"]))
                data[-1] ^= 0xFF
                handle.seek(archive.members["a.txt"]["offset"])
                handle.write(data)
            with self.assertRaises(Exception):
                RecordArchive(archive_file).read("a.txt")

    def test_streaming_extraction_reports_byte_progress(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            stage = root / "stage"
            (stage / "frames").mkdir(parents=True)
            large = bytes(range(256)) * 16384  # 4 MiB pseudo-pattern
            (stage / "cycles.dat").write_bytes(large)
            (stage / "manifest.json").write_bytes(b'{"schema": 2}')
            archive_file = root / "progress.ox86"
            compress_directory(stage, archive_file)
            archive = RecordArchive(archive_file)
            expected_total = len(large) + len(b'{"schema": 2}')

            events = []
            extracted = archive.extract_to(root / "out", progress=lambda d, t, n: events.append((d, t, n)))
            self.assertEqual(extracted, expected_total)
            self.assertEqual((root / "out" / "cycles.dat").read_bytes(), large)
            self.assertTrue(events)
            self.assertEqual(events[0][0], 0)
            self.assertEqual(events[-1][0], expected_total)
            self.assertEqual(events[-1][1], expected_total)
            totals = {event[1] for event in events}
            self.assertEqual(totals, {expected_total})
            done_values = [event[0] for event in events]
            self.assertEqual(done_values, sorted(done_values))

            # Cache.ensure forwards progress on a miss and stays silent on a cache hit.
            cache = RecordCache(root / "cache", max_bytes=10**9, min_tmp_free=0, min_mem_available=0)
            miss_events = []
            cache.ensure("p1", archive, progress=lambda d, t, n: miss_events.append((d, t, n)))
            self.assertTrue(miss_events)
            hit_events = []
            cache.ensure("p1", archive, progress=lambda d, t, n: hit_events.append((d, t, n)))
            self.assertEqual(hit_events, [])

    def test_streaming_extraction_rejects_corrupted_member(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            stage = root / "stage"
            stage.mkdir()
            payload = b"abcdefgh" * 4096
            (stage / "cycles.dat").write_bytes(payload)
            archive_file = root / "bad.ox86"
            compress_directory(stage, archive_file)
            archive = RecordArchive(archive_file)
            # Corrupt the compressed payload bytes; streaming decompression must fail cleanly.
            with archive_file.open("r+b") as handle:
                handle.seek(archive.members["cycles.dat"]["offset"] + 8)
                handle.write(b"\xff\x00\xff\x00\xff\x00\xff\x00")
            with self.assertRaises(ArchiveError):
                RecordArchive(archive_file).extract_to(root / "out")


class CacheTests(unittest.TestCase):
    def test_cache_hit_skips_extraction_and_lru_evicts_oldest_under_pressure(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            cache_root = root / "tmp-cache"
            cache = RecordCache(cache_root, max_bytes=10 * 1024 * 1024,
                                min_tmp_free=0, min_mem_available=0)
            for index, name in enumerate(("first", "second")):
                source = root / f"src_{name}"
                source.mkdir()
                (source / "data.bin").write_bytes(bytes([index]) * 512)
                cache.ensure(name, source)
                cache.cached(name)

            with patch.object(RecordArchive, "extract_to", side_effect=AssertionError("re-extracted")):
                self.assertEqual(cache.cached("first"), cache_root / "first")
                self.assertTrue((cache_root / "first" / "data.bin").is_file())

            # A tight tmp-disk budget triggers LRU eviction of the least recently used entry.
            pressure = RecordCache(cache_root, max_bytes=600, min_tmp_free=0, min_mem_available=0)
            self.assertEqual(pressure._entries["second"].last_access, cache._entries["second"].last_access)
            pressure.evict_if_needed()
            self.assertFalse((cache_root / "second").exists())
            self.assertTrue((cache_root / "first").exists())

            # Memory pressure also evicts old entries.
            mem_pressure = RecordCache(cache_root, max_bytes=10 ** 12, min_tmp_free=0,
                                       min_mem_available=10 ** 15)
            mem_pressure.evict_if_needed()
            self.assertFalse((cache_root / "first").exists())
            self.assertEqual(mem_pressure.stats()["entries"], 0)

    def test_archive_extraction_is_cached_for_backend_recordings(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            stage = root / ".building_demo"
            stage.mkdir()
            (stage / "manifest.json").write_text(json.dumps({
                "id": "demo", "schema": 2, "outputs": {"cycle_recording": "cycles.dat"}
            }), encoding="utf-8")
            (stage / "cycles.dat").write_bytes(b"cycle-bytes")
            cache_root = root / "tmp"
            isolated_cache = RecordCache(cache_root, max_bytes=10 ** 9, min_tmp_free=0, min_mem_available=0)
            with patch.object(backend, "RECORDINGS_DIR", root), \
                 patch.object(backend, "record_cache", isolated_cache):
                compress_directory(stage, archive_path("demo"))
                extracted = ensure_record_extracted("demo")
                self.assertEqual(extracted, cache_root / backend.cache_key("demo"))
                self.assertEqual((extracted / "cycles.dat").read_bytes(), b"cycle-bytes")
                self.assertEqual(load_manifest("demo")["id"], "demo")
                self.assertEqual([row["id"] for row in list_recordings()], ["demo"])
                self.assertTrue(list_recordings()[0]["compressed"])
                # Second open must be a pure cache hit.
                with patch.object(RecordArchive, "extract_to", side_effect=AssertionError("re-extracted")):
                    self.assertEqual(ensure_record_extracted("demo"), extracted)

    def test_build_recording_writes_max_compressed_archive(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            records = root / "records"
            records.mkdir()
            run = root / "run"
            (run / "frames").mkdir(parents=True)
            width, height = 64, 48
            pixels = width * height
            (run / "frames" / "vga_0000.hex").write_text("000\n" * pixels, encoding="ascii")
            (run / "frames.log").write_text(
                f"FRAME\t0\t1000\tchanged\tframes/vga_0000.hex\t525\t1\t{pixels}\t420000\n",
                encoding="utf-8",
            )
            (run / "trace.log").write_text(
                "META\tframe_width\t64\n"
                "META\tframe_height\t48\n"
                "META\tclock_hz\t25000000\n"
                "RUN\t1000\tPASS\tok\n"
                "INFO\t0\tcpu.eflags\t00000046\n"
                "INFO\t0\tcpu.cs.descriptor\t0000ffff00009b0f\n"
                "INFO\t0\tcpu.cs.selector\t0000f000\n",
                encoding="utf-8",
            )
            (run / "sim.log").write_text("PASS cycles=1000\n", encoding="utf-8")
            fields = {"cpu.eflags": "00000046", "cpu.cs.selector": "0000f000"}
            with CycleWriter(run / "cycles.dat", 0, fields, {"00000000:RAM": b"A"}) as writer:
                writer.append(1000, fields)
            isolated_cache = RecordCache(root / "tmp", max_bytes=10 ** 9, min_tmp_free=0, min_mem_available=0)
            with patch.object(backend, "RECORDINGS_DIR", records), \
                 patch.object(backend, "record_cache", isolated_cache):
                manifest = backend.build_recording(run, "synth", {
                    "tb": "tb/example.sv", "top": "example",
                    "cycles_per_second": 1000, "video_fps": 1,
                })
                archive = archive_path("synth")
                self.assertTrue(archive.is_file())
                self.assertFalse((records / "synth").exists())
                self.assertEqual(load_manifest("synth")["id"], "synth")
                self.assertEqual([row["id"] for row in list_recordings()], ["synth"])
                extracted = ensure_record_extracted("synth")
                self.assertEqual((extracted / "cycles.dat").read_bytes(), (run / "cycles.dat").read_bytes())
                archive_obj = RecordArchive(archive)
                with archive.open("rb") as handle:
                    handle.seek(archive_obj.members["cycles.dat"]["offset"])
                    packed = handle.read(archive_obj.members["cycles.dat"]["packed_size"])
                self.assertEqual(packed, zlib.compress((run / "cycles.dat").read_bytes(), level=9))
                self.assertEqual(manifest["outputs"]["cycle_recording"], "cycles.dat")


if __name__ == "__main__":
    unittest.main()
