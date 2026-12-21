#!/usr/bin/env python3
"""Embed the INT13/INT10 bring-up stubs into bios.bin.

Placement (PC profile, SeaBIOS 128KiB image, hole verified against the
current build layout):
  INT13 ATA stub : PA 0xF8400 (file 0x18400) - target of IVT[0x13]
  INT10 teletype : PA 0xF8700 (file 0x18700) - target of IVT[0x10]
The live-tree post.c startBoot plants v13=0xF0008400 / v10=0xF0008700.

Historical lesson: the old PC layout placed the INT13 stub at PA 0xF8200, but the compiled
layout later grew, so startBoot's bootstrap array (PA 0xF82A0) fell inside the
0xF8200-0xF84A1 stub overwrite region - embedding destroyed the array bytes, the 0:0x700
thunk copied stub machine-code fragments, real-mode execution ran off course, and the boot
sector was never entered correctly. The verified zero hole in the current build is
PA 0xF8320-0xF87FF (1248 bytes); both stubs fit without overlap. embed() enforces an all-zero
target region so a layout change fails loudly at build time instead of silently corrupting data."""
from pathlib import Path

INT10_STUB = bytes([
    0x50, 0x52,             # push ax; push dx
    0x80, 0xFC, 0x0E,       # cmp ah, 0x0E (teletype)
    0x75, 0x04,             # jne +4 (skip OUT)
    0xBA, 0xF8, 0x03,       # mov dx, 0x03F8
    0xEE,                   # out dx, al
    0x5A, 0x58,             # pop dx; pop ax
    0xCF,                   # iret
])

# PC profile placements (inside the 0xF8320-0xF87FF zero hole, non-overlapping)
PC_INT13_PA = 0xF8400
PC_INT10_PA = 0xF8700
# Standard 1.2MB / 15-sectors-per-track floppy parameter table (IBM PC AT DPT): the kernel's
# InitDisk reads the DPT from IVT[0x1E] to build the floppy geometry (sector count at [4]=0x0F);
# the AH=08 floppy query also points ES:DI here. Patched SeaBIOS ivt_init does not set 0x1E, so the
# kernel would read the default iret stub's machine code as the DPT. The thunk plants IVT[0x1E]=F000:8700.
PC_DPT_PA = 0xF8700
FLOPPY_DPT = bytes([
    0xDF, 0x02, 0x25, 0x02, 0x0F, 0x1B, 0xFF, 0x54, 0xF6, 0x0F, 0x08,
])
# freedos profile placements (verified against an older build; kept for compatibility)
FD_INT13_PA = 0xF8200
FD_INT10_PA = 0xF8500


# Embed a stub at a physical address, refusing to overwrite a nonzero hole.
def embed(bios_path, pa, blob):
    bios = bytearray(Path(bios_path).read_bytes())
    off = pa - 0xE0000
    if off < 0 or off + len(blob) > len(bios):
        raise SystemExit("stub PA out of range: %#x" % pa)
    if bytes(bios[off: off + len(blob)]) == blob:
        print("already embedded PA %#x size %d" % (pa, len(blob)))
        return
    hole = bytes(bios[off: off + len(blob)])
    if any(hole):
        first = next(i for i, b in enumerate(hole) if b)
        raise SystemExit(
            "stub PA %#x not a zero hole (first nonzero %#02x at +%#x); "
            "compiled layout shifted - re-verify placement" %
            (pa, hole[first], first))
    bios[off: off + len(blob)] = blob
    Path(bios_path).write_bytes(bios)
    print("embedded PA %#x file %#x size %d first4 %s" %
          (pa, off, len(blob), blob[:4].hex()))


import sys

# PC profile path: embed the INT13 stub and floppy DPT, then exit.
if len(sys.argv) > 1:
    # Target-image mode: embed the INT13 stub + floppy DPT (for the pc profile - its
    # startBoot real-mode thunk plants IVT[0x13]=F000:8400 and IVT[0x1E]=F000:8700
    # (DPT); the stub's AH=08 floppy query points ES:DI to F000:8700, while fixed-disk
    # queries return CF=1 (no fixed disk). INT10 is handled by SeaBIOS ivt_init's full
    # handler (F000:F065); no teletype stub is embedded - re-seeding it would hijack the
    # kernel console (AH=03/0F queries return no value and the banner is swallowed).
    target = sys.argv[1]
    int13_blob = Path("artifacts/seabios/int13_stub.bin").read_bytes()
    embed(target, PC_INT13_PA, int13_blob)
    embed(target, PC_DPT_PA, FLOPPY_DPT)
    sys.exit(0)


