/* Real-mode ATA and console services for the OpenX86 SeaBIOS profile. */

        DECLFUNC entry_13
        .global entry_13
# INT13 entry: validate the drive, then dispatch AH to the service handlers.
entry_13:
        pushw %bp
        movw %sp, %bp
        pushw %ds
        pushw %ax
        movw $0x0040, %ax
        movw %ax, %ds
        testb %dl, %dl
        jnz int13_validate_fixed
        testb $1, 0x10
        jmp int13_drive_checked
int13_validate_fixed:
        cmpb $0x80, %dl
        jne int13_drive_missing
int13_drive_checked:
        popw %ax
        popw %ds
        cmpb $0x00, %ah
        je int13_ok
        cmpb $0x02, %ah
        je int13_chs
        cmpb $0x08, %ah
        je int13_geometry
        testb %dl, %dl
        jz int13_floppy_service
        cmpb $0x41, %ah
        je int13_extensions
        cmpb $0x42, %ah
        je int13_packet
        jmp int13_invalid
int13_floppy_service:
        cmpb $0x15, %ah
        je int13_floppy_type
        cmpb $0x16, %ah
        je int13_ok
        cmpb $0x41, %ah
        je int13_extensions
        cmpb $0x42, %ah
        je int13_packet
        jmp int13_invalid
int13_floppy_type:
        movb $1, %ah
        jmp int13_success
int13_drive_missing:
        popw %ax
        popw %ds
int13_invalid:
        movb $0x01, %ah
        jmp int13_error
# INT13 AH=08: return geometry for floppy or fixed drive.
int13_geometry:
        testb %dl, %dl
        jnz int13_fixed_geometry
        callw int13_floppy_geometry
        movw $0x4f00, %cx          /* 80 cylinders */
        movb %al, %cl
        movw $0x0101, %dx          /* two heads, one drive */
        movb %ah, %bl
        jmp int13_ok
int13_fixed_geometry:
        movw $0x4f0f, %cx          /* 80 cylinders, 15 sectors per track */
        movw $0x0101, %dx          /* two heads, one drive */
        jmp int13_ok
int13_extensions:
        cmpw $0x55aa, %bx
        jne int13_invalid
        movw $0xaa55, %bx
        movw $0x0001, %cx
        movb $0x21, %ah
        jmp int13_success

        /* Return sectors per track in AL and the BIOS drive type in AH. */
int13_floppy_geometry:
        pushw %ds
        movw $0x0040, %ax
        movw %ax, %ds
        movb 0x90, %ah
        popw %ds
        andb $7, %ah
        movb $18, %al
        cmpb $2, %ah
        jne int13_floppy_geometry_done
        movb $15, %al
int13_floppy_geometry_done:
        retw

# INT13 AH=02: CHS read using the synchronous IDE DRQ model.
int13_chs:
        pushw %bx
        pushw %cx
        pushw %dx
        pushw %si
        pushl %edi
        pushw %es
        movzbw %al, %si
        testw %si, %si
        jz int13_xfer_error
        cmpb $2, %dh
        jae int13_xfer_error
        /* AX = caller CX: CH = low cylinder, CL[7:6] = high cylinder, CL[5:0] = sector. */
        movw -8(%bp), %ax
        movw %ax, %bx
        andw $0x003f, %bx
        jz int13_xfer_error
        cmpw $15, %bx
        ja int13_xfer_error
        andw $0x00c0, %ax
        shrw $1, %ax
        shrw $1, %ax
        shrw $1, %ax
        shrw $1, %ax
        shrw $1, %ax
        shrw $1, %ax
        movzbw %ch, %dx
        orw %dx, %ax
        /* LBA = (cylinder * 2 + head) * 15 + sector - 1 (1.2MB BPB geometry). */
        movw %ax, %di
        addw %di, %di
        movzbw %dh, %dx
        addw %dx, %di
        movw %di, %dx
        addw %dx, %dx
        addw %dx, %dx
        addw %dx, %dx
        addw %dx, %dx
        subw %di, %dx
        addw %bx, %dx
        decw %dx
        movzwl %dx, %edi
        movw -6(%bp), %bx
        jmp int13_read

