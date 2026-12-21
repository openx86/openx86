#!/usr/bin/env python3
"""Replace the FreeDOS-specific SeaBIOS handoff with a standard ATA boot sector."""

from pathlib import Path
import sys


START_BOOT = r'''// Load the primary ATA drive's boot sector and enter it in real mode.
void VISIBLE32FLAT
startBoot(void)
{
    static const u8 bootstrap[] = {
        0xfa,                   /* cli */
        0x31, 0xc0,             /* xor ax, ax */
        0x8e, 0xd8,             /* mov ds, ax */
        0x8e, 0xc0,             /* mov es, ax */
        0x8e, 0xd0,             /* mov ss, ax */
        0xbc, 0x00, 0x7c,       /* mov sp, 0x7c00 */
        0xb2, 0x00,             /* mov dl, 0x00 - hand off as a floppy! The medium is a FAT12
                                   floppy volume (no MBR/partition table); DL=0x80 makes the
                                   kernel's InitDisk take the hard-disk path and parse a
                                   nonexistent partition table (cylinder > 1023 loop) */
        0xfc,                   /* cld */
        /* IVT[0x13] -> INT13 ATA stub at F000:8400 (ata_scan is patch-skipped;
           the boot sector's kernel loading relies on this stub for AH=02/AH=42; the stub
           lies inside the 0xF8320-0xF87FF compiled zero hole - do not move it back to
           0xF8200, where it would overwrite this bootstrap array; see _embed_int13_stub_rom.py) */
        0xc7, 0x06, 0x4c, 0x00, 0x00, 0x84, /* mov word [0x004c], 0x8400 */
        0xc7, 0x06, 0x4e, 0x00, 0x00, 0xf0, /* mov word [0x004e], 0xf000 */
        /* IVT[0x1E] -> floppy parameter table at F000:8700. The kernel's InitDisk reads
           the DPT from 0x1E to build the floppy geometry; the patched SeaBIOS ivt_init
           does not set 0x1E, so the default iret stub's machine code would be read as a DPT. */
        0xc7, 0x06, 0x78, 0x00, 0x00, 0x87, /* mov word [0x0078], 0x8700 */
        0xc7, 0x06, 0x7a, 0x00, 0x00, 0xf0, /* mov word [0x007a], 0xf000 */
        0xea, 0x00, 0x7c, 0, 0, /* ljmp 0:0x7c00 */
    };
    static volatile u16 idt[] = {0x03ff, 0, 0};
    volatile u16 *boot = (volatile u16 *)0x7c00;
    volatile u8 *bpb = (volatile u8 *)0x7c00;
    volatile u32 *thunk = (volatile u32 *)0x0700;
    unsigned int i;
    u8 floppy_type = 0;

    kbd_init();
    serial_debug_putc('B');
    outb(0xe0, 0x1f6);
    outb(1, 0x1f2);
    outb(0, 0x1f3);
    outb(0, 0x1f4);
    outb(0, 0x1f5);
    outb(0x20, 0x1f7);
    for (i = 0; i < 10000; i++)
        if ((inb(0x1f7) & 0x89) == 8)
            break;
    if (i == 10000)
        return;
    for (i = 0; i < 256; i++)
        boot[i] = inw(0x1f0);
    if (boot[255] != 0xaa55)
        return;
    for (i = 0; i < sizeof(bootstrap); i += 4) {
        u32 word = bootstrap[i] | bootstrap[i+1] << 8 |
                   bootstrap[i+2] << 16 | (u32)bootstrap[i+3] << 24;
        thunk[i / 4] = word;
    }

    /* Report the geometry of the FAT12 floppy assembled by the disk image. */
    if ((bpb[36] == 0 || bpb[36] == 0x80) && boot[13] == 2) {
        if (bpb[21] == 0xf9 && boot[12] == 15 && bpb[19] == 0x60 && bpb[20] == 0x09)
            floppy_type = 2;  /* 1.2 MiB, 5.25-inch */
        else if (bpb[21] == 0xf0 && boot[12] == 18 && bpb[19] == 0x40 && bpb[20] == 0x0b)
            floppy_type = 4;  /* 1.44 MiB, 3.5-inch */
    }
    ((volatile u8 *)thunk)[13] = floppy_type ? 0x00 : 0x80;
    SET_BDA(floppy_media_state[0], floppy_type ? FMS_MEDIA_DRIVE_ESTABLISHED | floppy_type : 0);
    SET_BDA(hdcount, floppy_type ? 0 : 1);
    set_equipment_flags(0xc1, floppy_type ? 0x01 : 0);

    /* Match the SoC RAM decoder, leaving the EBDA and the PC memory hole out. */
    LegacyRamSize = 16 * 1024 * 1024;
    e820_list[0].start = 0;
    e820_list[0].size = (u32)GET_BDA(mem_size_kb) * 1024;
    e820_list[0].type = E820_RAM;
    e820_list[1].start = e820_list[0].size;
    e820_list[1].size = 1024 * 1024 - e820_list[0].size;
    e820_list[1].type = E820_RESERVED;
    e820_list[2].start = 1024 * 1024;
    e820_list[2].size = 15 * 1024 * 1024;
    e820_list[2].type = E820_RAM;
    e820_count = 3;

    asm volatile(
        "cli\n"
        "lidtl %0\n"
        "movl %%cr0, %%eax\n"
        "andl $~1, %%eax\n"
        "movl %%eax, %%cr0\n"
        ".byte 0x66, 0xea, 0, 7, 0, 0\n"
        : : "m"(idt[0]) : "eax", "memory");
}
'''


