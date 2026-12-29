#!/usr/bin/env python3
"""Build a real-mode ROM that invokes SeaVGABIOS and tests VBE INT 10h."""

import subprocess
import tempfile
from pathlib import Path

SOURCE = r"""
.code16
.section .text
.org 0x10000
    cli
    xorw %ax, %ax
    movw %ax, %ds
    movw %ax, %es
    movw %ax, %ss
    movw $0x7000, %sp
    movw $0x92, %dx
    movb $2, %al
    outb %al, %dx
    movw $0xcf8, %dx
    movl $0x80001010, %eax
    outl %eax, %dx
    movw $0xcfc, %dx
    movl $0xe1000000, %eax
    outl %eax, %dx
    movw $0xcf8, %dx
    movl $0x80001004, %eax
    outl %eax, %dx
    movw $0xcfc, %dx
    movw $3, %ax
    outw %ax, %dx
    movw $0x0010, %ax
    xorw %bx, %bx
    movw $0xffff, %dx
    lcall $0xc000, $3
    xorw %ax, %ax
    movw %ax, %ds
    movw %ax, %es
    movw $0x4f00, %ax
    movw $0x0500, %di
    int $0x10
    cmpw $0x004f, %ax
    jne failed
    cmpl $0x41534556, 0x0500
    jne failed
    movw $0x4f01, %ax
    movw $0x0105, %cx
    movw $0x0500, %di
    int $0x10
    cmpw $0x004f, %ax
    jne failed
    cmpw $1024, 0x0512
    jne failed
    cmpw $768, 0x0514
    jne failed
    cmpb $8, 0x0519
    jne failed
    cmpl $0xe1000000, 0x0528
    jne failed
    movw $0x4f02, %ax
    movw $0xc105, %bx
    int $0x10
    cmpw $0x004f, %ax
    jne failed
    movw $0x4f03, %ax
    int $0x10
    cmpw $0x004f, %ax
    jne failed
    andw $0x3fff, %bx
    cmpw $0x0105, %bx
    jne failed
    movl $0x56474150, 0x0600
    jmp done
failed:
    movl $0x56474146, 0x0600
done:
    hlt
    jmp done
.org 0x1fff0
    ljmp $0xf000, $0
.org 0x20000
"""


def main():
    output = Path(__file__).resolve().parents[1] / "artifacts/seabios-vga/vga-probe.bin"
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as directory:
        source = Path(directory) / "probe.s"
        obj = source.with_suffix(".o")
        source.write_text(SOURCE, encoding="ascii")
        subprocess.run(["as", "--32", "-o", str(obj), str(source)], check=True)
        subprocess.run(["objcopy", "-O", "binary", "-j", ".text", str(obj), str(output)], check=True)
    if output.stat().st_size != 131072:
        raise SystemExit("unexpected probe ROM length")
    print(output)


if __name__ == "__main__":
    main()
