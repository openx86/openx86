# DE2-115 开发板支持（Teradata/Terasic DE2-115，Cyclone IV EP4CE115F29C7）

本目录包含 openx86 SoC 在 Terasic DE2-115 开发板上的顶层工程。SoC 通过原生
80486 引脚级总线（ADS#/BE#[3:0]/BLAST#/BRDY# 等）驱动片上总线控制器，
DRAM 使用板上 IS42S16320C（16 位、64MB 芯片，控制器内部按两拍 16 位拼出
32 位数据），磁盘经 SD 卡座以原生 SDIO 4-bit 方式由 `P_USE_SDIO_DISK=1`
启用（BIOS INT 13h 经 SD 卡读取引导扇区与内核）。

## 文件说明

| 文件 | 用途 |
| ---- | ---- |
| `x86_soc_on_de2_115.v` | 引脚级顶层：将 `openx86_soc_top` 接到 DE2-115 板级引脚（时钟、复位、VGA、PS/2、SD、SDRAM、UART、LED）。 |
| `x86_soc_on_de2_115.qsf` | Quartus 工程设置：器件型号、引脚分配、顶层实体、全部 RTL/SystemVerilog 源文件清单（`rtl/**` 与 `include/*.sv`）。 |
| `x86_soc_on_de2_115.sdc` | Synopsys 设计约束：CLOCK_50/2/3 周期 20ns、`derive_pll_clocks`、`derive_clock_uncertainty`。 |
| `tcls/syn.tcl` | Quartus Tcl：清空并重建 SV 源文件清单后执行 analysis & elaboration（用于快速全量编译检查）。 |
| `tcls/add_sv.tcl` | 仅重建源文件清单（`rtl/**` + `include/*.sv`）。 |

## 引脚与外设映射

| 板级资源 | 连接 |
| -------- | ---- |
| `CLOCK_50` | SoC 全局时钟（50MHz，无 PLL，直连；SDRAM 时钟同步输出） |
| `KEY[0]` | 复位（按下为低 = 复位有效，松开释放） |
| `DRAM_*` | IS42S16320C，低 16 位数据芯片：`DRAM_DQ[15:0]`、`DRAM_DQM[1:0]`；高 16 位通道 `DRAM_DQM[3:2]=2'b11` 屏蔽 |
| `SD_CLK/SD_CMD/SD_DAT[3:0]` | 原生 SDIO 4-bit 主机 PHY（磁盘） |
| `VGA_*` | VGA DAC（由 SoC 内 VGA 文本控制器驱动） |
| `PS2_CLK/PS2_DAT` | 键盘端口（开漏：`oe && !out` 时拉低，否则高阻） |
| `PS2_CLK2/PS2_DAT2` | 辅助（鼠标）端口，同一开漏方式 |
| `UART_TXD/UART_RXD` | COM1（SeaBIOS/FreeDOS 调试输出） |

## 构建与烧写步骤

1. **准备 BIOS/磁盘产物**（宿主机 WSL 内执行，产物位于 `artifacts/`）：

   ```sh
   ./scripts/fetch_build_seabios.sh          # 构建并修补 SeaBIOS（PC 引导变体）
   python3 scripts/build_openx86_dos_bios.py artifacts/seabios/dos_bios.bin
   ./scripts/fetch_freedos_img.sh            # 生成 FreeDOS SD 卡镜像
   ```

2. **将产物转换为 FPGA 初始化文件**：BIOS 固件经 `rtl/chipset/chip_pc_bios_eeprom.sv`
   的 `$readmemh` 初始化（`P_ROM_INIT_FILE` 指向 hex 文件）。若 QSF 中的
   `P_ROM_INIT_FILE` 参数指向的 hex 缺失，用 `artifacts/seabios-pc/bios.bin`
   按字（32 位小端）转成 hex 放入同目录。

3. **打开工程**：在 Quartus 13.0 SP1（Cyclone IV 支持）中打开
   `fpga/boards/de2_115/x86_soc_on_de2_115.qsf`，执行 **Processing → Start
   Compilation**（完整编译）。也可以用命令行：

   ```sh
   quartus_sh --flow compile x86_soc_on_de2_115
   # 或仅做 elaboration 检查：
   quartus_sh -t tcls/syn.tcl
   ```

4. **下载**：`quartus_pgm -c 1 -m JTAG x86_soc_on_de2_115.sof`，或将 SOF 转换为
   POF 烧写到 EPCS 配置芯片实现上电自启。

5. **准备 SD 卡**：将 `artifacts/freedos` 生成的镜像写入 SD 卡首扇区起（原始
   dd 写入，非文件系统拷贝），插到 DE2-115 SD 卡座。

6. **运行**：接好 VGA 显示器与 PS/2 键盘，按 KEY[0] 复位。COM1（115200 8N1）
   输出 SeaBIOS POST 日志，VGA 上出现 SeaBIOS 引导后进入 FreeDOS shell，
   可执行 `DIR`、`TYPE` 等基本命令。

## 已知约束与调优点

- **SDRAM 时钟**：控制器当前将 `o_sdram_clk` 与系统时钟同相直连（见
  `rtl/memory/sdram_controller.sv` 中注释）。DE2-115 参考设计通常对
  DRAM_CLK 使用 PLL -3ns 相移。若实机出现读写不稳，优先在 `openx86_soc_top`
  的时钟路径上增加一个 PLL（c0→系统时钟、c1→-3ns DRAM_CLK）并同步更新 SDC。
- **综合规模**：完整 x86 流水线 + 外设集合较大，Cyclone IV 115K LE 上资源
  紧张；如需缩减，可在 QSF 中排除未使用的 peripheral（如 FDC/LPT）。
- **时序收敛**：50MHz 单时钟域，跨 CDC 已按项目规范处理（两级同步/握手）。
  编译后请核对 TimeQuest 报告中的 Fmax 与 Slack。
- **SD 卡兼容性**：原生 SDIO PHY 仅支持 SPI/1-bit 模式以外的标准 4-bit 卡初始化
  序列；个别卡（尤其是高容量 SDHC 的初始化时序）可能需要微调
  `rtl/peripheral/sdcard/sdcard_controller.sv` 的时钟分频。
