# OpenX86 RTL 架构审查

本次重构以模块职责、层次边界、独立端口、配置来源和硬件行为为中心。模块之间使用按方向声明的独立端口，同构寄存器通道采用定宽向量，译码和流水线继续使用现有 `micro_op_t` 数据类型。

## 模块清单

当前有 461 个 RTL 模块，每个模块均有对应的镜像测试文件，并注册在 Verilator CI 清单中。

- [完整模块清单](rtl-module-inventory.csv) 包含源文件、端口数量、参数、局部参数、父模块、子实例和 TB 路径。
- [审查脚本](../scripts/audit_rtl_structure.py) 检查模块名、端口命名、参数前缀、时钟复位端口顺序、逻辑声明初始化、镜像 TB 和源文件清单。

在 WSL 仓库根目录重新生成清单。

```sh
python3 scripts/audit_rtl_structure.py --csv docs/rtl-module-inventory.csv
```

实例关系通过静态源文件扫描得到，实际 generate 分支由各工具的 elaboration 确定。

## 特殊寄存器

TSC、PMC、MSR、LDTR 和任务寄存器选择子由 cpu_core 中的独立寄存器模块保存。EXU 负责指令权限检查、地址选择及写入控制。DR 和测试寄存器也使用 core 中已有的独立模块。

## 主要架构

```text
soc_top
├── cpu_top
│   ├── cpu_core
│   │   ├── GPR registers (rf_x86_gpr_*)
│   │   ├── x87 registers (rf_x87_fpu_*)
│   │   ├── system and segment registers
│   │   ├── mmu_subsystem
│   │   │   ├── IFU MMU
│   │   │   ├── LSU MMU
│   │   │   └── mmu_bus_arbiter
│   │   └── pipeline stages
│   │       ├── dec
│   │       └── uop (dec_to_uop / uop_queue)
│   ├── biu_uncached_adapter
│   ├── biu_bus_interface_unit
│   └── biu_burst_controller
├── soc_bus_bridge
├── soc_chipset
│   ├── bus_controller
│   │   └── sdram_request_arbiter
│   ├── legacy PC devices and interrupts
│   └── PCI host / IDE / VGA devices
├── sdram_controller
├── vga_graphics_adapter
└── sdcard_4bit_phy
```

## 结构变化

| 模块 | 基线 | 当前 | 变化 |
| --- | ---: | ---: | --- |
| `soc_top` | 1147 行 | 417 行 | 芯片组与物理接口分层 |
| `bus_controller` | 235 端口 | 182 端口 | 移除纯转接端口，单独管理 SDRAM 所有权 |
| `cpu_core` | 1256 行 | 858 行 | GPR、x87 状态与 MMU 子系统独立 |
| `cpu_pipeline` | 独立包装模块 | 已移除 | 流水线各级由 `cpu_core` 直接实例化 |
| `uop` / `uop_queue` | 独立转换与队列 | 第三级组合 | `uop` 连接转换器与队列 |
| `wbu` / `exu_x87_fxch` | 独立直通模块 | 已合并 | 写回映射和交换连线由父模块直接处理 |
| `v86_sensitive_check` / `x87_cr0_gate` | 流水线 common | 执行阶段 | 检查逻辑归属 EXU |
| `biu_bus_interface_unit` | 27 端口 | 22 端口 | MMU 与无缓存访问两主端口 |

`dec_to_uop` 保留组合微操作转换逻辑和明确的 one-hot 操作码输入。译码转换与 FIFO 之间以既有微操作格式作为自然边界。

GPR 和 x87 寄存器组继续实例化现有叶模块，保持寄存器的复位、字节/字写入优先级、80 位数据和控制/状态字语义。

目录依照功能划分，总线模块位于 `rtl/bus/`，PS/2 和 SD 卡 PHY/协议逻辑位于 `rtl/peripheral/`，CPU 可见控制器仍位于 `rtl/device/`。被移动的测试文件、CI 清单、FPGA QSF、仿真工具以及对应文档同步更新。

## 行为与时序优化

- MMU 页走访保存事务所有者及地址直到应答，避免迟到的 IFU 请求错误领取 LSU 的页表数据。
- 无缓存适配器在取指撤销和应答同周期发生时丢弃旧响应，避免冲刷后误领。
- 跨双字写入使用对齐字节和半字拍，四字节跨界写入在偏移 1、2、3 下分别需要 3、2、3 拍。原实现均使用 4 拍。
- BIU 允许另一个主设备利用完成通知所在的周期启动下一事务，同时阻止已完成主设备使用旧 valid 重复发起请求。
- SoC 系统频率统一向 PS/2、RTC、PIT、SDRAM 和 SDIO 传递。仿真入口明确设置独立的加速时基。RTC 周期计数器位宽随输入频率计算。
- 模拟器的 BIOS 写使能字节掩码与扩展 BIOS 连接完整，影子 ROM 和周期记录使用实际提交的字节。

Yosys 对 BIU 单元在相同通用综合流程下的逻辑单元数量由 336 降至 221，体现重构后仲裁状态和数据寄存器的简化。该数值来自通用逻辑映射，具体 FPGA/ASIC 时序需要目标技术库和布局布线报告。

## 验证

WSL Verilator lint 基线有 4 个位宽扩展警告，本次重构后通过整树 lint，且消除这 4 个警告。传统 VGA 和 PS/2 兼容配置（`P_ENABLE_PCI_VGA=0`、`P_USE_PS2_PHY=0`）也通过 lint。

模块结构审查结果为 0 项问题，464 个模块全部具有镜像 TB。新增和迁移后的模块测试以及关键 CPU、芯片组、MMU、BIU、VGA、SDRAM、PS/2 与板级 SoC 测试包含在 CI 清单内。

NOR Flash 定向测试及模拟器 BIOS 字节掩码写入、捕获与回放集成测试通过。芯片组 UVM 的 11 个测试（seed 1）全部通过。MMU 和 SDRAM 仲裁器均通过 Yosys 独立综合。

完整 Verilator CI 清单通过 `scripts/test_cpu.sh` 分批执行，共 871 个不同测试，最终全部通过。首次执行通过 809 项，另有 59 项因 ISA 测试共用寄存器层次引用、3 项因设备模型测试仍连接旧端口而编译失败。更新这些测试引用后，62 项补跑全部通过，最终无遗漏、无未解决失败。

LibreLane 配置生成成功，涵盖 464 个 RTL 模块源文件。Quartus 13.1 的分析与 elaboration 尝试因本机许可证无效而终止。完整 ASIC 综合需要可用的 LibreLane/Slang 工具链。
