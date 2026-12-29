# Terasic DE2-115 开发板

OpenX86 从板载 U18 并行 Flash 顶部读取系统 BIOS。ATA 硬盘使用独立的 SD 卡座。SoC 使用 `CLOCK_50`，视频输出连接 VGA。

在 WSL 的仓库根目录运行 `make fpga` 编译工程。烧录前请核对实板 U18 的 CFI 命令集与布局；板上使用 x8 模式，偏移以字节为单位。[Terasic 手册图 4-35](https://www.terasic.com.tw/attachment/archive/502/DE2_115_User_manual.pdf#page=67)

若板端 SDRAM 出现不稳定，检查 SDRAM 输出时钟相位和低 16 位引脚数据通道的时序。
