# OpenX86 — 开源 IA-32 处理器与 SoC（简体中文说明）

> English README: see [README.md](README.md)。

OpenX86 是一个用 SystemVerilog 编写的 **IA-32 x86 处理器与 PC SoC**。CPU 内核为六级顺序流水线，支持实模式与保护模式下的
x86 指令集（含 x87 FPU、MMX），外围集成了 80486 引脚级总线、SDRAM 控制
器、PC 芯片组（8259/8254/8237/16550/i8042/RTC 等）、VGA 文宗图形、IDE 与 SD 卡
控制器。在 Verilator 仿真中可以**真实启动 SeaBIOS 并引导 FreeDOS**，进入
`A:\>` 提示符后可执行 `DIR`、`TYPE` 等基本命令；同一套 RTL 也提供 DE2-115
FPGA 开发板工程（见 [fpga/boards/de2_115/README.md](fpga/boards/de2_115/README.md)）。

## 特性一览

- **指令集**：面向 Pentium/P6 非 SSE 指令，覆盖范围与限制见 [ISA 验证记录](docs/isa-conformance.md)。
  x87 浮点（寄存器栈模型）、MMX、FXSR、CPUID/RDTSC/MSR。
- **六级流水线**：IFU 取指 → DEC 译码（含前缀/ModRM/SIB/立即数子模块）→ UOP
  微操作转换 → REG 读寄存器 → EXU 执行（ALU/移位/数据传送/栈/串/访存/x87/MMX
  分发器）→ WBU 回写，公共异常/中断交付（EIU）与流水线控制器。
- **内存管理（IA-32 规范）**：段描述符编解码、描述符缓存、段检查（limit/P/DPL/
  RPL/CPL、可读可写一致性）；两级分页 TLB（P/PWT/PCD/RW/US/A/D 位语义、CR3 写入
  与 INVLPG 冲刷）、TSS 权限栈切换。
- **异常与中断**：实模式 IVT / 保护模式 IDT 门描述符读取、错误码压栈、特权级
  栈切换（TSS ESP0）、#PF/#GP/#SS/#NP/#UD/#DE/#NM 等按向量正确交付。
- **总线**：80486 引脚级外部总线（ADS#/BE#/BLAST#/BRDY#/M-IO#/DC#/W-R#、HOLD/HLDA），
  经 BIU（总线接口单元 + 突发控制器）对接 SoC 总线桥；CPU 侧访存通过无缓存直连
  适配器（`biu_uncached_adapter`，处理未对齐拆分与 I/O 直通）。
- **PC 芯片组**：8259 PIC、8254 PIT、8237 DMA、NS16550 COM、i8042 PS/2、
  MC146818 RTC、82077 FDC、Centronics LPT、PC 系统端口（A20/Port 92）、
  外部 BIOS 接口、i440fx PCI 存根。
- **存储与设备**：SDRAM 控制器（16 位芯片两拍拼 32 位）、IDE/ATA 控制器、
  原生 SDIO 4-bit 卡控制器与 PHY、VGA 文本/图形适配器与字库 ROM。
- **可启动性**：SeaBIOS（PC 变体补丁）完成 POST 后经 ATA/SD 卡引导 FreeDOS，
  VGA 上出现 `A:\>` 提示符，UART 输出调试串口日志。

## 目录结构

```
├── include/                  全局宏与类型定义（openx86_defs.h.sv）
├── rtl/                      可综合 RTL
│   ├── openx86_soc_top.sv    SoC 顶层（CPU + 总线控制器 + 外设集合）
│   ├── bus_controller.sv     CPU 地址空间 → 外设译码中枢
│   ├── cpu/                  CPU 内核（cpu_top/cpu_core/soc_bus_bridge）
│   │   ├── biu/              总线接口单元、突发控制器、无缓存直连适配器
│   │   ├── pipeline/         六级流水线（ifu/dec/uop/reg/exu/wbu + common）
│   │   ├── mmu/              分段/分页/TLB/TSS/描述符编解码
│   │   └── register_file/    GPR/段/控制/调试/测试寄存器与 x87 栈
│   ├── chipset/              PC 芯片组设备模型
│   ├── device/               IDE 控制器、PS/2 主机 PHY、VGA 设备
│   ├── peripheral/           SD 卡控制器与 PHY
│   ├── memory/               SDRAM 控制器
│   └── common/               FIFO、存储宏单元、边沿检测等公共件
├── tb/                       验证用 testbench（路径镜像 rtl/，{module}_tb.sv）
├── sim/filelists/            Verilator 文件清单与 CI TB 列表
├── scripts/                  构建/仿真/回归/BIOS 修补脚本
├── fpga/boards/de2_115/      DE2-115 FPGA 工程
├── docs/                     引导路线图等文档
└── artifacts/                SeaBIOS BIOS 与 FreeDOS 镜像（仿真输入）
```

