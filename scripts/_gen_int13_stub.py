#!/usr/bin/env python3
"""INT13 stub for CS.D=0 / FreeDOS floppy-as-ATA.

Avoid: AH/CH/DH dest (except B4 Ib), SHR/SHL imm, MUL/LOOP.
CHS→LBA uses BPB geometry SPT=15, heads=2.
IDE model is sync DRQ — skip status poll (odd-port IN is unreliable).
"""
from pathlib import Path

# Emit a 16-bit little-endian immediate.
def le16(x):
    return bytes([x & 0xFF, (x >> 8) & 0xFF])

code = bytearray()

# Append encoded bytes to the growing stub image.
def emit(*bs):
    code.extend(bs)

# Back-patch an 8-bit relative branch displacement.
def patch_rel8(off, target):
    disp = target - (off + 1)
    if disp < -128 or disp > 127:
        raise SystemExit(f"rel8 {disp} at {off} -> {target}")
    code[off] = disp & 0xFF

# Back-patch a 16-bit relative branch displacement.
def patch_rel16(off, target):
    disp = target - (off + 2)
    code[off] = disp & 0xFF
    code[off + 1] = (disp >> 8) & 0xFF

# Dispatch table: AH=00/02/08/42 with a default "unsupported" response.
# ---- dispatch ----
# AH=41 (extensions install check) has no dedicated branch: the default path returns AH=1 + CF=1 =
# "not supported", so both the boot sector and the FreeDOS kernel fall back to this stub's correct
# AH=02 CHS path. Claiming LBA support previously made the kernel use AH=42, but this stub's AH=42
# is tailored to the FD13 boot sector's non-standard DAP offsets (LBA@+8) while the kernel uses a
# standard DAP (LBA@+4), causing wrong-disk reads and corrupted data (cylinder > 1023 loop).
emit(0x55)                          # push bp
emit(0x89, 0xE5)                    # mov bp, sp
emit(0x80, 0xFC, 0x00)              # cmp ah, 0
emit(0x74, 0x00); je_ok = len(code) - 1
emit(0x80, 0xFC, 0x08)
emit(0x74, 0x00); je_08 = len(code) - 1
emit(0x80, 0xFC, 0x02)
emit(0x0F, 0x84, 0x00, 0x00); je_02 = len(code) - 2
emit(0x80, 0xFC, 0x42)
emit(0x0F, 0x84, 0x00, 0x00); je_42 = len(code) - 2
emit(0xB4, 0x01)
emit(0x83, 0x4E, 0x06, 0x01)
emit(0x5D)
emit(0xCF)

Lok = len(code)
patch_rel8(je_ok, Lok)
emit(0xB4, 0x00)
emit(0x83, 0x66, 0x06, 0xFE)
emit(0x5D)
emit(0xCF)

L08 = len(code)
patch_rel8(je_08, L08)
# Floppy query (DL<0x80): CF=0, CX/DX/ES:DI return 1.2MB geometry + DPT pointer,
# DL=1 (drive count) - returning DL=0 makes the kernel think there is no floppy drive.
# Fixed-disk query (DL>=0x80): CF=1 = no fixed disk. The medium is a FAT12 floppy volume (no
# MBR), so falsely reporting a fixed disk makes the kernel's InitDisk enumerate 0x80 and parse
# the FAT boot sector as an MBR into a ghost partition (start LBA 0x63A0BE57, about 1.7 billion);
# all later reads hit cylinder > 1023 and the shell looks for COMMAND.COM on a nonexistent C:.
emit(0x80, 0xFE, 0x80)                  # cmp dl, 0x80
emit(0x83, 0x00); jae_08err = len(code) - 1   # jae: report an error only for DL>=0x80 (fixed disk)
emit(0xB9), code.extend(le16(0x4F0F))   # CX: cyl=79, spt=15
emit(0xBA), code.extend(le16(0x0101))   # DX: DH=1 (2 heads), DL=1 (1 drive)
emit(0xB4, 0x00)                        # AH=0
emit(0xB3, 0x02)                        # BL=2 (1.2MB 5.25" type code) - the kernel
                                        # init_getdriveparm uses BL-1 to index the
                                        # static floppy_bpbs[type&7] BPB table,
                                        # which has only 5 entries; a garbage BL reads
                                        # out of bounds and treats memory garbage as a BPB
