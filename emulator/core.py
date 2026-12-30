#!/usr/bin/env python3
"""Shared backend bridge and native-desktop helpers for OpenX86 Emulator."""

from __future__ import annotations

import importlib.util
import json
import math
import os
import shutil
import subprocess
import sys
import threading
import time
from collections import OrderedDict
from configparser import ConfigParser
from pathlib import Path
from typing import Any

try:
    from .record_archive import RecordArchive, compress_directory
except ImportError:
    from record_archive import RecordArchive, compress_directory

NATIVE_DIR = Path(__file__).resolve().parent
ROOT = NATIVE_DIR.parent
CONFIG_PATH = NATIVE_DIR / "config.ini"
SETTINGS_PATH = (
    Path(os.environ.get("XDG_CONFIG_HOME", str(Path.home() / ".config")))
    / "openx86-emulator-native"
    / "settings.json"
)


def _load_shared_backend():
    """Load the native self-contained backend.py."""
    backend_file = NATIVE_DIR / "backend.py"
    if not backend_file.is_file():
        raise RuntimeError(f"Backend not found: {backend_file}")
    if str(NATIVE_DIR) not in sys.path:
        sys.path.insert(0, str(NATIVE_DIR))
    try:
        import backend  # type: ignore[import-not-found]
        return backend
    except ImportError:
        pass
    spec = importlib.util.spec_from_file_location("openx86_emulator_backend", backend_file)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Cannot load backend module: {backend_file}")
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


backend = _load_shared_backend()
EmulatorError = backend.EmulatorError

DEFAULT_SETTINGS: dict[str, Any] = {
    "theme": "light",
    "settings_version": 3,
    "scanlines": True,
    "monitor_zoom": "fit",
    "snap_to_second": True,
    "speed": 1.0,
    "font_size": 13,
    "records_dir": "records",
    "recording": "",
    "cycle": 0,
    "geometry": None,
    "window_maximized": False,
    "review_split_sizes": None,
    "workspace_split_sizes": None,
    "inspector_split_sizes": None,
    "open_outputs_with_windows_apps": True,
    "recent_run_dir": "",
    "favorites": [],
    "show_toolbar_hint": True,
    "library_sort": "created",
    "library_sort_desc": True,
}

_BOOL_TRUE = ("1", "true", "yes", "on")
_BOOL_FALSE = ("0", "false", "no", "off")


def _decode_setting(key: str, raw: str | None) -> Any:
    """Decode an INI value according to the default setting's type."""
    default = DEFAULT_SETTINGS.get(key)
    text = "" if raw is None else str(raw).strip()
    if isinstance(default, bool):
        return text.lower() in _BOOL_TRUE
    if isinstance(default, int) and not isinstance(default, bool):
        try:
            return int(text)
        except ValueError:
            return default
    if isinstance(default, float):
        try:
            return float(text)
        except ValueError:
            return default
    if isinstance(default, list):
        if not text:
            return []
        try:
            value = json.loads(text)
            return value if isinstance(value, list) else default
        except json.JSONDecodeError:
            return default
    if default is None:
        if not text or text.lower() in ("none", "null"):
            return None
        try:
            return json.loads(text)
        except json.JSONDecodeError:
            return text
    return str(raw) if raw is not None else default


def _encode_setting(value: Any) -> str:
    """Encode a setting value for config.ini (configparser-compatible)."""
    if isinstance(value, bool):
        return "true" if value else "false"
    if value is None:
        return ""
    if isinstance(value, (list, tuple, dict)):
        return json.dumps(list(value) if isinstance(value, tuple) else value, ensure_ascii=False)
    return str(value)


