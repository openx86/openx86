#!/usr/bin/env python3
"""Expose the OpenX86 1.44 MB SD image as BIOS drive A:."""

from pathlib import Path
import sys


def main() -> None:
    source = Path(sys.argv[1]) / "src/hw/ata.c"
    text = source.read_text()
    marker = "/* openx86: SD floppy geometry */"
    if marker in text:
        return
    anchor = "    boot_add_hd(&adrive->drive, desc, prio);"
    if anchor not in text:
        raise SystemExit("Cannot patch SeaBIOS ATA drive registration")
    replacement = """    /* openx86: SD floppy geometry */
    if (adrive->drive.sectors == 2880
        && adrive->drive.pchs.cylinder == 80
        && adrive->drive.pchs.head == 2
        && adrive->drive.pchs.sector == 18) {
        adrive->drive.lchs = adrive->drive.pchs;
        adrive->drive.floppy_type = 4;
        boot_add_floppy(&adrive->drive, desc, -1);
    } else {
        boot_add_hd(&adrive->drive, desc, prio);
    }"""
    source.write_text(text.replace(anchor, replacement, 1))


if __name__ == "__main__":
    main()
