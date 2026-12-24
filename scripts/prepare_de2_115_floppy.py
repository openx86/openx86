#!/usr/bin/env python3
"""Prepare the U18 floppy base image and the byte-addressed SeaBIOS ROM hex."""
import argparse
from pathlib import Path
import struct

SECTORS = 2880
SECTOR_BYTES = 512
FLASH_IMAGE_BASE = 0x010000
FLASH_JOURNAL_BASE = 0x230000
FLASH_JOURNAL_END = 0x7D0000
ROM_BYTES = 128 * 1024
MAGIC = b"OX86FDC1"


def to_1440k(image):
    """Expand the FreeDOS 1.2 MiB FAT12 layout without changing cluster numbers."""
    if len(image) < SECTOR_BYTES or image[510:512] != b"\x55\xaa":
        raise ValueError("expected a bootable FAT12 image")
    geometry = tuple(struct.unpack_from("<H", image, index)[0] for index in (11, 19, 24, 26))
    if geometry == (SECTOR_BYTES, SECTORS, 18, 2) and len(image) == SECTORS * SECTOR_BYTES:
        return bytearray(image)
    if (geometry != (SECTOR_BYTES, 2400, 15, 2) or len(image) < 2400 * SECTOR_BYTES
            or any(image[2400 * SECTOR_BYTES:]) or image[13:17] != b"\x01\x01\x00\x02"
            or struct.unpack_from("<H", image, 17)[0] != 224
            or struct.unpack_from("<H", image, 22)[0] != 7 or image[21] != 0xf9):
        raise ValueError("expected a 1.44 MiB FAT12 image or the standard 1.2 MiB FreeDOS image")
    expanded = bytearray(SECTORS * SECTOR_BYTES)
    expanded[:SECTOR_BYTES] = image[:SECTOR_BYTES]
    for fat in range(2):
        src = (1 + fat * 7) * SECTOR_BYTES
        dst = (1 + fat * 9) * SECTOR_BYTES
        expanded[dst:dst + 7 * SECTOR_BYTES] = image[src:src + 7 * SECTOR_BYTES]
        expanded[dst] = 0xf0
    old_root = 15 * SECTOR_BYTES
    new_root = 19 * SECTOR_BYTES
    expanded[new_root:new_root + 2400 * SECTOR_BYTES - old_root] = image[old_root:2400 * SECTOR_BYTES]
    struct.pack_into("<H", expanded, 19, SECTORS)
    expanded[21] = 0xf0
    struct.pack_into("<H", expanded, 22, 9)
    struct.pack_into("<H", expanded, 24, 18)
    return expanded


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--disk", type=Path, default=Path("artifacts/freedos/shell.img"))
    parser.add_argument("--bios", type=Path, default=Path("artifacts/seabios-floppy/bios.bin"))
    parser.add_argument("--out", type=Path, default=Path("artifacts/de2-115-floppy"))
    args = parser.parse_args()

    try:
        image = to_1440k(args.disk.read_bytes())
    except ValueError as error:
        parser.error(str(error))
    volume_size = SECTORS * SECTOR_BYTES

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