class Settings:
    """INI-backed preference store (emulator/config.ini) shared by GUI and CLI."""

    def __init__(self, path: Path = CONFIG_PATH):
        self.path = Path(path)
        self.data: dict[str, Any] = dict(DEFAULT_SETTINGS)
        self.load()
        self.apply_backend_paths()

    def load(self) -> None:
        parser = ConfigParser(interpolation=None)
        try:
            if self.path.is_file():
                parser.read(self.path, encoding="utf-8")
                stored: dict[str, str] = {}
                for section in ("paths", "settings"):
                    if parser.has_section(section):
                        stored.update(dict(parser.items(section)))
                for key, raw in stored.items():
                    if key in DEFAULT_SETTINGS or key.startswith("custom_"):
                        self.data[key] = _decode_setting(key, raw)
                    else:
                        self.data[key] = raw
            elif SETTINGS_PATH.is_file():
                # One-time migration from the legacy JSON preferences file.
                legacy = json.loads(SETTINGS_PATH.read_text(encoding="utf-8"))
                if isinstance(legacy, dict):
                    self.data.update(legacy)
            # v2: migrate existing installs from the old dark default to classic light.
            # v3: raise the default UI font size to 13pt for the professional EDA layout.
            version = int(self.data.get("settings_version", 1))
            if version < 2:
                self.data["theme"] = "light"
            if version < 3:
                self.data["font_size"] = 13
                if not self.data.get("theme"):
                    self.data["theme"] = "light"
            if version < 3:
                self.data["settings_version"] = 3
            self.data.pop("show_hud", None)
        except (OSError, ConfigParser.Error, json.JSONDecodeError, ValueError):
            pass
        if not self.path.is_file():
            self.save()

    def get(self, key: str, default: Any = None) -> Any:
        return self.data.get(key, default)

    def set(self, key: str, value: Any) -> None:
        self.data[key] = value

    def update(self, **kwargs: Any) -> None:
        self.data.update(kwargs)

    def records_dir_path(self) -> Path:
        """Resolve the configured recording storage directory (relative to emulator/)."""
        raw = str(self.data.get("records_dir") or "records").strip() or "records"
        candidate = Path(os.path.expanduser(raw))
        if not candidate.is_absolute():
            candidate = NATIVE_DIR / candidate
        return candidate

    def apply_backend_paths(self) -> Path:
        """Point the shared backend at the configured records directory."""
        records_dir = self.records_dir_path()
        try:
            records_dir.mkdir(parents=True, exist_ok=True)
        except OSError:
            pass
        backend.RECORDINGS_DIR = records_dir
        return records_dir

    def save(self) -> None:
        parser = ConfigParser(interpolation=None)
        parser.optionxform = str  # preserve key spelling
        parser.add_section("paths")
        records_raw = str(self.data.get("records_dir") or "records").strip() or "records"
        parser.set("paths", "records_dir", records_raw)
        parser.add_section("settings")
        for key, value in self.data.items():
            if key == "records_dir":
                continue
            parser.set("settings", str(key), _encode_setting(value))
        try:
            self.path.parent.mkdir(parents=True, exist_ok=True)
            with self.path.open("w", encoding="utf-8", newline="\n") as handle:
                parser.write(handle)
        except OSError:
            pass


def is_wsl() -> bool:
    if os.name != "posix":
        return False
    try:
        text = Path("/proc/version").read_text(encoding="utf-8", errors="replace").lower()
        return "microsoft" in text or "wsl" in text
    except OSError:
        return False


def has_wslg() -> bool:
    return is_wsl() and Path("/tmp/.X11-unix/X0").exists()


def detect_environment() -> dict[str, Any]:
    """Return diagnostics for native GUI and WSL launch guidance."""
    info: dict[str, Any] = {
        "platform": sys.platform,
        "python": sys.version.split()[0],
        "wsl": is_wsl(),
        "wslg": has_wslg(),
        "display": os.environ.get("DISPLAY", ""),
        "wayland_display": os.environ.get("WAYLAND_DISPLAY", ""),
        "qt_available": False,
        "pil_available": False,
        "verilator": "",
        "toolchain_ok": False,
        "video": {},
        "repo": str(ROOT),
    }
    try:
        import PyQt5  # noqa: F401
        info["qt_available"] = True
    except ImportError:
        pass
    try:
        import PIL  # noqa: F401
        info["pil_available"] = True
    except ImportError:
        pass
    toolchain = backend.probe_toolchain()
    info["toolchain_ok"] = bool(toolchain.get("ok"))
    info["verilator"] = toolchain.get("verilator", "")
    info["toolchain_error"] = toolchain.get("error", "")
    info["toolchain"] = toolchain
    try:
        info["video"] = backend.video_encoder_info()
    except Exception:
        info["video"] = {}
    return info


