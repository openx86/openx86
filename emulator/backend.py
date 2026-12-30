#!/usr/bin/env python3
"""OpenX86 emulator backend: run Verilator testbenches, build recordings, encode video."""

from __future__ import annotations

import json
import math
import os
import re
import secrets
import signal
import shlex
import shutil
import subprocess
import threading
import time
from collections import deque
from datetime import datetime
from pathlib import Path
from typing import Any, Callable

try:
    from .cycle_recording import CycleReader, RecordingError
    from .record_archive import ArchiveError, RecordArchive, RecordCache, compress_directory
except ImportError:
    from cycle_recording import CycleReader, RecordingError
    from record_archive import ArchiveError, RecordArchive, RecordCache, compress_directory

NATIVE_DIR = Path(__file__).resolve().parent
ROOT = NATIVE_DIR.parent
EMU_DIR = NATIVE_DIR
GUI_DIR = NATIVE_DIR / "ui"
RECORDINGS_DIR = NATIVE_DIR / "records"
RUNS_DIR = NATIVE_DIR / "runs"
REGISTRY_FILE = NATIVE_DIR / "testbenches.json"
ARCHIVE_SUFFIX = ".ox86"
record_cache = RecordCache()

TOOLCHAIN_TIMEOUT_S = 20
HEX_LINE_LIMIT = 64 * 1024 * 1024

TOP_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
PLUSARG_KEY_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
PLUSARG_VALUE_RE = re.compile(r"^[A-Za-z0-9_./:=+@,\-]{0,512}$")
RECORDING_ID_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$")
PASS_RE = re.compile(r"^PASS(?:\s|:|$)", re.MULTILINE)
FAIL_RE = re.compile(r"(^|\s)FAIL(\s|:|$)|^%Error|%Fatal|Assertion failed", re.IGNORECASE | re.MULTILINE)
SIM_WALL_RE = re.compile(r"\$finish at .*?walltime ([\d.]+) s; speed ([\d.]+) ms/s")
PASS_CYCLES_RE = re.compile(r"cycles=(\d+)")

RGB444_LUT = [
    bytes((((value >> 8) & 0xF) * 17, ((value >> 4) & 0xF) * 17, (value & 0xF) * 17))
    for value in range(4096)
]

_WSL_ROOT_CACHE: str | None = None


class EmulatorError(RuntimeError):
    """User-facing backend error."""


# ---------------------------------------------------------------------------
# Small utilities
# ---------------------------------------------------------------------------


def now_iso() -> str:
    return datetime.now().astimezone().isoformat(timespec="seconds")


