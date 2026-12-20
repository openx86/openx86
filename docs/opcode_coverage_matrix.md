# Opcode coverage matrix (80486DX target)

Status legend: `OK` = mapped + executed subset; `MAP` = MISC/uop mapped, semantics partial; `UD` = raises #UD; `DEC` = decoded only; `-` = missing.

| Class | Status | Notes |
|-------|--------|-------|
| ALU / logic / shift | OK | EXU units present; reg↔mem RMW + base+index EA + 字节/16 位大小感知标志（2026-10-31） |
| MUL / DIV | OK | |
| MOV / MOVSX / MOVZX / XCHG / LEA | OK | |
| Near JMP / CALL / RET / Jcc / LOOP | OK | |
| Far JMP / CALL / RET | MAP | Segment load path |
| PUSH / POP GPR | OK | |
| PUSH / POP sreg | MAP | MISC_SUB_PUSH/POP_SEG |
| PUSHA / POPA / PUSHF / POPF | MAP | PUSHF/POPF 真 EFLAGS 已实现；PUSHA/POPA 8 拍 FSM 写回通道待修（批次1b） |
| ENTER | MAP | 解码+MISC_SUB_ENTER FSM 已接（level 循环）；完成拍写回待修（批次1b） |
| LEAVE | OK | 16/32 位 ESP 调整已修（EBP+2/4） |
| String (MOVS/…) | MAP | Single-step + REP restart interface |
| BT / BTS / BTR / BTC / BSF / BSR / BSWAP | OK | |
| CBW / CWDE / CDQ / CWD | OK | MISC + EXU |
| BCD (AAA/AAS/DAA/DAS/AAD/AAM) | MAP | MISC + EXU |
| XLAT | OK | AL 通道窄化 + DS:BX+AL（2026-10-31） |
| BOUND / ARPL | MAP | Subcodes present |
| Flag control | OK | CLC/STC/CMC/CLD/STD/CLI/STI/LAHF/SAHF |
| IN / OUT | MAP | |
| INT / IRET | MAP | IDU path |
| LGDT / LIDT / SGDT / SIDT | MAP | |
| LMSW / MOV CR | MAP | |
| CLTS / SMSW | MAP | |
| LLDT / LTR / LAR / LSL / VERR / VERW | MAP | Subcodes; EXU TBD |
| LDS/LES/LFS/LGS/LSS | MAP | |
| CPUID | OK | 486DX identity + 4-reg WB |
| INVD / WBINVD / INVLPG | MAP | INVLPG→TLB parent TBD |
| x87 | MAP | Subset + CR0 #NM gate |
| MMX / SSE / MSR / RDTSC | UD | stage_2_dec decodes MMX/SSE1/P6 hits only; execution still UD |
| V86 sensitive trap | MAP | INT/IRET/IN/OUT wired |
| TSS privilege stack | MAP | Helper + IDU inputs |
| Task switch | - | Ongoing |

Additional 2026-10-31 decoder fixes: A0-A3 moffs 宽度跟随操作数宽度（16 位模式 2 字节）；
ModRM EA base 与 reg 字段分离（ADD/AND/TEST 等不再把 ModRM.reg 当 AGU 基址）；
无 ModRM 指令的 mod/rm/base 残值全部用 modrm_present 门控；
16 位栈指针（PUSH/POP/CALL/RET/ENTER/LEAVE/PUSHA/POPA）在 64KB 内回绕。

Update this table as milestones land.
