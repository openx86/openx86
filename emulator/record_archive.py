#!/usr/bin/env python3
"""Maximum-compression record archives with a system-tmp LRU extraction cache.

Recordings are stored in ``records/<id>.ox86`` as per-member zlib level-9
streams with a compressed index. Opening a recording extracts it once into a
system temporary directory; subsequent opens reuse the extracted files. When
temporary disk space or available system memory runs low, least-recently-used
cache entries are evicted.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import secrets
import shutil
import struct
import tempfile
import threading
import time
import zlib
from collections import OrderedDict
from pathlib import Path
from typing import Any, Callable

# progress(done_bytes, total_bytes, current_member_name) in uncompressed bytes.
ExtractProgress = Callable[[int, int, str], None]

MAGIC = b"OX86REC\x01"
INDEX_HEADER = struct.Struct("<QII")  # index offset, compressed index size, CRC32
COMPRESS_LEVEL = 9
CACHE_DIR_NAME = "openx86-record-cache"
CACHE_MARKER = ".cache_complete"
DEFAULT_MAX_CACHE_BYTES = 2 * 1024 * 1024 * 1024
DEFAULT_MIN_TMP_FREE = 512 * 1024 * 1024
DEFAULT_MIN_MEM_AVAILABLE = 512 * 1024 * 1024
_SAFE_KEY = re.compile(r"[^A-Za-z0-9_.-]+")


class ArchiveError(ValueError):
    """A compressed recording archive is invalid or cannot be extracted."""


def _safe_rel(name: str) -> str:
    text = str(name or "").replace("\\", "/")
    if not text or text.startswith("/") or ":" in text or ".." in text.split("/"):
        raise ArchiveError(f"Unsafe archive member name: {name!r}")
    return text


def _dir_size(path: Path) -> int:
    total = 0
    try:
        for item in path.rglob("*"):
            if item.is_file():
                total += item.stat().st_size
    except OSError:
        pass
    return total


def available_memory_bytes() -> int:
    """Return currently available physical memory, or a large sentinel if unknown."""
    try:
        if os.name == "posix":
            with open("/proc/meminfo", "r", encoding="ascii") as handle:
                for line in handle:
                    if line.startswith("MemAvailable:"):
                        return int(line.split()[1]) * 1024
        elif os.name == "nt":
            import ctypes

            class _MemoryStatusEx(ctypes.Structure):
                _fields_ = [
                    ("dwLength", ctypes.c_ulong),
                    ("dwMemoryLoad", ctypes.c_ulong),
                    ("ullTotalPhys", ctypes.c_ulonglong),
                    ("ullAvailPhys", ctypes.c_ulonglong),
                    ("ullTotalPageFile", ctypes.c_ulonglong),
                    ("ullAvailPageFile", ctypes.c_ulonglong),
                    ("ullTotalVirtual", ctypes.c_ulonglong),
                    ("ullAvailVirtual", ctypes.c_ulonglong),
                    ("ullAvailExtendedVirtual", ctypes.c_ulonglong),
                ]

            status = _MemoryStatusEx()
            status.dwLength = ctypes.sizeof(_MemoryStatusEx)
            if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)):
                return int(status.ullAvailPhys)
    except (OSError, ValueError, AttributeError):
        pass
    return 1 << 62


def compress_directory(source_dir: Path, archive_path: Path) -> dict[str, Any]:
    """Compress every file in ``source_dir`` at level 9 into an atomic archive."""
    source_dir = Path(source_dir)
    archive_path = Path(archive_path)
    files = sorted(
        (item for item in source_dir.rglob("*") if item.is_file()),
        key=lambda item: item.relative_to(source_dir).as_posix(),
    )
    tmp_path = archive_path.with_name(
        f".{archive_path.name}.{secrets.token_hex(4)}.tmp"
    )
    members: list[dict[str, Any]] = []
    raw_total = 0
    try:
        with tmp_path.open("wb") as out:
            out.write(MAGIC)
            out.write(b"\0" * INDEX_HEADER.size)
            for item in files:
                rel = item.relative_to(source_dir).as_posix()
                raw = item.read_bytes()
                packed = zlib.compress(raw, COMPRESS_LEVEL)
                offset = out.tell()
                out.write(packed)
                members.append({
                    "name": rel,
                    "offset": offset,
                    "packed_size": len(packed),
                    "raw_size": len(raw),
                    "crc": zlib.crc32(raw),
                })
                raw_total += len(raw)
            index_offset = out.tell()
            index = zlib.compress(
                json.dumps({"version": 1, "members": members}, separators=(",", ":")).encode("utf-8"),
                COMPRESS_LEVEL,
            )
            out.write(index)
            out.seek(len(MAGIC))
            out.write(INDEX_HEADER.pack(index_offset, len(index), zlib.crc32(index)))
            out.flush()
        os.replace(tmp_path, archive_path)
    except Exception:
        tmp_path.unlink(missing_ok=True)
        raise
    return {
        "archive_bytes": archive_path.stat().st_size,
        "raw_bytes": raw_total,
        "files": len(members),
    }


class RecordArchive:
    """Read-only view of a compressed recording archive."""

    def __init__(self, path: Path):
        self.path = Path(path)
        self.members: dict[str, dict[str, Any]] = {}
        try:
            with self.path.open("rb") as handle:
                if handle.read(len(MAGIC)) != MAGIC:
                    raise ArchiveError("Unsupported recording archive")
                header = handle.read(INDEX_HEADER.size)
                if len(header) != INDEX_HEADER.size:
                    raise ArchiveError("Truncated archive index")
                index_offset, index_size, index_crc = INDEX_HEADER.unpack(header)
                size = self.path.stat().st_size
                if index_size > 64 * 1024 * 1024 or index_offset + index_size > size:
                    raise ArchiveError("Archive index is invalid or too large")
                handle.seek(index_offset)
                raw_index = handle.read(index_size)
                if len(raw_index) != index_size or zlib.crc32(raw_index) != index_crc:
                    raise ArchiveError("Archive index checksum mismatch")
                data = json.loads(zlib.decompress(raw_index))
                if data.get("version") != 1 or not isinstance(data.get("members"), list):
                    raise ArchiveError("Unsupported archive index version")
                for member in data["members"]:
                    name = _safe_rel(member["name"])
                    offset = int(member["offset"])
                    packed_size = int(member["packed_size"])
                    raw_size = int(member["raw_size"])
                    if offset < len(MAGIC) + INDEX_HEADER.size or offset + packed_size > index_offset:
                        raise ArchiveError(f"Member outside archive: {name}")
                    self.members[name] = {
                        "name": name,
                        "offset": offset,
                        "packed_size": packed_size,
                        "raw_size": raw_size,
                        "crc": int(member["crc"]),
                    }
        except (OSError, zlib.error, ValueError, KeyError, TypeError) as exc:
            raise ArchiveError(f"Invalid recording archive: {exc}") from exc

    def has(self, name: str) -> bool:
        return _safe_rel(name) in self.members

    def names(self) -> list[str]:
        return sorted(self.members)

    def read(self, name: str) -> bytes:
        rel = _safe_rel(name)
        member = self.members.get(rel)
        if member is None:
            raise ArchiveError(f"Missing archive member: {rel}")
        with self.path.open("rb") as handle:
            handle.seek(member["offset"])
            packed = handle.read(member["packed_size"])
        if len(packed) != member["packed_size"]:
            raise ArchiveError(f"Truncated archive member: {rel}")
        try:
            raw = zlib.decompress(packed)
        except zlib.error as exc:
            raise ArchiveError(f"Cannot decompress {rel}: {exc}") from exc
        if len(raw) != member["raw_size"] or zlib.crc32(raw) != member["crc"]:
            raise ArchiveError(f"Archive member checksum mismatch: {rel}")
        return raw

    def _extract_member(self, handle, member: dict[str, Any], target: Path, on_bytes=None) -> int:
        """Stream one zlib member to disk in chunks, verifying CRC32 and size."""
        rel = member["name"]
        decompressor = zlib.decompressobj()
        remaining = int(member["packed_size"])
        crc = 0
        written = 0
        try:
            handle.seek(int(member["offset"]))
            with target.open("wb") as out:
                while remaining > 0:
                    packed = handle.read(min(256 * 1024, remaining))
                    if not packed:
                        raise ArchiveError(f"Truncated archive member: {rel}")
                    remaining -= len(packed)
                    raw = decompressor.decompress(packed)
                    if raw:
                        out.write(raw)
                        crc = zlib.crc32(raw, crc)
                        written += len(raw)
                        if on_bytes is not None:
                            on_bytes(len(raw))
                tail = decompressor.flush()
                if tail:
                    out.write(tail)
                    crc = zlib.crc32(tail, crc)
                    written += len(tail)
                    if on_bytes is not None:
                        on_bytes(len(tail))
        except zlib.error as exc:
            target.unlink(missing_ok=True)
            raise ArchiveError(f"Cannot decompress {rel}: {exc}") from exc
        if written != int(member["raw_size"]) or (crc & 0xFFFFFFFF) != int(member["crc"]):
            target.unlink(missing_ok=True)
            raise ArchiveError(f"Archive member checksum mismatch: {rel}")
        return written

    def extract_to(self, dest: Path, progress: ExtractProgress | None = None) -> int:
        """Extract all members to ``dest`` and optionally report byte progress.

        ``progress`` is invoked with ``(done_bytes, total_bytes, member_name)`` on the
        calling thread, roughly every 50 ms, plus once at start and once at completion.
        """
        dest = Path(dest)
        dest.mkdir(parents=True, exist_ok=True)
        names = self.names()
        total_bytes = sum(max(0, int(self.members[name]["raw_size"])) for name in names)
        done = 0
        last_emit = 0.0

        def emit(force: bool, name: str) -> None:
            nonlocal last_emit
            now = time.monotonic()
            if force or now - last_emit >= 0.05:
                last_emit = now
                progress(done, total_bytes, name)

        if progress is not None:
            emit(True, names[0] if names else "")
        with self.path.open("rb") as handle:
            for rel in names:
                target = dest / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                if progress is not None:
                    emit(True, rel)

                def on_bytes(count: int, _name: str = rel) -> None:
                    nonlocal done
                    done += count
                    if progress is not None:
                        emit(False, _name)

                self._extract_member(handle, self.members[rel], target, on_bytes)
        if progress is not None:
            emit(True, "")
        return done


class _CacheEntry:
    __slots__ = ("key", "path", "size", "last_access")

    def __init__(self, key: str, path: Path, size: int, last_access: float):
        self.key = key
        self.path = path
        self.size = size
        self.last_access = last_access


class RecordCache:
    """Thread-safe LRU cache of extracted recordings in the system tmp folder."""

    def __init__(
        self,
        root: Path | None = None,
        max_bytes: int | None = None,
        min_tmp_free: int | None = None,
        min_mem_available: int | None = None,
    ):
        self.root = Path(root) if root is not None else Path(tempfile.gettempdir()) / CACHE_DIR_NAME
        self.max_bytes = max_bytes if max_bytes is not None else int(
            os.environ.get("OPENX86_CACHE_MAX_BYTES", DEFAULT_MAX_CACHE_BYTES)
        )
        self.min_tmp_free = min_tmp_free if min_tmp_free is not None else int(
            os.environ.get("OPENX86_CACHE_MIN_TMP_FREE", DEFAULT_MIN_TMP_FREE)
        )
        self.min_mem_available = min_mem_available if min_mem_available is not None else int(
            os.environ.get("OPENX86_CACHE_MIN_MEM_AVAILABLE", DEFAULT_MIN_MEM_AVAILABLE)
        )
        self._lock = threading.RLock()
        self._entries: OrderedDict[str, _CacheEntry] = OrderedDict()
        self._last_access_ns = 0
        self._scan_existing()

    @staticmethod
    def key_for(records_dir: Path, rec_id: str) -> str:
        digest = hashlib.sha1(str(Path(records_dir).resolve()).encode("utf-8")).hexdigest()[:10]
        return f"{digest}_{_SAFE_KEY.sub('_', str(rec_id))}"

    def _marker_path(self, cache_dir: Path) -> Path:
        return cache_dir / CACHE_MARKER

    def _read_marker(self, cache_dir: Path) -> dict[str, Any] | None:
        try:
            data = json.loads(self._marker_path(cache_dir).read_text(encoding="utf-8"))
            return data if isinstance(data, dict) and "size" in data else None
        except (OSError, ValueError):
            return None

    def _write_marker(self, cache_dir: Path, size: int) -> float:
        marker = self._marker_path(cache_dir)
        self._last_access_ns = max(time.time_ns(), self._last_access_ns + 1)
        now = self._last_access_ns / 1_000_000_000
        marker.write_text(
            json.dumps({"size": size, "accessed_ns": self._last_access_ns}), encoding="utf-8"
        )
        os.utime(marker, (now, now))
        return now

    def _scan_existing(self) -> None:
        try:
            self.root.mkdir(parents=True, exist_ok=True)
            candidates = []
            for item in self.root.iterdir():
                if item.name.startswith(".staging_") and item.is_dir():
                    shutil.rmtree(item, ignore_errors=True)
                    continue
                if item.name.startswith(".") or not item.is_dir():
                    continue
                marker = self._read_marker(item)
                if marker is None:
                    shutil.rmtree(item, ignore_errors=True)
                    continue
                accessed_ns = int(marker.get("accessed_ns", 0))
                if not accessed_ns:
                    accessed_ns = int(self._marker_path(item).stat().st_mtime_ns)
                self._last_access_ns = max(self._last_access_ns, accessed_ns)
                candidates.append((accessed_ns, item.name, int(marker["size"])))
        except OSError:
            return
        for accessed_ns, key, size in sorted(candidates):
            self._entries[key] = _CacheEntry(key, self.root / key, size, accessed_ns / 1_000_000_000)

    def _tmp_free(self) -> int:
        try:
            self.root.mkdir(parents=True, exist_ok=True)
            return int(shutil.disk_usage(self.root).free)
        except OSError:
            return 1 << 62

    def _total_bytes(self) -> int:
        return sum(entry.size for entry in self._entries.values())

    def _under_pressure(self) -> bool:
        return (
            self._tmp_free() < self.min_tmp_free
            or available_memory_bytes() < self.min_mem_available
            or self._total_bytes() > self.max_bytes
        )

    def evict_if_needed(self, protect: str | None = None) -> int:
        """Evict least-recently-used entries until resource pressure is relieved."""
        removed = 0
        with self._lock:
            while self._entries and self._under_pressure():
                oldest_key = next(iter(self._entries))
                if oldest_key == protect and len(self._entries) == 1:
                    break
                if oldest_key == protect:
                    self._entries.move_to_end(oldest_key)
                    continue
                entry = self._entries.popitem(last=False)[1]
                shutil.rmtree(entry.path, ignore_errors=True)
                removed += 1
        return removed

    def cached(self, key: str) -> Path | None:
        """Return an already-extracted directory without decompressing anything."""
        with self._lock:
            entry = self._entries.get(key)
            if entry is None or not self._marker_path(entry.path).is_file():
                if entry is not None:
                    self._entries.pop(key, None)
                return None
            try:
                entry.last_access = self._write_marker(entry.path, entry.size)
            except OSError:
                pass
            self._entries.move_to_end(key)
            return entry.path

    def ensure(
        self,
        key: str,
        source: Path | RecordArchive,
        progress: ExtractProgress | None = None,
    ) -> Path:
        """Return the extracted cache directory, decompressing/copying only on a miss.

        ``progress`` is only reported on a cache miss (actual decompression work).
        """
        with self._lock:
            cached = self.cached(key)
            if cached is not None:
                return cached
            self.evict_if_needed()
            try:
                self.root.mkdir(parents=True, exist_ok=True)
            except OSError as exc:
                raise ArchiveError(f"Cannot create cache directory {self.root}: {exc}") from exc
            staging = self.root / f".staging_{key}_{secrets.token_hex(3)}"
            target = self.root / key
            try:
                if isinstance(source, RecordArchive):
                    source.extract_to(staging, progress=progress)
                else:
                    source = Path(source)
                    shutil.copytree(source, staging)
                size = _dir_size(staging)
                last_access = self._write_marker(staging, size)
                if target.exists():
                    shutil.rmtree(target)
                os.replace(staging, target)
            except Exception:
                shutil.rmtree(staging, ignore_errors=True)
                raise
            self._entries[key] = _CacheEntry(key, target, size, last_access)
            self._entries.move_to_end(key)
            self.evict_if_needed(protect=key)
            return target

    def invalidate(self, key: str) -> None:
        with self._lock:
            entry = self._entries.pop(key, None)
            path = entry.path if entry is not None else self.root / key
            shutil.rmtree(path, ignore_errors=True)

    def clear(self) -> None:
        with self._lock:
            for entry in self._entries.values():
                shutil.rmtree(entry.path, ignore_errors=True)
            self._entries.clear()

    def stats(self) -> dict[str, Any]:
        with self._lock:
            return {
                "root": str(self.root),
                "entries": len(self._entries),
                "bytes": self._total_bytes(),
                "max_bytes": self.max_bytes,
                "tmp_free": self._tmp_free(),
                "min_tmp_free": self.min_tmp_free,
                "mem_available": available_memory_bytes(),
                "min_mem_available": self.min_mem_available,
            }
