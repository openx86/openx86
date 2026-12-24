; Minimal BIOS payload for the DE2-115 board integration test.
; The testbench places this program at F000:0000 and installs its reset vector.
bits 16
org 0

    mov ax, 0
    mov ds, ax
    mov dword [0x0500], 0x12345678
    mov eax, [0x0500]
    mov [0x0504], eax
wait_key:
    in al, 0x64
    test al, 1
    jz wait_key
    in al, 0x60
    mov [0x0508], al
    mov dx, 0x1f2
    mov al, 1
    out dx, al
    inc dx
    out dx, al
    inc dx
    xor al, al
    out dx, al
    inc dx
    out dx, al
    inc dx
    mov al, 0xe0
    out dx, al
    inc dx
    mov al, 0x20
    out dx, al
wait_sector:
    in al, dx
    test al, 0x08
    jz wait_sector
    mov dx, 0x1f0
    in ax, dx
    mov [0x050c], ax
    mov dx, 0x1f2
    mov al, 1
    out dx, al
    inc dx
    xor al, al
    out dx, al
    inc dx
    out dx, al
    inc dx
    out dx, al
    inc dx
    mov al, 0xe0
    out dx, al
    inc dx
    mov al, 0x30
    out dx, al
wait_write_drq:
    in al, dx
    test al, 0x08
    jz wait_write_drq
    mov dx, 0x1f0
    mov cx, 256
    mov ax, 0xa55a
write_sector:
    out dx, ax
    loop write_sector
    mov dx, 0x1f7
wait_write_done:
    in al, dx
    test al, 0x80
    jnz wait_write_done
    mov dx, 0x1f2
    mov al, 1
    out dx, al
    inc dx
    xor al, al
    out dx, al
    inc dx
    out dx, al
    inc dx
    out dx, al
    inc dx
    mov al, 0xe0
    out dx, al
    inc dx
    mov al, 0x20
    out dx, al
wait_readback:
    in al, dx
    test al, 0x08
    jz wait_readback
    mov dx, 0x1f0
    in ax, dx
    mov [0x0510], ax

    ; Read the first Flash-backed floppy sector through the FDC and DMA channel 2.
    mov al, 0x06
    out 0x0a, al
    xor al, al
    out 0x0c, al
    out 0x04, al
    mov al, 0x06
    out 0x04, al
    xor al, al
    out 0x81, al
    mov al, 0xff
    out 0x05, al
    mov al, 0x01
    out 0x05, al
    mov al, 0x46
    out 0x0b, al
    mov al, 0x02
    out 0x0a, al
    mov dx, 0x3f2
    mov al, 0x1c
    out dx, al
    mov dx, 0x3f5
    mov al, 0xe6
    out dx, al
    xor al, al
    out dx, al
    out dx, al
    out dx, al
    mov al, 0x01
    out dx, al
    mov al, 0x02
    out dx, al
    mov al, 0x01
    out dx, al
    mov al, 0x1b
    out dx, al
    mov al, 0xff
    out dx, al
wait_floppy_result:
    mov dx, 0x3f4
    in al, dx
    and al, 0xc0
    cmp al, 0xc0
    jne wait_floppy_result
    mov dx, 0x3f5
    in al, dx
    mov [0x0518], al
    mov ax, [0x0600]
    mov [0x0514], ax
    hlt
