#!/usr/bin/env sh
# Prepare a FreeDOS boot disk that goes directly to the original FreeCOM shell.
set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
SOURCE="${1:-$ROOT/artifacts/freedos/disk.img}"
OUTPUT="${2:-$ROOT/artifacts/freedos/shell.img}"
if [ "$#" -gt 2 ]; then
  echo "Usage: $0 [FREEDOS_DISK [SHELL_DISK]]" >&2
  exit 2
fi
if ! command -v mcopy >/dev/null 2>&1; then
  echo "error: mcopy from mtools is required to prepare the FreeDOS shell disk" >&2
  exit 127
fi
if [ ! -f "$SOURCE" ]; then
  echo "error: FreeDOS source disk not found: $SOURCE" >&2
  exit 1
fi
if [ "$(realpath -e -- "$SOURCE")" = "$(realpath -m -- "$OUTPUT")" ]; then
  echo "error: shell disk output must differ from the source disk" >&2
  exit 2
fi

mkdir -p -- "$(dirname -- "$OUTPUT")"
WORK_DIR=$(mktemp -d "$(dirname -- "$OUTPUT")/.openx86-shell.XXXXXX")
trap 'rm -rf -- "$WORK_DIR"' EXIT INT TERM
cp -- "$SOURCE" "$WORK_DIR/disk.img"
printf 'DOS=LOW\r\nFILES=20\r\nBUFFERS=10\r\nSHELL=\\COMMAND.COM /P\r\n' >"$WORK_DIR/fdconfig.sys"
printf '@echo off\r\n' >"$WORK_DIR/autoexec.bat"

# Keep the original kernel and shell binaries. Only the startup files differ.
mcopy -i "$WORK_DIR/disk.img" ::FREEDOS/BIN/COMMAND.COM "$WORK_DIR/command.com"
mcopy -o -i "$WORK_DIR/disk.img" "$WORK_DIR/fdconfig.sys" ::FDCONFIG.SYS
mcopy -o -i "$WORK_DIR/disk.img" "$WORK_DIR/command.com" ::COMMAND.COM
mcopy -o -i "$WORK_DIR/disk.img" "$WORK_DIR/autoexec.bat" ::AUTOEXEC.BAT
mv -f -- "$WORK_DIR/disk.img" "$OUTPUT"
echo "FreeDOS shell disk ready: $OUTPUT"
