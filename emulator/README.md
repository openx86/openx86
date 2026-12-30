# Emulator — Native Linux / WSLg Desktop Workbench

`emulator/` is a self-contained **Qt5 native desktop workbench**: simulation, VGA frame
reconstruction, timeline/manifest, PNG/GIF/MP4 export, and compressed recording archives are
all built into `backend.py`, `record_archive.py`, `rtl/`, and `testbenches.json`. It opens
directly as a desktop window on Linux or WSLg (Windows 11) without a browser or local HTTP
port. Recordings are stored by default as maximum-compression archives in `emulator/records/`
(configurable via `config.ini` or Preferences); simulation run directories live in
`emulator/runs/`.

## Highlights

| Area | Capability |
| --- | --- |
| Window & Graphics | Professional EDA workbench styling: panel headers, native Fusion menus/dialogs, waveform-style time ruler and cursor readouts, monospace data tables, segmented status bar; 13 pt default font (adjustable), high-DPI scaling; nearest-neighbor VGA scaling with cached pixmaps, CRT scanlines/vignette, 1:1 / 2× / fullscreen monitor, native Fusion spin boxes |
| Layout | Recording library on the left with Run/Rebuild actions, search, sort/rename/delete toolbar; **compiling, queued and running jobs are pinned to the top** with status colors, progress bars, percentages, stage timing and live counters; transport controls directly above the timeline |
| Library Management | Job queue (compiling amber / running blue / generating purple / queued gray / failed red); double-click a recording (or press Enter, or right-click the bold **Open Recording** first item) to open it — single-click only selects without extracting; jobs open their progress/log dialog the same way. Multi-select recordings (Ctrl/Shift click, Ctrl+A), batch deletion, F2 rename (title and archive ID with favorites/recent sync), favorites, copy ID, open directory; sort by creation time, title, duration, cycles, frames, disk size, or verdict |
| Compressed Archives & Tmp Cache | Recordings are saved as `records/<id>.ox86` archives with per-member zlib **level 9** (highest) compression and a compressed index. Opening a recording streams-extracts it once into the system temporary directory (`openx86-record-cache`) with live decompression progress in the status bar (percentage, extracted bytes, and current member tooltip); subsequent opens are pure cache hits with no decompression and no progress bar. Least-Recently-Used (LRU) eviction removes the oldest cached recordings when tmp disk space, available memory, or the cache byte budget runs low. Legacy uncompressed `records/<id>/` directories remain supported. |
| Playback Engine | 60 Hz smooth cycle advancement (0.25×–4×), LRU image cache to eliminate scrubbing flicker; snap-on-click / continuous-drag seeking, Shift frame stepping, wheel stepping by second or VGA frame; hot-path caches (binary frame search, dirty-checked state refresh, incremental UART text, incremental event coloring, precomputed timeline marks, batched thumbnail decoding) |
| Replay Inspector | Architectural bit-field registers (`EFLAGS`, `CR0`, `CR4`, `FCW`, `FSW`) are placed on their own full-width row as a two-row bit table: meaning names (`CF`, `ZF`, `IOPL[1]`, …) on top with descriptive tooltips on hover, and actual bit values below (`0` in red, `1` in green). Each segment register's `Descriptor` and `Selector` appear on the same row, while different segment registers (`CS`, `DS`, `ES`, `FS`, `GS`, `SS`) are placed on separate rows. All UI text uses standard technical English. |
| Timeline & Filmstrip | Adaptive second ticks, color-coded event markers, VGA change ticks, hover time/cycle readouts; unique-screen filmstrip thumbnails decoded in background batches, click to jump to the frame's start cycle |
| Responsive Interaction | Heavy work (archive extraction, manifest loading, frame/state reads, event/library filtering, job polling, video export) runs on background worker pools with queued callbacks; UI updates are batched and coalesced by generation so logic never blocks the UI thread. |
| Run Experience | Preset and custom TB launcher, plusargs table editor, stage progress and live log tail, **live VGA frame preview inside the monitor**; multiple testbenches can be submitted and execute sequentially; double-click a job row for full progress and log; successful jobs auto-open playback |
| WSL Integration | Double-click `launch_wsl.bat` or `launch_wsl.ps1` to open a WSLg native window; auto-detects `DISPLAY`, installs PyQt5 if needed; MP4/GIF/directories can be opened with Windows default apps |
| Personalization | Classic Light EDA theme by default (native Fusion menus), optional Classic Dark; all preferences stored in `emulator/config.ini`; complete keyboard shortcuts (F1) and environment diagnostics (`doctor`) |

## Quick Start

### State and Memory Inspection

