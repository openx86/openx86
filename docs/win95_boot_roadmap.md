# OpenX86 — 80486DX ISA + Windows 95 Desktop Roadmap

Acceptance environment: **Verilator + full SoC** (`soc_top`).
Architectural target: **Intel 80486DX** (CPUID family=4, on-chip FPU).
Win95 disk/BIOS images are **not** committed; load via `+SEABIOS_BIN=` / `+DISK_IMG=`.

> **目标状态（2026-12-20）**：Win95 启动与桌面验证（M8 / `_todo/win95_boot_tb.sv`）暂时暂停，CI 暂不运行。

## Policy

1. Unimplemented opcodes raise **#UD** (never silent NOP).
2. Post-486 features (MMX/SSE/MSR/…) stay out of CPUID; decode may #UD.
3. Each milestone has regression TB; CI covers through SeaBIOS smoke where legal artifacts exist.

## Milestone checklist

### M0 — ISA contract

- [x] `docs/win95_boot_roadmap.md`
- [x] CPUID identity = 486DX (family 4) + EAX/EBX/ECX/EDX writeback
- [x] Unmapped `dec_to_uop` → `MISC_SUB_UD`
- [x] Fix CWDE/CDQ/CWD decode bugs
- [x] Instruction footprint TB scaffold (`tb/cpu/isa/instruction_footprint_tb.sv`)

### M1 — User integer ISA

- [x] ALU reg↔mem 全形式（ADD/ADC/SUB/SBB/AND/OR/XOR/CMP/TEST/INC/DEC/NEG/NOT，
      双向 + base+index EA + 字节/16 位大小感知 CF/OF/ZF/SF/PF/AF）——此前大量
      mem 形式为静默 NOP、字节运算污染父寄存器高位（2026-10-31，`isa_alu_stack_tb`）
- [x] 解码器修复：A0-A3 moffs 宽度、EA base/reg 字段分离、无 ModRM 残值门控（2026-10-31）
- [x] 16 位栈指针 64KB 回绕（PUSH/POP/CALL/RET/LEAVE/PUSHA/POPA/ENTER）
- [x] PUSHF/POPF 真 EFLAGS（status+IF/DF/IOPL；特权掩码在批次3补全）
- [x] XLAT（AL 通道窄化）
- [ ] PUSHA/POPA 8 拍 FSM 每步写回通道选择（批次1b，`isa_alu_stack_tb` 注释有复现）
- [ ] ENTER/LEAVE 完成拍 EAX 通道污染（批次1b）
- [x] ENTER subcode reserved (`MISC_SUB_ENTER`; full decode port chain TBD)
- [x] LEAVE micro-op + EXU skeleton (ESP:=EBP + POP EBP)
- [x] PUSH/POP segment register mapping
- [x] CBW / CWDE / CDQ / XLAT / BCD subcodes + EXU
- [x] REP/REPE/REPNE string unit restart interface (prefix→uop wiring ongoing)
- [x] BOUND / ARPL subcodes
- [x] FLAG_CTRL immediates for CLC/STC/CMC/CLD/STD/CLI/STI

### M2 — Protected mode / paging

- [x] Simple TLB (`rtl/cpu/mmu/paging/tlb_simple.sv`) + INVLPG invalidate path
- [x] Wire TLB into `paging_unit` (fill on walk, hit bypass, invall/invlpg ports)
- [x] System instruction MISC subcodes (LAR/LSL/VERR/VERW/LLDT/LTR/CLTS/SMSW/LEAVE/…)
- [x] EXU stubs: CLTS (clear CR0.TS), SMSW (read CR0[15:0]), LEAVE (ESP=EBP + POP skeleton)
- [ ] Full descriptor privilege checks (ongoing)
- [ ] Complete far JMP/CALL/RET privilege rules (ongoing)

### M3 — Interrupt / TSS

- [x] TSS privilege stack helper (`rtl/cpu/mmu/tss/tss_privilege_stack.sv`)
- [x] IDU optional stack-switch inputs (`i_need_stack_switch`, `i_new_ss`, `i_new_esp`, …)
- [x] Wire TSS helper + old SS cache into EIU parent (CPL≠0 → ESP0/SS0 fetch)
- [ ] Full task gate / task switch (ongoing)
- [ ] Nested task NT / busy TSS (ongoing)
- [ ] LTR loads real TR base/descriptor (soft `tr_base` placeholder)

