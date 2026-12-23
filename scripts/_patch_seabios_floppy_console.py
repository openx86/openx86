#!/usr/bin/env python3
"""Provide the text console for the native SeaBIOS floppy profile."""
from pathlib import Path
import subprocess
import sys
import tempfile


def main():
    tree = Path(sys.argv[1]) / "src"
    layout_path = tree / "romlayout.S"
    layout = layout_path.read_text()
    include = '#include "openx86_floppy_console.S"'
    if include in layout:
        return
    for entry, replacement in (
        ("        DECL_IRQ_ENTRY_ARG 13",
         "        .global entry_13\nentry_13:\n        jmp entry_openx86_floppy_int13\n" + include),
        ("        IRQ_ENTRY 0e",
         "        .global entry_0e\nentry_0e:\n        jmp entry_openx86_floppy_irq"),
        ("        IRQ_ENTRY 08",
         "        .global entry_08\nentry_08:\n        jmp entry_openx86_floppy_timer"),
        ("entry_10:\n        iretw", "entry_10:\n        jmp entry_openx86_floppy_int10"),
        ("        IRQ_ENTRY_ARG 16", "        .global entry_16\nentry_16:\n        jmp entry_openx86_int16"),
    ):
        if entry not in layout:
            raise SystemExit(f"SeaBIOS console entry not found: {entry}")
        layout = layout.replace(entry, replacement, 1)

    here = Path(__file__).resolve().parent
    with tempfile.TemporaryDirectory() as temporary:
        obj = Path(temporary) / "boot.o"
        raw = Path(temporary) / "boot.bin"
        subprocess.run(["as", "--32", "-o", obj, here / "seabios_floppy_boot.S"], check=True)
        subprocess.run(["objcopy", "-O", "binary", "-j", ".text", obj, raw], check=True)
        (tree / "openx86_floppy_boot.inc").write_text(
            ", ".join(f"0x{b:02x}" for b in raw.read_bytes()) + "\n"
        )

    post_path = tree / "post.c"
    post = post_path.read_text()
    start = post.index("void VISIBLE32FLAT\nstartBoot(void)")
    end = post.index("\n}\n", start) + 3
    post_path.write_text(post[:start] + r"""
void VISIBLE32FLAT
startBoot(void)
{
    static const u8 thunk[] = {
#include "openx86_floppy_boot.inc"
    };
    static volatile u16 realmode_idt[] = {0x03ff, 0, 0};
    volatile u8 *destination = (volatile u8 *)0x0700;
    unsigned int i;

    serial_debug_putc('F');
    for (i = 0; i < sizeof(thunk); i++)
        destination[i] = thunk[i];
    asm volatile(
        "cli\n"
        "lidtl %0\n"
        "movl %%cr0, %%eax\n"
        "andl $~1, %%eax\n"
        "movl %%eax, %%cr0\n"
        ".byte 0x66, 0xea, 0, 7, 0, 0\n"
        : : "m"(realmode_idt[0]) : "eax", "memory");
}
""" + post[end:])
    keyboard = (here / "seabios_pc_services.S").read_text()
    keyboard = keyboard[keyboard.index("        DECLFUNC entry_openx86_int16"):]
    video = (here / "seabios_floppy_console.S").read_text()
    floppy = (here / "seabios_floppy_fdc.S").read_text()
    (tree / "openx86_floppy_console.S").write_text(video + "\n" + keyboard + "\n" + floppy)
    layout_path.write_text(layout)


if __name__ == "__main__":
    main()