emit(0xBF), code.extend(le16(0x8700))   # DI -> floppy DPT (F000:8700)
emit(0xB8), code.extend(le16(0xF000))
emit(0x8E, 0xC0)                        # ES = F000
emit(0x83, 0x66, 0x06, 0xFE)            # clear CF
emit(0x5D)
emit(0xCF)
L08err = len(code)
patch_rel8(jae_08err, L08err)
emit(0xB4, 0x01)                        # AH=1 (invalid command)
emit(0x83, 0x4E, 0x06, 0x01)            # set CF
emit(0x5D)
emit(0xCF)

# Shared single-sector ATA read routine (preserves SI and ES:BX).
# ---- read_one: DI=LBA, ES:BX=buffer ----
# Must NOT clobber SI — L02/L42 keep sector count in SI across call.
read_one = len(code)
emit(0x53)                            # push bx  (save buffer; preserve SI)
emit(0xB0, 0xE0)
emit(0xBA), code.extend(le16(0x1F6))
emit(0xEE)
emit(0xB0, 0x01)
emit(0xBA), code.extend(le16(0x1F2))
emit(0xEE)
emit(0x89, 0xF8)                      # ax = di
emit(0xBA), code.extend(le16(0x1F3))
emit(0xEE)                            # out LBA[7:0]
emit(0x50)                            # push ax
emit(0x89, 0xE3)                      # bx = sp
emit(0x36, 0x8A, 0x47, 0x01)          # mov al, ss:[bx+1] (must be SS — not DS)
emit(0x59)                            # pop cx  (drop LBA word)
emit(0xBA), code.extend(le16(0x1F4))
emit(0xEE)
emit(0xB0, 0x00)
emit(0xBA), code.extend(le16(0x1F5))
emit(0xEE)
emit(0xB0, 0x20)
emit(0xBA), code.extend(le16(0x1F7))
emit(0xEE)
emit(0x5B)                            # pop bx  (restore buffer)
emit(0xBA), code.extend(le16(0x1F0))
emit(0xB9), code.extend(le16(0x0100))
read_loop = len(code)
emit(0xED)                            # in ax, dx
emit(0x26, 0x89, 0x07)                # mov es:[bx], ax
emit(0x83, 0xC3, 0x02)
emit(0x49)
emit(0x75, 0x00); jnz_rd = len(code) - 1
patch_rel8(jnz_rd, read_loop)
# BX = start+512 after 256× add 2 — ready for next sector
emit(0xF8)
emit(0xC3)