## 快速开始（WSL 验证环境）

项目规定 **lint 与仿真一律在 WSL 内执行**（Windows 宿主通过
`wsl.exe -e bash -lc "cd /mnt/d/GitHub/openx86/openx86 && <cmd>"` 调用）。
工具链：Verilator 5.x、python3、make、g++。

```sh
# 1. 全树 lint（自动收集 rtl/**/*.sv，包文件优先）
./scripts/verilator_lint.sh

# 2. 单个 testbench
./scripts/sim_tb_verilator.sh --tb tb/cpu/cpu_core_tb.sv [--top MODULE] [-- +PLUSARGS]

# 3. 全量回归（遍历 sim/filelists/ci_verilator_tbs.txt）
./scripts/test_cpu.sh

# 4. FreeDOS 启动仿真（约 80M 周期，需要 artifacts 就绪）
./scripts/fetch_build_seabios.sh
python3 scripts/build_openx86_dos_bios.py artifacts/seabios/dos_bios.bin
./scripts/fetch_freedos_img.sh
./scripts/sim_tb_verilator.sh --tb emulator/tb/freedos_boot_tb.sv -- \
    +SEABIOS_BIN=artifacts/seabios-pc/bios.bin \
    +DISK_IMG=artifacts/freedos/shell.img +MAX_CYCLES=180000000
```

TB 通过约定：日志中出现以 `PASS` 开头的行且无 `FAIL`/`%Fatal`/`Assertion failed`
即通过（运行器对 `sim.log` 做 grep 判定）。

## 架构总览

```
                ┌──────────────────────────── cpu_top ────────────────────────────┐
 cpu_core ──────▶ cpu_core（流水线 + MMU + 寄存器堆）                              │
                │     │取指/数据请求                                             │
                │     ▼                                                          │
                │  biu_uncached_adapter   ←—— 取代旧 cache_unit：无缓存直连，     │
                │     │                     未对齐访存拆分、跨双字拼接、I/O 直通   │
                │     ▼                                                          │
                │  biu_bus_interface_unit（取指/数据/页表走三路仲裁，MMU 优先）    │
                │     ▼                                                          │
                │  biu_burst_controller ── 80486 引脚级总线（ADS#/BRDY#/BLAST#）──▶ 外部
                └──────────────────────────────────────────────────────────────────┘
                     │
                     ▼  soc_bus_bridge（引脚级 ↔ 内部简单总线）
                bus_controller（地址译码）──▶ SDRAM / BIOS ROM / 芯片组 / IDE / VGA / SD
```

流水线各级（目录 `rtl/cpu/pipeline/stage_*`）：

| 级 | 顶层模块 | 职责 |
| -- | -------- | ---- |
| 1 | `ifu` | 物理地址取指（经 MMU）、指令字节 FIFO、跨双字指令装配、段/页错误上报 |
| 2 | `dec` | 前缀、操作码（86/186/286/386/486/P5/P6/x87/MMX 各解码子模块）、ModRM/SIB/位移立即数 |
| 3 | `uop` | 译码结果 → 微操作（`dec_to_uop`/`uop`/`uop_to_exu`） |
| 4 | `reg_read` | 微操作读 GPR/段描述符缓存，供执行级使用 |
| 5 | `exu` | 执行分发器：ALU/移位/数据传送/栈/串/访存/系统指令/x87/MMX 各执行单元 |
| 6 | `wbu` | 回写 GPR/FLAGS/段/控制寄存器，推动 EIP，产生访存请求 |

公共组件（`rtl/cpu/pipeline/common/`）：

