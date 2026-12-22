#!/usr/bin/env python3
"""Local HTTP server and JSON API for OpenX86 Emulator Studio."""

from __future__ import annotations

import io
import json
import mimetypes
import threading
import time
import urllib.parse
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any

try:  # pragma: no cover - import style depends on entry point
    from . import backend
except ImportError:  # pragma: no cover
    import backend

MAX_BODY_BYTES = 256 * 1024
CONTENT_TYPES = {
    ".html": "text/html; charset=utf-8",
    ".js": "application/javascript; charset=utf-8",
    ".css": "text/css; charset=utf-8",
    ".json": "application/json; charset=utf-8",
    ".png": "image/png",
    ".gif": "image/gif",
    ".mp4": "video/mp4",
    ".webm": "video/webm",
    ".svg": "image/svg+xml",
    ".log": "text/plain; charset=utf-8",
    ".txt": "text/plain; charset=utf-8",
}


class EmulatorServer(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True

    def __init__(self, address: tuple[str, int], runner: backend.Runner, toolchain: dict[str, Any]):
        super().__init__(address, EmulatorRequestHandler)
        self.runner = runner
        self.toolchain = toolchain
        self.started_at = time.time()


class EmulatorRequestHandler(BaseHTTPRequestHandler):
    server: EmulatorServer
    protocol_version = "HTTP/1.1"

    # Quiet down per-request access logs (the GUI polls the job endpoint).
    def log_message(self, fmt: str, *args: Any) -> None:  # noqa: A003
        return

    # ------------------------------------------------------------------ utils
    def _send_bytes(
        self,
        status: int,
        body: bytes,
        content_type: str,
        extra_headers: dict[str, str] | None = None,
    ) -> None:
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        if extra_headers:
            for key, value in extra_headers.items():
                self.send_header(key, value)
        self.end_headers()
        if self.command != "HEAD":
            try:
                self.wfile.write(body)
            except (BrokenPipeError, ConnectionResetError):
                pass

    def _send_json(self, status: int, payload: Any) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self._send_bytes(status, body, "application/json; charset=utf-8")

    def _send_error_json(self, status: int, message: str, extra: dict[str, Any] | None = None) -> None:
        payload: dict[str, Any] = {"error": message}
        if extra:
            payload.update(extra)
        self._send_json(status, payload)

    def _send_file(self, path: Path, content_type: str | None = None) -> None:
        if not path.is_file():
            self._send_error_json(404, "File not found.")
            return
        ctype = content_type or CONTENT_TYPES.get(path.suffix.lower()) or "application/octet-stream"
        data = path.read_bytes()
        self._send_bytes(200, data, ctype)

    def _read_json_body(self) -> dict[str, Any]:
        try:
            length = int(self.headers.get("Content-Length", "0"))
        except ValueError as exc:
            raise backend.EmulatorError("Invalid Content-Length header.") from exc
        if length < 0 or length > MAX_BODY_BYTES:
            raise backend.EmulatorError("Request body is too large.")
        raw = self.rfile.read(length) if length else b"{}"
        try:
            payload = json.loads(raw.decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError) as exc:
            raise backend.EmulatorError(f"Invalid JSON body: {exc}") from exc
        if not isinstance(payload, dict):
            raise backend.EmulatorError("JSON body must be an object.")
        return payload

    # ------------------------------------------------------------------ routes
    def do_GET(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlsplit(self.path)
        route = urllib.parse.unquote(parsed.path)
        query = urllib.parse.parse_qs(parsed.query)

        if route in ("/", "/index.html"):
            self._send_file(backend.GUI_DIR / "index.html", "text/html; charset=utf-8")
            return
        if route == "/favicon.ico":
            self._send_bytes(204, b"", "image/x-icon")
            return
        if route.startswith("/static/"):
            rel = route[len("/static/"):]
            self._send_gui_file(rel)
            return
        if route == "/api/state":
            active = self.server.runner.active_job()
            self._send_json(
                200,
                {
                    "recordings": backend.list_recordings(),
                    "testbenches": backend.load_registry(),
                    "active_job": active.snapshot() if active else None,
                    "toolchain": self.server.toolchain,
                    "server": {
                        "started_at": self.server.started_at,
                        "mode": "wsl" if self.server.toolchain.get("mode") == "wsl" else "native",
                        "recordings_dir": "emulator/recordings",
                        "runs_dir": "emulator/runs",
                    },
                },
            )
            return
        if route == "/api/recordings":
            self._send_json(200, {"recordings": backend.list_recordings()})
            return
        if route.startswith("/api/recordings/"):
            rid = route[len("/api/recordings/"):].strip("/")
            try:
                manifest = backend.load_manifest(rid)
            except backend.EmulatorError as exc:
                self._send_error_json(404, str(exc))
                return
            # Attach a short log tail so the overview can show the PASS line even before sim.log loads.
            self._send_json(200, manifest)
            return
        if route.startswith("/api/jobs/") and route.endswith("/frame"):
            job_id = route[len("/api/jobs/"):-len("/frame")].strip("/")
            job = self.server.runner.get_job(job_id)
            if job is None:
                self._send_error_json(404, "Job not found.")
                return
            try:
                frames = backend.parse_frames_log(job.run_dir)
                frame = next((item for item in reversed(frames) if item["changed"]), None)
                if frame is None:
                    self._send_bytes(204, b"", "image/png")
                    return
                source = backend._resolve_frame_file(job.run_dir, frame["raw_file"])
                if getattr(job, "_live_frame_source", None) != str(source):
                    pixels = backend.read_hex_frame(source, 640, 480)
                    image = backend.rgb_bytes_to_pil(pixels, 640, 480)
                    buf = io.BytesIO()
                    image.save(buf, format="PNG")
                    job._live_frame_png = buf.getvalue()
                    job._live_frame_source = str(source)
                self._send_bytes(200, job._live_frame_png, "image/png")
            except (backend.EmulatorError, OSError, ValueError):
                self._send_bytes(204, b"", "image/png")
            return
        if route.startswith("/api/jobs/"):
            job_id = route[len("/api/jobs/"):].strip("/")
            job = self.server.runner.get_job(job_id)
            if job is None:
                self._send_error_json(404, "Job not found (the server may have restarted).")
                return
            self._send_json(200, job.snapshot())
            return
        if route.startswith("/recordings/"):
            self._send_recording_file(route[len("/recordings/"):])
            return
        if route == "/api/export-options":
            self._send_json(200, {"formats": ["mp4", "gif", "png"]})
            return
        self._send_error_json(404, "Not found.")

    def do_HEAD(self) -> None:  # noqa: N802
        self.do_GET()

    def do_POST(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlsplit(self.path)
        route = urllib.parse.unquote(parsed.path)
        if route == "/api/run":
            try:
                payload = self._read_json_body()
            except backend.EmulatorError as exc:
                self._send_error_json(400, str(exc))
                return
            try:
                job = self.server.runner.start_job(payload)
            except backend.EmulatorError as exc:
                active = self.server.runner.active_job()
                status = 409 if active and active.status in ("queued", "running") else 400
                extra = {"active_job_id": active.job_id} if active else None
                self._send_error_json(status, str(exc), extra)
                return
            print(f"[emulator] job {job.job_id} started: {job.req['tb']} -> {job.req['recording_id']}", flush=True)
            self._send_json(202, {"job": job.snapshot()})
            return
        self._send_error_json(404, "Not found.")

    # ---------------------------------------------------------------- helpers
    def _send_gui_file(self, rel: str) -> None:
        base = backend.GUI_DIR.resolve()
        target = (base / rel).resolve()
        if base not in target.parents or not target.is_file():
            self._send_error_json(404, "Static asset not found.")
            return
        self._send_file(target)

    def _send_recording_file(self, tail: str) -> None:
        parts = [part for part in tail.split("/") if part]
        if len(parts) < 2:
            self._send_error_json(404, "Recording file not found.")
            return
        rid = parts[0]
        if not backend.RECORDING_ID_RE.match(rid):
            self._send_error_json(404, "Invalid recording id.")
            return
        base = (backend.RECORDINGS_DIR / rid).resolve()
        target = base.joinpath(*parts[1:]).resolve()
        if base not in target.parents or not target.is_file():
            self._send_error_json(404, "Recording file not found.")
            return
        ctype = CONTENT_TYPES.get(target.suffix.lower())
        if ctype is None:
            ctype = mimetypes.guess_type(str(target))[0] or "application/octet-stream"
        try:
            data = target.read_bytes()
        except OSError:
            self._send_error_json(404, "Recording file not readable.")
            return
        # Video/PNG files are immutable once published; allow light caching for smooth playback.
        self.send_response(200)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "public, max-age=3600")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        if self.command != "HEAD":
            try:
                self.wfile.write(data)
            except (BrokenPipeError, ConnectionResetError):
                pass


def run_gui(host: str = "127.0.0.1", port: int = 8765, open_browser: bool = True) -> None:
    # Probe once before binding so startup logs are ordered and do not delay the first request.
    runner = backend.Runner()
    toolchain = backend.probe_toolchain()
    server: EmulatorServer | None = None
    last_error: OSError | None = None
    for candidate in range(port, port + 20):
        try:
            server = EmulatorServer((host, candidate), runner, toolchain)
            break
        except OSError as exc:
            last_error = exc
    if server is None:
        raise backend.EmulatorError(f"Cannot bind a local port starting at {port}: {last_error}")
    bound_port = server.server_address[1]
    url = f"http://{host}:{bound_port}/"
    print("=" * 68, flush=True)
    print(" OpenX86 Emulator Studio", flush=True)
    print(f" URL          : {url}", flush=True)
    print(f" Recordings   : {backend.RECORDINGS_DIR}", flush=True)
    print(f" Toolchain    : {toolchain.get('verilator') or toolchain.get('error') or 'not detected'}", flush=True)
    print(f" Run mode     : {toolchain.get('mode')}", flush=True)
    print(" Press Ctrl+C to stop.", flush=True)
    print("=" * 68, flush=True)
    if open_browser:
        threading.Timer(0.6, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever(poll_interval=0.3)
    except KeyboardInterrupt:
        print("\n[emulator] shutting down ...", flush=True)
    finally:
        server.server_close()


if __name__ == "__main__":
    run_gui(open_browser=False)
