; SeaBIOS / SeaVGABIOS integration test boot sector.
bits 16
org 0x7c00

boot:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7c00
    sti
    mov bx, 0x7e00
    mov ax, 0x0202
    mov cx, 0x0002
    xor dh, dh
    int 0x13
    jc loader_failed
    jmp 0x0000:0x7e00
loader_failed:
    mov al, 'L'
    out 0xe9, al
    mov dx, 0xf4
    mov eax, 0x11
    out dx, eax
    jmp $
times 510 - ($ - $$) db 0
dw 0xaa55

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7c00
    sti
    cld
    mov al, 'S'
    out 0xe9, al

    cmp word [0x42], 0xc000
    jne fail1
    mov ax, 0x0003
    int 0x10
    mov ax, 0x0e41
    mov bx, 0x0007
    int 0x10
    mov ax, 0x0200
    xor bx, bx
    xor dx, dx
    int 0x10
    mov ah, 0x08
    xor bx, bx
    int 0x10
    cmp al, 'A'
    jne fail2
    mov ax, 0x0013
    int 0x10

    mov ax, 0x4f00
    mov di, 0x9000
    mov dword [di], 'VBE2'
    int 0x10
    cmp ax, 0x004f
    jne fail3
    cmp dword [0x9000], 'VESA'
    jne fail3
    les si, [0x900e]
    xor bx, bx
    mov cx, 256
list_modes:
    es lodsw
    cmp ax, 0xffff
    je list_done
    cmp ax, 0x0100
    jb next_mode
    cmp ax, 0x0101
    je count_mode
    cmp ax, 0x0111
    jne fail8
count_mode:
    inc bx
next_mode:
    loop list_modes
    jmp fail8
list_done:
    cmp bx, 2
    jne fail8
    xor ax, ax
    mov es, ax

    mov cx, 0x0101
    call check_mode
    mov cx, 0x0111
    call check_mode
    mov ax, 0x4f02
    mov bx, 0x4101
    int 0x10
    cmp ax, 0x004f
    jne fail4
    mov ax, 0x4f03
    int 0x10
    cmp ax, 0x004f
    jne fail4
    and bx, 0x7fff
    cmp bx, 0x4101
    jne fail4

    mov ax, 0x4f02
    mov bx, 0x0101
    int 0x10
    cmp ax, 0x004f
    jne fail4
    mov ax, 0x4f05
    xor bx, bx
    mov dx, 1
    int 0x10
    cmp ax, 0x004f
    jne fail5
    mov ax, 0xa000
    mov es, ax
    mov byte [es:0], 0x5a
    mov ax, 0x4f05
    xor bx, bx
    xor dx, dx
    int 0x10
    cmp ax, 0x004f
    jne fail5
    mov byte [es:0], 0xa5
    mov ax, 0x4f05
    xor bx, bx
    mov dx, 1
    int 0x10
    cmp ax, 0x004f
    jne fail5
    cmp byte [es:0], 0x5a
    jne fail5
    mov ax, 0x4f02
    mov bx, 0x4111
    int 0x10
    cmp ax, 0x004f
    jne fail4
    mov eax, [0x9228]
    test eax, eax
    jz fail7
    mov [lfb_address], eax
    call enable_flat_fs
    mov edi, [lfb_address]
    mov word [fs:edi], 0x6b39
    cmp word [fs:edi], 0x6b39
    jne fail7
    mov ax, 0x4f02
    mov bx, 0x8111
    int 0x10
    cmp ax, 0x004f
    jne fail7
    mov ax, 0xa000
    mov es, ax
    cmp word [es:0], 0x6b39
    jne fail7
    mov word [es:0], 0x71c4
    mov ax, 0x4f02
    mov bx, 0xc111
    int 0x10
    cmp ax, 0x004f
    jne fail7
    call enable_flat_fs
    mov edi, [lfb_address]
    cmp word [fs:edi], 0x71c4
    jne fail7
    mov al, 'P'
    out 0xe9, al
    mov dx, 0xf4
    mov eax, 0x10
    out dx, eax
    jmp $

check_mode:
    push cx
    mov ax, 0x4f01
    xor bx, bx
    mov es, bx
    mov di, 0x9200
    int 0x10
    cmp ax, 0x004f
    jne fail6
    test word [0x9200], 0x0080
    jz fail6
    cmp word [0x9212], 640
    jne fail6
    cmp word [0x9214], 480
    jne fail6
    pop cx
    cmp cx, 0x0101
    jne check_16bpp
    cmp byte [0x9219], 8
    jne fail6
    ret
check_16bpp:
    cmp byte [0x9219], 16
    jne fail6
    ret

; Load a flat FS descriptor for access to the VBE linear framebuffer.
enable_flat_fs:
    cli
    in al, 0x92
    or al, 2
    out 0x92, al
    lgdt [gdt_ptr]
    mov eax, cr0
    or eax, 1
    mov cr0, eax
    mov ax, 0x10
    mov fs, ax
    mov eax, cr0
    and eax, 0xfffffffe
    mov cr0, eax
    jmp 0x0000:flat_ready
flat_ready:
    sti
    ret

align 8
gdt:
    dq 0
    dq 0x00cf9a000000ffff
    dq 0x00cf92000000ffff
gdt_end:
gdt_ptr:
    dw gdt_end - gdt - 1
    dd gdt
lfb_address:
    dd 0

fail1: mov al, '1'
    jmp failed
fail2: mov al, '2'
    jmp failed
fail3: mov al, '3'
    jmp failed
fail4: mov al, '4'
    jmp failed
fail5: mov al, '5'
    jmp failed
fail6: mov al, '6'
    jmp failed
fail7: mov al, '7'
    jmp failed
fail8: mov al, '8'
failed:
    out 0xe9, al
    mov dx, 0xf4
    mov eax, 0x11
    out dx, eax
    jmp $

times 1536 - ($ - $$) db 0
