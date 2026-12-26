# OpenX86 — 80486DX ISA + FreeDOS Boot / Windows 95 Desktop Roadmap

Acceptance environment: **Verilator + full SoC** (`openx86_soc_top`).
Architectural target: **Intel 80486DX** (CPUID family=4, on-chip FPU).
Active system-level boot target: **FreeDOS** (`emulator_native/tb/freedos_boot_tb.sv`).
Win95 disk/BIOS images are **not** committed; load via `+SEABIOS_BIN=` / `+DISK_IMG=`.

> **目标状态（2026-12-20）**：FreeDOS 启动为当前活动测试目标；Win95 启动与桌面验证（M8 / `_todo/win95_boot_tb.sv`）暂时暂停，相关代码、测试与文档保留，CI 暂不运行。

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

- [x] `rtl/cpu/pipeline/common/v86_sensitive_check.sv` (CLI/STI/PUSHF/POPF/INT/IRET/IN/OUT vs IOPL)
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

### M7 — SeaBIOS POST + FreeDOS DIR

- [x] `emulator_native/tb/seabios_post_tb.sv` + `REQUIRE_POST=1` (UART “SeaBIOS”)
- [x] `emulator_native/tb/freedos_boot_tb.sv` CP1–CP4 + `REQUIRE_DOS=1` (real `bios.bin` + FreeDOS; no TB VGA/IVT plant)
- [x] Scripts: `fetch_build_seabios.sh` → `_patch_seabios_good.py` (incl. skip THRE poll), `fetch_freedos_img.sh`
- [x] IDE data port 16-bit PIO; `CONFIG_ATA_PIO32=n`
- [x] Real-mode IVT INT (`IDTR` reset limit `3FFh`) + CS reload on delivery
- [x] BIU: IO IN/OUT keep payload in low bytes (no mem-style lane steer by port[1:0]) — fixes IDE `1F7` IDENTIFY
- [x] `REQUIRE_DOS=1` CP2: UART `Booting` + guest ATA READ LBA0 → `0000:7C00` (crumb `J`); no TB plant
- [ ] CP3/CP4: FreeDOS FD13 boot uses INT13 AH=41/42 then CHS; direct ATA INT13 stub added (`handle_13`) but KERNEL still not verified at `0060:0000` (mem@600 often 0). Need working `insw_fl` + packet parse + INT10 text. IRQ0/`handle_08` reboots — TB soft-ticks BDA `0x46C`. VGA halfword BE→two-byte write in `bus_controller`.
- [ ] `call16_int(0x19)` path still fragile; `startBoot` uses direct LBA0 + real-mode far jump

### FreeDOS ladder status (2026-11-01 update)

- [x] `freedos_boot_tb` 在 Verilator 5.046 下可编译（`$fopen` 不再作 if 条件——codegen bug 绕过）
- [x] IFU 16 位 EIP 64KB 回绕（实模式/16 位段跑飞根因之一）
- [x] SLU 远 RET/CALL 实模式隐藏描述符（`slu_real_mode_desc`）
- [x] 分段 base 切换为隐藏描述符（PE 实模式），V86 仍 sel<<4（VM 已透传）
- [ ] **当前阻塞：IFU 预取 append 丢 1 字节**（慢 store 后取指 chunk byte0 丢失；
      `isa_alu_stack_tb` 注释有最小复现描述）——boot sector 因此无法正常执行
- 调试工具：`freedos_boot_tb +ITRACE +ITRACE_LO=<dec> +ITRACE_HI=<dec>`（%d 不解析 0x）
- 2026-11-01 根因链（IRET 弹回 0:0）：PM→RM 切换的远跳 reload 窗口内 IRQ0（IF=1）被
  `eiu_exception_interrupt_unit` 合法 accept，但 EIU 锁存的 saved EIP/CS 为过渡态 0/0 →
  中断帧 0:0 → 处理器 IRET 返回 0:0 → F000:0x1001（ROM 零洞）跑飞 → 「搬迁拷贝未落
  0xF750」是下游症状。修法：外部中断 accept 加 reload-in-flight 门控（批次1b）。
  门控已实施（i_reload_in_flight ← wbu_ip_enable）但未解决——0/0 帧 accept 时刻假设
  不完整。下一步：EIU_IDLE accept 拍 trace 锁存值 + eiu_mem 压栈写探针（IDU 压栈走
  eiu_mem 通路，pipe_mem 探针看不到）。
