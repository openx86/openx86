#!/usr/bin/env sh
# Run a single SystemVerilog testbench with Verilator.
# Usage:
#   scripts/sim_tb_verilator.sh --tb path/to/tb.sv [--top MODULE] [--rebuild] [-- +PLUSARGS...]
# Extra args after "--" (or VERILATOR_TB_EXTRA_ARGS) are forwarded to the sim binary.
# Set VERILATOR_TB_CACHE_DIR to choose a cache directory; --rebuild bypasses it.
# Custom VERILATOR_TB_BUILD_ARGS disable caching because they can add arbitrary inputs.

# Fail fast on unset variables, pipeline errors, and missing commands.
set -eu

# Resolve the repository root from the script location, then run from it.
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# Collect the TB path and optional top-module override from the command line.
TB=""
TOP=""
REBUILD=0

# Parse --tb/--top options; "--" terminates option parsing and forwards plusargs.
while [ $# -gt 0 ]; do
  case "$1" in
    --tb)
      TB="$2"
      shift 2
      ;;
    --top)
      TOP="$2"
      shift 2
      ;;
    --rebuild)
      REBUILD=1
      shift
      ;;
    --)
      shift
      break
      ;;
    *)
      if [ -z "$TB" ]; then
        TB="$1"
      else
        echo "error: unknown argument: $1 (use -- before plusargs)" >&2
        exit 2
      fi
      shift
      ;;
  esac
done

# Append plusargs supplied through the environment to the simulator arguments.
if [ -n "${VERILATOR_TB_EXTRA_ARGS:-}" ]; then
  # shellcheck disable=SC2086
  set -- "$@" $VERILATOR_TB_EXTRA_ARGS
fi

# Reject invocations without a testbench path.
if [ -z "$TB" ]; then
  echo "error: missing --tb or TB path argument" >&2
  exit 2
fi

# Verify the Verilator toolchain is available.
if ! command -v verilator >/dev/null 2>&1; then
  echo "error: verilator not installed or not on PATH" >&2
  exit 127
fi

# Verify the requested testbench file exists.
if [ ! -f "$TB" ]; then
  echo "error: testbench not found: $TB" >&2
  exit 2
fi

# Default the top module name to the testbench filename stem.
if [ -z "$TOP" ]; then
  TOP="$(basename "$TB" .sv)"
fi

# Create a private temporary build directory and clean it up on exit.
OBJDIR="$(mktemp -d "${TMPDIR:-/tmp}/openx86_verilator_tb.XXXXXXXX")"
CACHE_STAGE=""
trap 'rm -rf "$OBJDIR"; if [ -n "$CACHE_STAGE" ]; then rm -rf "$CACHE_STAGE"; fi' EXIT
trap 'exit 1' INT TERM

# Build the RTL source list with packages first to satisfy Verilator package ordering.
RTL_LIST="${OBJDIR}/rtl_sv_files.lst"
: >"$RTL_LIST"
find rtl -type f -name '*_pkg.sv' | LC_ALL=C sort >>"$RTL_LIST"
find rtl -type f -name '*.sv' ! -name '*_pkg.sv' | LC_ALL=C sort >>"$RTL_LIST"

