#!/usr/bin/env sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

if [ ! -f images/disk/changwei/changwei.bin ]; then
  echo "error: build images/disk/changwei/changwei.bin first" >&2
  exit 1
fi
if [ ! -f bios/seabios/out/bios.bin ] || [ ! -f bios/seabios/out/vgabios.bin ]; then
  echo "error: build bios/seabios/out/bios.bin and vgabios.bin first" >&2
  exit 1
fi
exec sh scripts/sim_tb_verilator.sh \
  --tb tb/soc/changwei_tb.sv \
  -- \
  +SD_IMAGE=images/disk/changwei/changwei.bin \
  +MAX_CYCLES="${MAX_CYCLES:-500000000}"