# INT13 AH=42: extended read with DAP LBA and the FreeDOS remap.
int13_packet:
        pushw %bx
        pushw %cx
        pushw %dx
        pushw %si
        pushl %edi
        pushw %es
        cmpb $16, (%si)
        jb int13_xfer_error
        movw 2(%si), %cx
        jcxz int13_xfer_error
        cmpl $0, 12(%si)
        jne int13_xfer_error
        movl 8(%si), %edi
        cmpl $0x0fffffff, %edi
        ja int13_xfer_error
        movw 4(%si), %bx
        movw 6(%si), %ax
        movw %ax, %es
        movw %cx, %si

        /* EDI = current LBA, SI = sector count, ES:BX = destination. */
int13_read:
        movw $0x01f6, %dx
        movb $0xe0, %al
        outb %al, %dx
        movw $0x01f2, %dx
        movb $1, %al
        outb %al, %dx
        movw %di, %ax
        movw $0x01f3, %dx
        outb %al, %dx
        movb %ah, %al
        incw %dx
        outb %al, %dx
        xorb %al, %al
        incw %dx
        outb %al, %dx
        incw %dx
        incw %dx
        movb $0x20, %al
        outb %al, %dx
        movw $4096, %cx
int13_poll:
        inb %dx, %al
        testb $0x80, %al
        jnz int13_poll_next
        testb $0x01, %al
        jnz int13_xfer_error
        testb $0x08, %al
        jnz int13_data
int13_poll_next:
        decw %cx
        jnz int13_poll
        jmp int13_xfer_error

int13_data:
        movw $0x01f0, %dx
        movw $256, %cx
int13_word:
        inw %dx, %ax
        movw %ax, %es:(%bx)
        addw $2, %bx
        decw %cx
        jnz int13_word
        incl %edi
        decw %si
        jnz int13_read
        xorb %ah, %ah
        jmp int13_xfer_return
int13_xfer_error:
        movb $0x04, %ah
int13_xfer_return:
        popw %es
        popl %edi
        popw %si
        popw %dx
        popw %cx
        popw %bx
        testb %ah, %ah
        jnz int13_error
# Common success/error exits set AH and CF before IRET.
int13_ok:
        xorb %ah, %ah
int13_success:
        andw $0xfffe, 6(%bp)
        popw %bp
        iretw
int13_error:
        orw $1, 6(%bp)
        popw %bp
        iretw

        DECLFUNC entry_openx86_int10
# INT10 teletype service: forward AH=0E characters to COM1.
entry_openx86_int10:
        cmpb $0x0e, %ah
        jne int10_return
        pushw %dx
        movw $0x03f8, %dx
        outb %al, %dx
        popw %dx
int10_return:
        iretw

        DECLFUNC entry_openx86_int12
# INT12 service: report the conventional memory size in KB.
entry_openx86_int12:
        pushw %ds
        xorw %ax, %ax
        movw %ax, %ds
        movw 0x0413, %ax
        popw %ds
        iretw

        /* The 8042 exposes raw PS/2 set 2 bytes. Poll it for BIOS console input. */
        DECLFUNC entry_openx86_int16
# INT16 keyboard service: poll the 8042 and queue translated scan codes.
entry_openx86_int16:
        pushw %bp
        movw %sp, %bp
        pushw %bx
        pushw %cx
        pushw %ds
        movw $0x0040, %bx
        movw %bx, %ds
        movb %ah, %ch
        andb $0xef, %ch
        cmpb $2, %ch
        je int16_flags
        cmpb $1, %ch
        ja int16_return
