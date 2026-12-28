# openx86

openx86 是一个面向 bring-up 和持续演进的 x86 SoC/CPU RTL 仓库。

- SoC 主线用于打通总线、芯片组、内存与外设路径。
- `cpu_top` / `cpu_core` 及相关子系统在 `rtl/cpu/` 下按 80386 功能块（BIU/IU/EU/MMU 等）组织，并配有分层 testbench。

## 当前目录结构

### RTL

- `rtl/openx86_soc_top.sv`：SoC 顶层
- `rtl/bus_controller.sv`：总线整合
- `rtl/chipset/`：825x、RTC、COM、LPT、PS2 等芯片组模块
- `rtl/common/`：ROM/RAM/边沿检测等公共模块
- `rtl/cpu/`：Intel486 风格目录（`top/`、`biu/`、`iu/`、`eu/`、`mmu/`、`pipe/` 等）与对应 `*.sv`
- `rtl/device/`：设备侧模块（如 `ide_controller`、`vga`、`ps2`）
- `rtl/memory/`：内存控制器
- `rtl/peripheral/`：外设协议/PHY 相关模块（如 SDCard）

### Testbench

`tb/` 已按 `rtl/` 代码结构重构：

- `tb/chipset/`
- `tb/common/`
- `tb/cpu/biu/`、`tb/cpu/iu/`、`tb/cpu/eu/`、`tb/cpu/wb/`（与 `rtl/cpu/` 功能划分一致）
- `tb/device/`
- `tb/memory/`
- `devices_model/`
- `tb/top/`（SoC 顶层 TB）
- `tb/integration/`（系统集成类 TB）

## Filelist（单一事实来源）

回归入口使用 `sim/filelists/ci_verilator_tbs.txt`。Verilator 运行器按包优先顺序收集 `rtl/**/*.sv`。
ASIC 配置生成器同时读取以下清单和 RTL 树：

- `sim/filelists/rtl.f`：SoC/系统路径集合
- 其他清单保留供专用工具和实验使用。

## 快速开始（WSL）

在仓库根目录运行。Windows 上通过 `wsl.exe -e bash -lc "cd /mnt/d/GitHub/openx86/openx86 && make lint"` 执行 lint 和仿真。
需要 GNU Make、Verilator 5.x、Python 3、C++ 编译器。固件构建还需要 Git、binutils，FreeDOS 镜像准备需要 mtools 和网络访问。

```sh
make                     # 全部完整目标
make lint                # RTL 检查
make test                # 完整 CI TB 清单，首次运行可能很久
make test-tb TB=tb/common/fifo_tb.sv
make test-chipset        # 芯片组定向测试
make test-uvm UVM_ARGS="--module pic" # 独立 UVM 回归
make bios                # VGA 版 SeaBIOS 和 SeaVGABIOS
make fpga                # 准备软盘镜像并编译 DE2-115
make asic                # LibreLane Classic 流程
make help
```

默认 `make` 在缺少 Quartus 或 LibreLane/Docker 时提示并跳过相应硬件目标。显式运行硬件目标时缺少工具会报错。已启动的流程失败会返回非零状态。
FPGA 需要 Quartus 命令行工具。ASIC 需要 LibreLane、Docker 和可用的 PDK，使用 `PDK_ROOT` 指定目录，默认 `~/openx86-pdk`。

### 阶段目标

```sh
make fpga-synth          # 分析与综合
make fpga-fit            # 综合后布局布线
make fpga-asm            # 布局布线后生成编程文件
make fpga-sta            # 布局布线后分析时序
make asic-config         # 生成配置
make asic-synth          # 综合
make asic-floorplan      # 布局规划
make asic-place          # 布局
make asic-route          # 详细布线
```

FPGA 阶段使用同一工程数据库。ASIC 阶段各自从 RTL 运行至指定步骤，结果保存在 `asic/librelane/runs/`。完整 ASIC 流程包含启用的检查，当前全芯片 GDS 尚未验证。
`make fpga-images` 可单独准备 FreeDOS 软盘和旧版 floppy BIOS。生成物位于 `artifacts/de2-115-floppy/`，烧录需要手动完成。VGA 版 BIOS 输出位于 `artifacts/seabios-vga/`。

## 约定

- 新增/重构 RTL 模块时，优先在 `tb/` 中按 `rtl/` 对应层级放置 testbench。
- SoC 顶层测试统一放在 `tb/top/`。
- 集成链路测试统一放在 `tb/integration/`。
