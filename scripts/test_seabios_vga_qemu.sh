#!/usr/bin/env sh
# Run both built images with QEMU's standard VGA device and a BIOS test sector.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
OUT=build/firmware
mkdir -p "$OUT"
test -f bios/seabios/out/bios.bin && test -f bios/seabios/out/vgabios.bin || {
  echo "error: run scripts/build_seabios_vga.sh first" >&2
  exit 1
}
nasm -f bin tb/firmware/seabios_vga_boot.asm -o "$OUT/seabios_vga_boot.img"
set +e
timeout 45s qemu-system-i386 -machine pc,accel=tcg -m 64M \
  -bios bios/seabios/out/bios.bin -vga none \
  -device VGA,romfile=bios/seabios/out/vgabios.bin \
  -drive file="$OUT/seabios_vga_boot.img",format=raw,if=ide -boot c \
  -display none -serial "file:$OUT/seabios_serial.log" \
  -debugcon "file:$OUT/seabios_debugcon.log" \
  -device isa-debug-exit,iobase=0xf4,iosize=0x04 -no-reboot
status=$?
set -e
if [ "$status" -ne 33 ] || [ "$(cat "$OUT/seabios_debugcon.log")" != SP ]; then
  echo "error: QEMU test failed (exit $status); see $OUT/seabios_*.log" >&2
  exit 1
fi
echo "PASS SeaBIOS/SeaVGABIOS QEMU integration"
