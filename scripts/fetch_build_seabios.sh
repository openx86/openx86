#!/usr/bin/env sh
# Fetch and build SeaBIOS into artifacts/seabios/bios.bin (128KiB image).
set -eu

ROOT="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

PROFILE="${SEABIOS_BOOT_PROFILE:-freedos}"
case "$PROFILE" in
  freedos) DEFAULT_OUT_DIR="$ROOT/artifacts/seabios" ;;
  pc) DEFAULT_OUT_DIR="$ROOT/artifacts/seabios-pc" ;;
  floppy) DEFAULT_OUT_DIR="$ROOT/artifacts/seabios-floppy" ;;
  *) echo "error: SEABIOS_BOOT_PROFILE must be freedos, pc or floppy" >&2; exit 2 ;;
esac

OUT_DIR="${SEABIOS_OUT_DIR:-$DEFAULT_OUT_DIR}"
SRC_DIR="${SEABIOS_SRC_DIR:-$OUT_DIR/src}"
REPO_URL="${SEABIOS_REPO:-https://github.com/coreboot/seabios.git}"
REPO_REF="${SEABIOS_REF:-rel-1.16.3}"

mkdir -p "$OUT_DIR"

if [ ! -d "$SRC_DIR/.git" ]; then
  echo "Cloning SeaBIOS $REPO_REF ..."
  rm -rf "$SRC_DIR"
  git clone --depth 1 --branch "$REPO_REF" "$REPO_URL" "$SRC_DIR"
else
  echo "Using existing SeaBIOS tree: $SRC_DIR"
  # Reset tracked sources so patches apply cleanly.
  git -C "$SRC_DIR" checkout "$REPO_REF" -- src/ 2>/dev/null || \
    git -C "$SRC_DIR" checkout -- src/ || true
fi

cat >"$SRC_DIR/.config" <<'EOF'
CONFIG_COREBOOT=n
CONFIG_QEMU=y
CONFIG_QEMU_HARDWARE=y
CONFIG_DEBUG_LEVEL=1
CONFIG_DEBUG_SERIAL=y
CONFIG_DEBUG_SERIAL_PORT=0x3f8
CONFIG_ATA=y
CONFIG_ATA_DMA=n
CONFIG_ATA_PIO32=n
CONFIG_FLOPPY=n
CONFIG_FLASH_FLOPPY=n
CONFIG_VIRUSCHECKSUM=n
CONFIG_BOOTMENU=n
CONFIG_BOOTORDER=n
CONFIG_CPUID=y
CONFIG_THREADS=n
CONFIG_USB=n
CONFIG_USB_UHCI=n
CONFIG_USB_OHCI=n
CONFIG_USB_EHCI=n
CONFIG_USB_XHCI=n
CONFIG_USB_MSC=n
CONFIG_USB_UAS=n
CONFIG_USB_HUB=n
CONFIG_USB_HID=n
CONFIG_PVSCSI=n
CONFIG_ESP=n
CONFIG_MEGASAS=n
CONFIG_MPT=n
CONFIG_LSI=n
CONFIG_AHCI=n
CONFIG_SDCARD=n
CONFIG_NVME=n
CONFIG_VIRTIO=n
CONFIG_VIRTIO_PCI=n
CONFIG_VIRTIO_MMIO=n
CONFIG_VIRTIO_BLK=n
CONFIG_VIRTIO_SCSI=n
CONFIG_XEN=n
CONFIG_TPM=n
CONFIG_TCGBIOS=n
CONFIG_OPTIONROMS=y
CONFIG_OPTIONROMS_DEPLOYED=n
CONFIG_VGAHOOKS=y
CONFIG_ROM_SIZE=128
CONFIG_ENTRY_EXTRASTACK=n
EOF