- `pipeline_controller`：流水线冲刷/停顿/重定向控制。
- `eiu_exception_interrupt_unit` + `eiu_interrupt_delivery_unit`：异常/中断交付
  （IDT/IVT 门读取、错误码、栈切换、INTA）。
- `x87_cr0_gate`：CR0.EM/TS 对 x87 的 #NM 门控。
- `v86_sensitive_check`：虚拟 8086 模式敏感指令检测。

## RTL 代码详解

### 顶层与总线

| 文件 | 说明 |
| ---- | ---- |
| `rtl/openx86_soc_top.sv` | SoC 顶层：实例化 cpu_top 与 bus_controller，选择行为级内存或真实 SDRAM，SD 卡磁盘模式由 `P_USE_SDIO_DISK` 控制。 |
| `rtl/bus_controller.sv` | CPU 总线译码中枢：RAM/ROM/芯片组/IDE/VGA/SD 地址窗口分配、读写应答编排。 |
| `rtl/cpu/cpu_top.sv` | 80486 引脚级 CPU 顶层：cpu_core + 无缓存适配器 + BIU + 突发控制器。 |
| `rtl/cpu/cpu_core.sv` | 内核封装：流水线、MMU（IFU/LSU 两个 mmu_core + 页表走线仲裁器）、全部寄存器堆、异常聚合。 |
| `rtl/cpu/soc_bus_bridge.sv` | 80486 引脚级总线 ↔ SoC 内部简单总线协议桥。 |
| `rtl/cpu/biu/biu_bus_interface_unit.sv` | 取指/数据/页表走三端口仲裁，锁存响应并按端口回 ready。 |
| `rtl/cpu/biu/biu_burst_controller.sv` | 80486 总线突发状态机：ADS# 时序、BE# 通道使能、写通道移位、存储读低对齐提取、I/O 直通。 |
| `rtl/cpu/biu/biu_uncached_adapter.sv` | 无缓存 CPU 请求适配器：取指按对齐双字读、未对齐数据访存拆分/拼接、跨界写按字节拍拆分；孤儿请求（冲刷后请求方撤回 valid）完成时吞掉响应脉冲，防止错位响应污染流水线。 |

### 流水线

| 文件 | 说明 |
| ---- | ---- |
| `stage_1_ifu/ifu` | 取指单元：按 4/6 个对齐双字批次取指，字节 FIFO 供译码；处理重定向（reload EIP）与段/页错误。 |
| `stage_2_dec/dec*` | 译码级：`dec` 顶层；`dec_x86_prefix(_one)` 前缀；`dec_x86_opcode_*` 各代操作码；`dec_x86_operand_*` ModRM/SIB/域/位移立即数；`dec_x87_*`、`dec_mmx_opcode` 协处理器/向量扩展解码。 |
| `stage_3_uop/*` | 微操作转换与 EXU 接口打包。 |
| `stage_4_reg/reg_read` | 寄存器读取级（含旁路读）。 |
| `stage_5_exu/exu` | 执行级顶层：微操作分发、内存 FSM（含宽读、LGDT/LIDT 多拍、串指令）、异常产生。 |
| `stage_5_exu/exu_alu_*` | 算术逻辑单元族（add/adc/sub/sbb/and/or/xor/test/cmp/inc/dec/neg/not/mul/imul/div/idiv）。 |
| `stage_5_exu/exu_shift_*` | 移位族（shl/shr/sar/rol/ror/rcl/rcr/shld/shrd）。 |
| `stage_5_exu/exu_data_*` | 数据传送族（mov/movsx/movzx/lea/setcc/cmov/xchg/bswap/xadd/cmpxchg/movbe）。 |
| `stage_5_exu/exu_bit_*` | 位操作族（bt/bts/btr/btc/bsf/bsr）。 |
| `stage_5_exu/exu_stack_*` | 栈族（push/pop/call/ret/enter-leave 协同）。 |
| `stage_5_exu/exu_string` | 串指令（MOVS/STOS/LODS/SCAS/CMPS/INS/OUTS，含 REP/REPNE 计数与方向）。 |
| `stage_5_exu/exu` 中的系统路径 | 系统指令（LGDT/LIDT/FAR 跳转调用返回、INVD/WBINVD/INVLPG、SMSW/LMSW、HLT 等）。 |
| `stage_5_exu/exu_msr` / `exu_rdtsc` / `exu_cpuid` | 模型专属寄存器、时间戳、处理器标识。 |
| `stage_5_exu/exu_x87_*` | x87 算术、数据传送和状态单元，由执行级直接连接。 |
| `stage_5_exu/exu_mmx_*` | MMX 指令执行单元，由执行级直接连接。 |
| `stage_5_exu/exu` | 执行单元连接、结果选择和 FLAGS 控制。 |
| `stage_5_exu/exu_lsu_access_memory` | 访存请求与单事务 FSM（含冷却拍防误领），由流水线直接连接。 |
| `stage_6_wbu/wbu` | 回写级：GPR/FLAGS/段/EIP/CR/DR 写回，访存请求转发。 |
| `stage_3_uop/../common/*` | 见「架构总览」。 |

