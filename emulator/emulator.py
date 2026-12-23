#!/usr/bin/env python3
"""OpenX86 Emulator Studio command line entry point.

Examples:
    python emulator/emulator.py gui
    python emulator/emulator.py run --preset seabios_post --name seabios_post --force
    python emulator/emulator.py run --tb emulator/tbs/vga_testcard_emulator_tb.sv \
        --plusarg MAX_CYCLES=1680000 --cps 300000 --fps 12
    python emulator/emulator.py rebuild emulator/runs/test_card --name testcard --cps 300000
    python emulator/emulator.py list
"""

from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path
from typing import Any

try:  # pragma: no cover
    from . import backend
except ImportError:  # pragma: no cover
    import backend


def _ensure_utf8_stdout() -> None:
    for stream in (sys.stdout, sys.stderr):
        reconfigure = getattr(stream, "reconfigure", None)
        if reconfigure:
            try:
                reconfigure(encoding="utf-8", errors="replace")
            except Exception:
                pass


def _preset_by_id(preset_id: str) -> dict[str, Any]:
    for entry in backend.load_registry():
        if entry.get("id") == preset_id:
            return entry
    known = ", ".join(entry.get("id", "?") for entry in backend.load_registry())
    raise backend.EmulatorError(f"Unknown preset: {preset_id!r} (available: {known})")


def _parse_plusargs(items: list[str] | None) -> dict[str, str]:
    result: dict[str, str] = {}
    for item in items or []:
        text = item.strip().lstrip("+")
        if not text:
            continue
        key, sep, value = text.partition("=")
        if not sep:
            raise backend.EmulatorError(f"--plusarg expects KEY=VALUE, got: {item!r}")
        result[key.strip()] = value.strip()
    return result


def _build_run_request(args: argparse.Namespace) -> dict[str, Any]:
    entry: dict[str, Any] | None = None
    if args.preset:
        entry = _preset_by_id(args.preset)
    tb = args.tb or (entry.get("tb") if entry else None)
    if not tb:
        raise backend.EmulatorError("Provide --preset <id> or --tb <repo-relative .sv path>.")
    if entry is None:
        try:
            tb_rel, _ = backend._normalize_tb_path(tb)  # noqa: SLF001 - shared validation
            entry = backend.registry_entry(tb_rel)
        except backend.EmulatorError:
            entry = None
    if entry and tb and not args.tb:
        tb = entry["tb"]
    defaults = (entry or {}).get("defaults", {})
    plusargs: dict[str, str] = {}
    if entry:
        for spec in entry.get("plusargs", []):
            plusargs[spec["name"]] = str(spec.get("default", ""))
    plusargs.update(_parse_plusargs(args.plusarg))
    if entry and args.max_cycles is not None:
        plusargs["MAX_CYCLES"] = str(args.max_cycles)
    request: dict[str, Any] = {
        "tb": tb,
        "top": args.top or (entry.get("top") if entry else None),
        "name": args.name,
        "cycles_per_second": args.cps if args.cps is not None else defaults.get("cycles_per_second", 1_000_000),
        "video_fps": args.fps if args.fps is not None else defaults.get("video_fps", 12),
        "plusargs": plusargs,
        "overwrite": bool(args.force),
    }
    if entry and not args.tb:
        request["vga_timing"] = defaults.get("vga_timing")
    return request


def cmd_gui(args: argparse.Namespace) -> int:
    try:
        from . import server
    except ImportError:
        import server

    server.run_gui(host=args.host, port=args.port, open_browser=not args.no_browser)
    return 0


def cmd_run(args: argparse.Namespace) -> int:
    request = _build_run_request(args)
    runner = backend.Runner()
    job = runner.start_job(request)
    print(f"[emulator] job {job.job_id}: tb={job.req['tb']} top={job.req['top']}", flush=True)
    last_stage = ""
    last_heartbeat = time.time()
    last_log_count = 0
    while True:
        snapshot = job.snapshot()
        stage = snapshot["stage"]
        if stage != last_stage:
            print(f"[{snapshot['elapsed_seconds']:6.1f}s] {stage}", flush=True)
            last_stage = stage
        now = time.time()
        tail = snapshot["log_tail"]
        if now - last_heartbeat >= 5.0 and snapshot["status"] == "running":
            if snapshot.get("stage_index") == 2:
                last_line = next((line for line in reversed(tail) if line.strip()), "")
                if last_line:
                    print(f"[{snapshot['elapsed_seconds']:6.1f}s]   {last_line[:150]}", flush=True)
            elif snapshot.get("stage_index") == 1:
                print(f"[{snapshot['elapsed_seconds']:6.1f}s] Compilation in progress (Verilator / g++ building the simulation model)...", flush=True)
            else:
                print(f"[{snapshot['elapsed_seconds']:6.1f}s] {stage} in progress ...", flush=True)
            last_heartbeat = now
        last_log_count = len(tail)
        if snapshot["status"] in ("success", "failed"):
            break
        time.sleep(0.3)
    if snapshot["status"] == "failed":
        print(f"[emulator] FAILED: {snapshot.get('error')}", file=sys.stderr, flush=True)
        for line in snapshot["log_tail"][-25:]:
            print(f"  | {line}", file=sys.stderr)
        return 1
    rec = snapshot.get("recording") or {}
    print("[emulator] SUCCESS", flush=True)
    print(f"  recording      : {rec.get('id')}")
    print(f"  title          : {rec.get('title')}")
    print(f"  verdict        : {rec.get('verdict')}")
    print(f"  total cycles   : {rec.get('total_cycles'):,}")
    print(f"  duration       : {rec.get('duration_seconds'):.3f} s "
          f"({rec.get('cycles_per_second'):,} cycles/s; integer seconds 0..{rec.get('max_second')})")
    print(f"  VGA frames     : {rec.get('frames')} completed / {rec.get('frames_changed')} unique screens")
    print(f"  outputs        : mp4={rec.get('has_mp4')} gif={rec.get('has_gif')} poster=yes")
    print(f"  directory      : emulator/recordings/{rec.get('id')}")
    print(f"  view           : python emulator/emulator.py gui  -> http://127.0.0.1:8765/")
    return 0


