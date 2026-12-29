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
    tb/system/dos622_ver_tb.sv)
      dos_bios="${DOS622_BIOS_BIN:-artifacts/seabios-floppy/bios.bin}"
      dos_disk="${DOS622_DISK_IMG:-images/disk/dos622/dos-622-disk1.img}"
      if [ ! -f "$dos_bios" ] || [ ! -f "$dos_disk" ]; then
        echo "error: DOS 6.22 boot requires $dos_bios and $dos_disk" >&2
        FAIL=$((FAIL + 1))
        continue
      fi
      set -- -- "+SEABIOS_BIN=$dos_bios" "+DISK_IMG=$dos_disk" \
        "+MAX_CYCLES=${DOS622_MAX_CYCLES:-180000000}"
      ;;
    emulator/tb/freedos_boot_tb.sv)
      dos_bios="${FREEDOS_BIOS_BIN:-artifacts/seabios-pc/bios.bin}"
      dos_disk="${FREEDOS_DISK_IMG:-artifacts/freedos/shell.img}"
      if [ ! -f "$dos_bios" ] || [ ! -f "$dos_disk" ]; then
        echo "error: freedos_boot requires $dos_bios and $dos_disk" >&2
        echo "       build the pc BIOS and prepare the FreeDOS shell image first" >&2
        FAIL=$((FAIL + 1))
        continue
      fi
      set -- -- "+SEABIOS_BIN=$dos_bios" "+DISK_IMG=$dos_disk" \
        "+MAX_CYCLES=${FREEDOS_MAX_CYCLES:-180000000}"
      ;;
    emulator/tb/freedos_floppy_boot_tb.sv)
      floppy_bios="${FLOPPY_BIOS_BIN:-artifacts/seabios-floppy/bios.bin}"
      floppy_image="${FLOPPY_FLASH_IMG:-artifacts/de2-115-floppy/flash-base.bin}"
      if [ ! -f "$floppy_bios" ] || [ ! -f "$floppy_image" ]; then
        echo "error: floppy boot requires $floppy_bios and $floppy_image" >&2
        FAIL=$((FAIL + 1))
        continue
      fi
      set -- -- "+SEABIOS_BIN=$floppy_bios" "+FLASH_IMG=$floppy_image" \
        "+MAX_CYCLES=${FLOPPY_MAX_CYCLES:-180000000}"
      ;;
    emulator/tb/seabios_post_tb.sv)
      if [ -f artifacts/seabios/bios.bin ]; then
        set -- -- +SEABIOS_BIN=artifacts/seabios/bios.bin +REQUIRE_POST=3 +MAX_CYCLES=1000000
      fi
      ;;
    emulator/tb/changwei_boot_tb.sv)
      changwei_bios="${CHANGWEI_BIOS_BIN:-artifacts/seabios-floppy/bios.bin}"
      changwei_img="${CHANGWEI_DISK_IMG:-images/disk/changwei.bin}"
      if [ ! -f "$changwei_bios" ] || [ ! -f "$changwei_img" ]; then
        echo "error: changwei boot requires $changwei_bios and $changwei_img" >&2
        FAIL=$((FAIL + 1))
        continue
      fi
      set -- -- "+SEABIOS_BIN=$changwei_bios" "+DISK_IMG=$changwei_img" \
        "+MAX_CYCLES=${CHANGWEI_MAX_CYCLES:-2000000}"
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