### MMU（IA-32 内存管理）

| 文件 | 说明 |
| ---- | ---- |
| `mmu/mmu_core` | 分段+分页组合 MMU：段错误优先上报，分页启用时走 TLB/页表走线，页错误带 P/W/U/S 错误码。 |
| `mmu/lsu_mmu_translate` | LSU 侧翻译包装（数据访问段索引、写权限、完成/忙碌握手）。 |
| `mmu/mmu_bus_arbiter` | IFU/LSU 页表走线请求仲裁到 BIU 页表端口。 |
| `mmu/paging/paging_unit` | 两级分页：PDE/PTE 权限（RW/US/A/D/PWT/PCD/PS）、页错误码合成。 |
| `mmu/paging/tlb_simple` | 直接映射 TLB：线性→物理与权限缓存，INVLPG/CR3 写全冲刷。 |
| `mmu/segmentation/segmentation_unit` | 段检查：limit（字节/页粒度）、P、DPL/RPL/CPL、代码可读、数据可写、SS 特例。 |
| `mmu/segmentation/segment_descriptor_{encode,decode,cache}` | 描述符组装/字段解析/隐藏部分缓存。 |
| `mmu/segmentation/segment_load_unit` | 段加载单元：GDT/LDT 描述符读取（经数据端口）、far jump/call/ret、选择子检查、写回描述符缓存。 |
| `mmu/tss/tss_privilege_stack` | TSS ESP0/SS0 读取用于特权级栈切换。 |

### 寄存器堆（`rtl/cpu/register_file/`）

- 通用寄存器：`rf_x86_gpr_{eax,ebx,ecx,edx,esi,edi,ebp,esp}`。
- 段寄存器（选择子 + 隐藏描述符缓存）：`rf_x86_seg_{cs,ds,es,fs,gs,ss}`。
- 系统寄存器：`rf_x86_cr0..cr7`、`rf_x86_dr0..dr7`、`rf_x86_tr0..tr7`、
  `rf_x86_gdtr/idtr/eflags/eip`。
- x87：`rf_x87_fpu_{st0..st7,fcw,fsw}` 80 位栈寄存器与控制/状态字。

### 芯片组与外设

