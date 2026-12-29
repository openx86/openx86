#!/usr/bin/env sh
# Build the OpenX86 SeaBIOS and SeaVGABIOS images in a managed source tree.
set -eu
ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/artifacts/seabios-vga"
SOURCE="$OUT/src"
CONFIG="${SEABIOS_VGA_CONFIG:-}"
REVISION=28aa46349b97ef0ebf742ae4fb9f9fad03578670
mkdir -p "$OUT"
if [ ! -e "$SOURCE" ]; then
  git clone --no-checkout https://github.com/coreboot/seabios.git "$SOURCE"
  git -C "$SOURCE" checkout --detach "$REVISION"
fi
if [ ! -f "$SOURCE/Makefile" ] || { [ -n "$CONFIG" ] && [ ! -f "$CONFIG" ]; }; then
  echo "error: missing SeaBIOS source or OpenX86 configuration" >&2
  exit 1
fi
if [ "$(git -C "$SOURCE" rev-parse HEAD)" != "$REVISION" ]; then
  echo "error: SeaBIOS source must be at $REVISION" >&2
  exit 1
fi
# Minimal configuration for the pinned SeaBIOS revision. olddefconfig fills defaults.
if [ -n "$CONFIG" ]; then
  cp "$CONFIG" "$SOURCE/.config"
else
  cat >"$SOURCE/.config" <<'EOF'
# CONFIG_XEN is not set
# CONFIG_THREADS is not set
# CONFIG_BOOTMENU is not set
# CONFIG_BOOTORDER is not set
# CONFIG_HOST_BIOS_GEOMETRY is not set
# CONFIG_ENTRY_EXTRASTACK is not set
CONFIG_ROM_SIZE=128
# CONFIG_AHCI is not set
# CONFIG_SDCARD is not set
# CONFIG_VIRTIO_BLK is not set
# CONFIG_VIRTIO_SCSI is not set
# CONFIG_PVSCSI is not set
# CONFIG_ESP_SCSI is not set
# CONFIG_LSI_SCSI is not set
# CONFIG_MEGASAS is not set
# CONFIG_MPT_SCSI is not set
# CONFIG_FLOPPY is not set
# CONFIG_FLASH_FLOPPY is not set
# CONFIG_NVME is not set
# CONFIG_USB is not set
# CONFIG_USE_SMM is not set
# CONFIG_TCGBIOS is not set
# CONFIG_MPTABLE is not set
# CONFIG_ACPI is not set
# CONFIG_ACPI_PARSE is not set
CONFIG_VGA_BOCHS=y
CONFIG_DEBUG_SERIAL=y
EOF
fi
python3 "$ROOT/scripts/patch_seabios_vga_openx86.py" "$SOURCE"
make -C "$SOURCE" olddefconfig
for setting in CONFIG_QEMU=y CONFIG_ROM_SIZE=128 CONFIG_VGA_BOCHS=y CONFIG_VGA_BOCHS_STDVGA=y CONFIG_VGA_VBE=y CONFIG_VGA_PCI=y; do
  if ! grep -qx "$setting" "$SOURCE/.config"; then
    echo "error: SeaBIOS configuration did not retain $setting" >&2
    exit 1
  fi
done
make -C "$SOURCE" -j"${JOBS:-4}"
# Recreate the pristine option ROM even when make considers it up to date.
python3 "$SOURCE/scripts/buildrom.py" "$SOURCE/out/vgabios.bin.raw" "$SOURCE/out/vgabios.bin"
python3 "$ROOT/scripts/restrict_seabios_vbe_modes.py" "$SOURCE"
python3 - "$SOURCE/out" <<'PY'
from pathlib import Path
import sys

out = Path(sys.argv[1])
system = (out / "bios.bin").read_bytes()
vga = (out / "vgabios.bin").read_bytes()
if len(system) != 128 * 1024:
    raise SystemExit("error: system BIOS must be 128 KiB")
size = vga[2] * 512 if len(vga) >= 3 else 0
if vga[:2] != b"\x55\xaa" or not size or size > len(vga) or sum(vga[:size]) & 255:
    raise SystemExit("error: invalid VGA option ROM")
print(f"SeaBIOS: {len(system)} bytes; SeaVGABIOS: {len(vga)} bytes")
PY
cp "$SOURCE/out/bios.bin" "$OUT/bios.bin"
cp "$SOURCE/out/vgabios.bin" "$OUT/vgabios.bin"
python3 - "$OUT" <<'PYTHON'
from pathlib import Path
import sys

out = Path(sys.argv[1])
vga = (out / "vgabios.bin").read_bytes()
if len(vga) > 65536:
    raise SystemExit("error: VGA ROM exceeds the 64 KiB flash reservation")
(out / "flash-bios.bin").write_bytes(vga.ljust(65536, bytes([255])) + (out / "bios.bin").read_bytes())
PYTHON