### M4 — Virtual 8086

- [x] `rtl/cpu/core/pipeline/stage_5_exu/v86_sensitive_check.sv` (CLI/STI/PUSHF/POPF/INT/IRET/IN/OUT vs IOPL)
- [x] Instantiate checker in `cpu_pipeline` (CLI/STI/PUSHF/POPF/INT/IRET/IN/OUT from uop)
- [ ] Full V86 monitor exception restart (ongoing)
- [ ] I/O permission bitmap walk (ongoing)

### M5 — x87 (486DX)

- [x] `x87_cr0_gate` (#NM when CR0.EM|TS)
- [x] FLDCW / FSTCW / FSTSW / FINIT subops in `exu_x87_core`
- [x] Wire `x87_cr0_gate` into EXU/#NM delivery (vector 7)
- [ ] FLDENV/FSTENV/full compare/transcendentals (ongoing)
- [ ] Wait/#MF precise delivery (ongoing)

### M6 — Chipset / disk / display

- [x] IDE/SoC TB disk image `$fread` preload path (`g_bram_only.image`)
- [x] BIOS ROM 128KiB linear map (`E0000–FFFFF` / high alias) + PC reset `CS=F000 EIP=FFF0`
- [x] IDE BRAM ≥1.44MiB (2880 sectors); VGA text window CPU read path
- [x] 8237 DMA CH2 master transfer engine documented
- [x] Behavioral SDRAM byte/halfword merge (BE + RMW) + string step by width
- [x] Cache fill ready gated by completed beat PA (`o_req_ready_addr`); burst ADS/BRDY arm
- [ ] Full SeaBIOS port probe compatibility (ongoing)

### Known-good SeaBIOS rebuild

```bash
git -C artifacts/seabios/src checkout -f -- src/
python3 scripts/_patch_seabios_good.py artifacts/seabios/src
# or: ./scripts/fetch_build_seabios.sh
make -C artifacts/seabios/src PYTHON=python3 olddefconfig && make -j"$(nproc)"
cp artifacts/seabios/src/out/bios.bin artifacts/seabios/bios.bin
```

WSL CI gate: `./scripts/verilator_lint.sh` then `./scripts/test_cpu.sh`.

### M8 — Windows 95 desktop (暂停 / PAUSED)

- [x] `_todo/win95_boot_tb.sv` CP0–CP6 checkpoint framework (retained, paused in CI)
- [ ] CP2–CP6 pass against real Win95 image (local / private runner) (paused)

## Boot checkpoints (Win95 TB, paused)

| CP | Meaning |
|----|---------|
| CP0 | Reset / BIOS entry |
| CP1 | SeaBIOS POST complete (UART/log) |
| CP2 | MBR → IO.SYS / bootloader |
| CP3 | Protected mode / paging enabled |
| CP4 | V86 / driver init stable |
| CP5 | Graphics mode switch |
| CP6 | Desktop framebuffer signature |

## Hierarchical TB paths

| Resource | Path |
|----------|------|
| BIOS EEPROM | `dut.u_bios_24lc32.mem` |
| IDE disk BRAM | `dut.u_bus_controller.u_ide.u_disk.g_bram_only.image` |
| COM1 TX byte | `dut.u_bus_controller.u_chip_com1.thr_shadow` |
| COM1 TX strobe | `dut.u_bus_controller.u_chip_com1.thr_write_pulse` |

## Local run examples

```bash
# Paused: Win95 boot smoke (code retained; re-enable when Win95 target resumes)
# scripts/sim_tb_verilator.sh --tb _todo/win95_boot_tb.sv

# Fetch/build guest artifacts (not committed; gitignored under artifacts/)
scripts/fetch_build_seabios.sh          # → artifacts/seabios/bios.bin + dos_bios.bin

# SeaBIOS POST (forced)
scripts/sim_tb_verilator.sh --tb emulator/tb/seabios_post_tb.sv -- \
  +SEABIOS_BIN=artifacts/seabios/bios.bin +REQUIRE_POST=1 +MAX_CYCLES=200000

# Full testbench regression
./scripts/test_cpu.sh
```
