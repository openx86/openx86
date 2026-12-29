#!/usr/bin/env python3
"""Limit a SeaVGABIOS build to the OpenX86 VBE modes.

The upstream mode table is writable during VGA initialization.  Locate it
through the linked ELF and verify every entry against the source before
changing mode IDs in the ROM.  Fail closed if the upstream layout changes.
"""

import re
import struct
import subprocess
import sys
from pathlib import Path


def main():
    source = Path(sys.argv[1])
    rom_path = source / "out/vgabios.bin"
    rom = bytearray(rom_path.read_bytes())
    symbols = subprocess.check_output(
        ["nm", "-S", "--defined-only", str(source / "out/vgarom.o")], text=True
    )
    match = re.search(r"^([0-9a-fA-F]+) ([0-9a-fA-F]+) [a-zA-Z] svga_modes$", symbols, re.M)
    if not match:
        raise SystemExit("error: svga_modes symbol not found")
    offset, size = (int(value, 16) for value in match.groups())
    table = (source / "vgasrc/svgamodes.c").read_text(encoding="utf-8")
    modes = [int(value, 16) for value in re.findall(r"\{\s*(0x[0-9a-fA-F]+),\s*\{\s*MM_", table)]
    if not modes or size != len(modes) * 14 or offset + size > len(rom):
        raise SystemExit("error: unexpected SeaVGABIOS mode table layout")
    if rom[:2] != b"\x55\xaa" or rom[2] * 512 != len(rom) or sum(rom) & 255:
        raise SystemExit("error: invalid input VGA ROM")
    if not {0x101, 0x105, 0x111}.issubset(modes):
        raise SystemExit("error: required VBE modes missing")
    for index, mode in enumerate(modes):
        actual = struct.unpack_from("<H", rom, offset + index * 14)[0]
        if actual != mode:
            raise SystemExit(f"error: mode table mismatch at entry {index}")
    for index, mode in enumerate(modes):
        if mode not in (0x101, 0x105, 0x111):
            struct.pack_into("<H", rom, offset + index * 14, 0xffff)
    rom[6] = 0
    rom[6] = -sum(rom) & 255
    rom_path.write_bytes(rom)


if __name__ == "__main__":
    main()