| 文件 | 说明 |
| ---- | ---- |
| `chipset/chip_8259_pic` | 可编程中断控制器（级联主从、EOI、IRQ→向量）。 |
| `chipset/chip_8254_pit` | 定时器（通道 0/2，IRQ0/扬声器）。 |
| `chipset/chip_8237_dma` | DMA 控制器（软盘/DMA 通道寄存器模型）。 |
| `chipset/chip_ns16550_com` | COM1 串口（THR/RBR/LSR/MSR，16550 兼容寄存器）。 |
| `chipset/chip_i8042_ps2` | 键盘/鼠标控制器（端口 60/64）。 |
| `chipset/chip_mc146818_rtc` | RTC/NVRAM（CMOS 0x70/0x71）。 |
| `chipset/chip_82077_fdc` | 软盘控制器寄存器模型。 |
| `chipset/chip_centronics_lpt` | 并口 LPT。 |
| `chipset/chip_pc_sysport` | 系统端口 0x92（A20 快速门控）。 |
| `chipset/bios_flash_controller` | 外部 BIOS 芯片控制器：DE2-115 U18 Flash 顶部 128 KiB 作为 BIOS，配合片上 PAM shadow RAM；CPU 写入只更新 shadow。复位时先清除 shadow 有效位，随后从 Flash 读取。 |
| `chipset/chip_at24lc32_eeprom` | I2C EEPROM。 |
| `chipset/chip_i440fx_pci_stub` | i440fx PCI 配置空间存根。 |
| `device/ide_controller` | ATA PIO 控制器（主通道 0x1F0/0x3F6，扇区读写给 BIOS INT 13h）。 |
| `device/ps2/ps2_host_phy` | PS/2 时钟/数据开漏 PHY。 |
| `device/vga/vga_*` | VGA 文本/图形适配器、属性与字库 ROM。 |
| `peripheral/sdcard/*` | 原生 SDIO 4-bit 主机（卡初始化、扇区读）供 SD 卡作为 IDE 磁盘。 |
| `memory/sdram_controller` | SDRAM 控制器（初始化/刷新/读写，32 位数据分两拍 16 位）。 |
| `common/*` | fifo、single/dual-port ROM/RAM 宏单元、edge_detect。 |

## 验证体系

- **TB 组织**：`tb/` 目录结构 1:1 镜像 `rtl/`，文件名 `{module}_tb.sv`；
  每个 RTL 模块配套一个 testbench（`sim/filelists/ci_verilator_tbs.txt` 登记全部
  CI 用例，新增 TB 必须同步登记）。
- **关键端到端 TB**：
  - `emulator/tb/freedos_boot_tb.sv`：SeaBIOS POST → ATA/SD 引导 FreeDOS → PS/2 注入按键 →
    VGA/UART 断言 `A:\>` 与 `DIR` 目录列表。
  - `emulator/tb/seabios_post_tb.sv`：SeaBIOS POST 全流程检查（reset/32-bit flat、标准版本横幅、
    Hard Disk/Floppy/DVD/CD 启动失败序列与 `No bootable device.`、IVT 初始化与 flat halt）。
  - `tb/cpu/isa/*`：指令级 ISA 覆盖（ALU/栈/串/IO/原始冒险/指令足迹）。
  - `tb/cpu/mmu/*`、`tb/cpu/pipeline/*`、`tb/cpu/biu/*` 等模块级 TB。
- **质量门槛**：lint 0 error、回归全 PASS、无新增可综合警告、不变量断言。

## 脚本说明（`scripts/`）

| 脚本 | 用途 |
| ---- | ---- |
| `verilator_lint.sh` | 全树 Verilator lint（包文件优先）。 |
| `sim_tb_verilator.sh` | 单 TB 编译运行（支持 `--tb/--top/--` 与 plusargs）。 |
| `test_cpu.sh` | 遍历 CI TB 列表的回归。 |
| `fetch_build_seabios.sh` / `_patch_seabios_pc_boot.py` | 获取/修补/构建 SeaBIOS PC 引导变体。 |
| `_patch_seabios_boot_output.py` | freedos profile：输出标准 SeaBIOS 版本横幅与无引导设备启动序列。 |
| `build_openx86_dos_bios.py` / `_gen_int13_stub.py` | 组装 DOS BIOS（INT 13h 存根 + 服务）。 |
| `fetch_freedos_img.sh` / `prepare_freedos_shell.sh` | 生成 FreeDOS FAT12 镜像。 |

## FPGA（DE2-115）

见 [fpga/boards/de2_115/README.md](fpga/boards/de2_115/README.md)：Quartus 工程、
引脚映射、BIOS ROM 初始化、SD 卡启动与已知调优点（SDRAM 时钟相移等）。

## 文档与许可

- `docs/win95_boot_roadmap.md`：Win95 引导路线图（目标与差距）。
- 本仓库代码以 MIT 许可发布（见 [LICENSE](LICENSE)）。

### DE2-115 BIOS Flash

将 128 KiB BIOS 镜像按字节顺序写入 U18 Flash 的 `0x7E0000–0x7FFFFF`，复位向量位于 `0x7FFFF0`。该区域由 BIOS 读取，软盘控制器使用其余配置的 Flash 区域。上电后控制器用 32768 个时钟周期清除 shadow RAM 有效位。