int16_next:
        movw 0x1a, %bx
        cmpw 0x1c, %bx
        je int16_poll
        movw (%bx), %ax
        testb %ch, %ch
        jnz int16_available
        callw int16_advance
        movw %bx, 0x1a
        jmp int16_available
int16_poll:
        inb $0x64, %al
        andb $0x21, %al
        cmpb $1, %al
        jne int16_empty
        inb $0x60, %al
        cmpb $0xf0, %al
        jne int16_make_or_break
        orb $0x80, 0x96
        jmp int16_poll
int16_make_or_break:
        movb 0x96, %cl
        cmpb $0xe0, %al
        je int16_poll
        andb $0x7f, 0x96
        cmpb $0x12, %al
        je int16_left_shift
        cmpb $0x59, %al
        je int16_right_shift
        testb $0x80, %cl
        jnz int16_poll
        cmpb $0x58, %al
        je int16_caps
        cmpb $0x83, %al
        ja int16_poll
        movzbw %al, %bx
        shlw $2, %bx
        movw %cs:int16_set2_keymap(%bx), %ax
        testw %ax, %ax
        jz int16_poll
        movb 0x17, %cl
        testb $3, %cl
        jz int16_caps_check
        movw %cs:int16_set2_keymap+2(%bx), %ax
int16_caps_check:
        testb $0x40, %cl
        jz int16_key
        movb %al, %cl
        orb $0x20, %cl
        cmpb $'a', %cl
        jb int16_key
        cmpb $'z', %cl
        ja int16_key
        xorb $0x20, %al
int16_key:
        testb %ch, %ch
        jz int16_available
        /* Status calls leave the key in the BIOS buffer for the next read. */
        movw 0x1c, %bx
        movw %ax, (%bx)
        callw int16_advance
        movw %bx, 0x1c
int16_available:
        andw $0xffbf, 6(%bp)
        jmp int16_return
int16_empty:
        testb %ch, %ch
        jz int16_next
        orw $0x0040, 6(%bp)
        jmp int16_return
int16_left_shift:
        movb $2, %al
        jmp int16_shift
int16_right_shift:
        movb $1, %al
int16_shift:
        testb $0x80, %cl
        jnz int16_shift_release
        orb %al, 0x17
        jmp int16_poll
int16_shift_release:
        notb %al
        andb %al, 0x17
        jmp int16_poll
int16_caps:
        xorb $0x40, 0x17
        jmp int16_poll
int16_flags:
        movw 0x17, %ax
int16_return:
        popw %ds
        popw %cx
        popw %bx
        popw %bp
        iretw
int16_advance:
        addw $2, %bx
        cmpw 0x82, %bx
        jb int16_advance_done
        movw 0x80, %bx
int16_advance_done:
        retw

        /* Each set 2 scan code indexes an unshifted and shifted BIOS key word. */
