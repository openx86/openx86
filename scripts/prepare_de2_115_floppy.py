#!/usr/bin/env python3
"""Prepare the U18 floppy base image and the byte-addressed SeaBIOS ROM hex."""
import argparse
from pathlib import Path
import struct

SECTORS = 2400
SECTOR_BYTES = 512
FLASH_IMAGE_BASE = 0x100000
FLASH_JOURNAL_BASE = 0x230000
FLASH_JOURNAL_END = 0x6F0000
ROM_BYTES = 128 * 1024
MAGIC = b"OX86FDC1"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--disk", type=Path, default=Path("artifacts/freedos/shell.img"))
    parser.add_argument("--bios", type=Path, default=Path("artifacts/seabios-floppy/bios.bin"))
    parser.add_argument("--out", type=Path, default=Path("artifacts/de2-115-floppy"))
    args = parser.parse_args()

    image = bytearray(args.disk.read_bytes())
    geometry = tuple(struct.unpack_from("<H", image, index)[0] for index in (11, 19, 24, 26))
    volume_size = SECTORS * SECTOR_BYTES
    if (
        len(image) < volume_size
        or geometry != (SECTOR_BYTES, SECTORS, 15, 2)
        or image[510:512] != b"\x55\xaa"
        or any(image[volume_size:])
    ):
        parser.error("expected a 1.2 MiB FreeDOS FAT12 image with only optional zero padding")

    bios = args.bios.read_bytes()
    if len(bios) != ROM_BYTES:
        parser.error("expected a 128 KiB SeaBIOS ROM")

    # The source image may use the hard-disk drive number in its FAT12 BPB.
    # Its boot code reads this field for INT 13h, so set it to floppy A:.
    image[0x24] = 0x00

    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "flash-base.bin").write_bytes(MAGIC.ljust(SECTOR_BYTES, b"\xff") + image[:volume_size])
    (args.out / "bios-floppy.hex").write_text(
        "".join(f"{byte:02x}\n" for byte in bios), encoding="ascii", newline="\n"
    )
    print(f"Flash base image offset: 0x{FLASH_IMAGE_BASE:06x}")
    print(f"Reserved journal: 0x{FLASH_JOURNAL_BASE:06x}–0x{FLASH_JOURNAL_END - 1:06x}")
    print(f"Prepared {args.out / 'flash-base.bin'} and {args.out / 'bios-floppy.hex'}")


if __name__ == "__main__":
    main()
