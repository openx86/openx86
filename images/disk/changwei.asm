; boot.asm - 极简 MBR 引导程序

[bits 16]           ; 16 位实模式
[org 0x7c00]        ; BIOS 将 MBR 加载到 0x7C00 处

start:
    ; 初始化段寄存器
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax

    ; 设置栈指针
    mov sp, 0x7c00
    sti
    cld

    ; 设置字符串起始地址
    mov si, message

    ; 设置显示页和前景色
    mov bh, 0x00
    mov bl, 0x07

print_string:
    ; 读取一个字符到 AL，SI 自动加 1
    lodsb

    ; 判断是否到达字符串末尾
    cmp al, 0
    je halt

    ; 使用 BIOS 视频中断输出字符
    mov ah, 0x0e
    int 0x10

    ; 继续输出下一个字符
    jmp print_string

halt:
    ; 无限循环
    jmp $

; 定义字符串，以 0 作为结束标志
message:
    db 'www.changwei.me', 0

; 填充至 510 字节，并加上 MBR 签名
times 510 - ($ - $$) db 0
dw 0xaa55