# Freedos profile path: embed INT13 and INT10 stubs in the legacy layout.
embed("artifacts/seabios/bios.bin", FD_INT13_PA,
      Path("artifacts/seabios/int13_stub.bin").read_bytes())
embed("artifacts/seabios/bios.bin", FD_INT10_PA, INT10_STUB)


# Binary-patch startBoot IVT immediates to the verified stub placements.
def patch_startboot_ivt(bios_path):
    """Binary-patch startBoot's IVT immediates (works on stale builds where a
    source rebuild is unavailable). v13: 0xF0009000->0xF0008200,
    v10: 0xF000F065->0xF0008500 (migrates the old 0xF0008480 placement)."""
    d = bytearray(Path(bios_path).read_bytes())
    pairs = [
        (bytes([0xB8, 0x00, 0x90, 0x00, 0xF0]),
         bytes([0xB8, 0x00, 0x82, 0x00, 0xF0])),
        # Migration FIRST: images patched by the pre-2026-11-21 layout
        # (v10=8480, which overlapped the INT13 'K'-path tail) move to
        # 0xF0008500. Must precede the fresh patch or its not-found check
        # aborts before the migration runs.
        (bytes([0xB8, 0x80, 0x84, 0x00, 0xF0]),
         bytes([0xB8, 0x00, 0x85, 0x00, 0xF0])),
        (bytes([0xB8, 0x65, 0xF0, 0x00, 0xF0]),
         bytes([0xB8, 0x00, 0x85, 0x00, 0xF0])),
    ]
    for old, new in pairs:
        idx = d.find(old)
        if idx < 0:
            if d.find(new) >= 0:
                continue  # already patched
            raise SystemExit("startBoot IVT immediate not found: %s" % old.hex())
        d[idx: idx + len(old)] = new
    Path(bios_path).write_bytes(d)


# Replace the broken bit-unpacker loop with a jump to the IVT/handoff path.
def skip_broken_unpacker(bios_path):
    """Binary-patch startBoot's bit-unpacker loop (PA 0xF7C16-0xF7C4A) to a
    direct jump to the IVT-write/handoff sequence at PA 0xF7C4C.

    The old bit-unpacker (movzbl 0xF8040(%edx) bit-stream read + shl/or assembly) makes
    eax advance in 3+4k steps on this CPU (cmp $0x160 never matches), so jne 0xF7C18 loops
    forever - startBoot hangs in the unpack loop and the IVT write / clear-PE / ljmpw
    0x1FE0:0x7C5E handoff never runs. Its 0x9000 output is dead code under the current
    layout (IVT[13]=0xF0008200 static ROM stub, IVT[10]=0xF0008500) - 0x9000/0x9200 are
    only referenced by the pre-migration IVT. Skipping the unpack loop restores the handoff;
    the IVT writes and ljmpw stay untouched."""
    off = 0xF7C16 - 0xE0000
    end = 0xF7C4C - 0xE0000
    if d[off: off + 5] == bytes([0xE9, 0x31, 0x00, 0x00, 0x00]):
        print("unpacker skip-jump already present")
        return
    # E9 rel32: next-ip 0xF7C1B -> target 0xF7C4C = +0x31
    d[off: off + 5] = bytes([0xE9, 0x31, 0x00, 0x00, 0x00])
    for i in range(off + 5, end):
        d[i] = 0x90
    Path(bios_path).write_bytes(d)
    print("patched unpacker skip-jump at PA 0xF7C16 -> 0xF7C4C")


# Stale-build fixups: skip unpacker, repoint IVT, and refresh the DOS BIOS copy.
skip_broken_unpacker("artifacts/seabios/bios.bin")
patch_startboot_ivt("artifacts/seabios/bios.bin")
Path("artifacts/seabios/dos_bios.bin").write_bytes(
    Path("artifacts/seabios/bios.bin").read_bytes())