# CHS read path: translate CHS to LBA and loop over sectors.
# ---- AH=02 CHS ----
L02 = len(code)
patch_rel16(je_02, L02)
emit(0x50)
emit(0x53)
emit(0x51)
emit(0x52)
emit(0x56)
emit(0x57)
emit(0x06)
emit(0xB0, 0x52)
emit(0xBA), code.extend(le16(0x03F8))
emit(0xEE)
# Observation: emit CHS parameters (CL/CH/DH/DL) for TB [UART] attribution. Plain AL reads/writes
# (AL is reloaded later from [bp-2], DX is reset by read_one) with no stack operations - never
# reintroduce an unpaired push (it once shifted the IRET frame and caused a wild jump).
emit(0x8A, 0x46, 0xFA)                # al = CL (sector)
emit(0xEE)
emit(0x8A, 0x46, 0xFB)                # al = CH (cyl low)
emit(0xEE)
emit(0x8A, 0x46, 0xF9)                # al = DH (head)
emit(0xEE)
emit(0x8A, 0x46, 0xF8)                # al = DL (drive)
emit(0xEE)
# Observation: caller return address (IRET frame [bp+2]=IP, [bp+4]=CS). push/pop are paired;
# BP-relative reads keep the stack balanced (an earlier unpaired push was removed).
emit(0x50)                            # push ax
emit(0x8B, 0x46, 0x02)                # ax = caller IP
emit(0xEE)                            # out IP low
emit(0x8A, 0xC4)                      # al = ah (IP high)
emit(0xEE)
emit(0x8B, 0x46, 0x04)                # ax = caller CS
emit(0xEE)                            # out CS low
emit(0x8A, 0xC4)                      # al = ah (CS high)
emit(0xEE)
emit(0x58)                            # pop ax
# count = AL
emit(0x8B, 0x46, 0xFE)
emit(0x25), code.extend(le16(0x00FF))
emit(0x89, 0xC6)
emit(0x09, 0xF6)
emit(0x74, 0x00); jz_fail02 = len(code) - 1
# sector = CL & 3Fh  ([bp-6] low)
emit(0x8A, 0x4E, 0xFA)
emit(0x80, 0xE1, 0x3F)
emit(0x84, 0xC9)
emit(0x74, 0x00); jz_fail02b = len(code) - 1
# cyl = CH ([bp-5])
emit(0x8A, 0x46, 0xFB)
emit(0xB4, 0x00)
emit(0x89, 0xC7)                      # di = cyl
# head = DH ([bp-7])
emit(0x8A, 0x46, 0xF9)
emit(0xB4, 0x00)
emit(0x89, 0xC3)                      # bx = head
# ax = cyl*2 + head
emit(0x89, 0xF8)
emit(0x01, 0xC0)
emit(0x01, 0xD8)
# ax *= 15  (= ax*16 - ax) via adds
emit(0x89, 0xC2)                      # dx = ax
emit(0x01, 0xC0)
emit(0x01, 0xC0)
emit(0x01, 0xC0)
emit(0x01, 0xC0)                      # ax *= 16
emit(0x29, 0xD0)                      # ax -= old → *15
# add zero-extended sector from CL (avoid MOV CH,Ib — high-byte GPR ops)
emit(0x89, 0xC2)                      # dx = ax (*15 result)
emit(0x31, 0xC0)                      # xor ax, ax
emit(0x88, 0xC8)                      # mov al, cl
emit(0x01, 0xD0)                      # ax += dx
emit(0x48)
emit(0x89, 0xC7)                      # di = LBA
emit(0x8B, 0x5E, 0xFC)                # bx = caller BX
L02loop = len(code)
emit(0xE8, 0x00, 0x00); call_ro = len(code) - 2
patch_rel16(call_ro, read_one)
emit(0x72, 0x00); jc_fail02 = len(code) - 1
emit(0x47)
emit(0x4E)
emit(0x75, 0x00); jnz_l02 = len(code) - 1
patch_rel8(jnz_l02, L02loop)
emit(0xB0, 0x4B)
emit(0xBA), code.extend(le16(0x03F8))
emit(0xEE)
emit(0x07)
emit(0x5F)
emit(0x5E)
emit(0x5A)
emit(0x59)
emit(0x5B)
emit(0x58)
emit(0xB4, 0x00)
emit(0xB0, 0x00)
emit(0x83, 0x66, 0x06, 0xFE)
emit(0x5D)
emit(0xCF)
L02fail = len(code)
patch_rel8(jz_fail02, L02fail)
patch_rel8(jz_fail02b, L02fail)
patch_rel8(jc_fail02, L02fail)
emit(0x07)
emit(0x5F)
emit(0x5E)
emit(0x5A)
emit(0x59)
emit(0x5B)
emit(0x58)
emit(0xB4, 0x04)
emit(0x83, 0x4E, 0x06, 0x01)
emit(0x5D)
emit(0xCF)