def load_registry() -> list[dict[str, Any]]:
    if not REGISTRY_FILE.is_file():
        return []
    try:
        data = json.loads(REGISTRY_FILE.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise EmulatorError(f"Cannot read testbench registry: {exc}") from exc
    return list(data.get("testbenches", []))


def registry_entry(tb_rel: str) -> dict[str, Any] | None:
    for entry in load_registry():
        if entry.get("tb") == tb_rel:
            return entry
    return None


def slugify(text: str, fallback: str = "recording") -> str:
    slug = re.sub(r"[^A-Za-z0-9_.-]+", "_", (text or "").strip()).strip("._-")
    if not slug:
        slug = fallback
    return slug[:64]


def unique_recording_id(base: str) -> str:
    base = slugify(base)
    candidate = base
    index = 2
    while recording_exists(candidate):
        candidate = f"{base}-{index}"
        index += 1
    return candidate


def archive_path(rec_id: str) -> Path:
    return RECORDINGS_DIR / f"{rec_id}{ARCHIVE_SUFFIX}"


def legacy_dir(rec_id: str) -> Path:
    return RECORDINGS_DIR / rec_id


def recording_exists(rec_id: str) -> bool:
    return archive_path(rec_id).exists() or legacy_dir(rec_id).exists()


def record_source(rec_id: str) -> tuple[str, Path] | None:
    """Return the on-disk compressed archive or a legacy uncompressed directory."""
    archive = archive_path(rec_id)
    if archive.is_file():
        return "archive", archive
    directory = legacy_dir(rec_id)
    if directory.is_dir():
        return "directory", directory
    return None


def cache_key(rec_id: str) -> str:
    return RecordCache.key_for(RECORDINGS_DIR, rec_id)


def cached_record_dir(rec_id: str) -> Path | None:
    """Return the extracted tmp directory only when it is already cached."""
    return record_cache.cached(cache_key(rec_id))


def ensure_record_extracted(
    rec_id: str,
    progress: Callable[[int, int, str], None] | None = None,
) -> Path:
    """Extract a recording into the system tmp cache once, then reuse it.

    ``progress(done_bytes, total_bytes, member_name)`` is reported from the calling
    worker thread only when decompression actually happens (not on cache hits).
    """
    source = record_source(rec_id)
    if source is None:
        raise EmulatorError(f"Recording not found: {rec_id}")
    kind, path = source
    try:
        return record_cache.ensure(
            cache_key(rec_id),
            RecordArchive(path) if kind == "archive" else path,
            progress=progress,
        )
    except (ArchiveError, OSError) as exc:
        raise EmulatorError(f"Cannot extract recording {rec_id}: {exc}") from exc


def read_record_member(rec_id: str, rel: str) -> bytes | None:
    """Read a single member without extracting the whole recording."""
    cached = cached_record_dir(rec_id)
    if cached is not None:
        path = cached / rel
        return path.read_bytes() if path.is_file() else None
    source = record_source(rec_id)
    if source is None:
        return None
    kind, path = source
    if kind == "archive":
        archive = RecordArchive(path)
        return archive.read(rel) if archive.has(rel) else None
    member = path / rel
    return member.read_bytes() if member.is_file() else None


def record_has_member(rec_id: str, rel: str) -> bool:
    cached = cached_record_dir(rec_id)
    if cached is not None:
        return (cached / rel).is_file()
    source = record_source(rec_id)
    if source is None:
        return False
    kind, path = source
    return RecordArchive(path).has(rel) if kind == "archive" else (path / rel).is_file()


def delete_recording_files(rec_id: str) -> None:
    record_cache.invalidate(cache_key(rec_id))
    archive = archive_path(rec_id)
    directory = legacy_dir(rec_id)
    if archive.is_file():
        archive.unlink()
    if directory.is_dir():
        shutil.rmtree(directory)


def rename_recording_files(old_id: str, new_id: str) -> None:
    archive = archive_path(old_id)
    directory = legacy_dir(old_id)
    if archive.is_file():
        os.replace(archive, archive_path(new_id))
    elif directory.is_dir():
        os.replace(directory, legacy_dir(new_id))
    record_cache.invalidate(cache_key(old_id))
    record_cache.invalidate(cache_key(new_id))


def file_size(path: Path) -> int:
    try:
        return path.stat().st_size
    except OSError:
        return 0


def dir_size(path: Path) -> int:
    total = 0
    for item in path.rglob("*"):
        if item.is_file():
            total += file_size(item)
    return total


def _toolchain_command(tokens: list[str]) -> list[str]:
    """Build a command that runs the Verilator script inside WSL (Windows host) or bash."""
    if os.name == "nt":
        wsl = shutil.which("wsl.exe") or shutil.which("wsl")
        if not wsl:
            raise EmulatorError(
                "WSL is required on Windows: install WSL2 and Verilator 5.x inside the WSL distro."
            )
        root = _wsl_repo_root(wsl)
        script = f"cd {shlex.quote(root)} && exec {shlex.join(tokens)}"
        return [wsl, "-e", "bash", "-lc", script]
    return ["bash", "-lc", f"cd {shlex.quote(str(ROOT))} && exec {shlex.join(tokens)}"]


def _wsl_repo_root(wsl_exe: str) -> str:
    global _WSL_ROOT_CACHE
    if _WSL_ROOT_CACHE:
        return _WSL_ROOT_CACHE
    try:
        out = subprocess.check_output(
            [wsl_exe, "-e", "wslpath", "-a", "-u", str(ROOT)],
            stderr=subprocess.STDOUT,
            text=True,
            timeout=TOOLCHAIN_TIMEOUT_S,
        ).strip()
        if not out.startswith("/"):
            raise subprocess.SubprocessError(f"wslpath returned {out!r}")
    except (OSError, subprocess.SubprocessError) as exc:
        # wslpath is normally present; fall back to the conventional /mnt/<drive> mapping.
        drive = ROOT.drive.rstrip(":").lower() if ROOT.drive else ""
        if drive:
            parts = ROOT.parts[1:]
            out = "/mnt/" + drive + "/" + "/".join(parts)
        else:
            raise EmulatorError(f"WSL is not usable (wslpath failed): {exc}") from exc
    _WSL_ROOT_CACHE = out
    return out


def probe_toolchain() -> dict[str, Any]:
    """Return host toolchain information; failures are reported, never raised."""
    info: dict[str, Any] = {"mode": "wsl" if os.name == "nt" else "native", "ok": False}
    try:
        cmd = _toolchain_command(["bash", "-lc", "verilator --version; python3 --version"])
        out = subprocess.run(
            cmd, capture_output=True, text=True, timeout=TOOLCHAIN_TIMEOUT_S, encoding="utf-8", errors="replace"
        )
        lines = [line.strip() for line in out.stdout.splitlines() if line.strip()]
        info["ok"] = out.returncode == 0 and any("Verilator" in line for line in lines)
        info["lines"] = lines
        info["python"] = next((line for line in lines if line.startswith("Python")), "")
        info["verilator"] = next((line for line in lines if "Verilator" in line), "")
    except (OSError, subprocess.SubprocessError, EmulatorError) as exc:
        info["error"] = str(exc)
    return info


# ---------------------------------------------------------------------------
# Request validation
# ---------------------------------------------------------------------------


def _normalize_tb_path(raw: str) -> tuple[str, Path]:
    text = str(raw or "").strip().replace("\\", "/")
    if not text:
        raise EmulatorError("Testbench path is required.")
    candidate = Path(text)
    if not candidate.is_absolute():
        candidate = ROOT / candidate
    try:
        resolved = candidate.resolve(strict=True)
    except OSError as exc:
        raise EmulatorError(f"Testbench not found: {text}") from exc
    if resolved.suffix != ".sv" or not resolved.is_file():
        raise EmulatorError(f"Testbench must be a .sv file: {text}")
    try:
        rel = resolved.relative_to(ROOT).as_posix()
    except ValueError as exc:
        raise EmulatorError("Testbench must live inside the repository.") from exc
    return rel, resolved


def _normalize_plusargs(raw: Any) -> dict[str, str]:
    if raw is None:
        return {}
    if isinstance(raw, dict):
        items = list(raw.items())
    elif isinstance(raw, list):
        items = []
        for entry in raw:
            text = str(entry).strip().lstrip("+")
            if not text:
                continue
            key, _, value = text.partition("=")
            items.append((key.strip(), value.strip()))
    else:
        raise EmulatorError("plusargs must be an object or a list of KEY=VALUE strings.")
    result: dict[str, str] = {}
    for key, value in items:
        key = str(key).strip()
        if not key:
            continue
        if not PLUSARG_KEY_RE.match(key):
            raise EmulatorError(f"Invalid plusarg name: {key!r}")
        if key in ("EMU_RUN_DIR", "EMU_CYCLE_RECORD"):
            raise EmulatorError(f"{key} is reserved by the emulator.")
        text = "" if value is None else str(value).strip()
        if not PLUSARG_VALUE_RE.match(text):
            raise EmulatorError(
                f"Invalid value for plusarg {key}: only letters, digits and _ . / : = + @ , - are allowed."
            )
        result[key] = text
    return result


def prepare_run_request(req: dict[str, Any]) -> dict[str, Any]:
    if not isinstance(req, dict):
        raise EmulatorError("Request body must be a JSON object.")
    tb_rel, tb_path = _normalize_tb_path(req.get("tb", ""))
    entry = registry_entry(tb_rel) or {}
    defaults = entry.get("defaults", {}) if isinstance(entry.get("defaults"), dict) else {}

    top_raw = str(req.get("top") or entry.get("top") or tb_path.stem).strip()
    if not TOP_RE.match(top_raw):
        raise EmulatorError(f"Invalid top module name: {top_raw!r}")

    try:
        cps = int(req.get("cycles_per_second", defaults.get("cycles_per_second", 1_000_000)))
    except (TypeError, ValueError) as exc:
        raise EmulatorError("cycles_per_second must be an integer.") from exc
    if cps < 1 or cps > 1_000_000_000_000:
        raise EmulatorError("cycles_per_second must be between 1 and 1,000,000,000,000.")
    try:
        fps = int(req.get("video_fps", defaults.get("video_fps", 12)))
    except (TypeError, ValueError) as exc:
        raise EmulatorError("video_fps must be an integer.") from exc
    if fps < 1 or fps > 60:
        raise EmulatorError("video_fps must be between 1 and 60.")

    plusargs = _normalize_plusargs(req.get("plusargs"))
    name_raw = str(req.get("name") or entry.get("id") or tb_path.stem).strip()
    overwrite = bool(req.get("overwrite", False))
    base_id = slugify(name_raw, fallback=entry.get("id") or tb_path.stem)
    recording_id = base_id if overwrite else unique_recording_id(base_id)

    timing = req.get("vga_timing") or defaults.get("vga_timing")
    if timing is not None and not isinstance(timing, dict):
        raise EmulatorError("vga_timing must be an object when provided.")

    return {
        "tb": tb_rel,
        "tb_path": str(tb_path),
        "top": top_raw,
        "preset_id": entry.get("id"),
        "title": entry.get("name") or tb_path.stem,
        "description": entry.get("description", ""),
        "cycles_per_second": cps,
        "video_fps": fps,
        "plusargs": plusargs,
        "recording_id": recording_id,
        "overwrite": overwrite,
        "vga_timing": timing,
    }


# ---------------------------------------------------------------------------
# Trace / frame parsing
# ---------------------------------------------------------------------------


class LiveStateTail:
    """Read complete, explicitly committed INFO snapshots from a growing trace."""

    def __init__(self, path: Path):
        self.path = path
        self.offset = 0
        self.pending_bytes = b""
        self.pending_cycle = None
        self.pending_fields: dict[str, str] = {}

    def poll(self) -> tuple[int, dict[str, str]] | None:
        try:
            if self.path.stat().st_size < self.offset:
                self.offset = 0
                self.pending_bytes = b""
                self.pending_cycle = None
                self.pending_fields = {}
            with self.path.open("rb") as file:
                file.seek(self.offset)
                chunk = file.read(1024 * 1024)
                self.offset = file.tell()
        except OSError:
            return None
        lines = (self.pending_bytes + chunk).split(b"\n")
        self.pending_bytes = lines.pop()
        if len(self.pending_bytes) > 65536:
            self.pending_bytes = b""
        latest = None
        for line in lines:
            parts = line.decode("utf-8", errors="replace").rstrip("\r").split("\t", 3)
            if len(parts) != 4 or parts[0] != "INFO":
                continue
            try:
                cycle = int(parts[1])
            except ValueError:
                continue
            if cycle != self.pending_cycle:
                self.pending_cycle = cycle
                self.pending_fields = {}
            self.pending_fields[parts[2]] = parts[3]
            if parts[2] == "capture.complete" and parts[3] == "1":
                latest = (cycle, dict(self.pending_fields))
        return latest


def read_live_memory_response(path: Path, request_id: int, start: int) -> tuple[int, dict[str, bytes]] | None:
    """Parse a complete live memory window, rejecting partial or stale writes."""
    try:
        lines = path.read_text(encoding="ascii").splitlines()
        if len(lines) != 258 or lines[-1] != "END":
            return None
        raw_id, raw_start, raw_cycle = lines[0].split()
        if int(raw_id, 16) != request_id or int(raw_start, 16) != start:
            return None
        cycle = int(raw_cycle)
        regions = {}
        begin = None
        data = bytearray()
        for offset, text in enumerate(lines[1:-1] + ["--"]):
            if text == "--":
                if begin is not None:
                    regions[f"{start + begin:08X}:live"] = bytes(data)
                    begin = None
                    data.clear()
            else:
                if len(text) != 2:
                    return None
                value = int(text, 16)
                if begin is None:
                    begin = offset
                data.append(value)
        return cycle, regions
    except (OSError, ValueError, UnicodeError):
        return None


def _trace_lines(path: Path):
    with path.open("r", encoding="utf-8", errors="replace") as stream:
        yield from stream


def parse_trace(path: Path) -> dict[str, Any]:
    if not path.is_file():
        raise EmulatorError(
            "trace.log is missing: the testbench must call emu_trace_open() from emu_trace_pkg."
        )
    meta: dict[str, str] = {}
    marks: list[dict[str, Any]] = []
    info: list[tuple[int, str, str]] = []
    uart: list[tuple[int, int]] = []
    io_events: list[dict[str, Any]] = []
    run: dict[str, Any] | None = None
    for raw in _trace_lines(path):
        raw = raw.rstrip("\r\n")
        if not raw.strip():
            continue
        parts = raw.split("\t")
        tag = parts[0]
        try:
            if tag == "META" and len(parts) >= 3:
                meta[parts[1]] = "\t".join(parts[2:])
            elif tag == "MARK" and len(parts) >= 4:
                marks.append(
                    {
                        "cycle": int(parts[1]),
                        "kind": parts[2],
                        "title": parts[3],
                        "detail": parts[4] if len(parts) > 4 else "",
                        "source": "tb",
                    }
                )
            elif tag == "INFO" and len(parts) >= 4:
                info.append((int(parts[1]), parts[2], "\t".join(parts[3:])))
            elif tag == "UART" and len(parts) >= 3:
                uart.append((int(parts[1]), int(parts[2], 16) & 0xFF))
            elif tag in ("UART_RX", "KEY") and len(parts) >= 3:
                cycle, byte = int(parts[1]), int(parts[2], 16) & 0xFF
                kind = "uart_rx" if tag == "UART_RX" else "ps2_key"
                io_events.append({"cycle": cycle, "kind": kind, "byte": byte})
                marks.append({"cycle": cycle, "kind": kind,
                              "title": "UART Input" if tag == "UART_RX" else "PS/2 Keyboard Input",
                              "detail": f"0x{byte:02X}", "source": "tb"})
            elif tag == "RUN" and len(parts) >= 3:
                run = {
                    "total_cycles": int(parts[1]),
                    "verdict": parts[2],
                    "summary": parts[3] if len(parts) > 3 else "",
                }
        except ValueError:
            continue

    state_map: dict[int, dict[str, str]] = {}
    for cycle, key, value in info:
        state_map.setdefault(cycle, {})[key] = value
    states = [{"cycle": cycle, "fields": fields} for cycle, fields in sorted(state_map.items())]

    # Keep each transmitted byte at its own cycle for precise playback.
    chunks: list[dict[str, Any]] = []
    for cycle, byte in uart:
        if byte == 0x0D:
            continue
        text = "\n" if byte == 0x0A else chr(byte) if 0x20 <= byte <= 0x7E or byte == 0x09 else "."
        chunks.append({"cycle": cycle, "text": text})

    lines: list[dict[str, Any]] = []
    current = ""
    line_cycle = 0
    for cycle, byte in uart:
        if byte == 0x0D:
            continue
        if byte == 0x0A:
            lines.append({"cycle": cycle, "text": current})
            current = ""
            line_cycle = cycle
        elif 0x20 <= byte <= 0x7E or byte == 0x09:
            current += chr(byte)
            line_cycle = cycle
        else:
            current += "."
    if current:
        lines.append({"cycle": line_cycle, "text": current})

    return {
        "meta": meta,
        "marks": marks,
        "states": states,
        "uart": {"chunks": chunks, "lines": lines, "total_chars": len(uart)},
        "io_events": io_events,
        "run": run,
    }


def _resolve_frame_file(run_dir: Path, raw_file: str) -> Path:
    text = raw_file.strip().strip('"')
    candidates: list[Path] = []
    if text:
        p = Path(text)
        if p.is_absolute():
            candidates.append(p)
        candidates.extend([ROOT / text, run_dir / text, run_dir / "frames" / p.name])
        candidates.append(RUNS_DIR / text)
    for cand in candidates:
        if cand.is_file():
            return cand
    raise EmulatorError(f"Recorded frame file not found: {raw_file.strip() or '<empty>'}")


def parse_frames_log(run_dir: Path) -> list[dict[str, Any]]:
    log_path = run_dir / "frames.log"
    if not log_path.is_file():
        raise EmulatorError(
            "frames.log is missing: the testbench must instantiate emu_vga_recorder."
        )
    frames: list[dict[str, Any]] = []
    for raw in log_path.read_text(encoding="utf-8", errors="replace").splitlines():
        if not raw.strip():
            continue
        parts = [part.strip() for part in raw.split("\t")]
        if parts[0] != "FRAME" or len(parts) < 9:
            continue
        try:
            frames.append(
                {
                    "no": int(parts[1]),
                    "end_cycle": int(parts[2]),
                    "changed": parts[3].lower() == "changed",
                    "raw_file": parts[4],
                    "hsync_falls": int(parts[5]),
                    "vsync_falls": int(parts[6]),
                    "pixels": int(parts[7]),
                    "period": int(parts[8]),
                }
            )
        except ValueError:
            continue
    return frames


def read_hex_frame(path: Path, width: int, height: int) -> bytes:
    pixels = width * height
    values: list[int] = []
    with path.open("r", encoding="ascii", errors="replace") as handle:
        for line in handle:
            text = line.strip()
            if text:
                try:
                    values.append(int(text, 16))
                except ValueError:
                    continue
                if len(values) > pixels:
                    break
    if len(values) != pixels:
        raise EmulatorError(f"{path.name}: expected {pixels} pixels, got {len(values)}.")
    data = bytearray()
    for value in values:
        data.extend(RGB444_LUT[value & 0xFFF])
    return bytes(data)


def rgb_bytes_to_pil(data: bytes, width: int, height: int):
    from PIL import Image

    return Image.frombytes("RGB", (width, height), data)


def active_frame_for_cycle(frames: list[dict[str, Any]], cycle: int) -> dict[str, Any] | None:
    active = None
    for frame in frames:
        if frame["start_cycle"] <= cycle:
            active = frame
        else:
            break
    return active


# ---------------------------------------------------------------------------
# Video / GIF export
# ---------------------------------------------------------------------------


def _load_rgb_image(rec_dir: Path, rel_path: str):
    from PIL import Image

    with Image.open(rec_dir / rel_path) as image:
        return image.convert("RGB")


def video_encoder_info() -> dict[str, Any]:
    """Describe the MP4 encoder that export_media will use on this host."""
    info: dict[str, Any] = {"ffmpeg": "", "source": "", "opencv": False}
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg:
        info["ffmpeg"] = ffmpeg
        info["source"] = "PATH"
    else:
        try:  # optional pip package that bundles a static ffmpeg binary
            import imageio_ffmpeg  # type: ignore[import-not-found]

            bundled = imageio_ffmpeg.get_ffmpeg_exe()
            if bundled and Path(bundled).is_file():
                info["ffmpeg"] = bundled
                info["source"] = "imageio-ffmpeg"
        except Exception:
            pass
    try:
        import cv2  # noqa: F401

        info["opencv"] = True
    except Exception:
        pass
    return info


def _run_ffmpeg_pipe(
    ffmpeg: str,
    out_path: Path,
    cycles: list[int],
    image_for,
    fps: int,
    width: int,
    height: int,
    codec_args: list[str],
) -> tuple[bool, str]:
    """Stream raw RGB24 frames into ffmpeg's stdin and return (ok, stderr)."""
    cmd = [
        ffmpeg,
        "-y",
        "-hide_banner",
        "-loglevel",
        "error",
        "-f",
        "rawvideo",
        "-pix_fmt",
        "rgb24",
        "-s",
        f"{width}x{height}",
        "-r",
        str(fps),
        "-i",
        "pipe:0",
        "-an",
    ]
    if width % 2 or height % 2:
        cmd += ["-vf", "pad=ceil(iw/2)*2:ceil(ih/2)*2"]
    cmd += [*codec_args, "-movflags", "+faststart", str(out_path)]
    try:
        proc = subprocess.Popen(
            cmd,
            stdin=subprocess.PIPE,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
        )
    except OSError as exc:
        return False, str(exc)
    broken = ""
    try:
        assert proc.stdin is not None
        for cycle in cycles:
            rgb = image_for(cycle)
            data = rgb.tobytes() if hasattr(rgb, "tobytes") else bytes(rgb)
            proc.stdin.write(data)
        proc.stdin.close()
    except (BrokenPipeError, OSError, AssertionError) as exc:
        broken = str(exc)
        try:
            proc.kill()
        except OSError:
            pass
    finally:
        if proc.stdin is not None and not proc.stdin.closed:
            try:
                proc.stdin.close()
            except OSError:
                pass
    stderr = ""
    if proc.stderr is not None:
        try:
            stderr = proc.stderr.read().decode("utf-8", errors="replace").strip()
        finally:
            proc.stderr.close()
    returncode = proc.wait()
    ok = returncode == 0 and out_path.is_file() and out_path.stat().st_size > 0
    return ok, stderr or broken


def _encode_mp4(
    stage_dir: Path,
    cycles: list[int],
    image_for,
    fps: int,
    width: int,
    height: int,
    warnings: list[str],
) -> str | None:
    """Encode MP4 via ffmpeg (preferred) or OpenCV; return relative output name."""
    out_path = stage_dir / "video.mp4"
    if out_path.exists():
        out_path.unlink()

    encoder = video_encoder_info()
    ffmpeg = encoder.get("ffmpeg")
    ffmpeg_error = ""
    if ffmpeg:
        attempts = (
            [
                "-c:v",
                "libx264",
                "-preset",
                "veryfast",
                "-crf",
                "20",
                "-pix_fmt",
                "yuv420p",
            ],
            ["-c:v", "mpeg4", "-q:v", "4", "-pix_fmt", "yuv420p"],
        )
        errors: list[str] = []
        for codec_args in attempts:
            ok, err = _run_ffmpeg_pipe(
                str(ffmpeg), out_path, cycles, image_for, fps, width, height, codec_args
            )
            if ok:
                return "video.mp4"
            errors.append(err or f"ffmpeg exited with an error ({codec_args[1]})")
            if out_path.exists():
                try:
                    out_path.unlink()
                except OSError:
                    pass
        ffmpeg_error = "; ".join(errors)

    try:
        import cv2
        import numpy as np
    except Exception as exc:  # pragma: no cover - optional dependency
        if ffmpeg_error:
            warnings.append("MP4 export failed with ffmpeg: " + ffmpeg_error)
        elif not ffmpeg:
            warnings.append(f"MP4 export skipped (ffmpeg/OpenCV unavailable): {exc}")
        return None

    writer = cv2.VideoWriter(
        str(out_path),
        cv2.VideoWriter_fourcc(*"mp4v"),
        float(fps),
        (width, height),
    )
    if not writer.isOpened():
        warnings.append("MP4 export skipped: OpenCV mp4v VideoWriter could not be opened.")
        return None
    try:
        for cycle in cycles:
            rgb = np.asarray(image_for(cycle), dtype=np.uint8)
            writer.write(rgb[:, :, ::-1])
    finally:
        writer.release()
    if out_path.is_file() and out_path.stat().st_size > 0:
        return "video.mp4"
    warnings.append("MP4 export failed: output file is empty.")
    return None


def export_media(
    stage_dir: Path,
    frames: list[dict[str, Any]],
    total_cycles: int,
    cps: int,
    fps: int,
    width: int,
    height: int,
    warnings: list[str],
) -> dict[str, str | None]:
    outputs: dict[str, str | None] = {"mp4": None, "gif": None, "poster": None}
    if not frames:
        return outputs

    poster_frame = active_frame_for_cycle(frames, total_cycles) or frames[-1]
    poster_rel = "poster.png"
    shutil.copyfile(stage_dir / poster_frame["image"], stage_dir / poster_rel)
    outputs["poster"] = poster_rel

    duration_s = total_cycles / cps
    image_cache: dict[str, Any] = {}

    def image_for(cycle: int):
        frame = active_frame_for_cycle(frames, cycle) or frames[0]
        path = frame["image"]
        if path not in image_cache:
            image_cache[path] = _load_rgb_image(stage_dir, path)
        return image_cache[path]

    # Animated GIF: one slide per screen change with variable hold duration.
    change_points = sorted(
        {0}
        | {
            int(frame["start_cycle"])
            for frame in frames
            if frame["changed"] and 0 < frame["start_cycle"] < total_cycles
        }
    )
    gif_frames = []
    gif_durations: list[int] = []
    for index, start in enumerate(change_points):
        end = change_points[index + 1] if index + 1 < len(change_points) else total_cycles
        if end <= start:
            continue
        gif_frames.append(image_for(start).copy())
        gif_durations.append(max(20, int(round((end - start) / cps * 1000))))
    if gif_frames:
        try:
            gif_frames[0].save(
                stage_dir / "preview.gif",
                save_all=True,
                append_images=gif_frames[1:],
                duration=gif_durations,
                loop=0,
                optimize=False,
            )
            outputs["gif"] = "preview.gif"
        except Exception as exc:  # pragma: no cover - optional export
            warnings.append(f"GIF export skipped: {exc}")

    # MP4: constant frame rate sampling of the VGA timeline.
    frame_count = max(1, int(math.ceil(duration_s * fps - 1e-9)))
    cycles = [min(total_cycles, int(round(index * cps / fps))) for index in range(frame_count)]
    mp4_name = _encode_mp4(stage_dir, cycles, image_for, fps, width, height, warnings)
    if mp4_name:
        outputs["mp4"] = mp4_name
    return outputs


# ---------------------------------------------------------------------------
# Recording builder
# ---------------------------------------------------------------------------


def _fail_line(log_text: str) -> str:
    for line in log_text.splitlines():
        if re.search(r"%Error|%Fatal|(^|\s)FAIL(\s|:|$)|error:", line, re.IGNORECASE):
            return line.strip()
    lines = [line.strip() for line in log_text.splitlines() if line.strip()]
    return lines[-1] if lines else ""


def _copy_cycle_recording(run_dir: Path, stage_dir: Path) -> bool:
    source = run_dir / "cycles.dat"
    if not source.is_file():
        return False
    try:
        reader = CycleReader(source)
        reader.snapshot(reader.blocks[0][0])
        reader.snapshot(reader.blocks[-1][1])
        shutil.copyfile(source, stage_dir / "cycles.dat")
    except (OSError, RecordingError) as exc:
        raise EmulatorError(f"Cannot save cycle recording: {exc}") from exc
    return True


def _validate_cycle_recording(path: Path, total_cycles: int) -> CycleReader:
    try:
        reader = CycleReader(path)
        if reader.blocks[0][0] != 0 or reader.blocks[-1][1] != total_cycles:
            raise RecordingError("Cycle range does not match the simulation timeline")
        if any(current[0] != previous[1] + 1 for previous, current in zip(reader.blocks, reader.blocks[1:])):
            raise RecordingError("Cycle recording contains a gap")
        reader.snapshot(reader.blocks[0][0])
        reader.snapshot(reader.blocks[-1][1])
        return reader
    except (OSError, RecordingError) as exc:
        raise EmulatorError(f"Cycle recording is missing or invalid: {exc}") from exc


def build_recording(
    run_dir: Path,
    recording_id: str,
    config: dict[str, Any],
    overwrite: bool = False,
) -> dict[str, Any]:
    """Merge trace.log, frames.log, sim.log and raw VGA frames into a recording."""
    if not RECORDING_ID_RE.match(recording_id):
        raise EmulatorError(f"Invalid recording id: {recording_id!r}")
    trace = parse_trace(run_dir / "trace.log")
    raw_frames = parse_frames_log(run_dir)
    meta = trace["meta"]
    width = int(meta.get("frame_width", 640))
    height = int(meta.get("frame_height", 480))
    if width <= 0 or height <= 0 or width * height > 4096 * 4096:
        raise EmulatorError("Invalid frame dimensions in trace metadata.")
    if not raw_frames:
        raise EmulatorError("The simulation produced no complete VGA frames.")

    sim_log_path = run_dir / "sim.log"
    sim_log_text = sim_log_path.read_text(encoding="utf-8", errors="replace") if sim_log_path.is_file() else ""
    pass_match = re.search(r"^PASS\s+(.*)$", sim_log_text, re.MULTILINE)
    pass_line = pass_match.group(0).strip() if pass_match else ""
    total_cycles = 0
    verdict = "PASS"
    run_summary = ""
    if trace["run"]:
        total_cycles = int(trace["run"]["total_cycles"])
        run_summary = trace["run"].get("summary", "")
    if total_cycles <= 0:
        cycle_match = PASS_CYCLES_RE.search(pass_line)
        total_cycles = int(cycle_match.group(1)) if cycle_match else raw_frames[-1]["end_cycle"]
    if not trace["run"]:
        verdict = "PASS" if pass_line else "UNKNOWN"
    elif trace["run"].get("verdict"):
        verdict = str(trace["run"]["verdict"])
    if total_cycles <= 0:
        raise EmulatorError("Simulation ended at cycle 0; nothing to record.")
    _validate_cycle_recording(run_dir / "cycles.dat", total_cycles)

    cps = int(config.get("cycles_per_second", 1_000_000))
    fps = int(config.get("video_fps", 12))
    if cps < 1:
        raise EmulatorError("cycles_per_second must be positive.")
    if fps < 1 or fps > 60:
        raise EmulatorError("video_fps must be between 1 and 60.")

    clock_hz = int(meta.get("clock_hz", 0) or 0)
    warnings: list[str] = []
    if not clock_hz:
        warnings.append("clock_hz was not reported by the testbench.")

    target_archive = archive_path(recording_id)
    stage_dir = RECORDINGS_DIR / f".building_{recording_id}_{secrets.token_hex(3)}"
    if stage_dir.exists():
        shutil.rmtree(stage_dir)
    (stage_dir / "frames").mkdir(parents=True, exist_ok=True)

    try:
        # 1. Convert changed frames to PNG and resolve frame timeline.
        expected_timing = config.get("vga_timing") if isinstance(config.get("vga_timing"), dict) else {}
        exp_period = int(expected_timing.get("frame_cycles", 0) or 0)
        exp_hsync = int(expected_timing.get("hsync_falls", 0) or 0)
        exp_vsync = int(expected_timing.get("vsync_falls", 0) or 0)
        timing_problems: set[str] = set()
        frames: list[dict[str, Any]] = []
        last_image: str | None = None
        saved_count = 0
        previous_period: int | None = None
        for raw in raw_frames:
            period = int(raw["period"])
            start_cycle = max(0, raw["end_cycle"] - period)
            if raw["changed"] or last_image is None:
                source = _resolve_frame_file(run_dir, raw["raw_file"])
                pixels = read_hex_frame(source, width, height)
                image = rgb_bytes_to_pil(pixels, width, height)
                image_rel = f"frames/vga_{saved_count:04d}.png"
                image.save(stage_dir / image_rel, format="PNG")
                last_image = image_rel
                saved_count += 1
            else:
                image_rel = last_image
            frame = {
                "no": raw["no"],
                "changed": bool(raw["changed"]),
                "cycle": raw["end_cycle"],
                "end_cycle": raw["end_cycle"],
                "period": period,
                "start_cycle": start_cycle,
                "image": image_rel,
                "hsync_falls": raw["hsync_falls"],
                "vsync_falls": raw["vsync_falls"],
                "pixels": raw["pixels"],
            }
            frames.append(frame)

            if raw["pixels"] != width * height:
                timing_problems.add(f"Abnormal pixel count in frame: pixels={raw['pixels']}, expected {width * height}")
            if raw["end_cycle"] > total_cycles + 8:
                timing_problems.add(
                    f"Frame end cycle {raw['end_cycle']} exceeds total simulation cycles {total_cycles}"
                )
            if previous_period is not None and period != previous_period:
                timing_problems.add(f"Inconsistent frame period: {period} cycles (previous frame {previous_period})")
            previous_period = period
            if exp_period and period != exp_period:
                timing_problems.add(f"Frame period {period} cycles, expected {exp_period}")
            if exp_hsync and raw["hsync_falls"] != exp_hsync:
                timing_problems.add(f"HSYNC pulses {raw['hsync_falls']}, expected {exp_hsync}")
            if exp_vsync and raw["vsync_falls"] != exp_vsync:
                timing_problems.add(f"VSYNC pulses {raw['vsync_falls']}, expected {exp_vsync}")

        min_frames = int(expected_timing.get("min_frames", 0) or 0)
        if min_frames and len(frames) < min_frames:
            timing_problems.add(f"Complete frame count {len(frames)} is less than expected {min_frames}")
        for problem in sorted(timing_problems):
            warnings.append(f"VGA timing check: {problem}")

        # 2. Timeline math.
        duration_s = total_cycles / cps
        max_second = total_cycles // cps
        frame_period = frames[-1]["period"] if frames else 0
        frame_hz = (clock_hz / frame_period) if (clock_hz and frame_period) else 0.0

        # 3. Events: TB markers plus automatic VGA change events.
        events: list[dict[str, Any]] = []
        order = 0
        for mark in trace["marks"]:
            cycle = max(0, int(mark["cycle"]))
            events.append(
                {
                    "cycle": cycle,
                    "second": min(cycle // cps, max_second),
                    "kind": mark.get("kind", "note"),
                    "title": mark.get("title", ""),
                    "detail": mark.get("detail", ""),
                    "source": "tb",
                    "_order": order,
                }
            )
            order += 1
        # Testbenches that emit their own frame markers keep them; otherwise add VGA change events.
        tb_frame_cycles = [
            int(mark["cycle"])
            for mark in trace["marks"]
            if mark.get("kind") in ("frame", "vga_frame")
        ]
        for frame in frames:
            if not frame["changed"]:
                continue
            cycle = frame["cycle"]
            if any(abs(cycle - tb_cycle) <= 2 for tb_cycle in tb_frame_cycles):
                continue
            events.append(
                {
                    "cycle": cycle,
                    "second": min(cycle // cps, max_second),
                    "kind": "vga_frame",
                    "title": f"VGA Frame Update - Frame {frame['no']}",
                    "detail": f"Complete frame ended at cycle {cycle:,}, image {frame['image']}",
                    "source": "vga",
                    "_order": order,
                }
            )
            order += 1
        events.sort(key=lambda item: (item["cycle"], item["_order"]))
        for index, event in enumerate(events):
            event["index"] = index
            event.pop("_order", None)

        # 4. States.
        states = []
        for state in trace["states"]:
            cycle = int(state["cycle"])
            states.append(
                {
                    "cycle": cycle,
                    "second": min(cycle // cps, max_second),
                    "fields": state["fields"],
                }
            )

        # 5. Per-second summary.
        seconds: list[dict[str, Any]] = []
        for second in range(max_second + 1):
            start = second * cps
            end = min(total_cycles, start + cps - 1)
            if start >= total_cycles:
                end = total_cycles
            seconds.append(
                {
                    "second": second,
                    "cycle": start,
                    "start_cycle": start,
                    "end_cycle": end,
                    "start_time": float(second),
                    "end_time": round(min(duration_s, second + 1), 6),
                    "events": [],
                    "frame_updates": [],
                }
            )
        for event in events:
            sec = event["second"]
            if 0 <= sec < len(seconds):
                seconds[sec]["events"].append(event["index"])
        for frame in frames:
            if not frame["changed"]:
                continue
            sec = min(frame["cycle"] // cps, max_second)
            if 0 <= sec < len(seconds):
                seconds[sec]["frame_updates"].append(frame["no"])

        # 6. Export GIF, MP4 and poster.
        outputs = export_media(stage_dir, frames, total_cycles, cps, fps, width, height, warnings)

        # 7. Copy simulation log for the GUI log viewer.
        if sim_log_path.is_file():
            shutil.copyfile(sim_log_path, stage_dir / "sim.log")
        outputs["sim_log"] = "sim.log" if (stage_dir / "sim.log").is_file() else None

        if not _copy_cycle_recording(run_dir, stage_dir):
            raise EmulatorError("Cycle recording disappeared while building the recording.")
        outputs["cycle_recording"] = "cycles.dat"

        wall_match = SIM_WALL_RE.search(sim_log_text)
        sim_wall = float(wall_match.group(1)) if wall_match else None
        sim_speed = float(wall_match.group(2)) if wall_match else None
        created_at = now_iso()

        tb_rel = config.get("tb", "")
        title = config.get("title") or Path(tb_rel).stem or "Emulator recording"
        manifest: dict[str, Any] = {
            "schema": 2,
            "id": recording_id,
            "title": title,
            "subtitle": config.get("subtitle") or "",
            "description": config.get("description", ""),
            "created_at": created_at,
            "testbench": {
                "tb": tb_rel,
                "top": config.get("top", ""),
                "preset_id": config.get("preset_id"),
                "plusargs": config.get("plusargs", {}),
            },
            "run": {
                "verdict": verdict,
                "pass_line": pass_line,
                "summary": run_summary,
                "total_cycles": total_cycles,
                "sim_wall_seconds": sim_wall,
                "sim_speed_ms_per_s": sim_speed,
                "sim_log": outputs["sim_log"],
            },
            "hardware": {
                "clock_hz": clock_hz,
                "width": width,
                "height": height,
                "pixel_format": meta.get("pixel_format", "rgb444"),
                "frame_period_cycles": frame_period,
                "frame_rate_hz": round(frame_hz, 3),
                "vga_timing": expected_timing,
            },
            "timebase": {
                "cycles_per_second": cps,
                "clock_hz": clock_hz,
                "total_cycles": total_cycles,
                "duration_seconds": round(duration_s, 6),
                "max_second": max_second,
                "rule": "cycle = second * cycles_per_second",
            },
            "playback": {
                "default_fps": fps,
                "video_fps": fps,
            },
            "frames": frames,
            "events": events,
            "states": states,
            "uart": trace["uart"],
            "io_events": trace["io_events"],
            "seconds": seconds,
            "outputs": outputs,
            "warnings": warnings,
            "stats": {
                "frames_completed": len(frames),
                "frames_changed": sum(1 for frame in frames if frame["changed"]),
                "uart_chars": trace["uart"]["total_chars"],
                "event_count": len(events),
                "state_snapshots": len(states),
                "recorded_bytes": 0,
            },
        }
        manifest_text = json.dumps(manifest, ensure_ascii=False, indent=2)
        (stage_dir / "manifest.json").write_text(
            manifest_text, encoding="utf-8", newline="\n"
        )
        # Record the on-disk footprint including manifest.json itself, then refresh the file.
        manifest["stats"]["recorded_bytes"] = dir_size(stage_dir)
        manifest_text = json.dumps(manifest, ensure_ascii=False, indent=2)
        (stage_dir / "manifest.json").write_text(
            manifest_text, encoding="utf-8", newline="\n"
        )

        if recording_exists(recording_id):
            if not overwrite:
                raise EmulatorError(f"Recording already exists: {recording_id}")
            delete_recording_files(recording_id)
        compress_directory(stage_dir, target_archive)
        record_cache.invalidate(cache_key(recording_id))
        shutil.rmtree(stage_dir, ignore_errors=True)
        return manifest
    except Exception:
        shutil.rmtree(stage_dir, ignore_errors=True)
        raise


def _record_manifest_and_cycles(rec_id: str) -> tuple[bytes | None, bool]:
    """Load just the manifest and cycle-data presence using a single archive lookup."""
    cached = cached_record_dir(rec_id)
    if cached is not None:
        manifest_path = cached / "manifest.json"
        raw = manifest_path.read_bytes() if manifest_path.is_file() else None
        return raw, (cached / "cycles.dat").is_file()
    source = record_source(rec_id)
    if source is None:
        return None, False
    kind, path = source
    if kind == "archive":
        archive = RecordArchive(path)
        raw = archive.read("manifest.json") if archive.has("manifest.json") else None
        return raw, archive.has("cycles.dat")
    manifest_path = path / "manifest.json"
    raw = manifest_path.read_bytes() if manifest_path.is_file() else None
    return raw, (path / "cycles.dat").is_file()


def load_manifest(recording_id: str) -> dict[str, Any]:
    if not RECORDING_ID_RE.match(recording_id or ""):
        raise EmulatorError("Invalid recording id.")
    try:
        raw, has_cycles = _record_manifest_and_cycles(recording_id)
        if raw is None:
            raise EmulatorError(f"Recording not found: {recording_id}")
        manifest = json.loads(raw.decode("utf-8"))
        if (manifest.get("schema") != 2 or
                manifest.get("outputs", {}).get("cycle_recording") != "cycles.dat" or
                not has_cycles):
            raise EmulatorError("Unsupported recording format; only cycle recordings are supported.")
        return manifest
    except (OSError, ArchiveError, UnicodeError, json.JSONDecodeError) as exc:
        if isinstance(exc, EmulatorError):
            raise
        raise EmulatorError(f"Cannot read recording {recording_id}: {exc}") from exc


def recording_summary(manifest: dict[str, Any]) -> dict[str, Any]:
    timebase = manifest.get("timebase", {})
    stats = manifest.get("stats", {})
    run = manifest.get("run", {})
    hardware = manifest.get("hardware", {})
    rec_id = str(manifest.get("id", ""))
    source = record_source(rec_id)
    size_bytes = 0
    if source is not None:
        _, path = source
        size_bytes = file_size(path) if path.is_file() else dir_size(path)
    return {
        "id": manifest.get("id"),
        "title": manifest.get("title", ""),
        "subtitle": manifest.get("subtitle", ""),
        "tb": manifest.get("testbench", {}).get("tb", ""),
        "top": manifest.get("testbench", {}).get("top", ""),
        "preset_id": manifest.get("testbench", {}).get("preset_id"),
        "created_at": manifest.get("created_at", ""),
        "verdict": run.get("verdict", "UNKNOWN"),
        "total_cycles": timebase.get("total_cycles", 0),
        "cycles_per_second": timebase.get("cycles_per_second", 1),
        "duration_seconds": timebase.get("duration_seconds", 0),
        "max_second": timebase.get("max_second", 0),
        "frames": stats.get("frames_completed", 0),
        "frames_changed": stats.get("frames_changed", 0),
        "uart_chars": stats.get("uart_chars", 0),
        "clock_hz": hardware.get("clock_hz", 0),
        "width": hardware.get("width", 0),
        "height": hardware.get("height", 0),
        "has_mp4": bool(manifest.get("outputs", {}).get("mp4")),
        "has_gif": bool(manifest.get("outputs", {}).get("gif")),
        "warnings": len(manifest.get("warnings", [])),
        "size_bytes": size_bytes,
        "compressed": source is not None and source[0] == "archive",
    }


def list_recordings() -> list[dict[str, Any]]:
    if not RECORDINGS_DIR.is_dir():
        return []
    summaries: list[dict[str, Any]] = []
    seen: set[str] = set()
    for item in RECORDINGS_DIR.iterdir():
        if item.is_file() and item.name.endswith(ARCHIVE_SUFFIX):
            rec_id = item.name[:-len(ARCHIVE_SUFFIX)]
        elif item.is_dir() and not item.name.startswith("."):
            rec_id = item.name
        else:
            continue
        if not RECORDING_ID_RE.match(rec_id) or rec_id in seen:
            continue
        seen.add(rec_id)
        try:
            manifest = load_manifest(rec_id)
            summaries.append(recording_summary(manifest))
        except (EmulatorError, OSError, KeyError, ValueError):
            continue
    summaries.sort(key=lambda item: item.get("created_at", ""), reverse=True)
    return summaries


# ---------------------------------------------------------------------------
# Simulation runner
# ---------------------------------------------------------------------------


class Job:
    def __init__(self, job_id: str, run_dir: Path, req: dict[str, Any]):
        self.job_id = job_id
        self.run_dir = run_dir
        self.req = req
        self.status = "queued"
        self.stage = "Prepare"
        self.stage_index = 0
        self.error: str | None = None
        self.recording_id = req["recording_id"]
        self.created_at = now_iso()
        self.started_at: float | None = None
        self.finished_at: float | None = None
        self.returncode: int | None = None
        self.log_tail: deque[str] = deque(maxlen=80)
        self.manifest_summary: dict[str, Any] | None = None
        self._lock = threading.Lock()
        self.cancel_requested = threading.Event()

    def set(self, **kwargs: Any) -> None:
        with self._lock:
            for key, value in kwargs.items():
                setattr(self, key, value)

    def add_log(self, line: str) -> None:
        with self._lock:
            self.log_tail.append(line)

    def elapsed(self) -> float:
        if not self.started_at:
            return 0.0
        end = self.finished_at if self.finished_at else time.time()
        return round(end - self.started_at, 2)

    def snapshot(self) -> dict[str, Any]:
        with self._lock:
            # The runner buffers simulator stdout; frames.log appears when simulation starts.
            if self.status == "running" and self.stage_index == 1 and (self.run_dir / "frames.log").is_file():
                self.stage = "Simulate"
                self.stage_index = 2
            return {
                "job_id": self.job_id,
                "status": self.status,
                "stage": self.stage,
                "stage_index": self.stage_index,
                "error": self.error,
                "recording_id": self.recording_id,
                "requested_recording_id": self.req["recording_id"],
                "created_at": self.created_at,
                "elapsed_seconds": self.elapsed(),
                "returncode": self.returncode,
                "log_tail": list(self.log_tail),
                "recording": self.manifest_summary,
                "request": {
                    "tb": self.req["tb"],
                    "top": self.req["top"],
                    "cycles_per_second": self.req["cycles_per_second"],
                    "video_fps": self.req["video_fps"],
                    "plusargs": self.req["plusargs"],
                },
            }


class Runner:
    """Runs at most one simulation job at a time on a background thread."""

    def __init__(self) -> None:
        self._lock = threading.RLock()
        self._jobs: dict[str, Job] = {}
        self._processes: dict[str, subprocess.Popen[str]] = {}
        self._active_id: str | None = None

    def active_job(self) -> Job | None:
        with self._lock:
            if self._active_id:
                return self._jobs.get(self._active_id)
            return None

    def get_job(self, job_id: str) -> Job | None:
        with self._lock:
            return self._jobs.get(job_id)

    def cancel_job(self, job_id: str) -> bool:
        with self._lock:
            job = self._jobs.get(job_id)
            if job is None or job.status in ("success", "failed"):
                return False
            job.cancel_requested.set()
            proc = self._processes.get(job_id)
        if proc is not None:
            _terminate_process(proc)
        return True

    def start_job(self, req: dict[str, Any]) -> Job:
        with self._lock:
            if self._active_id:
                active = self._jobs.get(self._active_id)
                if active and active.status in ("queued", "running"):
                    raise EmulatorError(
                        f"Another simulation is already running ({active.recording_id})."
                    )
            normalized = prepare_run_request(req)
            now = datetime.now().strftime("%Y%m%d_%H%M%S")
            job_id = f"job_{now}_{secrets.token_hex(2)}"
            run_dir = RUNS_DIR / job_id
            if run_dir.exists():
                shutil.rmtree(run_dir)
            (run_dir / "frames").mkdir(parents=True, exist_ok=True)
            job = Job(job_id, run_dir, normalized)
            self._jobs[job_id] = job
            self._active_id = job_id
            thread = threading.Thread(
                target=self._execute, args=(job,), name=f"emulator-{job_id}", daemon=True
            )
            thread.start()
            return job

    def _execute(self, job: Job) -> None:
        req = job.req
        run_rel = job.run_dir.relative_to(ROOT).as_posix()
        plusargs = [f"+{key}={value}" for key, value in req["plusargs"].items()]
        plusargs.append(f"+EMU_RUN_DIR={run_rel}")
        plusargs.append("+EMU_CYCLE_RECORD=1")
        tokens = [
            "./scripts/sim_tb_verilator.sh",
            "--tb",
            req["tb"],
            "--top",
            req["top"],
            "--",
            *plusargs,
        ]
        job.set(status="running", stage="Compile", stage_index=1, started_at=time.time())
        job.add_log(f"[emulator] tb={req['tb']} top={req['top']} cps={req['cycles_per_second']} fps={req['video_fps']}")
        job.add_log("[emulator] " + " ".join(tokens))
        sim_log_path = job.run_dir / "sim.log"
        sim_log = None
        proc: subprocess.Popen[str] | None = None
        try:
            if job.cancel_requested.is_set():
                job.set(status="failed", stage="Interrupted", error="Interrupted by user.")
                return
            cmd = _toolchain_command(tokens)
            popen_kwargs: dict[str, Any] = {}
            if os.name == "nt":
                popen_kwargs["creationflags"] = 0x08000000  # CREATE_NO_WINDOW
            else:
                popen_kwargs["start_new_session"] = True
            sim_log = sim_log_path.open("w", encoding="utf-8", errors="replace", newline="\n")
            proc = subprocess.Popen(
                cmd,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                stdin=subprocess.DEVNULL,
                text=True,
                encoding="utf-8",
                errors="replace",
                bufsize=1,
                **popen_kwargs,
            )
            with self._lock:
                self._processes[job.job_id] = proc
            if job.cancel_requested.is_set():
                _terminate_process(proc)
            job.add_log(f"[emulator] verilator script pid={proc.pid}")
            assert proc.stdout is not None
            with proc.stdout as stdout:
                for raw_line in stdout:
                    line = raw_line.rstrip("\r\n")
                    sim_log.write(line + "\n")
                    sim_log.flush()
                    job.add_log(line)
                    if job.stage_index == 1 and (
                        line.startswith("Verilator simulation: starting") or line.startswith("=== ")
                        or line.startswith("PASS ") or "emulator_vga:" in line
                    ):
                        job.set(stage="Simulate", stage_index=2)
            returncode = proc.wait()
            job.set(returncode=returncode)
            sim_log.close()
            sim_log = None
            if job.cancel_requested.is_set():
                job.set(status="failed", stage="Interrupted", error="Interrupted by user.")
                return
            log_text = sim_log_path.read_text(encoding="utf-8", errors="replace")
            passed = (
                returncode == 0
                and bool(PASS_RE.search(log_text))
                and not FAIL_RE.search(log_text)
            )
            if not passed:
                detail = _fail_line(log_text)
                if returncode != 0 and not detail:
                    detail = f"Verilator script exited with status {returncode}."
                job.set(
                    status="failed",
                    stage="Failed",
                    error=detail or "Simulation did not report PASS.",
                )
                return
            job.set(stage="Generate Recording", stage_index=3)
            job.add_log("[emulator] simulation passed, building recording and encoding video ...")
            try:
                manifest = build_recording(
                    job.run_dir,
                    req["recording_id"],
                    req,
                    overwrite=req.get("overwrite", False),
                )
            except EmulatorError as exc:
                job.set(status="failed", stage="Failed", error=str(exc))
                job.add_log(f"[emulator] build failed: {exc}")
                return
            summary = recording_summary(manifest)
            job.set(manifest_summary=summary, recording_id=manifest["id"])
            job.set(status="success", stage="Complete", stage_index=4)
            job.add_log(
                f"[emulator] recording ready: {manifest['id']} "
                f"({summary['duration_seconds']:.3f} s, {summary['frames']} frames, "
                f"{summary['frames_changed']} unique screens)"
            )
        except EmulatorError as exc:
            job.set(status="failed", stage="Failed", error=str(exc))
            job.add_log(f"[emulator] {exc}")
        except Exception as exc:  # pragma: no cover - defensive
            job.set(status="failed", stage="Failed", error=f"Unexpected emulator error: {exc}")
            job.add_log(f"[emulator] unexpected error: {exc}")
        finally:
            if proc is not None and proc.poll() is None:
                _terminate_process(proc)
            if sim_log is not None:
                sim_log.close()
            with self._lock:
                self._processes.pop(job.job_id, None)
                if self._active_id == job.job_id:
                    self._active_id = None
                job.set(finished_at=time.time())
                if job.started_at and job.finished_at:
                    pass


def _terminate_process(proc: subprocess.Popen[str]) -> None:
    """Terminate a simulation process and its POSIX process group, escalating if needed."""
    try:
        if proc.poll() is not None:
            return
        if os.name == "nt":
            proc.terminate()
        else:
            os.killpg(proc.pid, signal.SIGTERM)
    except ProcessLookupError:
        pass
    try:
        proc.wait(timeout=3)
    except subprocess.TimeoutExpired:
        try:
            if os.name == "nt":
                proc.kill()
            else:
                os.killpg(proc.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        proc.wait()


def wait_for_job(runner: Runner, job: Job, poll_interval: float = 0.4, on_tick=None) -> dict[str, Any]:
    while True:
        snapshot = job.snapshot()
        if on_tick:
            on_tick(snapshot)
        if snapshot["status"] in ("success", "failed"):
            return snapshot
        time.sleep(poll_interval)


def rebuild_recording(
    run_dir: Path, recording_id: str, cycles_per_second: int, video_fps: int, overwrite: bool = True
) -> dict[str, Any]:
    """Rebuild a recording (PNG/GIF/MP4/manifest) from an existing run directory."""
    run_dir = run_dir if run_dir.is_absolute() else ROOT / run_dir
    trace = parse_trace(run_dir / "trace.log")
    tb_name = trace["meta"].get("tb", "emulator_run")
    config = {
        "tb": f"<rebuilt from {run_dir.name}>",
        "top": tb_name,
        "title": f"{tb_name} (rebuilt)",
        "cycles_per_second": cycles_per_second,
        "video_fps": video_fps,
        "plusargs": {},
        "vga_timing": {
            "frame_cycles": 420000,
            "hsync_falls": 525,
            "vsync_falls": 1,
            "min_frames": 1,
        }
        if int(trace["meta"].get("frame_width", 0)) == 640
        else None,
    }
    return build_recording(run_dir, recording_id, config, overwrite=overwrite)
