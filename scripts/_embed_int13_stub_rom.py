#!/usr/bin/env python3
"""Embed the INT13/INT10 bring-up stubs into bios.bin.

Placement (PC profile, SeaBIOS 128KiB image, hole verified against the
current build layout):
  INT13 ATA stub : PA 0xF8400 (file 0x18400) - target of IVT[0x13]
  INT10 teletype : PA 0xF8700 (file 0x18700) - target of IVT[0x10]
The live-tree post.c startBoot plants v13=0xF0008400 / v10=0xF0008700.

历史教训：旧 PC 布局把 INT13 桩放在 PA 0xF8200，但编译布局随后增长，
startBoot 的 bootstrap 数组（PA 0xF82A0）落进了 0xF8200-0xF84A1 的桩
覆盖区——嵌入把数组字节毁掉，0:0x700 thunk 复制的是桩机器码碎片，
实模式执行后跑飞，引导扇区从未被正确进入。现行构建的零空洞实测为
PA 0xF8320-0xF87FF（1248 字节），两个桩都在其中且互不重叠。embed()
强制校验目标区全零，布局再变时会在构建期响亮报错而非静默破坏。
"""
from pathlib import Path

INT10_STUB = bytes([
    0x50, 0x52,             # push ax; push dx
    0x80, 0xFC, 0x0E,       # cmp ah, 0x0E (teletype)
    0x75, 0x04,             # jne +4 (skip OUT)
    0xBA, 0xF8, 0x03,       # mov dx, 0x03F8
    0xEE,                   # out dx, al
    0x5A, 0x58,             # pop dx; pop ax
    0xCF,                   # iret
])

# PC profile placements（0xF8320-0xF87FF 零空洞内，互不重叠）
PC_INT13_PA = 0xF8400
PC_INT10_PA = 0xF8700
# 标准 1.2MB/15 扇区道软盘参数表（IBM PC AT DPT）：内核 InitDisk 从
# IVT[0x1E] 读 DPT 建立软盘几何（扇区数在 [4]=0x0F），AH=08 软盘查询的
# ES:DI 也指向这里。SeaBIOS 补丁版 ivt_init 不设置 0x1E，内核会拿默认
# iret 桩的机器码当 DPT——几何参数全是垃圾。thunk 种植 IVT[0x1E]=F000:8700。
PC_DPT_PA = 0xF8700
FLOPPY_DPT = bytes([
    0xDF, 0x02, 0x25, 0x02, 0x0F, 0x1B, 0xFF, 0x54, 0xF6, 0x0F, 0x08,
])
# freedos profile placements（该布局由旧构建验证，保持兼容）
FD_INT13_PA = 0xF8200
FD_INT10_PA = 0xF8500


def embed(bios_path, pa, blob):
    bios = bytearray(Path(bios_path).read_bytes())
    off = pa - 0xE0000
    if off < 0 or off + len(blob) > len(bios):
        raise SystemExit("stub PA out of range: %#x" % pa)
    if bytes(bios[off: off + len(blob)]) == blob:
        print("already embedded PA %#x size %d" % (pa, len(blob)))
        return
    hole = bytes(bios[off: off + len(blob)])
    if any(hole):
        first = next(i for i, b in enumerate(hole) if b)
        raise SystemExit(
            "stub PA %#x not a zero hole (first nonzero %#02x at +%#x); "
            "compiled layout shifted - re-verify placement" %
            (pa, hole[first], first))
    bios[off: off + len(blob)] = blob
    Path(bios_path).write_bytes(bios)
    print("embedded PA %#x file %#x size %d first4 %s" %
          (pa, off, len(blob), blob[:4].hex()))


import sys

