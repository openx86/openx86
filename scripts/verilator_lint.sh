#!/usr/bin/env sh
# Run a combined --lint-only check (syntax and statically detectable issues) over all *.sv under rtl/.
# Requires verilator on PATH; run from the repo root or auto-locate via ROOT below.

set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if ! command -v verilator >/dev/null 2>&1; then
  echo "error: verilator not installed or not on PATH" >&2
  exit 127
fi

if [ ! -d rtl ]; then
  echo "error: rtl/ directory not found (ROOT=$ROOT)" >&2
  exit 2
fi

# Temporary output directory, to avoid polluting the repo root with the default obj_dir
LINT_OBJDIR="${TMPDIR:-/tmp}/openx86_verilator_rtl_lint_$$"
mkdir -p "$LINT_OBJDIR"
trap 'rm -rf "$LINT_OBJDIR"' EXIT INT TERM

# Collect all SystemVerilog sources under rtl (stable sort for comparable logs)
# List packages (*_pkg.sv) first so path order cannot place a package definition after an import.
RTL_SV_LIST="${LINT_OBJDIR}/rtl_sv_files.lst"
: >"$RTL_SV_LIST"
find rtl -type f -name '*_pkg.sv' | LC_ALL=C sort >>"$RTL_SV_LIST"
find rtl -type f -name '*.sv' ! -name '*_pkg.sv' | LC_ALL=C sort >>"$RTL_SV_LIST"

if ! [ -s "$RTL_SV_LIST" ]; then
  echo "error: no *.sv files found under rtl/" >&2
  exit 2
fi

# Verilator command file: options + all sources (avoids the command-line length limit)
# `include "openx86_defs.h.sv"` -> include/
# `include "iu_decode_outputs_decl.svh"` -> rtl/cpu/include/
CMDFILE="${LINT_OBJDIR}/verilator_rtl_lint.vf"
{
  printf '%s\n' "-Iinclude" "-Irtl/cpu" "-Irtl/cpu/include" "-Irtl/cpu/pipeline/stage_5_exu"
  cat "$RTL_SV_LIST"
} >"$CMDFILE"

echo "Verilator RTL lint: $(wc -l <"$RTL_SV_LIST") file(s)"
verilator --version
echo "Running: verilator --lint-only -f $CMDFILE"
# Runtime messages stay in English for stable CI/log parsing; implementation notes live in comments.
echo "Info: temporary lint objdir = $LINT_OBJDIR"

# Unused outputs are intentionally left open at explicit named connections.
# shellcheck disable=SC2086
# -Wno-fatal: whole-tree -Wall emits many warnings that would exit nonzero at the warning cap;
verilator \
  --lint-only \
  --timescale 1ns/1ps \
  -Wall \
  -Wno-PINCONNECTEMPTY \
  -Wno-DECLFILENAME \
  -Wno-UNUSEDSIGNAL \
  -Wno-UNUSEDPARAM \
  -Wno-SYNCASYNCNET \
  -Wno-fatal \
  --top-module openx86_soc_top \
  -Mdir "$LINT_OBJDIR" \
  -f "$CMDFILE" \
  ${VERILATOR_EXTRA_ARGS:-}

echo "Lint completed: no fatal Verilator errors."
