"""Compressed, indexed cycle snapshots for the emulator's recording pipeline.

Each independently compressed block begins with a full checkpoint. Subsequent
entries contain only changed fields and memory writes. The reader scans block
headers, not payloads, to construct an index and reconstructs just one block.
"""

from __future__ import annotations

import base64
import bisect
import json
import struct
import zlib
from pathlib import Path
from typing import BinaryIO, Mapping, Sequence

MAGIC = b"OX86CYC\x01"
HEADER = struct.Struct("<QQIII")  # first cycle, last cycle, compressed, raw, CRC
MAX_BLOCK = 512 * 1024 * 1024


class RecordingError(ValueError):
    """A cycle recording is incomplete, invalid, or cannot represent a request."""


def _encode(data: bytes | bytearray) -> str:
    return base64.b64encode(data).decode("ascii")


def _decode(data: str) -> bytes:
    return base64.b64decode(data, validate=True)


class CycleWriter:
    """Write an initial snapshot followed by ordered, non-overlapping cycles."""

    def __init__(self, path: Path, cycle: int, fields: Mapping[str, str],
                 regions: Mapping[str, bytes], checkpoint_cycles: int = 4096,
                 aliases: Mapping[str, str] | None = None):
        if cycle < 0 or checkpoint_cycles < 1:
            raise ValueError("Invalid initial cycle or checkpoint interval")
        self.aliases = dict(aliases or {})
        if any(alias in regions or target not in regions for alias, target in self.aliases.items()):
            raise ValueError("Invalid memory region alias")
        self.file: BinaryIO = Path(path).open("xb")
        self.file.write(MAGIC)
        self.fields = dict(fields)
        self.regions = {name: bytearray(data) for name, data in regions.items()}
        self.cycle = cycle
        self.checkpoint_cycles = checkpoint_cycles
        self.block_start = cycle
        self.entries = [self._checkpoint(cycle)]
        self.closed = False

    def _checkpoint(self, cycle: int) -> dict:
        return {"cycle": cycle, "fields": dict(self.fields),
                "regions": {name: _encode(data) for name, data in self.regions.items()},
                "aliases": self.aliases}

    def append(self, cycle: int, fields: Mapping[str, str],
               writes: Sequence[tuple[str, int, bytes]] = ()) -> None:
        if self.closed or cycle <= self.cycle:
            raise ValueError("Cycles must be strictly increasing")
        changes = {key: value for key, value in fields.items() if self.fields.get(key) != value}
        encoded_writes = []
        for name, offset, data in writes:
            if name not in self.regions or offset < 0 or offset + len(data) > len(self.regions[name]):
                raise ValueError("Memory write outside recorded region")
            encoded_writes.append((name, offset, bytes(data)))
        if cycle - self.block_start >= self.checkpoint_cycles:
            self._flush(last_cycle=cycle - 1)
            self.block_start = cycle
            self.fields.update(changes)
            for name, offset, data in encoded_writes:
                self.regions[name][offset:offset + len(data)] = data
            self.entries = [self._checkpoint(cycle)]
        else:
            self.fields.update(changes)
            for name, offset, data in encoded_writes:
                self.regions[name][offset:offset + len(data)] = data
            if changes or encoded_writes:
                self.entries.append({"cycle": cycle, "fields": changes,
                                     "writes": [[name, offset, _encode(data)]
                                                for name, offset, data in encoded_writes]})
        self.cycle = cycle

    def _flush(self, last_cycle: int | None = None) -> None:
        raw = json.dumps(self.entries, separators=(",", ":"), ensure_ascii=True).encode("ascii")
        packed = zlib.compress(raw, level=9)
        end = self.cycle if last_cycle is None else last_cycle
        self.file.write(HEADER.pack(self.block_start, end, len(packed), len(raw), zlib.crc32(raw)))
        self.file.write(packed)
        self.file.flush()

    def close(self) -> None:
        if not self.closed:
            try:
                self._flush()
            finally:
                self.closed = True
                self.file.close()

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc, tb):
        if exc_type is None:
            self.close()
        else:
            self.closed = True
            self.file.close()


