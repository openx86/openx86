/* Real-mode hardware services used by the OpenX86 Flash floppy profile. */

        DECLFUNC entry_openx86_floppy_irq
entry_openx86_floppy_irq:
        pushw %ax
        pushw %ds
        movw $0x0040, %ax
        movw %ax, %ds
        orb $0x80, 0x3e
        movb $0x20, %al
        outb %al, $0x20
        popw %ds
        popw %ax
        iretw

        DECLFUNC entry_openx86_floppy_timer
entry_openx86_floppy_timer:
        pushw %ax
        pushw %ds
        movw $0x0040, %ax
        movw %ax, %ds
        addw $1, 0x6c
        adcw $0, 0x6e
        movb $0x20, %al
        outb %al, $0x20
        popw %ds
        popw %ax
        iretw

        DECLFUNC entry_openx86_floppy_int13
entry_openx86_floppy_int13:
        pushw %bp
        movw %sp, %bp
        testb %dl, %dl
        jne .Lfd_invalid
        cmpb $0x00, %ah
        je .Lfd_reset_request
        cmpb $0x02, %ah
        je .Lfd_transfer
        cmpb $0x03, %ah
        je .Lfd_transfer
        cmpb $0x08, %ah
        je .Lfd_geometry
        cmpb $0x15, %ah
        je .Lfd_type
        cmpb $0x16, %ah
        je .Lfd_ok
        cmpb $0x17, %ah
        je .Lfd_ok
        cmpb $0x18, %ah
        je .Lfd_dpt
.Lfd_invalid:
        movb $0x01, %ah
        jmp .Lfd_error
.Lfd_geometry:
        movb $0x04, %bl
        movw $0x4f12, %cx
        movw $0x0101, %dx
.Lfd_dpt:
        pushw %cs
        popw %es
        movw $openx86_floppy_dpt, %di
        jmp .Lfd_ok
.Lfd_type:
        movb $1, %ah
        jmp .Lfd_success
.Lfd_ok:
        xorb %ah, %ah
.Lfd_success:
        andw $0xfffe, 6(%bp)
        popw %bp
        iretw
.Lfd_error:
        orw $1, 6(%bp)
        popw %bp
        iretw

.Lfd_reset_request:
        pushw %ds
        pushw %dx
        pushw %bx
        movw $0x0040, %ax
        movw %ax, %ds
        callw .Lfd_reset
        popw %bx
        popw %dx
        popw %ds
        jnc .Lfd_ok
        movb $0x80, %ah
        jmp .Lfd_error

# The DMA transaction is split at each 512-byte sector. Keep CHS, direction
# and the current physical RAM address in the caller's stack frame.
.Lfd_transfer:
        testb %al, %al
        jz .Lfd_invalid
        cmpb $80, %ch
        jae .Lfd_invalid
        cmpb $2, %dh
        jae .Lfd_invalid
        cmpb $1, %cl
        jb .Lfd_invalid
        cmpb $18, %cl
        ja .Lfd_invalid
        pushw %bx
        pushw %cx
        pushw %dx
        pushw %si
        pushw %di
        pushw %ds
        subw $12, %sp
        movb %al, -15(%bp)
        movw %ax, -14(%bp)         /* count and AH operation */
        movb %ch, -16(%bp)         /* cylinder */
        movb %dh, -17(%bp)         /* head */
        movb %cl, -18(%bp)         /* sector */
        movw %es, %ax
        movw %ax, %dx
        shrw $12, %dx
        shlw $4, %ax
        addw %bx, %ax
        adcw $0, %dx
        movw %dx, -22(%bp)
        movw %ax, -24(%bp)        /* current DMA address */
        movw $0x0040, %ax
        movw %ax, %ds
        cmpb $0, 0x3f
        jne .Lfd_one_sector
        callw .Lfd_reset
        jc .Lfd_timed_out
.Lfd_one_sector:
        cmpb $80, -16(%bp)
        jae .Lfd_boundary
        cmpw $0xfe00, -24(%bp)
        ja .Lfd_boundary
        testb $0xff, -21(%bp)     /* 8237 address must fit 24 bits */
        jnz .Lfd_boundary

        callw .Lfd_arm_irq
        movb $0x0f, %al           /* SEEK */
        callw .Lfd_send
        jc .Lfd_timed_out
        movb -17(%bp), %al
        shlb $2, %al
        callw .Lfd_send
        jc .Lfd_timed_out
        movb -16(%bp), %al
        callw .Lfd_send
        jc .Lfd_timed_out
        callw .Lfd_wait_irq
        jc .Lfd_timed_out
        callw .Lfd_sense
        jc .Lfd_timed_out
        testb $0xc0, %ah
        jnz .Lfd_controller_error
        cmpb -16(%bp), %al
        jne .Lfd_controller_error

        movb $0x06, %al
        outb %al, $0x0a           /* mask CH2 while changing address/count */
        xorb %al, %al
        outb %al, $0x0c
        movw -24(%bp), %ax
        outb %al, $0x04
        movb %ah, %al
        outb %al, $0x04
        movb -22(%bp), %al
        outb %al, $0x81
        movb $0xff, %al
        outb %al, $0x05
        movb $0x01, %al
        outb %al, $0x05
        movb $0x46, %al
        cmpb $0x03, -13(%bp)
        jne 1f
        movb $0x4a, %al
