#!/usr/bin/env python3
"""Embed the INT13/INT10 bring-up stubs into bios.bin.

Placement (SeaBIOS 128KiB image zero-hole, static-layout verified):
  INT13 ATA stub : PA 0xF8200 (file 0x18200) - target of IVT[0x13]
  INT10 teletype : PA 0xF8500 (file 0x18500) - target of IVT[0x10]
The live-tree post.c startBoot plants v13=0xF0008200 / v10=0xF0008500.
The INT13 blob is 673 bytes (ends PA 0xF84A1); the INT10 stub MUST sit
past it — the old 0xF8480 placement overlapped the AH=42 'K'-path tail
(balanced register pops + ah/al clear + CF clear + pop bp + iret) and
left only `pop ds` before the INT10 entry, so every non-one-shot AH=42
completion IRET'd into es/di/si garbage (000e:0060 wandering + #UD loop).
Never place stubs near file 0x19000: the TB historically shadow-planted
the INT10 stub there, which collided with the INT13 stub (phantom IRET
byte at the stub dispatch).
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


def embed(bios_path, pa, blob):
    bios = bytearray(Path(bios_path).read_bytes())
    off = pa - 0xE0000
    if off < 0 or off + len(blob) > len(bios):
        raise SystemExit("stub PA out of range: %#x" % pa)
    bios[off: off + len(blob)] = blob
    Path(bios_path).write_bytes(bios)
    print("embedded PA %#x file %#x size %d first4 %s" %
          (pa, off, len(blob), blob[:4].hex()))


import sys

if len(sys.argv) > 1:
    # 目标镜像模式：仅嵌入两个桩（供 pc profile 使用——其 startBoot 的
    # 实模式 thunk 自己种植 IVT，无需 unpacker/IVT 二进制迁移补丁）。
    target = sys.argv[1]
    embed(target, 0xF8200,
          Path("artifacts/seabios/int13_stub.bin").read_bytes())
    embed(target, 0xF8500, INT10_STUB)
    sys.exit(0)


embed("artifacts/seabios/bios.bin", 0xF8200,
      Path("artifacts/seabios/int13_stub.bin").read_bytes())
embed("artifacts/seabios/bios.bin", 0xF8500, INT10_STUB)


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