# Build a Verilator command file with include paths, RTL sources, and the TB.
CMDFILE="${OBJDIR}/verilator_tb.vf"
CYCLE_CAPTURE_LINK_ARGS=""
{
  printf '%s\n' "-Iinclude" "-Irtl/cpu" "-Irtl/cpu/include" "-Irtl/cpu/core/pipeline/stage_5_exu"
  cat "$RTL_LIST"
  # System and emulator testbenches share the trace and VGA recorder sources.
  case "$TB" in
    emulator/*|tb/soc/*|tb/device/vga/vga_testcard_emulator_tb.sv)
      if [ -d emulator/rtl ]; then
        find emulator/rtl -type f -name '*_pkg.sv' | LC_ALL=C sort
        find emulator/rtl -type f -name '*.sv' ! -name '*_pkg.sv' | LC_ALL=C sort
      fi
      printf '"%s"\n' "$ROOT/emulator/capture/emu_cycle_capture.cpp"
      CYCLE_CAPTURE_LINK_ARGS="-LDFLAGS -lz"
      ;;
  esac
  case "$TB" in
    emulator/tb/*|tb/soc/*)
      if [ "$TB" != "tb/soc/tpl_tb.sv" ]; then
        printf '%s\n' tb/soc/tpl_tb.sv
      fi
      ;;
  esac
  case "$TB" in
    tb/soc_top_tb.sv|tb/chipset/bios_external_model_tb.sv|emulator/*|tb/soc/*)
      printf '%s\n' tb/chipset/bios_external_model.sv ;;
  esac
  printf '%s\n' "$TB"
} >"$CMDFILE"

# Report the configuration and forward any plusargs to the simulator.
echo "Verilator TB: top=$TOP tb=$TB"
if [ "$#" -gt 0 ]; then
  printf 'Plusargs:'
  printf ' <%s>' "$@"
  printf '\n'
fi
# Log the toolchain version for reproducibility.
verilator --version

# Cache only builds with known inputs. Custom build arguments can add arbitrary
# source files, include paths, or compiler/linker inputs outside the repository.
CACHE_ENABLED=1
if [ -n "${VERILATOR_TB_BUILD_ARGS:-}" ]; then
  CACHE_ENABLED=0
  echo "Verilator cache: disabled for custom build arguments"
fi
if [ "$CACHE_ENABLED" -eq 1 ]; then
  CACHE_ROOT="${VERILATOR_TB_CACHE_DIR:-$ROOT/build/verilator_tb_cache}"
  mkdir -p "$CACHE_ROOT"
  CACHE_ROOT="$(CDPATH= cd -- "$CACHE_ROOT" && pwd)"
  CACHE_KEY="$(python3 scripts/verilator_tb_cache_key.py "$CMDFILE" "$TB" "$TOP")"
  while :; do
    CACHE_ENTRY="$CACHE_ROOT/$CACHE_KEY"
    exec 9>"$CACHE_ROOT/$CACHE_KEY.lock"
    flock 9
    LOCKED_KEY="$(python3 scripts/verilator_tb_cache_key.py "$CMDFILE" "$TB" "$TOP")"
    if [ "$LOCKED_KEY" = "$CACHE_KEY" ]; then
      break
    fi
    flock -u 9
    exec 9>&-
    CACHE_KEY="$LOCKED_KEY"
  done
  CACHE_HIT=0
  if [ "$REBUILD" -eq 0 ] && [ -x "$CACHE_ENTRY/sim" ] && [ -f "$CACHE_ENTRY/sim.sha256" ]; then
    if (cd "$CACHE_ENTRY" && sha256sum -c sim.sha256 >/dev/null 2>&1); then
      CACHE_HIT=1
    fi
  fi
  if [ "$CACHE_HIT" -eq 1 ]; then
    echo "Verilator cache: hit ($CACHE_KEY)"
  else
    echo "Verilator cache: miss ($CACHE_KEY)"
  fi
else
  CACHE_HIT=0
fi

# shellcheck disable=SC2086
# Compile the testbench into a standalone simulation binary.
# BLKSEQ is a false positive for TB clock generators and procedural stimulus.
if [ "$CACHE_HIT" -eq 0 ]; then
  verilator \
  --binary \
  --assert \
  --timescale 1ns/1ps \
  -Wall \
  -Wno-fatal \
  -Wno-DECLFILENAME \
  -Wno-PINCONNECTEMPTY \
  -Wno-BLKSEQ \
  -Wno-UNUSEDSIGNAL \
  -Wno-UNUSEDPARAM \
  -Wno-SYNCASYNCNET \
  --top-module "$TOP" \
  -Mdir "$OBJDIR" \
  -f "$CMDFILE" \
    ${CYCLE_CAPTURE_LINK_ARGS:-} \
    ${VERILATOR_TB_BUILD_ARGS:-}
fi

SIM_BINARY="$OBJDIR/V$TOP"
if [ "$CACHE_ENABLED" -eq 1 ]; then
  if [ "$CACHE_HIT" -eq 0 ]; then
    # Do not associate a build with a fingerprint if inputs changed while building.
    NEW_CACHE_KEY="$(python3 scripts/verilator_tb_cache_key.py "$CMDFILE" "$TB" "$TOP")"
    if [ "$NEW_CACHE_KEY" != "$CACHE_KEY" ]; then
      echo "Verilator cache: inputs changed during build; result not cached"
      CACHE_ENABLED=0
      flock -u 9
    fi
  fi
fi
if [ "$CACHE_ENABLED" -eq 1 ]; then
  if [ "$CACHE_HIT" -eq 0 ]; then
    # Build privately first and publish only the completed, checked executable.
    mkdir -p "$OBJDIR/cache_entry"
    cp "$SIM_BINARY" "$OBJDIR/cache_entry/sim"
    (cd "$OBJDIR/cache_entry" && sha256sum sim > sim.sha256)
    CACHE_STAGE="$(mktemp -d "$CACHE_ROOT/.entry.XXXXXXXX")"
    cp "$OBJDIR/cache_entry/sim" "$OBJDIR/cache_entry/sim.sha256" "$CACHE_STAGE/"
    rm -rf "$CACHE_ENTRY"
    mv "$CACHE_STAGE" "$CACHE_ENTRY"
    CACHE_STAGE=""
  fi
  # Give each run its own executable so a concurrent rebuild cannot replace it.
  cp "$CACHE_ENTRY/sim" "$OBJDIR/cached_sim"
  SIM_BINARY="$OBJDIR/cached_sim"
  flock -u 9
fi

# The standalone VGA card also writes trace files when run outside the emulator.
if [ "$TB" = "tb/device/vga/vga_testcard_emulator_tb.sv" ]; then
  HAS_RUN_DIR=0
  for arg in "$@"; do
    case "$arg" in
      +EMU_RUN_DIR=*) HAS_RUN_DIR=1 ;;
    esac
  done
  if [ "$HAS_RUN_DIR" -eq 0 ]; then
    mkdir -p "$OBJDIR/emu/frames"
    set -- "$@" "+EMU_RUN_DIR=$OBJDIR/emu"
  fi
fi

# Run the simulation, capture its log, and print it for CI visibility.
LOG="${OBJDIR}/sim.log"
SIM_EC=0
echo "Verilator simulation: starting"
"$SIM_BINARY" "$@" >"$LOG" 2>&1 || SIM_EC=$?
cat "$LOG"

# Treat FAIL/%Error/%Fatal/assertion failures in the log as a test failure.
if grep -Eiq '(^|[[:space:]])FAIL([[:space:]:]|$)|^%Error|%Fatal|Assertion failed' "$LOG"; then
  echo "error: TB reported FAIL: $TOP" >&2
  exit 1
fi
# Treat a nonzero simulator exit status as a test failure.
if [ "$SIM_EC" -ne 0 ]; then
  echo "error: TB simulator exit $SIM_EC: $TOP" >&2
  exit 1
fi
# Require an explicit PASS line; a silent clean exit is not a pass.
if ! grep -Eq '^PASS([[:space:]:]|$)|^[[:alnum:]_]+_tb PASS$' "$LOG"; then
  echo "error: TB completed without PASS: $TOP" >&2
  exit 1
fi
echo "TB completed: $TOP"