- 2026-11-01 二轮更正（EIUP 探针）：**INT10 中断帧压栈完全正确**（FLAGS/CS/EIP 三拍
  落点无误），「0:0 帧」是 IRETP 探针的 SDRAM 写透延迟陈旧读（假象）；IRET 本体没问题。
  **真根因**：SeaBIOS 原版 `entry_10`（ORG 0xf065）= `iretw` 空桩——无 VGA ROM 时 INT10
  全部被吞。修复：INT10 电传打字桩（AH=0Eh→COM1）——bios.bin binary-patch
  （mov eax,0xFF065→0x9200）+ freedos_boot_tb `tb_plant_int10_stub()` 无条件种桩 + 软 tick
  重种 IVT[0x40]。**实证生效：uart_len 90→91**（FreeDOS 首个 INT10 输出到达 UART）。
- 2026-11-01 当前阻塞：INT10 桩 iret 后执行流窜到 CS=0x0086（FLAGS 值被当 CS 弹）——
  eiu_interrupt_delivery_unit 的 esp_r 记账（S_PUSH_* 减 2×3 与 IRET +6 的基值同源性）。
  2026-11-01 审计结论：IDU esp_r 记账自洽；EXU 平衡 push/pop 序列健康（progD PASS）。
  2026-11-01 **根因终审**：INT10 桩的解码从 0x9203 开始（0x9200-02 的 push ax/push dx
  从未执行）——实际执行 0x9203 `FC`、0x9204 `0E`(push cs，−2)、jne、pop×2（从失衡
  基址 +2）、iret → CS 弹到 FLAGS 槽 0x0086 跑飞。**真根因：IDU 向量重载后 IFU
  fifo/eip 对齐偏 3 字节**（reload EIP=0x9200 但首条解码在 0x9203）。下一步：修
  ifu reload 对齐（eip_r/fifo 头/fetch_eip_r 重置序列 vs o_eip 消费指针）。
  2026-11-01 fetch_eip_r reload 修复已实施（`<= {reload_eip[31:2],2'b00}`，原置 0
  会让 reload 后首 burst 从 PA 0 取指——架构错误已修但 +3 偏移仍在）——下一步探
  IDU o_new_eip/i_reload_eip_value 在 reload 拍的实际值（0x9200 vs 0x9203），核对
  gate_offset 提取方向与 gate 读地址。
  2026-11-01 二轮：IDU gate_offset 提取/地址计算**正确**（读代码证实）；EIUA#2 实锤
  CPU 在 0000:0x9200 执行了 stub 但 0x9200-02 未解码——FPUSH 探针抓到 reload 后首个
  chunk **dword byte0 读成 0x00**（字节 1-3 正确！与 F065 处 `00 83 ec 14` 同症状）。
  已修：burst 控制器读方向 BE 全使能（`o_be_n <= i_req_write ? be_n_calc : 4'h0`，
  架构正确保留）；已验证 sdram_controller 读路径干净（BE 仅写合并）。**零化点收敛到
  bus_controller 的 SDRAM 读 mux 或 cache 填充捕获**——下一轮 grep i_sdram_rdata 的
  lane/BE 处理并用 FPUSH 验证。
  2026-11-01 四轮：bus_controller SDRAM 读 mux 干净；FCH 探针 4 beat 数据全对；
  cache 的 mux/提取函数读代码正确——**矛盾点：beat0 捕获 [0]=0x50 而 push 拍 [0]=0x00**
  （buffer[0] 在捕获与 push 之间被改写，或捕获用了不同值）——下一轮加 beat 捕获
  trace（word_idx/fetch_instruction 逐拍）锁定改写者。
  2026-11-01 三轮：bus_controller SDRAM 读 mux 干净（`i_sdram_ready ? rdata : 0`）；
  FCH 探针（cache 侧）4 beat 数据全对（`pa=9200 rd=fc805200` 等）——**零化点在 cache
  输出→fifo 捕获之间**；cache 的 o_code_data mux/f_extract_word/f_extract_sized 读
  代码均正确——剩余=**捕获时序**（fill_resp→hit mux 切换拍 vs fetch_push_data 的
  skip 索引）。
  2026-11-01 五轮：fifo push 机制审计正确（skip=0/pb=16/beat0 捕获 [0]=0x50）但
  push 拍 [0]=0x00——**矛盾定位到 cache 的 fill 响应时序**：o_code_ready 脉冲若在
  行未填满时发出，f_extract_word 读到的行 byte0=0 → fifo byte0=0x00。修法=ready
  推迟到 fill 完成（或 resp 改读 fill 直通数据）。
  2026-11-01 六轮（CAPT 捕获拍实测）：捕获拍 rd=fc805200（byte0 在 **SDRAM 读数据
  上就是 0x00**，bytes 1-3 全对）——cache/捕获/fifo 全部无辜。SoC 用
  P_BEHAVIORAL_MEM=1（behav 直读），byte0=0x00 = **behav_mem[0x2480][7:0] 内容本身
  被运行期写清**（TB plant 写过 0x50）。下一轮：加 behav_mem[0x2480] 写监视抓清零
  写（lat_wdata/lat_be_n），嫌疑=SDRAM 写合并跨半字处理或 guest 合法写。