The shared SoC testbench samples CPU, selected chipset, and bus state every 65,536 simulation
cycles; the standalone VGA test card samples every 50,000 cycles or on screen changes. Live
views show the latest complete sample; replay shows the most recent sample at or before the
selected cycle. Changes shorter than the sampling interval may not be visible.

When running the shared SoC testbench, the **Memory** tab supports physical, CPU linear, and
segment:offset views of RAM, VGA, and BIOS; unmapped or untranslatable regions show `??`.
Address translation and byte reads use the same cycle's state and never trigger device
register side effects. Paging matches the current RTL (two-level 4 KiB tables; large pages are
not implemented). The standalone VGA test card exposes VRAM at `0xA0000`. Hex, ASCII,
selected-byte binary, and contiguous binary views are supported, and live memory refreshes on
sample boundaries.

### Recording Format

Preset simulations produce `cycles.dat` inside the compressed archive: an initial memory and
register checkpoint plus per-cycle state changes and memory writes, organized as compressed
blocks with checkpoints for fast forward/backward seeking. SoC recordings capture SDRAM, VGA,
and BIOS shadow; the standalone VGA test card captures full VRAM. A recording is marked failed
if writing or closing the capture fails. The library only lists recordings with cycle-accurate
data; legacy files are not deleted.

The shared SoC and standalone VGA presets enable cycle recording. Custom testbenches must call
the `emu_cycle_capture_pkg` capture API to produce replayable recordings. Building the capture
library requires a C++ compiler and zlib development headers (`zlib1g-dev` on Ubuntu).

### Windows → WSL Native GUI (Recommended)

Prerequisites: WSL2 + Ubuntu (or another Linux distro), Windows 11 WSLg, Verilator 5.x inside WSL.

- **Double-click** `emulator/launch_wsl.bat` (or run `.\emulator\launch_wsl.ps1` in PowerShell)
- Or from a Windows command prompt:

```bat
python emulator\emulator.py wsl
powershell -ExecutionPolicy Bypass -File emulator\launch_wsl.ps1 -Recording vga_testcard
```

On first launch, if PyQt5, fonts, or Pillow is missing, the launcher attempts to install them
(use `--no-install` to disable, or run `./emulator/scripts/install_deps.sh` manually).
Set `WSL_DISTRO=Ubuntu` or pass `-Distro Ubuntu` to select a distribution.

### Linux / WSL Terminal

```sh
# One-command launch (checks DISPLAY and dependencies)
./emulator/launch.sh

# Install native GUI dependencies only (PyQt5 / Pillow / fonts / Verilator)
./emulator/scripts/install_deps.sh

# Launch a specific recording near second 2 (cycle 600000)
python3 emulator/emulator.py gui --recording vga_testcard --cycle 600000

# Environment diagnostics / toolchain check
python3 emulator/emulator.py doctor
```

When run directly inside WSL without `DISPLAY` but with WSLg's `/tmp/.X11-unix/X0`, the
launcher sets `DISPLAY=:0`. The native GUI uses no TCP ports.

## CLI Commands

`emulator/emulator.py` subcommands `run` / `rebuild` / `list` are implemented in
`emulator/emulator_cli.py`:

```sh
python3 emulator/emulator.py gui [--recording ID] [--cycle N] [--theme dark|light]
python3 emulator/emulator.py run --preset vga_testcard --name my_run --force
python3 emulator/emulator.py run --preset changwei --name changwei_boot
python3 emulator/emulator.py run --preset msdos622 --name dos_boot
python3 emulator/emulator.py run --preset post --name seabios_post
python3 emulator/emulator.py run --tb tb/device/vga/vga_testcard_emulator_tb.sv \
  --plusarg MAX_CYCLES=1680000 --cps 300000 --fps 12 --name my_card
python3 emulator/emulator.py rebuild emulator/runs/job_... --name my_rec --cps 1000000
python3 emulator/emulator.py list
python3 emulator/emulator.py doctor
python3 emulator/emulator.py wsl [--distro Ubuntu]   # Windows host only
```

SoC presets load `bios/seabios/out/bios.bin` and `bios/seabios/out/vgabios.bin` by default.
Build the SD-aware system BIOS with `sh scripts/build_openx86_sd_bios.sh` in WSL. This uses the
local `bios/seabios` Git checkout and its `openx86-seabios.config`. The BIOS exposes a
2880-sector, 80/2/18 ATA image as drive A: for DOS boot. Other geometries remain hard disks.
The existing VGA BIOS is retained when present. The template accepts `+BIOS_BIN`, `+VGABIOS_BIN`
and `+SD_IMAGE` overrides. The Changwei and DOS presets supply their respective disk images.
Recordings include VGA frames and the UART stream.

To run without the GUI, use the same testbenches with the Verilator runner from the repository
root:

