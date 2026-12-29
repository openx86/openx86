# OpenX86 PCI、VGA 与 IDE

## 实现范围

SoC 已接入 PCI 配置机制 1、主通道 PCI IDE 和 PCI VGA。VBE 打包像素使用 SDRAM 显存，传统文本及图形输出继续使用原有 `vga_graphics_adapter`。PCI VGA 的配置空间、DISPI、LFB 和 ROM BAR 已连接 CPU 总线，BIOS 启动及板级像素时钟仍待验证。

## 总线与地址

CPU 总线传递 32 位数据及低有效字节使能。主桥将 CF8 地址锁存，按 CFC–CFF 的字节位置产生配置事务。未映射的 BDF 返回全 1。主桥保留原有 PAM 寄存器。

| BDF | 设备 | 状态 |
| --- | --- | --- |
| 00:00.0 | 主桥 | 已接入，配置标识 8086:1237 |
| 00:02.0 | PCI VGA | 已接入，配置标识 1234:1111 |
| 00:03.0 | PCI IDE | 已接入，配置标识 1234:86D1 |

配置空间由 `pci_config_function` 实现。偏移 00h 为设备和厂商 ID，04h 为命令和状态，08h 为类别和版本，0Ch 为缓存行、延迟和头类型，10h–24h 为 BAR，2Ch 为子系统 ID，30h 为 ROM BAR，3Ch 为中断线路和引脚。未实现的能力链表指针为零。BAR 探测保留原地址，实际译码受命令位控制。ROM BAR 需要调用方提供 ROM 掩码并连接 ROM 数据路径。

IDE 兼容模式使用 1F0h–1F7h、3F6h。原生模式使用 BAR0 和 BAR1，控制寄存器在 BAR1 基址加 2。BAR4 的 16 字节窗口提供总线主控寄存器。次通道未实现，BAR2、BAR3 不声明。编程接口位 0 切换主通道模式，位 1 表示可切换，位 7 表示支持总线主控。

兼容 IDE 使用从片 PIC 的 IRQ14，原生 IDE 的 INTA 经过 `pci_irq_router` 接到 IRQ11。四路 INTx 的线路由参数固定，默认分别为 IRQ11、IRQ10、IRQ9、IRQ5。ELCR 位于 4D0h、4D1h，按允许的 IRQ 位选择边沿或电平触发，复位时 IRQ11 为电平。配置空间 Interrupt Line 复位为 11，软件写入不会改变硬件连接。当前没有可编程的 PIRQ 路由寄存器。

## IDE 与磁盘

主设备支持 CHS、LBA28、512 字节扇区、多扇区 PIO 和 DMA。未连接的从设备不可用。IDENTIFY 报告 LBA、单扇区 multiple 模式及启用时的多字 DMA 0 模式。LBA48 和 UDMA 未实现。

| ATA 命令 | 操作 |
| --- | --- |
| ECh | IDENTIFY DEVICE |
| 20h、21h、30h、31h | 读写扇区 |
| C4h、C5h、C6h | 读写 multiple、设置 multiple |
| 40h、41h | 读验证 |
| EFh、91h、90h | 支持的特性设置、初始化参数、诊断 |
| E7h、E5h | 刷新、检查电源模式 |
| C8h、CAh | 读写 DMA |

不支持的命令返回 ABRT，越界地址返回错误。读取普通状态清除 ATA 中断，读取备用状态不清除。DMA 命令还需要 PCI Command 的 Bus Master Enable 和总线主控启动位。

总线主控偏移 0 的位 0 为启动，位 3 为方向，置 1 表示写入系统内存。偏移 2 的位 0、1、2 分别为活动、错误、中断，错误和中断位写 1 清除。偏移 4 保存 PRDT 地址。描述符包含物理地址、字节数和结束位，零字节数表示 64 KiB。引擎检查对齐、64 KiB 边界和传输总长度。DMA 与既有 8237 DMA 共享 SDRAM 入口并保持事务所有权。

当前 SD 路径复用 `sdcard_controller` 和原生四位主机，使用 512 字节缓冲与单块读写。SDSC 使用字节地址，SDHC 使用块地址。仿真可选择可写镜像。可见容量由 `P_DISK_SECTOR_COUNT` 决定，默认 2880 扇区，尚未从 CSD 自动获取卡容量。CSD/CID 容量发现、拔卡检测和多块命令仍需完善。SD 卡必须预先按整盘格式准备分区和文件系统。