- 2026-11-01 更正：a) 「IFU append 丢字节」实为 isa_alu_stack_tb 多程序间 **cache 未清**
  （TB 层 artifact，单程序 dos_boot 不受影响）；b) ROM 区写（0xFF065←0x65 等）是 SeaBIOS
  romvar 合法写——需要 **PAM/ROM-shadow 模型**（写落 RAM shadow、读按使能），EEPROM 已临时
  写保护（chip_pc_bios_eeprom LP_WRITABLE=0），写保护后不再跑飞（F000 段有界循环等 romvar）。

### FreeDOS ladder status (2026-11-04 串指令家族大修)

**本日定性**：历史上「FPUSH byte0 清零 / +3 偏移 / 幻影 CF-IRET」三类症状全是
**取指内存内容本身错误**（SeaBIOS 合法变量写、TB stub 索引 0x19000=PA 0xF9000 与
INT13 桩同址碰撞、TB 字面量手误），IFU/cache/burst/SDRAM 读路径全部无辜。

**已修复（RTL）**：
- 串指令家族七种 kind 全实装（`dec_to_uop` kind 编码扩 imm[4:2]；`exu` MOVS 式
  FSM 推广到 STOS/LODS/CMPS/SCAS/INS/OUTS；REP/REPNE 内部循环；SCAS/CMPS 按宽度标志；
  INS/OUTS 走 IO 通路；hold 相位 IO 多周期握手 `str_io_hold`）。此前非 MOVS 串全部残废
  （kind 全映射 STOS、REP 永不循环、指针推进错地址、REPNE 不循环、IO 死锁）。
- REP 计数改走 src3（REG 站读 ECX）——`i_gpr_ecx` 旁路读有 RAW 冒险。
- 串宽按 W 位贯通（`o_opcode_str_w`：186→opcode wrapper→dec→dec_uop→
  dec_to_uop；串指令无 ModRM，`i_gpr_bit_width` 不可靠）。
- **A0-A3 moffs 三修**：has_disp 恒 1（stale modrm_mod 曾丢位移）、mem_size 按 W 位
  （无 ModRM 宽度不可靠）、A2/A3 store 发射覆盖（dispatcher MOV 表项 mem_valid=0
  曾使 store 永不发射——SeaBIOS PM IVT 初始化 `66 a3` 踩中，写飞 0xFE82E）。
