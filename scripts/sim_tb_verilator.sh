#!/usr/bin/env sh
# Run a single SystemVerilog testbench with Verilator.
# Usage:
#   scripts/sim_tb_verilator.sh --tb path/to/tb.sv [--top MODULE] [-- +PLUSARGS...]
# Extra args after "--" (or VERILATOR_TB_EXTRA_ARGS) are forwarded to the sim binary.

# Fail fast on unset variables, pipeline errors, and missing commands.
set -eu

# Resolve the repository root from the script location, then run from it.
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# Collect the TB path and optional top-module override from the command line.
TB=""
TOP=""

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
OBJDIR="${TMPDIR:-/tmp}/openx86_verilator_tb_${TOP}_$$"
mkdir -p "$OBJDIR"
trap 'rm -rf "$OBJDIR"' EXIT INT TERM

# Build the RTL source list with packages first to satisfy Verilator package ordering.
RTL_LIST="${OBJDIR}/rtl_sv_files.lst"
: >"$RTL_LIST"
find rtl -type f -name '*_pkg.sv' | LC_ALL=C sort >>"$RTL_LIST"
find rtl -type f -name '*.sv' ! -name '*_pkg.sv' | LC_ALL=C sort >>"$RTL_LIST"

# Build a Verilator command file with include paths, RTL sources, and the TB.
CMDFILE="${OBJDIR}/verilator_tb.vf"
{
  printf '%s\n' "-Iinclude" "-Irtl/cpu" "-Irtl/cpu/include" "-Irtl/cpu/pipeline/stage_5_exu"
  cat "$RTL_LIST"
  # Emulator testbenches reuse trace packages and VGA recorder helpers under emulator/rtl.
  case "$TB" in
    emulator/*)
      if [ -d emulator/rtl ]; then
        find emulator/rtl -type f -name '*_pkg.sv' | LC_ALL=C sort
        find emulator/rtl -type f -name '*.sv' ! -name '*_pkg.sv' | LC_ALL=C sort
      fi
      ;;
  esac
  case "$TB" in
    emulator/tb/*) printf '%s\n' emulator/tb/emu_soc_platform.sv ;;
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
# shellcheck disable=SC2086
# Compile the testbench into a standalone simulation binary.
# BLKSEQ is a false positive for TB clock generators and procedural stimulus.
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
  ${VERILATOR_TB_BUILD_ARGS:-}

# Run the simulation, capture its log, and print it for CI visibility.
LOG="${OBJDIR}/sim.log"
SIM_EC=0
"${OBJDIR}/V${TOP}" "$@" >"$LOG" 2>&1 || SIM_EC=$?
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