DMA 与 CPU 共用 SDRAM 路径。当前 CPU 顶层使用 `biu_uncached_adapter`，没有片上数据缓存，WBINVD 在该实现中为空操作。若后续加入数据缓存，需要在 DMA 前后实施写回和失效，或接入硬件一致性机制。

## VGA 模块

启用 PCI VGA 时，最后 4 MiB SDRAM（0x00C00000–0x00FFFFFF）用于显存。CPU 普通内存上限为 12 MiB，CMOS 报告 11 MiB 扩展内存。LFB 和 A0000 银行窗口共享显存，扫描及清屏请求使用 SDRAM 仲裁。64 KiB ROM BAR 读取原始 VGA ROM，C0000 窗口支持独立影子内存。DE2-115 的 DAC 接收完整 RGB888。640×480 使用 25 MHz 有效像素节拍，1024×768 使用 50 MHz 节拍，尚未达到 65 MHz 标准时序。

已删除无实例引用的 `vga_async_fifo`、`vga_text_color` 和 `vga_text_intense`，并清理相应测试、源文件列表和未引用信号。原 PCI 配置桩 `chip_i440fx_pci_stub` 由 `pci_host_bridge` 替代，其配置译码和 PAM 测试已迁移。原 `vga_graphics_adapter` 仍承担传统文本和图形输出。

`pci_vga` 提供类别 030000h、可重定位的预取型 BAR0、传统显存窗口及 DISPI 端口。传统寄存器包括索引寄存器、属性控制器翻转、CRTC 保护和 DAC。平面数据通路实现锁存器、读模式 0/1、写模式 0/1/2/3、链式和奇偶寻址。每个平面的字节按四字节交错存储。

DISPI 使用 1CEh 索引和 1CFh 数据，支持分辨率、色深、使能、银行、虚拟宽高和显示偏移。显存大小默认 4 MiB，地址由 BAR0 决定。启用时未设置保留显存位会清空显存。支持索引色、RGB555、RGB565、RGB888 和 XRGB8888 的打包扫描。

`pci_vga_display` 连接寄存器、扫描和共享显存仲裁。像素与存储时钟独立，行请求使用翻转握手，行缓冲交替读写。缺少行时输出黑色并置位欠载标志。模式和偏移应在垂直消隐期间更新，跨时钟配置需保持稳定。显存接口逐个对齐字传输，尚未提供 SDRAM 突发接口。传统文本、字体、光标及平面图形扫描尚未接入该模块。

| DISPI 索引 | 内容 |
| --- | --- |
| 0 | 接口版本 |
| 1、2、3 | X、Y、色深 |
| 4、5 | 使能、银行 |
| 6、7 | 虚拟宽、高 |
| 8、9 | X、Y 偏移 |
| 10 | 显存大小，单位 64 KiB |

### 传统 VGA 端口

| 端口 | 功能 |
| --- | --- |
| 3C0h、3C1h | 属性索引、数据和翻转状态 |
| 3C2h、3CCh | Miscellaneous Output 写入、读回 |
| 3C4h、3C5h | Sequencer 索引和数据 |
| 3C6h–3C9h | DAC 掩码、读索引、写索引和颜色分量 |
| 3CEh、3CFh | Graphics Controller 索引和数据 |
| 3B4h、3B5h 或 3D4h、3D5h | CRTC 索引和数据 |
| 3BAh 或 3DAh | 输入状态和属性翻转复位 |

Miscellaneous Output 位 0 选择单色或彩色端口。Sequencer 索引 2 的低四位为平面写掩码，索引 4 控制寻址。Graphics Controller 索引 0、1、2、3、4、5、6、7、8 分别控制置位复位、使能、颜色比较、旋转与逻辑操作、读平面、读写模式、窗口、颜色屏蔽和位掩码。

### 时钟与事务

```text
CPU / PCI VGA registers and memory requests
                |
          VRAM arbiter <--- scanout memory requests
                |                    |
       external VRAM port       line buffers
                                     |
                           pixel timing and DAC
```

存储请求在 ready 前保持地址、数据和字节使能稳定。扫描请求通过翻转信号跨时钟域，完成信号经双级同步返回。双时钟行缓冲在存储时钟写入，在像素时钟读取。模式配置应在垂直消隐期间更新并保持稳定。

### 固件接入条件

SeaBIOS 和 SeaVGABIOS 的联合构建流程见 `scripts/build_seabios_vga.sh` 和 `docs/seabios-vga.md`。VGA 的 BDF、显存保留和 ROM BAR 数据路径已接入。VBE 的 PhysBasePtr 由固件读取实际 BAR 地址。独立实模式固件探针实际调用 SeaVGABIOS 入口，在 12089552 周期通过 VBE 控制器信息、重定位后的模式信息及 INT 10h 设置、读取 105h 模式验证。系统 BIOS 自动枚举 PCI VGA、分配 VGA BAR 和 ROM BAR、调用 C000:0003，并在 32659938 周期通过 VGA I/O 和 INT 10h 向量的检查。