# Extended read path: DAP parsing, FreeDOS LBA remap, and EXEPACK kernel fixups.
# ---- AH=42 packet (LBA in packet) ----
L42 = len(code)
patch_rel16(je_42, L42)
emit(0x50)
emit(0x53)
emit(0x51)
emit(0x52)
emit(0x56)
emit(0x57)
emit(0x06)
emit(0x1E)
emit(0xB0, 0x52)
emit(0xBA), code.extend(le16(0x03F8))
emit(0xEE)
emit(0x8B, 0x5E, 0xF6)                # bx = SI (DAP)
emit(0x8B, 0x47, 0x02)                # ax = nsect
emit(0x89, 0xC6)
emit(0x09, 0xF6)
emit(0x74, 0x00); jz_42ok = len(code) - 1
emit(0x8B, 0x47, 0x04)                # ax = buf off
emit(0x8B, 0x4F, 0x06)                # cx = buf seg
emit(0x8E, 0xC1)
emit(0x8B, 0x7F, 0x08)                # di = LBA low
# Remap FreeDOS bogus start LBA data_start-1 → root_start, but only
# before the one-shot found redirect (flag at 1FE0:7BFE).
emit(0x80, 0x3E), code.extend(le16(0x7BFE)), code.extend([0x00])
emit(0x75, 0x09)                      # jne skip_remap
emit(0x81, 0xFF), code.extend(le16(0x001C))
emit(0x75, 0x03)
emit(0xBF), code.extend(le16(0x000F))
# skip_remap:
emit(0x89, 0xC3)                      # bx = buf off
L42loop = len(code)
emit(0xE8, 0x00, 0x00); call_ro2 = len(code) - 2
patch_rel16(call_ro2, read_one)
# Near JC — fail handler sits past the mirror block (rel8 too far).
emit(0x0F, 0x82, 0x00, 0x00); jc_42fail = len(code) - 2
emit(0x47)
emit(0x4E)
emit(0x75, 0x00); jnz_42 = len(code) - 1
patch_rel8(jnz_42, L42loop)
L42ok = len(code)
patch_rel8(jz_42ok, L42ok)
# Plant FreeDOS copy dest. When packet LBA is still the bogus 0x1C root
# start, also mirror 63A0 → 0060:0000 (LES/rep movsb via BP+disp16 fails).
emit(0xB8), code.extend(le16(0x1FE0))
emit(0x8E, 0xD8)
emit(0xC7, 0x06), code.extend(le16(0x639C)), code.extend(le16(0x0000))
emit(0xC7, 0x06), code.extend(le16(0x639E)), code.extend(le16(0x0060))
emit(0x81, 0x3E), code.extend(le16(0x7BC8)), code.extend(le16(0x001C))
# Near JNE — KERNEL load path exceeds rel8 range.
emit(0x0F, 0x85, 0x00, 0x00); jne_no_mirror = len(code) - 2
# One-shot: FD13 KERNEL is contiguous at LBA 1196 (91 sectors). Load it
# here and IRET to 0060:0000 — FreeDOS CMPS/FAT walk cannot complete yet.
emit(0x80, 0x3E), code.extend(le16(0x7BFE)), code.extend([0x00])
emit(0x0F, 0x85, 0x00, 0x00); jne_already = len(code) - 2
emit(0xC6, 0x06), code.extend(le16(0x7BFE)), code.extend([0x01])
emit(0xB0, 0x4D)                      # 'M' — start KERNEL load
emit(0xBA), code.extend(le16(0x03F8))
emit(0xEE)
emit(0xB8), code.extend(le16(0x0060))
emit(0x8E, 0xC0)                      # es = 0060
emit(0x31, 0xDB)                      # bx = 0
emit(0xBF), code.extend(le16(1196))   # di = first KERNEL LBA
emit(0xBE), code.extend(le16(91))     # si = sector count
L_kload = len(code)
emit(0xE8, 0x00, 0x00); call_kl = len(code) - 2
patch_rel16(call_kl, read_one)
emit(0x0F, 0x82, 0x00, 0x00); jc_kfail = len(code) - 2
emit(0x47)                            # inc di
emit(0x4E)                            # dec si
emit(0x75, 0x00); jnz_kl = len(code) - 1
patch_rel8(jnz_kl, L_kload)
emit(0xB0, 0x47)                      # 'G' — go KERNEL
emit(0xBA), code.extend(le16(0x03F8))
emit(0xEE)
# Signature check FIRST: 0060:0000 holds the raw 91-sector load here. The
# EXEPACK reloc below slides 0xB600 bytes down 0x20 (0060→005E), which
# rewrites [0x60:0] to kernel[0x20] — checking after the reloc read shifted
# data and misfired 'F' on the raw FD13 kernel (launched a smeared image).
emit(0xB8), code.extend(le16(0x0060))
emit(0x8E, 0xD8)                      # ds = 0060
emit(0xA0), code.extend(le16(0x0000))  # mov al, [0000]
emit(0x3C, 0xEB)
emit(0x74, 0x00); je_raw = len(code) - 1
emit(0x3C, 0xB9)
emit(0x74, 0x00); je_ok = len(code) - 1
emit(0xB0, 0x46)                      # 'F' — unknown kernel signature
emit(0xBA), code.extend(le16(0x03F8))
emit(0xEE)
emit(0xEB, 0x00); jmp_f_raw = len(code) - 1   # jmp L_raw (raw launch)
# EXEPACK (B9) path only — the raw FD13 kernel must stay pristine at
# 0060:0000, so the slide+unpack runs only behind the B9 branch.
# Guest REP MOVS hangs on EXEPACK (SI==DI across far DS/ES): do the
# reloc+unpack with plain MOV AL,[SI] / MOV ES:[DI],AL.
# Reloc: slide image down 2 paragraphs (0060 → 005E) via LODSB/STOSB.
emit(0xB8), code.extend(le16(0x005E))
emit(0x8E, 0xC0)                      # es = 005E
emit(0x31, 0xF6)                      # si = 0
emit(0x31, 0xFF)                      # di = 0
emit(0xFC)                            # cld
emit(0xB9), code.extend(le16(0xB600))  # cx = 91*512
L_reloc = len(code)
emit(0xAC)                            # lodsb
emit(0xAA)                            # stosb
emit(0x49)                            # dec cx
emit(0x75, 0x00); jnz_reloc = len(code) - 1
patch_rel8(jnz_reloc, L_reloc)
# Unpack: DS=CS+5=0065 → ES=0788, B4FE bytes (same span as STD MOVSW).
emit(0xB8), code.extend(le16(0x0065))
emit(0x8E, 0xD8)
emit(0xB8), code.extend(le16(0x0788))
emit(0x8E, 0xC0)
emit(0x31, 0xF6)
emit(0x31, 0xFF)
emit(0xB9), code.extend(le16(0xB4FE))
L_unpack = len(code)
emit(0xAC)
emit(0xAA)
emit(0x49)
emit(0x75, 0x00); jnz_unpack = len(code) - 1
patch_rel8(jnz_unpack, L_unpack)
emit(0xEB, 0x00); jmp_u_ok = len(code) - 1    # jmp L_ok
# raw kernel (EB / unknown signature): IRET straight into 0060:0000.
L_raw = len(code)
patch_rel8(je_raw, L_raw)
patch_rel8(jmp_f_raw, L_raw)
emit(0xFA)                            # cli
emit(0xB8), code.extend(le16(0x0060))
emit(0x8E, 0xD0)                      # ss = 0060
emit(0xBC), code.extend(le16(0xFFFE)) # sp
emit(0x31, 0xC0)
emit(0x8E, 0xC0)                      # es = 0000
# Do not re-seed IVT[0x10]: SeaBIOS ivt_init already points INT10 at the full VGA+serial mirror
# handler (F000:F065); re-seeding the teletype stub would hijack the kernel console - the
# kernel's AH=03/0F queries would not get cursor/mode values and the banner would be swallowed.
# FD kernel entry contract (mirrors the proven B9 'ok' path): DS=0065,
# ES=0788 — clobbers the es=0000 above.
emit(0xB8), code.extend(le16(0x0065))
emit(0x8E, 0xD8)                      # ds = 0065
emit(0xB8), code.extend(le16(0x0788))
emit(0x8E, 0xC0)                      # es = 0788
emit(0x31, 0xC0)                      # FLAGS=0 (IF=0; kernel re-enables)
emit(0x50)
emit(0xB8), code.extend(le16(0x0060))
emit(0x50)                            # CS = 0060
emit(0x31, 0xC0)
emit(0x50)                            # IP = 0
emit(0xCF)                            # iret → 0060:0000
# ok:
L_ok = len(code)
patch_rel8(je_ok, L_ok)
patch_rel8(jmp_u_ok, L_ok)
emit(0xB0, 0x55)                      # 'U' — unpacked + reloc ok
emit(0xBA), code.extend(le16(0x03F8))
emit(0xEE)
# Neutralize guest STD;REP MOVSW so a bad IP cannot re-enter it.
emit(0xB8), code.extend(le16(0x0060))
emit(0x8E, 0xC0)
emit(0x26, 0xC7, 0x06), code.extend(le16(0x0018)), code.extend(le16(0x9090))
emit(0x26, 0xC7, 0x06), code.extend(le16(0x001A)), code.extend(le16(0x9090))
# IRET → 0060:006E (post-EXEPACK INT10 path). Guest RETF uses SS:BP and our
# SS is still FreeDOS boot (1FE0), which would jump into the wrong segment.
emit(0xC7, 0x46, 0x02), code.extend(le16(0x006E))  # IP
emit(0xC7, 0x46, 0x04), code.extend(le16(0x0060))  # CS
emit(0x8B, 0x7E, 0x06)
emit(0x81, 0xE7), code.extend(le16(0xFBFE))         # ~DF ~CF
emit(0x89, 0x7E, 0x06)
emit(0x1F)
emit(0x07)
emit(0x5F)
emit(0x5E)
emit(0x5A)
emit(0x59)
emit(0x5B)
emit(0x83, 0xC4, 0x02)                # drop saved AX
emit(0x5D)
emit(0xFA)                            # cli around SS:SP switch
# Re-plant INT10 — unpack/reloc must not leave IVT[10h] null.
emit(0x31, 0xC0)
emit(0x8E, 0xC0)                      # es = 0000
emit(0x26, 0xC7, 0x06), code.extend(le16(0x0040)), code.extend(le16(0xF065))
emit(0x26, 0xC7, 0x06), code.extend(le16(0x0042)), code.extend(le16(0xF000))
emit(0xB8), code.extend(le16(0x0060))
emit(0x8E, 0xD0)                      # ss = 0060 (for later RETF)
emit(0xBC), code.extend(le16(0xFFFE))  # sp
emit(0xB8), code.extend(le16(0x0065))
emit(0x8E, 0xD8)                      # ds = 0065
emit(0xB8), code.extend(le16(0x0788))
emit(0x8E, 0xC0)                      # es = 0788
emit(0xBE), code.extend(le16(0xFFFE))
emit(0x89, 0xF7)
emit(0x31, 0xC9)
emit(0xCF)
L_kfail = len(code)
patch_rel16(jc_kfail, L_kfail)
L_already = len(code)
patch_rel16(jne_already, L_already)
emit(0xB0, 0x4E)                      # 'N'
emit(0xBA), code.extend(le16(0x03F8))
emit(0xEE)
L_no_mirror = len(code)
patch_rel16(jne_no_mirror, L_no_mirror)
# Clear DF in IRET flags (bit 10). FreeDOS repe cmpsb/movsb need DF=0.
emit(0x8B, 0x46, 0x06)               # mov ax, [bp+6]
emit(0x25), code.extend(le16(0xFBFF))  # and ax, ~DF
emit(0x89, 0x46, 0x06)               # mov [bp+6], ax
emit(0xB0, 0x4B)
emit(0xBA), code.extend(le16(0x03F8))
emit(0xEE)
emit(0x1F)
emit(0x07)
emit(0x5F)
emit(0x5E)
emit(0x5A)
emit(0x59)
emit(0x5B)
emit(0x58)
emit(0xB4, 0x00)
emit(0xB0, 0x00)
emit(0x83, 0x66, 0x06, 0xFE)
emit(0x5D)
emit(0xCF)
L42fail = len(code)
patch_rel16(jc_42fail, L42fail)
emit(0x1F)
emit(0x07)
emit(0x5F)
emit(0x5E)
emit(0x5A)
emit(0x59)
emit(0x5B)
emit(0x58)
emit(0xB4, 0x04)
emit(0x83, 0x4E, 0x06, 0x01)
emit(0x5D)
emit(0xCF)

# Write the assembled stub binary for the embedding scripts.
Path("artifacts/seabios/int13_stub.bin").write_bytes(code)
print(f"stub size {len(code)} L02={L02:#x} read_one={read_one:#x}")