- 新 TB `tb/cpu/isa/isa_string_io_tb.sv`（REP STOSB/LODSB/INSW/OUTSB/CMPSW/SCASB +
  66 前缀 imm32 + A3 store + E9 rel16 + 66 68 push32；IO 端口模型）已注册回归，全绿。

**stub 布局（`_embed_int13_stub_rom.py` 固化）**：INT13@PA 0xF8200、INT10@PA 0xF8480
（SeaBIOS 128K 镜像 file 0x18200 起 2560B 零洞）；startBoot IVT 立即数二进制补丁
v13→F000:8200 / v10→F000:8480（file 0x17C4C/0x17C56）。TB 不再 shadow 种桩
（旧 0x19000 索引 = PA 0xF9000 碰撞是幻影 IRET 根源）。

**当前阻塞**：boot sector INT13 读已进入 SeaBIOS 自带 ATA handler，`freedos_boot_tb
REQUIRE_DOS=1` 仍卡 CP3/CP4（5M cycles）；下一轮用 ITRACE/EXC 探针定位（freedos_boot_tb
的 FISS/FPUSH/CAPT/FCH 已改挂 +ITRACE_BUS，EXC 探针含 ROM/shadow dump）。
SeaBIOS 本地重构建因 gcc stdarg.h 路径变更失败（out/*.d 过期依赖），需 clean 重建或
docker；二进制补丁路径当前有效。

### FreeDOS ladder status (2026-07-21)

| CP | `REQUIRE_DOS=1` | Notes |
|----|-----------------|-------|
| CP1 | PASS | UART `SeaBIOS` |
| CP2 | PASS | `…OPDEQTBooting…J`, then guest at `CS=0060` |
| CP3 | FAIL | No guest prompt / no INT10 echo yet |
| CP4 | FAIL | DIR not reached |

`seabios_post REQUIRE_POST=1`: PASS (~2k cycles).

Live SeaBIOS tree under `artifacts/seabios/src` has more patches than `_patch_seabios_good.py` alone (INT10 stub, INT13 ATA PIO, map_hd minimal, debug_enter/isr stubs, skip e820 in bda_init). Rebuild in-tree; do not `checkout -f` without re-applying.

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
scripts/fetch_freedos_img.sh            # → artifacts/freedos/disk.img

# SeaBIOS POST (forced)
scripts/sim_tb_verilator.sh --tb emulator_native/tb/seabios_post_tb.sv -- \
  +SEABIOS_BIN=artifacts/seabios/bios.bin +REQUIRE_POST=1 +MAX_CYCLES=200000

# FreeDOS 1.3 to its FreeCOM prompt and a PS/2 DIR command
# The shell image uses mcopy from mtools.
SEABIOS_BOOT_PROFILE=pc ./scripts/fetch_build_seabios.sh
./scripts/prepare_freedos_shell.sh
./scripts/sim_tb_verilator.sh --tb emulator_native/tb/freedos_boot_tb.sv -- \
  +SEABIOS_BIN=artifacts/seabios-pc/bios.bin \
  +DISK_IMG=artifacts/freedos/shell.img \
  +REQUIRE_DOS=1 +MAX_CYCLES=80000000

# Full testbench regression, including the strict FreeDOS boot step
./scripts/test_cpu.sh
```

The `pc` firmware profile reads the first ATA sector, checks its `55 AA`
signature, and transfers control to `0000:7C00` with `DL=80h`. It serves
subsequent disk reads through INT 13h, relays BIOS teletype output to
COM1, and accepts PS/2 keyboard input through INT 16h. This firmware builds separately from the earlier FreeDOS bring-up ROM.
The shell image retains the FreeDOS kernel and FreeCOM binaries and uses a
short startup configuration that proceeds directly to the command prompt.
The regression accepts alternate inputs via `FREEDOS_BIOS_BIN` and
`FREEDOS_DISK_IMG`, and a different cycle budget via `FREEDOS_MAX_CYCLES`.
