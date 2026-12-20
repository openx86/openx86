#!/usr/bin/env sh
# Verilator TB regression from CI filelist (sim/filelists/ci_verilator_tbs.txt).

set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

LIST="${VERILATOR_TB_LIST:-sim/filelists/ci_verilator_tbs.txt}"
FAIL=0
PASS=0

if [ ! -f "$LIST" ]; then
  echo "error: TB list not found: $LIST" >&2
  exit 2
fi

echo "Verilator TB regression from: $LIST"

while IFS= read -r tb || [ -n "$tb" ]; do
  tb=$(printf '%s' "$tb" | tr -d '\r')
  case "$tb" in
    ""|\#*) continue ;;
  esac
  if [ ! -f "$tb" ]; then
    echo "FAIL: missing TB: $tb" >&2
    FAIL=$((FAIL + 1))
    continue
  fi
  echo "=== RUN $tb ==="
  set --
  case "$tb" in
    tb/dos_boot_tb.sv)
      dos_bios="${FREEDOS_BIOS_BIN:-artifacts/seabios-pc/bios.bin}"
      dos_disk="${FREEDOS_DISK_IMG:-artifacts/freedos/shell.img}"
      if [ ! -f "$dos_bios" ] || [ ! -f "$dos_disk" ]; then
        echo "error: dos_boot requires $dos_bios and $dos_disk" >&2
        echo "       build the pc BIOS and prepare the FreeDOS shell image first" >&2
        FAIL=$((FAIL + 1))
        continue
      fi
      set -- -- "+SEABIOS_BIN=$dos_bios" "+DISK_IMG=$dos_disk" \
        "+MAX_CYCLES=${FREEDOS_MAX_CYCLES:-80000000}"
      ;;
    tb/seabios_post_tb.sv)
      if [ -f artifacts/seabios/bios.bin ]; then
        set -- -- +SEABIOS_BIN=artifacts/seabios/bios.bin +REQUIRE_POST=1 +MAX_CYCLES=200000
      fi
      ;;
  esac
  if ./scripts/sim_tb_verilator.sh --tb "$tb" "$@"; then
    PASS=$((PASS + 1))
  else
    echo "FAIL: $tb" >&2
    FAIL=$((FAIL + 1))
  fi
done <"$LIST"

echo "TB summary: pass=$PASS fail=$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