def cmd_rebuild(args: argparse.Namespace) -> int:
    manifest = backend.rebuild_recording(
        Path(args.run_dir),
        args.name or Path(args.run_dir).name,
        args.cps,
        args.fps,
        overwrite=bool(args.force),
    )
    summary = backend.recording_summary(manifest)
    print(f"[emulator] rebuilt recording: {summary['id']}")
    print(f"  duration : {summary['duration_seconds']:.3f} s, max_second={summary['max_second']}")
    print(f"  frames   : {summary['frames']} completed / {summary['frames_changed']} unique")
    print(f"  outputs  : {', '.join(k for k, v in manifest.get('outputs', {}).items() if v)}")
    if manifest.get("warnings"):
        for warning in manifest["warnings"]:
            print(f"  warning  : {warning}")
    return 0


def cmd_list(_args: argparse.Namespace) -> int:
    rows = backend.list_recordings()
    if not rows:
        print("No recordings yet. Run: python emulator/emulator.py run --preset vga_testcard")
        return 0
    print(f"{'id':28} {'verdict':7} {'seconds':>8} {'cycles':>12} {'frames':>7} {'unique':>6}  title")
    for row in rows:
        print(
            f"{row['id']:28} {row['verdict']:7} {row['duration_seconds']:8.3f} "
            f"{row['total_cycles']:12,} {row['frames']:7} {row['frames_changed']:6}  {row['title']}"
        )
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="emulator.py",
        description="OpenX86 Emulator Studio: run testbenches, record VGA, and browse the timeline GUI.",
    )
    sub = parser.add_subparsers(dest="command")

    gui = sub.add_parser("gui", help="Start the local GUI server and browser playback studio.")
    gui.add_argument("--host", default="127.0.0.1")
    gui.add_argument("--port", type=int, default=8765)
    gui.add_argument("--no-browser", action="store_true", help="Do not open the browser automatically.")
    gui.set_defaults(func=cmd_gui)

    run = sub.add_parser("run", help="Run a testbench with Verilator and build a recording.")
    run.add_argument("--preset", help="Registry preset id (e.g. seabios_post, changwei_boot, vga_testcard).")
    run.add_argument("--tb", help="Testbench .sv path inside the repository.")
    run.add_argument("--top", help="Top module name (defaults to the testbench filename stem).")
    run.add_argument("--name", help="Recording id / output folder name (defaults to preset id).")
    run.add_argument("--cps", type=int, help="Timeline cycles per second.")
    run.add_argument("--fps", type=int, help="Recorded video frames per second (1..60).")
    run.add_argument("--max-cycles", type=int, help="Shortcut for +MAX_CYCLES=<n>.")
    run.add_argument("--plusarg", action="append", metavar="KEY=VALUE", help="Extra/override plusarg.")
    run.add_argument("--force", action="store_true", help="Overwrite an existing recording id.")
    run.set_defaults(func=cmd_run)

    rebuild = sub.add_parser("rebuild", help="Rebuild PNG/GIF/MP4/manifest from an existing run directory.")
    rebuild.add_argument("run_dir", help="Path to a run directory containing trace.log/frames.log.")
    rebuild.add_argument("--name", help="Recording id (defaults to run directory name).")
    rebuild.add_argument("--cps", type=int, default=1_000_000)
    rebuild.add_argument("--fps", type=int, default=12)
    rebuild.add_argument("--force", action="store_true", help="Overwrite an existing recording id.")
    rebuild.set_defaults(func=cmd_rebuild)

    listing = sub.add_parser("list", help="List available recordings.")
    listing.set_defaults(func=cmd_list)
    return parser


def main(argv: list[str] | None = None) -> int:
    _ensure_utf8_stdout()
    parser = build_parser()
    args = parser.parse_args(argv)
    if not getattr(args, "command", None):
        args = parser.parse_args(["gui"])
    try:
        return int(args.func(args))
    except backend.EmulatorError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    except KeyboardInterrupt:
        print("\n[emulator] interrupted", file=sys.stderr)
        return 130


if __name__ == "__main__":
    raise SystemExit(main())
