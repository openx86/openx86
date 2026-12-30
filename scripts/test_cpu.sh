#!/usr/bin/env sh
# Verilator TB regression from CI filelist (sim/filelists/ci_verilator_tbs.txt).

set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# Select the CI testbench list, allowing an environment override.
LIST="${VERILATOR_TB_LIST:-sim/filelists/ci_verilator_tbs.txt}"
FAIL=0
PASS=0

# Fail early if the regression list is missing.
if [ ! -f "$LIST" ]; then
  echo "error: TB list not found: $LIST" >&2
  exit 2
fi

echo "Verilator TB regression from: $LIST"

# Iterate every list entry, tolerating a missing final newline.
while IFS= read -r tb || [ -n "$tb" ]; do
  # Strip CR so CRLF-formatted lists work on all hosts.
  tb=$(printf '%s' "$tb" | tr -d '\r')
  # Skip blank lines and comments in the list.
  case "$tb" in
    tb/soc/post_tb.sv|tb/soc/changwei_tb.sv|tb/soc/msdos622_tb.sv)
      if [ ! -f bios/seabios/out/bios.bin ] || [ ! -f bios/seabios/out/vgabios.bin ]; then
        echo "SKIP: $tb requires bios/seabios/out BIOS images"
        continue
      fi
      if [ "$tb" = "tb/soc/changwei_tb.sv" ] && [ ! -f images/disk/changwei/changwei.bin ]; then
        echo "SKIP: $tb requires the Changwei image"
        continue
      fi
      if [ "$tb" = "tb/soc/msdos622_tb.sv" ] && [ ! -f images/disk/dos622/dos-622-disk1.img ]; then
        echo "SKIP: $tb requires the DOS image"
        continue
      fi
      ;;
    ""|\#*) continue ;;
  esac
  # Count a missing testbench as a failure and continue the regression.
  if [ ! -f "$tb" ]; then
    echo "FAIL: missing TB: $tb" >&2
    FAIL=$((FAIL + 1))
    continue
  fi
  echo "=== RUN $tb ==="
  set --
  # Select boot artifacts and plusargs for artifact-dependent system TBs.
  case "$tb" in
    emulator/tb/seabios_post_tb.sv)
      if [ -f artifacts/seabios/bios.bin ]; then
        set -- -- +SEABIOS_BIN=artifacts/seabios/bios.bin +REQUIRE_POST=3 +MAX_CYCLES=1000000
      fi
      ;;
  esac
  if sh scripts/sim_tb_verilator.sh --tb "$tb" "$@" </dev/null; then
    PASS=$((PASS + 1))
  else
    echo "FAIL: $tb" >&2
    FAIL=$((FAIL + 1))
  fi
done <"$LIST"

# Print the regression summary and fail the script if any TB failed.
echo "TB summary: pass=$PASS fail=$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