_QT_MODULES: tuple[Any, Any, Any] | None = None


def import_qt():
    """Import PyQt5 modules with a friendly installation hint."""
    global _QT_MODULES
    if _QT_MODULES is not None:
        return _QT_MODULES
    try:
        from PyQt5 import QtCore, QtGui, QtWidgets  # noqa: F401
        _QT_MODULES = (QtCore, QtGui, QtWidgets)
        return _QT_MODULES
    except ImportError as exc:
        raise RuntimeError(
            "PyQt5 is required for the native GUI.\n"
            "Install it inside Linux/WSL with:  ./emulator/scripts/install_deps.sh"
        ) from exc


def format_cycles(value: int) -> str:
    return f"{int(value or 0):,}"


def format_duration(seconds: float) -> str:
    value = float(seconds or 0.0)
    if value < 60:
        return f"{value:.2f} s"
    minutes, rem = divmod(value, 60)
    return f"{int(minutes)}m {rem:04.1f}s"


def format_bytes(num: int) -> str:
    value = float(num or 0)
    for unit in ("B", "KB", "MB", "GB", "TB"):
        if value < 1024 or unit == "TB":
            return f"{value:.0f} {unit}" if unit == "B" else f"{value:.1f} {unit}"
        value /= 1024
    return f"{value:.1f} TB"


def wsl_to_windows(path: Path) -> str | None:
    """Translate a WSL path to a Windows path via wslpath -w."""
    if not is_wsl():
        return None
    try:
        out = subprocess.check_output(
            ["wslpath", "-w", str(path)], text=True, stderr=subprocess.DEVNULL, timeout=5
        ).strip()
        return out or None
    except (OSError, subprocess.SubprocessError):
        return None


