/* Enter the native INT 13h soft-disk service from real mode. */
.code16
.text
        cli
        xorw %ax, %ax
        movw %ax, %ds
        movw %ax, %es
        movw %ax, %ss
        movw $0x7c00, %sp
        cld
        sti
        movw $0x7c00, %bx
        movw $0x0201, %ax
        movw $0x0001, %cx
        xorw %dx, %dx
        int $0x13
        jc failure
        cmpw $0xaa55, 0x7dfe
        jne failure
        xorw %dx, %dx
        ljmp $0, $0x7c00
failure:
        movw $0x03f8, %dx
        movb $'!', %al
        outb %al, %dx
        cli
1:      hlt
        jmp 1b