1:      outb %al, $0x0b
        movb $0x02, %al
        outb %al, $0x0a

        callw .Lfd_arm_irq
        movb $0x46, %al           /* MFM READ DATA, one head and one sector */
        cmpb $0x03, -13(%bp)
        jne 2f
        movb $0x45, %al
2:      callw .Lfd_send
        jc .Lfd_timed_out
        movb -17(%bp), %al
        shlb $2, %al
        callw .Lfd_send
        jc .Lfd_timed_out
        movb -16(%bp), %al
        callw .Lfd_send
        jc .Lfd_timed_out
        movb -17(%bp), %al
        callw .Lfd_send
        jc .Lfd_timed_out
        movb -18(%bp), %al
        callw .Lfd_send
        jc .Lfd_timed_out
        movb $2, %al
        callw .Lfd_send
        jc .Lfd_timed_out
        movb -18(%bp), %al
        callw .Lfd_send
        jc .Lfd_timed_out
        movb $0x1b, %al
        callw .Lfd_send
        jc .Lfd_timed_out
        movb $0xff, %al
        callw .Lfd_send
        jc .Lfd_timed_out

        callw .Lfd_wait_irq
        jc .Lfd_timed_out
        callw .Lfd_receive
        jc .Lfd_timed_out
        movb %al, -19(%bp)        /* ST0 */
        callw .Lfd_receive
        jc .Lfd_timed_out
        movb %al, -20(%bp)        /* ST1 */
        movw $5, %si
3:      callw .Lfd_receive
        jc .Lfd_timed_out
        decw %si
        jnz 3b
        testb $0x02, -20(%bp)
        jnz .Lfd_write_protect
        testb $0xc0, -19(%bp)
        jnz .Lfd_controller_error

        decb -14(%bp)
        jz .Lfd_transfer_ok
        addw $512, -24(%bp)
        adcw $0, -22(%bp)
        incb -18(%bp)
        cmpb $19, -18(%bp)
        jb .Lfd_one_sector
        movb $1, -18(%bp)
        xorb $1, -17(%bp)
        jnz .Lfd_one_sector
        incb -16(%bp)
        jmp .Lfd_one_sector

.Lfd_transfer_ok:
        andw $0xfffe, 6(%bp)
        xorw %ax, %ax
        movb -15(%bp), %al
        jmp .Lfd_transfer_exit
.Lfd_boundary:
        movb $0x09, %ah
        jmp .Lfd_transfer_error
.Lfd_controller_error:
        movb $0x20, %ah
        jmp .Lfd_transfer_error
.Lfd_write_protect:
        movb $0x03, %ah
        jmp .Lfd_transfer_error
.Lfd_timed_out:
        movb $0, 0x3f
        movb $0x80, %ah
.Lfd_transfer_error:
        orw $1, 6(%bp)
.Lfd_transfer_exit:
        addw $12, %sp
        popw %ds
        popw %di
        popw %si
        popw %dx
        popw %cx
        popw %bx
        popw %bp
        iretw

.Lfd_reset:
        pushw %si
        movw $0x03f2, %dx
        xorb %al, %al
        outb %al, %dx
        callw .Lfd_arm_irq
        movw $0x03f2, %dx
        movb $0x1c, %al
        outb %al, %dx
        callw .Lfd_wait_irq
        jc 4f
        movw $4, %si
3:      callw .Lfd_sense
        jc 4f
        decw %si
        jnz 3b
        movb $0x03, %al
        callw .Lfd_send
        jc 4f
        movb $0xdf, %al
        callw .Lfd_send
        jc 4f
        movb $0x02, %al
        callw .Lfd_send
        jc 4f
        movb $1, 0x3f
        clc
4:      popw %si
        retw

.Lfd_sense:
        movb $0x08, %al
        callw .Lfd_send
        jc 4f
        callw .Lfd_receive
        jc 4f
        movb %al, %ah
        callw .Lfd_receive
4:      retw

.Lfd_arm_irq:
        andb $0x7f, 0x3e
        sti
        retw

.Lfd_wait_irq:
        pushw %bx
        movw 0x6c, %bx
1:      testb $0x80, 0x3e
        jnz 2f
        movw 0x6c, %ax
        subw %bx, %ax
        cmpw $1638, %ax           /* 90 seconds, including NOR recovery */
        jb 1b
        stc
        jmp 3f
2:      clc
3:      popw %bx
        retw

.Lfd_send:
        pushw %cx
        movb %al, %cl
        pushw %cx
        movb $0x80, %cl
        callw .Lfd_msr
        popw %ax
        jc 4f
        outb %al, %dx
4:      popw %cx
        retw

.Lfd_receive:
        pushw %cx
        movb $0xc0, %cl
        callw .Lfd_msr
        jc 4f
        inb %dx, %al
4:      popw %cx
        retw

.Lfd_msr:
        movw $0x4000, %bx
        movw $0x03f4, %dx
1:      inb %dx, %al
        andb $0xc0, %al
        cmpb %cl, %al
        je 2f
        decw %bx
        jnz 1b
        stc
        retw
2:      incw %dx
        clc
        retw

        .global openx86_floppy_dpt
openx86_floppy_dpt:
        .byte 0xdf, 0x02, 37, 2, 18, 0x1b, 0xff, 0x54, 0xf6, 15, 8