# Replace startBoot, patch real-mode entry points, and install the service source.
def main():
# Locate the SeaBIOS post.c source and load it for pattern matching.
    src_dir = Path(sys.argv[1]) / "src"
    post_path = src_dir / "post.c"
    source = post_path.read_text()
    if START_BOOT not in source:
        legacy_boot = (
            "// Load the primary ATA drive's boot sector and enter it in real mode.\n"
            "void VISIBLE32FLAT\nstartBoot(void)\n{"
        )
        marker = "// Begin the boot process by invoking an int0x19 in 16bit mode.\n"
        if marker + "void VISIBLE32FLAT\nstartBoot(void)\n{" in source:
            start = source.index(marker + "void VISIBLE32FLAT\nstartBoot(void)\n{")
        elif legacy_boot in source:
            start = source.index(legacy_boot)
        else:
            raise SystemExit("error: SeaBIOS startBoot pattern not found")
        end = source.index("\n}\n", start) + len("\n}\n")
        source = source[:start] + START_BOOT + source[end:]
        ebda_relocation = (
            "    if (!CONFIG_MALLOC_UPPERMEMORY)\n"
            "        ebda_seg = FLATPTR_TO_SEG(ALIGN_DOWN(SYMBOL(final_varlow_start), 1024)\n"
            "                                  - EBDA_SIZE_START*1024);\n"
        )
        if ebda_relocation in source:
            source = source.replace(ebda_relocation, "", 1)
        post_path.write_text(source)

# Patch romlayout.S to redirect INT13/INT10/INT16/INT12 to openx86 services.
    layout_path = src_dir / "romlayout.S"
    layout = layout_path.read_text()
    include = '#include "openx86_pc_services.S"'
    if include not in layout:
        disk_entry = "        DECL_IRQ_ENTRY_ARG 13"
        video_entry = "entry_10:\n        iretw"
        keyboard_entry = "        IRQ_ENTRY_ARG 16"
        memory_entry = "        IRQ_ENTRY_ARG 12"
        if (disk_entry not in layout or video_entry not in layout or
                keyboard_entry not in layout or memory_entry not in layout):
            raise SystemExit("error: SeaBIOS real-mode entry point pattern not found")
        layout = layout.replace(disk_entry, include, 1)
        layout = layout.replace(video_entry, "entry_10:\n        jmp entry_openx86_int10", 1)
        layout = layout.replace(
            keyboard_entry,
            "        .global entry_16\nentry_16:\n        jmp entry_openx86_int16", 1
        )
        layout = layout.replace(
            memory_entry,
            "        .global entry_12\nentry_12:\n        jmp entry_openx86_int12", 1
        )
        layout_path.write_text(layout)
# Copy the real-mode service assembly into the SeaBIOS source tree.
    service_source = Path(__file__).with_name("seabios_pc_services.S")
    (src_dir / "openx86_pc_services.S").write_text(service_source.read_text())


if __name__ == "__main__":
    main()
