#!/usr/bin/env python3
"""Adapt SeaBIOS option ROM allocation to OpenX86 VGA shadow memory."""

import sys
from pathlib import Path


def main():
    path = Path(sys.argv[1]) / "src/optionroms.c"
    source = path.read_text(encoding="utf-8")
    original = "    memset((void*)BUILD_ROM_START, 0, rom_get_max() - BUILD_ROM_START);"
    replacement = """    // The option ROM range is dword aligned. Use full-width memory writes.
    u32 rommax = rom_get_max();
    for (u32 addr = BUILD_ROM_START; addr < rommax; addr += sizeof(u32))
        *(volatile u32*)addr = 0;"""
    if replacement not in source:
        if source.count(original) != 1:
            raise SystemExit("error: unexpected SeaBIOS option ROM clear implementation")
        source = source.replace(original, replacement)

    original = "    // Clear option rom memory\n"
    replacement = """    // OpenX86's flash exposes the VGA option ROM at the legacy C0000 window.
    // Validate the ROM identity before reserving and running it in place.
    struct rom_header *legacy_rom = (void*)BUILD_ROM_START;
    if (legacy_rom->signature == OPTION_ROM_SIGNATURE
        && legacy_rom->size && legacy_rom->size <= 128
        && (u32)legacy_rom->pcioffset + sizeof(struct pci_data)
           <= (u32)legacy_rom->size * 512) {
        struct pci_data *legacy_pci = get_pci_rom(legacy_rom);
        struct pci_device *candidate;
        if (legacy_pci && legacy_pci->type == PCIROM_CODETYPE_X86) {
            foreachpci(candidate) {
                if (candidate->vendor != 0x1234 || candidate->device != 0x1111
                    || candidate->vendor != legacy_pci->vendor
                    || candidate->device != legacy_pci->device
                    || !is_pci_vga(candidate))
                    continue;
                vgahook_setup(candidate);
                if (!init_optionrom(legacy_rom, candidate->bdf, 1)) {
                    VgaROM = legacy_rom;
                    return;
                }
                break;
            }
        }
    }

    // Clear option rom memory
"""
    if replacement not in source:
        if source.count(original) != 1:
            raise SystemExit("error: unexpected SeaBIOS VGA ROM discovery implementation")
        source = source.replace(original, replacement)

    original = "    farcall16big(&br);"
    replacement = """    if (bdf == 0x0010 && seg == 0xc000 && offset == OPTION_ROM_INITVECTOR) {
        // The built-in VGA ROM initializes in conventional real mode.
        br.flags = 0;
        br.bx = 0;
        br.es = 0;
        br.di = 0;
        farcall16(&br);
    } else {
        farcall16big(&br);
    }"""
    if replacement not in source:
        if source.count(original) != 1:
            raise SystemExit("error: unexpected SeaBIOS VGA ROM call implementation")
        source = source.replace(original, replacement)
    path.write_text(source, encoding="utf-8")

    path = Path(sys.argv[1]) / "src/malloc.c"
    source = path.read_text(encoding="utf-8")
    original = """    if (CONFIG_MALLOC_UPPERMEMORY)
        return ALIGN_DOWN(RomBase->range_end - OPROM_HEADER_RESERVE
                          , OPTION_ROM_ALIGN);
    return SYMBOL(final_readonly_start);"""
    replacement = """    u32 rommax = SYMBOL(final_readonly_start);
    if (CONFIG_MALLOC_UPPERMEMORY)
        rommax = ALIGN_DOWN(RomBase->range_end - OPROM_HEADER_RESERVE
                            , OPTION_ROM_ALIGN);
    // OpenX86 provides 64 KiB of VGA option ROM shadow at C0000h.
    return rommax < 0xd0000 ? rommax : 0xd0000;"""
    if replacement not in source:
        if source.count(original) != 1:
            raise SystemExit("error: unexpected SeaBIOS option ROM allocation implementation")
        path.write_text(source.replace(original, replacement), encoding="utf-8")


if __name__ == "__main__":
    main()