if len(sys.argv) > 1:
    # 目标镜像模式：嵌入 INT13 桩 + 软盘 DPT（供 pc profile 使用——其
    # startBoot 的实模式 thunk 种植 IVT[0x13]=F000:8400 与
    # IVT[0x1E]=F000:8700（DPT）；桩的 AH=08 软盘查询把 ES:DI 指到
    # F000:8700，固定盘查询返回 CF=1（无固定盘）。INT10 由 SeaBIOS
    # ivt_init 的完整处理器（F000:F065）接管，不嵌入 teletype 桩——
    # 重种会劫持内核控制台（AH=03/0F 查询无返回、banner 被吞）。
    target = sys.argv[1]
    int13_blob = Path("artifacts/seabios/int13_stub.bin").read_bytes()
    embed(target, PC_INT13_PA, int13_blob)
    embed(target, PC_DPT_PA, FLOPPY_DPT)
    sys.exit(0)


embed("artifacts/seabios/bios.bin", FD_INT13_PA,
      Path("artifacts/seabios/int13_stub.bin").read_bytes())
embed("artifacts/seabios/bios.bin", FD_INT10_PA, INT10_STUB)


def patch_startboot_ivt(bios_path):
    """Binary-patch startBoot's IVT immediates (works on stale builds where a
    source rebuild is unavailable). v13: 0xF0009000->0xF0008200,
    v10: 0xF000F065->0xF0008500 (migrates the old 0xF0008480 placement)."""
    d = bytearray(Path(bios_path).read_bytes())
    pairs = [
        (bytes([0xB8, 0x00, 0x90, 0x00, 0xF0]),
         bytes([0xB8, 0x00, 0x82, 0x00, 0xF0])),
        # Migration FIRST: images patched by the pre-2026-11-21 layout
        # (v10=8480, which overlapped the INT13 'K'-path tail) move to
        # 0xF0008500. Must precede the fresh patch or its not-found check
        # aborts before the migration runs.
        (bytes([0xB8, 0x80, 0x84, 0x00, 0xF0]),
         bytes([0xB8, 0x00, 0x85, 0x00, 0xF0])),
        (bytes([0xB8, 0x65, 0xF0, 0x00, 0xF0]),
         bytes([0xB8, 0x00, 0x85, 0x00, 0xF0])),
    ]
    for old, new in pairs:
        idx = d.find(old)
        if idx < 0:
            if d.find(new) >= 0:
                continue  # already patched
            raise SystemExit("startBoot IVT immediate not found: %s" % old.hex())
        d[idx: idx + len(old)] = new
    Path(bios_path).write_bytes(d)


def skip_broken_unpacker(bios_path):
    """Binary-patch startBoot's bit-unpacker loop (PA 0xF7C16-0xF7C4A) to a
    direct jump to the IVT-write/handoff sequence at PA 0xF7C4C.

    旧位展开器（movzbl 0xF8040(%edx) 位流读入 + shl/or 组装）在本 CPU 上
    eax 以 3+4k 步进（cmp $0x160 永不相等），jne 0xF7C18 永远回跳——
    startBoot 卡死在解压循环，IVT 写/清 PE/ljmpw 0x1FE0:0x7C5E 交接永不执行。
    其 0x9000 产物在现行布局（IVT[13]=0xF0008200 静态 ROM 桩、
    IVT[10]=0xF0008500）下是死代码——0x9000/0x9200 仅被迁移前的旧 IVT 引用。
    跳过整个解压循环即可恢复交接，IVT 写与 ljmpw 保持不动。"""
    d = bytearray(Path(bios_path).read_bytes())
    off = 0xF7C16 - 0xE0000
    end = 0xF7C4C - 0xE0000
    if d[off: off + 5] == bytes([0xE9, 0x31, 0x00, 0x00, 0x00]):
        print("unpacker skip-jump already present")
        return
    # E9 rel32: next-ip 0xF7C1B -> target 0xF7C4C = +0x31
    d[off: off + 5] = bytes([0xE9, 0x31, 0x00, 0x00, 0x00])
    for i in range(off + 5, end):
        d[i] = 0x90
    Path(bios_path).write_bytes(d)
    print("patched unpacker skip-jump at PA 0xF7C16 -> 0xF7C4C")


skip_broken_unpacker("artifacts/seabios/bios.bin")
patch_startboot_ivt("artifacts/seabios/bios.bin")
Path("artifacts/seabios/dos_bios.bin").write_bytes(
    Path("artifacts/seabios/bios.bin").read_bytes())