### 操作系统验证状态

| 项目 | 状态 |
| --- | --- |
| DOS 6.22 | 已执行启动测试，未通过版本命令验收 |
| FreeDOS | 本次未验证 SD 启动 |
| Windows 95、98、ME | 尚未验证安装、启动或驱动 |
| Linux、Windows 2000 | 尚未验证 |

VBE BIOS 服务、操作系统标准 VGA 驱动和厂商 SVGA 驱动需要分别验证。

DE2-115 的 16 位、50 MHz SDRAM 理论连续带宽约 100 MB/s。1024×768、60 Hz 的 8 位有效像素约需 47 MB/s，32 位约需 189 MB/s。刷新、仲裁和行切换会进一步降低可用带宽。板级设计应优先保障 1024×768 的 8 位显示，并从 BIOS 内存表保留显存物理区域。

## 验证与构建

在 WSL 的仓库根目录运行：

```sh
./scripts/verilator_lint.sh
./scripts/sim_tb_verilator.sh --tb tb/device/pci/pci_ide_system_tb.sv
./scripts/sim_tb_verilator.sh --tb tb/device/vga/pci_vga_display_tb.sv
./scripts/test_cpu.sh
```

单元测试覆盖配置访问、BAR、仲裁、VGA 平面及调色板、VBE 和扫描、ATA PIO、DMA 描述符以及 SD 模型。IDE 系统测试通过实际总线配置和读写 DMA。完整回归尚未完成。

DOS 6.22 验证使用原始软盘镜像和软盘 BIOS 配置。先按项目脚本生成固件，再运行：

```sh
SEABIOS_BOOT_PROFILE=floppy ./scripts/fetch_build_seabios.sh
./scripts/sim_tb_verilator.sh --tb tb/system/dos622_ver_tb.sv -- +DOS_SCREEN
```

测试通过 PS/2 输入 `ver` 并检查文本显存中的版本号。已观察到启动文字，随后 CPU 进入 0000:0003，未获得版本输出。本次接入后复测 `+DOS_TRACE`，跳转前的间接远调用指针仍为 0000:0000，尚未确定指针未初始化的原因。尚未完成从物理 SD 启动操作系统的验证。Windows 95/98/ME 和 Linux 尚未验证。

DE2-115 的工程文件已列入新增 RTL。使用 Quartus Prime 打开 `fpga/boards/de2_115/x86_soc_on_de2_115.qsf` 对应工程进行综合和时序分析。当前环境未发现 Quartus，尚无资源、Fmax、WNS、TNS 或实板测量结果。

## 阶段记录

| 阶段 | 已实现 | 待完成 |
| --- | --- | --- |
| 0 | 梳理 CPU 总线、PIC、SDRAM、SD、VGA 与固件路径 | 板级资源和时序实测 |
| 1 | 配置机制 1、功能配置空间、BAR 译码、仲裁、固定 INTx 路由和 ELCR | 可编程 PIRQ 路由 |
| 2 | VGA 寄存器、平面访问、PCI BAR 的独立测试和 SoC 接入 | 传统模式完整扫描及寄存器一致性 |
| 3 | DISPI、LFB、ROM BAR、显存保留、打包像素扫描和 SeaVGABIOS 初始化 | SDRAM 突发、标准像素时钟、操作系统显示驱动 |
| 4 | ATA 任务文件、PIO、CHS、LBA28 和镜像模型 | 进一步的系统兼容性测试 |
| 5 | SD 单块后端和卡模型测试 | 容量发现、实板及 SD 系统启动 |
| 6 | PRDT、总线主控和 SDRAM 接入，集成读写测试通过 | 系统驱动验证 |
| 7 | 主通道原生模式和扩展 ATA 命令 | Windows 98 安装与驱动验证 |
| 8 | 相关测试、Lint 和本记录 | 全量回归、Quartus 综合与时序分析 |

新增 RTL 位于 `rtl/device/pci/` 和 `rtl/device/vga/`，主通道接入修改位于 `rtl/bus_controller.sv` 与 `rtl/device/ide_controller.sv`。对应测试在 `tb/device/`、`tb/peripheral/sdcard/` 和 `tb/system/`。板级源文件列表与测试列表分别更新在 DE2-115 QSF 和 CI 文件列表中。
