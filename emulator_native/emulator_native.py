#!/usr/bin/env python3
"""OpenX86 Emulator Native CLI: native Linux / WSLg desktop GUI and shared simulation commands."""

from __future__ import annotations

import argparse
import os
import shlex
import shutil
import subprocess
import sys
from pathlib import Path

NATIVE_DIR = Path(__file__).resolve().parent
ROOT = NATIVE_DIR.parent
if str(NATIVE_DIR) not in sys.path:
    sys.path.insert(0, str(NATIVE_DIR))
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

import core  # noqa: E402
from ui.theme import apply_qt_theme  # noqa: E402


def _native_cli():
    """Load the native CLI implementation for run / rebuild / list."""
    import importlib.util

    path = NATIVE_DIR / "emulator_cli.py"
    spec = importlib.util.spec_from_file_location("openx86_emulator_cli", path)
    if spec is None or spec.loader is None:
        raise core.EmulatorError(f"Cannot load native CLI: {path}")
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


def _ensure_utf8() -> None:
    for stream in (sys.stdout, sys.stderr):
        reconfigure = getattr(stream, "reconfigure", None)
        if reconfigure:
            try:
                reconfigure(encoding="utf-8", errors="replace")
            except Exception:
                pass


def cmd_gui(args: argparse.Namespace) -> int:
    try:
        core.import_qt()
    except RuntimeError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    from PyQt5 import QtCore, QtWidgets

    if os.name == "posix" and not (os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY")):
        print(
            "error: no DISPLAY / WAYLAND_DISPLAY found. Run inside a Linux desktop or WSLg, "
            "or set DISPLAY to your X server.",
            file=sys.stderr,
        )
        return 2
    settings = core.Settings()
    if args.theme:
        settings.set("theme", args.theme)
    if args.no_scanlines:
        settings.set("scanlines", False)
    QtWidgets.QApplication.setAttribute(QtCore.Qt.AA_EnableHighDpiScaling, True)
    try:
        QtWidgets.QApplication.setHighDpiScaleFactorRoundingPolicy(
            QtCore.Qt.HighDpiScaleFactorRoundingPolicy.PassThrough
        )
    except AttributeError:
        pass
    app = QtWidgets.QApplication(sys.argv)
    app.setApplicationName("OpenX86 Emulator Native")
    apply_qt_theme(app, settings)
    from emulator_native.ui.main_window import MainWindow

    env = core.detect_environment()
    runner = core.JobQueue()
    window = MainWindow(
        settings,
        runner,
        env,
        initial_recording=args.recording,
    )
    if args.cycle is not None:
        window.set_cycle(int(args.cycle))
    window.show()
    return int(app.exec_())


def cmd_doctor(_args: argparse.Namespace) -> int:
    settings = core.Settings()
    env = core.detect_environment()
    print("=" * 66)
    print(" OpenX86 Emulator Native — Environment Diagnostics")
    print("=" * 66)
    for key in ("platform", "python", "wsl", "wslg", "display", "wayland_display", "qt_available", "pil_available"):
        print(f"  {key:18}: {env.get(key)}")
    print(f"  {'repo':18}: {env['repo']}")
    print(f"  {'config':18}: {settings.path}")
    print(f"  {'records_dir':18}: {settings.records_dir_path()}")
    print(f"  {'verilator':18}: {env.get('verilator') or 'NOT FOUND'}")
    video = env.get("video", {}) if isinstance(env.get("video"), dict) else {}
    if video.get("ffmpeg"):
        print(f"  {'video_encoder':18}: ffmpeg ({video.get('source')})")
    elif video.get("opencv"):
        print(f"  {'video_encoder':18}: OpenCV mp4v")
    else:
        print(f"  {'video_encoder':18}: NOT FOUND (run ./emulator_native/scripts/install_deps.sh)")
    print(f"  {'recordings':18}: {len(core.backend.list_recordings())}")
    print("-" * 66)
    problems = []
    if os.name == "nt":
        import shutil
        if not (shutil.which("wsl.exe") or shutil.which("wsl")):
            problems.append("WSL not found → install WSL2 with Ubuntu and WSLg (Windows 11)")
        else:
            print(" Windows host: native GUI runs inside WSLg; launch with: python emulator_native/emulator_native.py wsl")
        if problems:
            print(" Issues:")
            for item in problems:
                print(f"   - {item}")
            return 1
        print(" All checks passed. Launch with: python emulator_native/emulator_native.py wsl")
        return 0
    if not env["qt_available"]:
        problems.append("PyQt5 missing → run: ./emulator_native/scripts/install_deps.sh")
    if not env["pil_available"]:
        problems.append("Pillow missing → run: ./emulator_native/scripts/install_deps.sh")
    video = env.get("video", {}) if isinstance(env.get("video"), dict) else {}
    if not video.get("ffmpeg") and not video.get("opencv"):
        problems.append("MP4 encoder missing → run: ./emulator_native/scripts/install_deps.sh")
    if os.name == "posix" and not (env["display"] or env["wayland_display"]):
        problems.append("No DISPLAY → use WSLg (Windows 11) or an X server (VcXsrv / Xvfb)")
    if not env["toolchain_ok"]:
        problems.append("Verilator missing → sudo apt-get install verilator build-essential python3")
    if problems:
        print(" Issues:")
        for item in problems:
            print(f"   - {item}")
        return 1
    print(" All checks passed. Launch with: ./emulator_native/launch.sh")
    return 0


def cmd_wsl(args: argparse.Namespace) -> int:
    """Launch the native GUI inside WSL directly from a Windows host."""
    if os.name != "nt":
        print("error: the 'wsl' command is only used on Windows hosts.", file=sys.stderr)
        return 2
    wsl = shutil.which("wsl.exe") or shutil.which("wsl")
    if not wsl:
        print("error: wsl.exe not found. Install WSL2 with Ubuntu and WSLg.", file=sys.stderr)
        return 2
    try:
        wsl_root = subprocess.check_output(
            [wsl, "-e", "wslpath", "-a", "-u", str(ROOT)],
            text=True,
            stderr=subprocess.STDOUT,
            timeout=15,
        ).strip()
        if not wsl_root.startswith("/"):
            raise subprocess.SubprocessError(wsl_root)
    except (OSError, subprocess.SubprocessError) as exc:
        print(f"error: cannot resolve WSL repository path: {exc}", file=sys.stderr)
        return 2
    extra: list[str] = []
    if args.distro:
        extra = ["--distro", args.distro]
    forwarded = list(args.launch_args)
    script = f"cd {shlex.quote(wsl_root)} && exec ./emulator_native/launch.sh {shlex.join([*extra, *forwarded])}"
    cmd = [wsl, *extra, "-e", "bash", "-lc", script]
    print("[emulator_native] launching native GUI in WSL:", wsl_root, flush=True)
    try:
        return int(subprocess.call(cmd))
    except KeyboardInterrupt:
        return 130


def _forward_cli_command(argv: list[str]) -> int:
    """Translate subcommands that share the native CLI implementation."""
    core.Settings()  # apply config.ini records_dir before the backend runs
    cli = _native_cli()
    cli._ensure_utf8_stdout()
    parser = cli.build_parser()
    args = parser.parse_args(argv)
    return int(args.func(args))


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="emulator_native.py",
        description="OpenX86 Emulator Native: Linux/WSLg native GUI with a self-contained Verilator simulation backend.",
    )
    sub = parser.add_subparsers(dest="command")

    gui = sub.add_parser("gui", help="Launch the native desktop GUI (default).")
    gui.add_argument("--recording", help="Recording id to open on startup.")
    gui.add_argument("--cycle", type=int, help="Initial playback cycle.")
    gui.add_argument("--theme", choices=("dark", "light"), help="Override color theme.")
    gui.add_argument("--no-scanlines", action="store_true", help="Disable CRT scanline overlay.")
    gui.set_defaults(func=cmd_gui)

    run = sub.add_parser("run", help="Run a testbench and build a recording (shared backend).")
    run.add_argument("web_args", nargs=argparse.REMAINDER, help="Arguments forwarded to emulator_native/emulator_cli.py run.")
    run.set_defaults(func=lambda a: _forward_cli_command(["run", *a.web_args]))

    rebuild = sub.add_parser("rebuild", help="Rebuild a recording from an existing run directory.")
    rebuild.add_argument("web_args", nargs=argparse.REMAINDER)
    rebuild.set_defaults(func=lambda a: _forward_cli_command(["rebuild", *a.web_args]))

    listing = sub.add_parser("list", help="List available recordings.")
    listing.set_defaults(func=lambda a: _forward_cli_command(["list"]))

    doctor = sub.add_parser("doctor", help="Check Qt, display, Verilator and WSLg availability.")
    doctor.set_defaults(func=cmd_doctor)

    wsl = sub.add_parser("wsl", help="From Windows, open the native GUI inside WSL directly.")
    wsl.add_argument("--distro", help="WSL distribution name (e.g. Ubuntu).")
    wsl.add_argument("launch_args", nargs=argparse.REMAINDER, help="Arguments forwarded to launch.sh.")
    wsl.set_defaults(func=cmd_wsl)
    return parser


def main(argv: list[str] | None = None) -> int:
    _ensure_utf8()
    parser = build_parser()
    raw = list(sys.argv[1:] if argv is None else argv)
    if raw and raw[0] in ("--help", "-h"):
        parser.print_help()
        return 0
    # Forward simulation commands verbatim (argparse REMAINDER does not accept leading options).
    if raw and raw[0] in ("run", "rebuild"):
        return _forward_cli_command(raw)
    if raw and raw[0] == "wsl":
        rest = raw[1:]
        distro = ""
        if rest and rest[0] == "--distro" and len(rest) > 1:
            distro, rest = rest[1], rest[2:]
        return cmd_wsl(argparse.Namespace(distro=distro, launch_args=rest))
    if not raw or raw[0].startswith("-"):
        args = parser.parse_args(["gui", *raw])
    else:
        args = parser.parse_args(raw)
    try:
        return int(args.func(args))
    except core.EmulatorError as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 2
    except KeyboardInterrupt:
        print("\n[emulator_native] interrupted", file=sys.stderr)
        return 130


if __name__ == "__main__":
    raise SystemExit(main())