class CycleReader:
    """Reconstruct a recorded cycle without loading the entire recording."""

    def __init__(self, path: Path):
        self.path = Path(path)
        self.blocks = []
        with self.path.open("rb") as file:
            if file.read(len(MAGIC)) != MAGIC:
                raise RecordingError("Unsupported cycle recording")
            size = self.path.stat().st_size
            while file.tell() < size:
                header = file.read(HEADER.size)
                if len(header) != HEADER.size:
                    raise RecordingError("Truncated block header")
                first, last, packed_size, raw_size, checksum = HEADER.unpack(header)
                if (first > last or packed_size > MAX_BLOCK or raw_size > MAX_BLOCK or
                        file.tell() + packed_size > size or
                        (self.blocks and first <= self.blocks[-1][1])):
                    raise RecordingError("Invalid or truncated recording block")
                self.blocks.append((first, last, file.tell(), packed_size, raw_size, checksum))
                file.seek(packed_size, 1)
        if not self.blocks:
            raise RecordingError("Recording contains no complete blocks")
        self.starts = [block[0] for block in self.blocks]
        self._block_index = -1
        self._cycle = -1
        self._entries: list[dict] = []
        self._cursor = 0
        self._fields: dict[str, str] = {}
        self._regions: dict[str, bytearray] = {}
        self._aliases: dict[str, str] = {}
        self._undo: list[tuple[int, list, list]] = []

    def _load_block(self, index: int) -> None:
        first, _, offset, packed_size, raw_size, checksum = self.blocks[index]
        try:
            with self.path.open("rb") as file:
                file.seek(offset)
                raw = zlib.decompress(file.read(packed_size))
            if len(raw) != raw_size or zlib.crc32(raw) != checksum:
                raise RecordingError("Recording block checksum mismatch")
            entries = json.loads(raw)
            base = entries[0]
            if base["cycle"] != first:
                raise RecordingError("Invalid checkpoint")
            fields = dict(base["fields"])
            regions = {name: bytearray(_decode(data)) for name, data in base["regions"].items()}
            aliases = base.get("aliases", {})
            if not isinstance(aliases, dict) or any(alias in regions or target not in regions
                                                    for alias, target in aliases.items()):
                raise RecordingError("Invalid memory region alias")
            previous = first
            for entry in entries[1:]:
                if not previous < entry["cycle"] <= self.blocks[index][1]:
                    raise RecordingError("Unordered cycle changes")
                previous = entry["cycle"]
            self._block_index = index
            self._cycle = first
            self._entries = entries[1:]
            self._cursor = 0
            self._fields = fields
            self._regions = regions
            self._aliases = dict(aliases)
            self._undo = []
        except (zlib.error, ValueError, KeyError, IndexError, TypeError) as exc:
            raise RecordingError(f"Invalid recording block: {exc}") from exc

    def _seek(self, cycle: int) -> None:
        index = bisect.bisect_right(self.starts, cycle) - 1
        if index < 0 or cycle > self.blocks[index][1]:
            raise RecordingError("Cycle is outside the recording")
        if index != self._block_index:
            self._load_block(index)
        try:
            while self._undo and self._undo[-1][0] > cycle:
                _, previous_fields, previous_writes = self._undo.pop()
                for name, start, data in reversed(previous_writes):
                    self._regions[name][start:start + len(data)] = data
                for name, existed, value in previous_fields:
                    if existed:
                        self._fields[name] = value
                    else:
                        self._fields.pop(name, None)
                self._cursor -= 1
            while self._cursor < len(self._entries) and self._entries[self._cursor]["cycle"] <= cycle:
                entry = self._entries[self._cursor]
                previous_fields = [(name, name in self._fields, self._fields.get(name)) for name in entry["fields"]]
                previous_writes = []
                decoded_writes = []
                for name, start, data in entry["writes"]:
                    decoded = _decode(data)
                    if name not in self._regions or start < 0 or start + len(decoded) > len(self._regions[name]):
                        raise RecordingError("Invalid recorded memory write")
                    decoded_writes.append((name, start, decoded))
                self._fields.update(entry["fields"])
                for name, start, decoded in decoded_writes:
                    previous_writes.append((name, start, bytes(self._regions[name][start:start + len(decoded)])))
                    self._regions[name][start:start + len(decoded)] = decoded
                self._undo.append((entry["cycle"], previous_fields, previous_writes))
                self._cursor += 1
            self._cycle = cycle
        except (ValueError, KeyError, IndexError, TypeError) as exc:
            raise RecordingError(f"Invalid recording changes: {exc}") from exc

    def fields_at(self, cycle: int) -> dict[str, str]:
        """Return state at a cycle while retaining decoded memory in the cache."""
        self._seek(cycle)
        return dict(self._fields)

    def snapshot_view(self, cycle: int) -> tuple[dict[str, str], dict[str, memoryview]]:
        """Return read-only views valid until the reader is advanced again."""
        self._seek(cycle)
        regions = {name: memoryview(data).toreadonly() for name, data in self._regions.items()}
        result = {alias: regions[target] for alias, target in self._aliases.items()}
        result.update(regions)
        return dict(self._fields), result

    def snapshot(self, cycle: int) -> tuple[dict[str, str], dict[str, bytes]]:
        self._seek(cycle)
        regions = {name: bytes(data) for name, data in self._regions.items()}
        result = {alias: regions[target] for alias, target in self._aliases.items()}
        result.update(regions)
        return dict(self._fields), result
