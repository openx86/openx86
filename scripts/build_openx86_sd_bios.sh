#!/usr/bin/env sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
SOURCE="${OPENX86_SEABIOS_SOURCE:-$ROOT/bios/seabios}"
OUTPUT="${OPENX86_BIOS_OUTPUT_DIR:-$ROOT/bios/seabios/out}"
if ! git -C "$SOURCE" rev-parse --verify HEAD >/dev/null 2>&1; then
  echo "error: SeaBIOS source checkout is required at $SOURCE" >&2
  exit 1
fi
WORK="$(mktemp -d "${TMPDIR:-/tmp}/openx86-sd-bios.XXXXXXXX")"
trap 'rm -rf "$WORK"' EXIT
git -C "$SOURCE" archive HEAD | tar -x -C "$WORK"
cp "$WORK/openx86-seabios.config" "$WORK/.config"
python3 "$ROOT/scripts/_patch_seabios_sd.py" "$WORK"
make -C "$WORK" olddefconfig
make -C "$WORK" -j"${BUILD_JOBS:-4}"
mkdir -p "$OUTPUT"
cp "$WORK/out/bios.bin" "$OUTPUT/bios.bin"
if [ ! -f "$OUTPUT/vgabios.bin" ]; then
  cp "$WORK/out/vgabios.bin" "$OUTPUT/vgabios.bin"
fi
echo "SeaBIOS ready: $OUTPUT/bios.bin"