echo "Building SeaBIOS ..."
# Known-good openx86 patches (call-in-place reloc)
if [ "$PROFILE" = floppy ]; then
  sed -i 's/^CONFIG_ATA=y$/CONFIG_ATA=n/; s/^CONFIG_FLOPPY=n$/CONFIG_FLOPPY=y/' "$SRC_DIR/.config"
  python3 "$ROOT/scripts/_patch_seabios_good.py" "$SRC_DIR" --floppy
  python3 "$ROOT/scripts/_patch_seabios_floppy_console.py" "$SRC_DIR"
else
  python3 "$ROOT/scripts/_patch_seabios_good.py" "$SRC_DIR"
fi
if [ "$PROFILE" = freedos ]; then
  python3 "$ROOT/scripts/_patch_seabios_boot_output.py" "$SRC_DIR"
fi
if [ "$PROFILE" = pc ]; then
  python3 "$ROOT/scripts/_patch_seabios_pc_boot.py" "$SRC_DIR"
fi

# Keep the freedos build tree clean so SeaBIOS reports a standard version string
# (rel-1.16.3-...), without the dirty-build timestamp suffix.
if [ "$PROFILE" = freedos ] && [ -d "$SRC_DIR/.git" ]; then
  git -C "$SRC_DIR" add -A >/dev/null 2>&1 || true
  git -C "$SRC_DIR" -c user.name="openx86" \
    -c user.email="openx86@localhost" commit -q -m "openx86 SeaBIOS patches" >/dev/null 2>&1 || true
  rm -f "$SRC_DIR/out/autoversion.h"
fi

make -C "$SRC_DIR" PYTHON="${PYTHON:-python3}" olddefconfig
make -C "$SRC_DIR" PYTHON="${PYTHON:-python3}" -j"$(nproc 2>/dev/null || echo 2)"

if [ -f "$SRC_DIR/out/bios.bin" ]; then
  cp -f "$SRC_DIR/out/bios.bin" "$OUT_DIR/bios.bin"
elif [ -f "$SRC_DIR/out/rom.bin" ]; then
  cp -f "$SRC_DIR/out/rom.bin" "$OUT_DIR/bios.bin"
else
  echo "error: SeaBIOS build did not produce out/bios.bin" >&2
  exit 1
fi

SIZE=$(wc -c <"$OUT_DIR/bios.bin" | tr -d ' ')
if [ "$SIZE" -gt 131072 ]; then
  tail -c 131072 "$OUT_DIR/bios.bin" >"$OUT_DIR/bios.bin.tmp"
  mv "$OUT_DIR/bios.bin.tmp" "$OUT_DIR/bios.bin"
elif [ "$SIZE" -lt 131072 ]; then
  dd if=/dev/zero bs=1 count=$((131072 - SIZE)) >>"$OUT_DIR/bios.bin" 2>/dev/null || \
    truncate -s 131072 "$OUT_DIR/bios.bin"
fi

echo "SeaBIOS ready: $OUT_DIR/bios.bin ($(wc -c <"$OUT_DIR/bios.bin" | tr -d ' ') bytes)"

if [ "$PROFILE" = pc ]; then
  # pc profile: ata_scan is patch-skipped; boot-sector int13 is serviced by the
  # INT13 ATA stub at F000:8200 (startBoot's real-mode thunk plants IVT[0x13]).
  python3 "$ROOT/scripts/_gen_int13_stub.py"
  python3 "$ROOT/scripts/_embed_int13_stub_rom.py" "$OUT_DIR/bios.bin"
  python3 "$ROOT/scripts/_patch_seabios_pc_ivt.py" "$OUT_DIR/bios.bin"
  echo "SeaBIOS ready: $OUT_DIR/bios.bin ($(wc -c <"$OUT_DIR/bios.bin" | tr -d ' ') bytes)"
  exit 0
fi

if [ "$PROFILE" = floppy ]; then
  exit 0
fi

# freedos profile: standard POST/boot-failure transcript; no INT13/INT10 stubs needed.

# Minimal openx86 DOS bring-up ROM (legacy standalone image).
python3 "$ROOT/scripts/build_openx86_dos_bios.py" "$OUT_DIR/dos_bios.bin"
echo "DOS BIOS ready: $OUT_DIR/dos_bios.bin"