# Scan-code set 2 lookup table for the INT16 translation path.
int16_set2_keymap:
        .word 0x0000, 0x0000, 0x4300, 0x4300, 0x0000, 0x0000, 0x3f00, 0x3f00 /* 00 */
        .word 0x3d00, 0x3d00, 0x3b00, 0x3b00, 0x3c00, 0x3c00, 0x5800, 0x5800 /* 04 */
        .word 0x0000, 0x0000, 0x4400, 0x4400, 0x4200, 0x4200, 0x4000, 0x4000 /* 08 */
        .word 0x3e00, 0x3e00, 0x0f09, 0x0f09, 0x2960, 0x297e, 0x0000, 0x0000 /* 0c */
        .word 0x0000, 0x0000, 0x0000, 0x0000, 0x0000, 0x0000, 0x0000, 0x0000 /* 10 */
        .word 0x0000, 0x0000, 0x1071, 0x1051, 0x0231, 0x0221, 0x0000, 0x0000 /* 14 */
        .word 0x0000, 0x0000, 0x0000, 0x0000, 0x2c7a, 0x2c5a, 0x1f73, 0x1f53 /* 18 */
        .word 0x1e61, 0x1e41, 0x1177, 0x1157, 0x0332, 0x0340, 0x0000, 0x0000 /* 1c */
        .word 0x0000, 0x0000, 0x2e63, 0x2e43, 0x2d78, 0x2d58, 0x2064, 0x2044 /* 20 */
        .word 0x1265, 0x1245, 0x0534, 0x0524, 0x0433, 0x0423, 0x0000, 0x0000 /* 24 */
        .word 0x0000, 0x0000, 0x3920, 0x3920, 0x2f76, 0x2f56, 0x2166, 0x2146 /* 28 */
        .word 0x1474, 0x1454, 0x1372, 0x1352, 0x0635, 0x0625, 0x0000, 0x0000 /* 2c */
        .word 0x0000, 0x0000, 0x316e, 0x314e, 0x3062, 0x3042, 0x2368, 0x2348 /* 30 */
        .word 0x2267, 0x2247, 0x1579, 0x1559, 0x0736, 0x075e, 0x0000, 0x0000 /* 34 */
        .word 0x0000, 0x0000, 0x0000, 0x0000, 0x326d, 0x324d, 0x246a, 0x244a /* 38 */
        .word 0x1675, 0x1655, 0x0837, 0x0826, 0x0938, 0x092a, 0x0000, 0x0000 /* 3c */
        .word 0x0000, 0x0000, 0x332c, 0x333c, 0x256b, 0x254b, 0x1769, 0x1749 /* 40 */
        .word 0x186f, 0x184f, 0x0b30, 0x0b29, 0x0a39, 0x0a28, 0x0000, 0x0000 /* 44 */
        .word 0x0000, 0x0000, 0x342e, 0x343e, 0x352f, 0x353f, 0x266c, 0x264c /* 48 */
        .word 0x273b, 0x273a, 0x1970, 0x1950, 0x0c2d, 0x0c5f, 0x0000, 0x0000 /* 4c */
        .word 0x0000, 0x0000, 0x0000, 0x0000, 0x2827, 0x2822, 0x0000, 0x0000 /* 50 */
        .word 0x1a5b, 0x1a7b, 0x0d3d, 0x0d2b, 0x0000, 0x0000, 0x0000, 0x0000 /* 54 */
        .word 0x0000, 0x0000, 0x0000, 0x0000, 0x1c0d, 0x1c0d, 0x1b5d, 0x1b7d /* 58 */
        .word 0x0000, 0x0000, 0x2b5c, 0x2b7c, 0x0000, 0x0000, 0x0000, 0x0000 /* 5c */
        .word 0x0000, 0x0000, 0x0000, 0x0000, 0x0000, 0x0000, 0x0000, 0x0000 /* 60 */
        .word 0x0000, 0x0000, 0x0000, 0x0000, 0x0e08, 0x0e08, 0x0000, 0x0000 /* 64 */
        .word 0x0000, 0x0000, 0x4f00, 0x4f00, 0x0000, 0x0000, 0x4b00, 0x4b00 /* 68 */
        .word 0x4700, 0x4700, 0x0000, 0x0000, 0x0000, 0x0000, 0x0000, 0x0000 /* 6c */
        .word 0x5200, 0x5200, 0x5300, 0x5300, 0x5000, 0x5000, 0x0000, 0x0000 /* 70 */
        .word 0x4d00, 0x4d00, 0x4800, 0x4800, 0x011b, 0x011b, 0x0000, 0x0000 /* 74 */
        .word 0x5700, 0x5700, 0x4e2b, 0x4e2b, 0x5100, 0x5100, 0x4a2d, 0x4a2d /* 78 */
        .word 0x372a, 0x372a, 0x4900, 0x4900, 0x0000, 0x0000, 0x0000, 0x0000 /* 7c */
        .word 0x0000, 0x0000, 0x0000, 0x0000, 0x0000, 0x0000, 0x4100, 0x4100 /* 80 */
