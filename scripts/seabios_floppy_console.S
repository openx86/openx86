        DECLFUNC entry_openx86_floppy_int10
# BIOS text console for the OpenX86 VGA text aperture.
entry_openx86_floppy_int10:
        cmpb $0x0f, %ah
        jne 1f
        movw $0x5003, %ax
        xorb %bh, %bh
        iretw
1:      cmpb $0x03, %ah
        jne 2f
        pushw %ds
        movw $0x0040, %dx
        movw %dx, %ds
        movw 0x50, %dx
        movw $0x0607, %cx
        popw %ds
        iretw
2:      pushw %ax
        pushw %bx
        pushw %cx
        pushw %dx
        pushw %si
        pushw %di
        pushw %ds
        pushw %es
        # The OpenX86 adapter uses a simplified mode register at port 03C0.
        # Select 80x25 text mode before servicing the firmware console.
        pushw %ax
        pushw %dx
        movw $0x03c0, %dx
        movb $0x01, %al
        outb %al, %dx
        popw %dx
        popw %ax
        movw $0x0040, %bx
        movw %bx, %ds
        movw $0xb800, %bx
        movw %bx, %es
        cmpb $0x02, %ah
        je .Lox_set_cursor
        cmpb $0x00, %ah
        je .Lox_clear
        cmpb $0x0e, %ah
        jne .Lox_video_done
        movw $0x03f8, %dx
        outb %al, %dx
        movw 0x50, %dx
        cmpb $13, %al
        je .Lox_return
        cmpb $10, %al
        je .Lox_newline
        cmpb $8, %al
        je .Lox_backspace
        cmpb $32, %al
        jb .Lox_video_done
        movb %al, %cl
        movb %dh, %al
        movb $80, %bl
        mulb %bl
        movzbw %dl, %bx
        addw %bx, %ax
        shlw $1, %ax
        movw %ax, %di
        movb %cl, %al
        movb $0x07, %ah
        stosw
        incb %dl
        cmpb $80, %dl
        jb .Lox_set_cursor
.Lox_newline:
        incb %dh
.Lox_return:
        xorb %dl, %dl
        cmpb $25, %dh
        jb .Lox_set_cursor
        pushw %ds
        pushw %es
        popw %ds
        xorw %di, %di
        movw $160, %si
        movw $1920, %cx
        cld
        rep movsw
        movw $80, %cx
        movw $0x0720, %ax
        rep stosw
        popw %ds
        movb $24, %dh
        jmp .Lox_set_cursor
.Lox_backspace:
        testb %dl, %dl
        jz .Lox_video_done
        decb %dl
.Lox_set_cursor:
        movw %dx, 0x50
        jmp .Lox_video_done
.Lox_clear:
        xorw %di, %di
        movw $2000, %cx
        movw $0x0720, %ax
        cld
        rep stosw
        movw $0, 0x50
.Lox_video_done:
        popw %es
        popw %ds
        popw %di
        popw %si
        popw %dx
        popw %cx
        popw %bx
        popw %ax
        iretw