def open_path(path: Path, windows_apps: bool = True) -> bool:
    """Open a file or directory with the desktop's default application."""
    if not path.exists():
        return False
    if is_wsl() and windows_apps:
        win_path = wsl_to_windows(path)
        if win_path:
            try:
                subprocess.Popen(
                    ["cmd.exe", "/c", "start", "", win_path],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )
                return True
            except OSError:
                pass
    opener = shutil.which("xdg-open") or shutil.which("wslview")
    if opener:
        try:
            subprocess.Popen(
                [opener, str(path)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
            )
            return True
        except OSError:
            pass
    if os.name == "nt":
        try:
            os.startfile(str(path))  # type: ignore[attr-defined]
            return True
        except OSError:
            pass
    return False


class FrameCache:
    """LRU cache converting recorded PNG frames to scalable Qt pixmaps."""

    def __init__(self, limit: int = 96):
        self.limit = limit
        self._pixmaps: OrderedDict[tuple[str, str], Any] = OrderedDict()
        self._images: OrderedDict[tuple[str, str], Any] = OrderedDict()

    def clear(self) -> None:
        self._pixmaps.clear()
        self._images.clear()

    def cached_image(self, rec_id: str, rel: str):
        key = (rec_id, rel)
        image = self._images.get(key)
        if image is not None:
            self._images.move_to_end(key)
        return image

    def store_image(self, rec_id: str, rel: str, image) -> None:
        if image is None or image.isNull():
            return
        self._images[(rec_id, rel)] = image
        self._images.move_to_end((rec_id, rel))
        if len(self._images) > self.limit:
            self._images.popitem(last=False)

    def _load_image(self, rec_id: str, rel: str):
        QtGui = import_qt()[1]
        key = (rec_id, rel)
        if key in self._images:
            self._images.move_to_end(key)
            return self._images[key]
        root = backend.cached_record_dir(rec_id)
        if root is None:
            try:
                root = backend.ensure_record_extracted(rec_id)
            except backend.EmulatorError:
                return None
        path = root / rel
        if not path.is_file():
            return None
        image = QtGui.QImage(str(path))
        if image.isNull():
            return None
        self._images[key] = image
        if len(self._images) > self.limit:
            self._images.popitem(last=False)
            self._pixmaps.pop(key, None)
        return image

    def image_for_frame(self, manifest: dict[str, Any], frame: dict[str, Any] | None):
        if not frame:
            return None
        return self._load_image(manifest["id"], frame["image"])

    def image_for_cycle(self, manifest: dict[str, Any], cycle: int):
        frame = backend.active_frame_for_cycle(manifest.get("frames", []), int(cycle))
        return self.image_for_frame(manifest, frame)

    def pixmap(self, rec_id: str, rel: str, width: int, height: int):
        QtGui = import_qt()[1]
        image = self._load_image(rec_id, rel)
        if image is None:
            return None
        key = (rec_id, rel)
        pix_key = (key, width, height)
        cached = self._pixmaps.get(pix_key)
        if cached is not None:
            self._pixmaps.move_to_end(pix_key)
            return cached
        QtCore = import_qt()[0]
        scaled = image.scaled(
            max(1, width), max(1, height), QtCore.Qt.KeepAspectRatio, QtCore.Qt.SmoothTransformation
        )
        pixmap = QtGui.QPixmap.fromImage(scaled)
        self._pixmaps[pix_key] = pixmap
        if len(self._pixmaps) > self.limit * 3:
            self._pixmaps.popitem(last=False)
        return pixmap


def frame_image_bytes_to_qimage(data: bytes, width: int, height: int):
    QtGui = import_qt()[1]
    return QtGui.QImage(data, width, height, width * 3, QtGui.QImage.Format_RGB888).copy()


# ---------------------------------------------------------------------------
# Recording library operations (native extensions over the shared backend)
# ---------------------------------------------------------------------------


def validate_recording_id(rec_id: str) -> str:
    text = str(rec_id or "").strip()
    if not backend.RECORDING_ID_RE.match(text):
        raise EmulatorError(
            "Recording ID may contain only letters, digits, underscores, dots and hyphens, "
            "must start with a letter or digit, and be at most 64 characters."
        )
    return text


def rename_recording(
    rec_id: str,
    new_title: str | None = None,
    new_id: str | None = None,
) -> dict[str, Any]:
    """Update a recording's display title and optionally rename its archive id."""
    old_id = validate_recording_id(rec_id)
    try:
        manifest = backend.load_manifest(old_id)
    except EmulatorError as exc:
        raise EmulatorError(f"Recording does not exist: {old_id}") from exc
    target_id = validate_recording_id(new_id) if new_id is not None else old_id
    title_now = str(manifest.get("title", ""))
    title_next = title_now if new_title is None else str(new_title).strip()
    if not title_next:
        raise EmulatorError("Recording title must not be empty.")
    renamed = target_id != old_id
    if renamed and backend.recording_exists(target_id):
        raise EmulatorError(f"Target recording ID already exists: {target_id}")
    if not renamed and title_next == title_now:
        return manifest
    manifest["title"] = title_next
    if renamed:
        manifest["id"] = target_id
        try:
            backend.rename_recording_files(old_id, target_id)
        except OSError as exc:
            raise EmulatorError(f"Cannot rename recording archive: {exc}") from exc
        rec_id = target_id
    source = backend.record_source(rec_id)
    if source is None:
        raise EmulatorError(f"Recording does not exist: {rec_id}")
    try:
        if source[0] == "archive":
            text = json.dumps(manifest, ensure_ascii=False, indent=2) + "\n"
            archive = RecordArchive(source[1])
            stage = source[1].parent / f".rename_{rec_id}_{os.getpid()}"
            stage.mkdir(parents=True, exist_ok=True)
            try:
                for name in archive.names():
                    if name == "manifest.json":
                        continue
                    target = stage / name
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(archive.read(name))
                (stage / "manifest.json").write_text(text, encoding="utf-8", newline="\n")
                compress_directory(stage, source[1])
            finally:
                shutil.rmtree(stage, ignore_errors=True)
        else:
            (source[1] / "manifest.json").write_text(
                json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
                encoding="utf-8",
                newline="\n",
            )
    except (OSError, ValueError) as exc:
        raise EmulatorError(f"Cannot write recording manifest: {exc}") from exc
    backend.record_cache.invalidate(backend.cache_key(rec_id))
    return manifest


def delete_recordings(ids: list[str]) -> tuple[list[str], dict[str, str]]:
    """Permanently delete recording archives or legacy directories; returns (deleted_ids, errors)."""
    deleted: list[str] = []
    errors: dict[str, str] = {}
    for raw in ids:
        rec_id = str(raw or "")
        try:
            validate_recording_id(rec_id)
            if backend.record_source(rec_id) is None:
                raise EmulatorError("Recording does not exist or was already removed.")
            backend.delete_recording_files(rec_id)
            deleted.append(rec_id)
        except (OSError, EmulatorError) as exc:
            errors[rec_id] = str(exc)
    return deleted, errors


# ---------------------------------------------------------------------------
# Native job queue with live progress (queue -> compile -> simulate -> build)
# ---------------------------------------------------------------------------


def _tail_frame_progress(run_dir: Path) -> tuple[int, int]:
    """Read the last complete FRAME line from frames.log without loading the file."""
    path = run_dir / "frames.log"
    try:
        size = path.stat().st_size
        with path.open("rb") as handle:
            handle.seek(max(0, size - 4096))
            chunk = handle.read()
    except OSError:
        return 0, 0
    lines = chunk.split(b"\n")
    if chunk and not chunk.endswith(b"\n"):
        lines = lines[:-1]
    for raw in reversed(lines):
        line = raw.decode("utf-8", errors="replace").strip()
        if not line.startswith("FRAME"):
            continue
        parts = line.split("\t")
        if len(parts) < 3:
            continue
        try:
            return int(parts[1]), int(parts[2])
        except ValueError:
            continue
    return 0, 0


def _expected_png_count(run_dir: Path) -> int:
    """Count PNG frames build_recording will write (changed frames + initial frame)."""
    path = run_dir / "frames.log"
    changed = 0
    first_seen = False
    first_changed = True
    try:
        with path.open("r", encoding="utf-8", errors="replace") as handle:
            for line in handle:
                if not line.startswith("FRAME"):
                    continue
                parts = line.rstrip("\n").split("\t")
                is_changed = len(parts) > 3 and parts[3].strip() == "changed"
                if not first_seen:
                    first_seen = True
                    first_changed = is_changed
                if is_changed:
                    changed += 1
    except OSError:
        return 0
    if not first_seen:
        return 0
    return max(1, changed + (0 if first_changed else 1))


class QueuedJob:
    """A queued or running simulation job exposed with live progress for the UI."""

    def __init__(self, queue: "JobQueue", queue_id: str, raw_req: dict[str, Any], normalized: dict[str, Any]):
        self._queue = queue
        self.queue_id = queue_id
        self.raw_req = raw_req
        self.req = normalized
        self.title = str(normalized.get("title") or normalized.get("recording_id") or "Simulation")
        self.tb = str(normalized.get("tb", ""))
        self.top = str(normalized.get("top", ""))
        self.created_iso = backend.now_iso()
        self._created = time.time()
        self._lock = threading.RLock()
        self._delegate: Any = None
        self._local_status = "queued"
        self._local_error: str | None = None
        self._placeholder_dir = backend.RUNS_DIR / f"pending_{queue_id}"
        self._progress: dict[str, Any] = {}
        self._progress_key: tuple[Any, ...] | None = None
        self._progress_at = 0.0
        self._last_fraction = 0.0
        self._sim_started: float | None = None
        self._gen_started: float | None = None
        self._media_started: float | None = None
        self._expected_png: int | None = None

    @property
    def status(self) -> str:
        delegate = self._delegate
        if delegate is not None:
            return str(delegate.status)
        return self._local_status

    @property
    def job_id(self) -> str:
        delegate = self._delegate
        if delegate is not None:
            return str(delegate.job_id)
        return self.queue_id

    @property
    def run_dir(self) -> Path:
        delegate = self._delegate
        if delegate is not None:
            return delegate.run_dir
        return self._placeholder_dir

    def attach(self, job) -> None:
        with self._lock:
            self._delegate = job

    def fail_local(self, message: str) -> None:
        with self._lock:
            self._delegate = None
            self._local_status = "failed"
            self._local_error = message

    def snapshot(self) -> dict[str, Any]:
        delegate = self._delegate
        if delegate is None:
            failed = self._local_status == "failed"
            preparing = self._local_status == "running"
            snap: dict[str, Any] = {
                "job_id": self.queue_id,
                "queue_id": self.queue_id,
                "status": self._local_status,
                "stage": "Failed" if failed else "Prepare" if preparing else "Queued",
                "stage_index": 0,
                "error": self._local_error,
                "recording_id": self.req.get("recording_id"),
                "requested_recording_id": self.req.get("recording_id"),
                "created_at": self.created_iso,
                "elapsed_seconds": round(max(0.0, time.time() - self._created), 2) if failed or preparing else 0.0,
                "returncode": None,
                "log_tail": [],
                "recording": None,
                "title": self.title,
                "request": {
                    "tb": self.req.get("tb", ""),
                    "top": self.req.get("top", ""),
                    "cycles_per_second": self.req.get("cycles_per_second", 1_000_000),
                    "video_fps": self.req.get("video_fps", 12),
                    "plusargs": dict(self.req.get("plusargs") or {}),
                    "title": self.title,
                },
            }
        else:
            snap = delegate.snapshot()
            if snap.get("status") == "queued":
                # The queue has already handed this job to the backend thread; expose it
                # as preparing rather than queued so the library shows it as active.
                snap["status"] = "running"
                snap["stage"] = "Prepare"
                snap["stage_index"] = 0
            snap["queue_id"] = self.queue_id
            snap["title"] = self.title
            request = dict(snap.get("request") or {})
            request["title"] = self.title
            snap["request"] = request
        snap["progress"] = self._queue._progress_for(self, snap)
        return snap


class JobQueue:
    """Native job queue on top of the shared single-slot simulation runner.

    Jobs execute one at a time (matching the shared backend contract) while the native
    library can list queued, compiling and running jobs with live progress/status.
    """

    def __init__(self, backend_runner=None):
        self._runner = backend_runner if backend_runner is not None else backend.Runner()
        self._lock = threading.RLock()
        self._entries: list[QueuedJob] = []
        self._active: QueuedJob | None = None
        self._seq = 0

    # -- backend.Runner compatible surface ---------------------------------
    def active_job(self):
        with self._lock:
            return self._active

    def get_job(self, job_id: str):
        with self._lock:
            for entry in self._entries:
                if entry.queue_id == job_id or entry.job_id == job_id:
                    return entry
            return None

    def start_job(self, req: dict[str, Any]) -> QueuedJob:
        if not isinstance(req, dict):
            raise EmulatorError("Request body must be a JSON object.")
        raw_req: dict[str, Any] = dict(req)
        if isinstance(req.get("plusargs"), dict):
            raw_req["plusargs"] = dict(req["plusargs"])
        normalized = backend.prepare_run_request(raw_req)
        with self._lock:
            self._seq += 1
            queue_id = f"q{self._seq:04d}"
            pending_ids = {
                str(entry.req.get("recording_id"))
                for entry in self._entries
                if entry.status in ("queued", "running")
            }
            candidate = str(normalized.get("recording_id") or "")
            if not normalized.get("overwrite") and candidate in pending_ids:
                base = candidate or "recording"
                index = 2
                candidate = f"{base}-{index}"
                while candidate in pending_ids or backend.recording_exists(candidate):
                    index += 1
                    candidate = f"{base}-{index}"
                normalized["recording_id"] = candidate
            entry = QueuedJob(self, queue_id, raw_req, normalized)
            self._entries.append(entry)
            self._start_next_locked()
            return entry

    def snapshots(self) -> list[dict[str, Any]]:
        with self._lock:
            active = self._active
            ordered: list[QueuedJob] = []
            if active is not None:
                ordered.append(active)
            ordered.extend(entry for entry in self._entries if entry is not active and entry.status == "queued")
            failed = [entry for entry in self._entries if entry is not active and entry.status == "failed"]
            ordered.extend(sorted(failed, key=lambda entry: entry._created, reverse=True))
            ordered.extend(
                entry
                for entry in self._entries
                if entry is not active and entry.status == "success" and entry not in ordered
            )
        snaps: list[dict[str, Any]] = []
        queue_pos = 0
        for entry in ordered:
            snap = entry.snapshot()
            if snap.get("status") == "queued":
                queue_pos += 1
                progress = dict(snap.get("progress") or {})
                progress["detail"] = f"Waiting in queue · position {queue_pos}"
                snap["progress"] = progress
            snaps.append(snap)
        return snaps

    def acknowledge(self, queue_id: str) -> bool:
        """Remove a completed job entry after the UI has opened its recording."""
        with self._lock:
            for entry in list(self._entries):
                if entry.queue_id == queue_id and entry.status == "success":
                    self._entries.remove(entry)
                    if self._active is entry:
                        self._active = None
                        self._start_next_locked()
                    return True
            return False

    def cancel_or_dismiss(self, queue_id: str) -> bool:
        """Cancel a queued job, or dismiss a failed job row."""
        with self._lock:
            for entry in list(self._entries):
                if entry.queue_id != queue_id and entry.job_id != queue_id:
                    continue
                if entry is self._active:
                    return False
                if entry.status in ("queued", "failed"):
                    self._entries.remove(entry)
                    return True
            return False

    # -- internals ----------------------------------------------------------
    def _start_next_locked(self) -> None:
        if self._active is not None:
            return
        entry = next(
            (item for item in self._entries if item._delegate is None and item.status == "queued"),
            None,
        )
        if entry is None:
            return
        self._active = entry
        entry._local_status = "running"
        threading.Thread(
            target=self._launch_and_watch,
            args=(entry,),
            name=f"openx86-jobs-{entry.queue_id}",
            daemon=True,
        ).start()

    def _launch_and_watch(self, entry: QueuedJob) -> None:
        try:
            job = self._runner.start_job(entry.raw_req)
            entry.attach(job)
        except Exception as exc:
            entry.fail_local(str(exc))
            with self._lock:
                if self._active is entry:
                    self._active = None
                    self._start_next_locked()
            return
        self._watch(entry)

    def _watch(self, entry: QueuedJob) -> None:
        job = entry._delegate
        while job is not None and job.status in ("queued", "running"):
            time.sleep(0.2)
        with self._lock:
            if self._active is entry:
                self._active = None
                self._start_next_locked()

    def _progress_for(self, entry: QueuedJob, snap: dict[str, Any]) -> dict[str, Any]:
        now = time.time()
        status = str(snap.get("status", "queued"))
        stage_index = int(snap.get("stage_index", 0) or 0)
        key = (status, stage_index)
        with entry._lock:
            if entry._progress and entry._progress_key == key and now - entry._progress_at < 0.35:
                cached = dict(entry._progress)
                cached["elapsed"] = round(float(snap.get("elapsed_seconds", cached.get("elapsed", 0.0))), 1)
                return cached
        elapsed = float(snap.get("elapsed_seconds", 0.0) or 0.0)
        error = snap.get("error")
        fraction = entry._last_fraction
        state = "queued"
        label = "Queued"
        detail = "Waiting to start"
        if status == "queued":
            fraction = 0.0
        elif status == "failed":
            state, label = "failed", "Failed"
            detail = str(error or "Job failed")
            fraction = max(entry._last_fraction, 0.0)
        elif status == "success":
            state, label, fraction = "complete", "Complete", 1.0
            detail = "Recording ready"
        elif stage_index <= 0:
            state, label = "compile", "Preparing"
            fraction = max(entry._last_fraction, 0.03)
            detail = f"Preparing runtime environment · {elapsed:.1f} s"
        elif stage_index == 1:
            state, label = "compile", "Compiling"
            delegate = entry._delegate
            started = delegate.started_at if delegate is not None and delegate.started_at else entry._created
            t_stage = max(0.0, now - started)
            frac = min(0.95, 1.0 - math.exp(-t_stage / 18.0))
            fraction = 0.04 + 0.36 * frac
            detail = f"Compiling Verilator · {elapsed:.1f} s"
        elif stage_index == 2:
            state, label = "run", "Running"
            with entry._lock:
                if entry._sim_started is None:
                    entry._sim_started = now
                t_stage = max(0.0, now - entry._sim_started)
            frame_no, last_cycle = _tail_frame_progress(entry.run_dir)
            frac = min(0.95, 1.0 - math.exp(-t_stage / 14.0))
            fraction = 0.40 + 0.42 * frac
            if last_cycle > 0:
                detail = f"#{frame_no} frame · cycle {last_cycle:,} · {elapsed:.1f} s"
            else:
                detail = f"Waiting for first frame · {elapsed:.1f} s"
        else:
            state, label = "generate", "Generating Recording"
            with entry._lock:
                if entry._gen_started is None:
                    entry._gen_started = now
                t_stage = max(0.0, now - entry._gen_started)
            png_count, expected = _generation_progress(entry)
            if expected and png_count >= expected:
                with entry._lock:
                    if entry._media_started is None:
                        entry._media_started = now
                    t_media = max(0.0, now - entry._media_started)
                frac_stage = 0.62 + 0.36 * min(0.95, 1.0 - math.exp(-t_media / 4.0))
                detail = f"Encoding MP4 / GIF · {elapsed:.1f} s"
            elif expected:
                with entry._lock:
                    entry._media_started = None
                frac_stage = 0.60 * min(1.0, png_count / max(1, expected))
                detail = f"Writing PNG {png_count}/{expected} · {elapsed:.1f} s"
            else:
                frac_stage = 0.05 * min(0.9, 1.0 - math.exp(-t_stage / 2.0))
                detail = f"Archiving outputs · {elapsed:.1f} s"
            fraction = 0.82 + 0.16 * max(0.0, min(1.0, frac_stage))
        fraction = max(entry._last_fraction if status == "failed" else 0.0, min(1.0, fraction))
        if status in ("queued", "running"):
            fraction = min(fraction, 0.99)
        with entry._lock:
            entry._last_fraction = fraction
            progress = {
                "state": state,
                "label": label,
                "fraction": round(fraction, 4),
                "percent": int(round(fraction * 100)),
                "detail": detail,
                "elapsed": round(elapsed, 1),
            }
            entry._progress = dict(progress)
            entry._progress_key = key
            entry._progress_at = now
        return progress


def _generation_progress(entry: QueuedJob) -> tuple[int, int]:
    """Return (png_written, png_expected) while build_recording converts frames."""
    delegate = entry._delegate
    rec_id = str(
        (delegate.req.get("recording_id") if delegate is not None else entry.req.get("recording_id")) or ""
    )
    prefix = f".building_{rec_id}_"
    stage_dir: Path | None = None
    try:
        for item in backend.RECORDINGS_DIR.iterdir():
            if not (item.is_dir() and item.name.startswith(prefix)):
                continue
            try:
                if stage_dir is None or item.stat().st_mtime >= stage_dir.stat().st_mtime:
                    stage_dir = item
            except OSError:
                continue
    except OSError:
        return 0, 0
    if stage_dir is None:
        return 0, 0
    png_count = 0
    try:
        with os.scandir(stage_dir / "frames") as iterator:
            for child in iterator:
                if child.name.endswith(".png") and child.is_file():
                    png_count += 1
    except OSError:
        pass
    with entry._lock:
        expected = entry._expected_png
    if expected is None:
        expected = _expected_png_count(entry.run_dir)
        with entry._lock:
            entry._expected_png = expected
    return png_count, expected
