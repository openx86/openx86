# Terasic DE2-115 开发板

OpenX86 将板载 U18 8 MiB 并行 Flash 用作 PC/AT 软驱 A: 的介质。系统 BIOS 位于 FPGA 内部 ROM，ATA 硬盘使用独立的 SD 卡座。SoC 使用 `CLOCK_50`，FreeDOS 控制台接 VGA 和 PS/2。

## 准备镜像与编译

当前 RTL 使用 1.44 MiB 软盘布局。镜像生成脚本可将标准 FreeDOS 1.2 MiB FAT12 镜像扩展到该布局，并保留文件的簇编号。烧录前应先完成下面的启动和持久化测试。

在仓库根目录的 WSL 环境执行以下命令。

```sh
./scripts/fetch_freedos_img.sh
./scripts/prepare_freedos_shell.sh
SEABIOS_BOOT_PROFILE=floppy ./scripts/fetch_build_seabios.sh
python3 scripts/prepare_de2_115_floppy.py
cp artifacts/de2-115-floppy/bios-floppy.hex fpga/boards/de2_115/
```

ROM 初始化文件每行一个字节，容量为 128 KiB。可用 Quartus II 13.1 打开 `x86_soc_on_de2_115.qpf`，或在本目录执行 `quartus_sh --flow compile x86_soc_on_de2_115`。较新版本保存工程后，若 13.1 报告不认识的 QSF 设置，需要删除对应的新版本设置。在 TimeQuest 中核对 50 MHz 时钟、Flash 数据与控制端口的约束。

## U18 布局

| 字节地址范围 | 内容 |
| --- | --- |
| `0x010000`–`0x0101FF` | 基础镜像头 |
| `0x010200`–`0x1781FF` | 2,880 个扇区，每扇区 512 字节 |
| `0x230000`–`0x7CFFFF` | 持久化扇区日志，首次初始化时应处于擦除状态 |

基础镜像头为 512 字节，前 8 字节依次为 ASCII `OX86FDC1`；其后紧跟 1,474,560 字节的原始 1.44 MiB 软盘镜像。替换旧版镜像时，还需要擦除日志区，避免旧日志覆盖新镜像的扇区。

烧录前核对实板 U18 的 CFI 命令集和擦除块布局。RTL 对匹配的 8 MiB AMD 兼容命令集和中部 64 KiB 擦除块启用写入。板上使用 x8 模式，表中的偏移以字节为单位。[Terasic 手册图 4-35](https://www.terasic.com.tw/attachment/archive/502/DE2_115_User_manual.pdf#page=67)

准备兼容 1.44 MiB 布局的镜像后，读回目标地址的现有内容，使用支持按块擦除的工具写入 `0x010000`，再逐字节比对读回数据。仅更新基础镜像时，已经提交的日志扇区仍会生效；旧布局的镜像与日志需要重新准备。

## 验证

完整 SoC 启动测试使用准备好的 1.44 MiB 镜像，并检查目录、写入和冷启动后的读回。

```sh
./scripts/sim_tb_verilator.sh --tb emulator_native/tb/freedos_floppy_boot_tb.sv
```

经 USB-Blaster 下载 OpenX86 SOF。进入 FreeDOS 后，通过 PS/2 键入 `DIR`、`ECHO OPENX86>PERSIST.TXT` 和 `TYPE PERSIST.TXT`，在 VGA 上查看结果。写入完成后，切断并恢复电源，加载同一个 FPGA 配置，再执行 `DIR` 和 `TYPE PERSIST.TXT` 校验 U18 中的文件。

若板端 SDRAM 出现不稳定，检查 SDRAM 输出时钟相位和低 16 位引脚数据通道的时序。