```sh
./scripts/sim_tb_verilator.sh --tb tb/soc/changwei_tb.sv
./scripts/sim_tb_verilator.sh --tb tb/soc/msdos622_tb.sv -- +MAX_CYCLES=100000000
./scripts/sim_tb_verilator.sh --tb tb/soc/tpl_tb.sv -- +SD_IMAGE=images/disk/changwei/changwei.bin
```

`./emulator/launch.sh [doctor|list|run|rebuild|gui] [args...]` supports the same subcommands;
the default is `gui`.

## Keyboard Shortcuts

| Key | Function |
| --- | --- |
| `Space` / `K` | Play / Pause |
| `[` / `]` | Previous / Next cycle |
| `←` / `→` | Previous / Next second |
| `Shift+←` / `Shift+→` | Previous / Next VGA frame |
| `Ctrl+←` / `Ctrl+→` | Seek backward / forward 10 seconds |
| `Home` / `End` | Jump to start / end |
| `0`–`9` | Jump to second N |
| `J` / `L` | Seek backward / forward 1 second |
| `↑` / `↓` | Playback speed ×2 / ÷2 |
| `F11` | VGA monitor fullscreen |
| `Ctrl+R` / `Ctrl+B` | Run testbench / Rebuild recording |
| `Ctrl+F` | Search current tab |
| `Ctrl+1`…`Ctrl+6` | Switch detail tabs |
| `Ctrl+,` / `F1` | Preferences / Shortcut list |
| `F2` | Rename selected recording (library) |
| `Del` / `Backspace` | Delete selected recordings or dismiss job records |
| `Ctrl` / `Shift` + Click | Multi-select library entries |
| `Ctrl+A` | Select all library entries |

## Directory Layout

```text
emulator/
├── README.md
├── emulator.py              # CLI entry: gui / run / rebuild / list / doctor / wsl
├── emulator_cli.py          # run / rebuild / list command implementation
├── backend.py               # Verilator runner, VGA frame reconstruction, manifest and media export
├── record_archive.py        # Level-9 recording archives and system-tmp LRU extraction cache
├── register_fields.py       # x86 bit-field definitions for the replay register inspector
├── config.ini               # Preferences ([paths] records_dir + [settings] theme/font/geometry/favorites)
├── records/                 # Default compressed archive storage (configurable)
├── runs/                    # Simulation working directories (generated)
├── core.py                  # Backend bridge, JobQueue, archive rename/delete, settings, frame cache, diagnostics
├── testbenches.json         # Preset registry
├── rtl/                     # emu_trace_pkg.sv and emu_vga_recorder.sv
├── tb/                      # Compatible system-level testbenches and capture helpers
├── ui/
│   ├── theme.py             # Classic Light/Dark Fusion palettes, scoped QSS, event/job colors
│   ├── widgets.py           # VGA monitor, timeline, filmstrip, library delegate, log highlighter, toasts
│   ├── memory_widget.py     # Hex/ASCII/binary memory view
│   ├── dialogs.py           # Run launcher, rebuild, rename, preferences, shortcuts, diagnostics
│   └── main_window.py       # Main window, replay inspector, and playback engine
├── launch.sh                # Linux/WSL launcher (auto-detects DISPLAY and dependencies)
├── launch_wsl.bat           # Windows double-click launcher (WSLg native GUI)
├── launch_wsl.ps1           # PowerShell launcher (-Distro / -Recording / -Theme)
└── scripts/
    └── install_deps.sh      # PyQt5 / Pillow / fonts / Verilator installer
```

MP4 export prefers `ffmpeg` (from PATH or the bundled static binary in `imageio-ffmpeg`) and
falls back to OpenCV `mp4v`.

## Troubleshooting

- **No DISPLAY after double-clicking `launch_wsl.bat`**: ensure WSLg is installed on Windows 11
  (`wsl --update`), or start VcXsrv / Xvfb inside WSL and set `DISPLAY`.
- **Glyphs render as boxes**: install a Unicode font package in WSL via
  `./emulator/scripts/install_deps.sh`.
- **PyQt5 is missing**: run `./emulator/scripts/install_deps.sh` (or `launch.sh --install`).
- **Replay works but new simulations fail**: install Verilator 5.x and `build-essential`, then
  run `python3 emulator/emulator.py doctor` for detailed diagnostics.
- **Generated recording lacks MP4**: install `ffmpeg` or run
  `./emulator/scripts/install_deps.sh` (installs `imageio-ffmpeg`), then rebuild the recording;
  existing archives are not upgraded automatically.
- **Background jobs and queue**: submitting a job continues after the launcher dialog closes.
  Multiple testbenches can be queued and execute sequentially in the current native process
  (only one Verilator job at a time, matching the backend contract); closing the main window
  terminates running and queued jobs.
