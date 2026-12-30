# Emulator — Linux / WSLg 原生桌面工作台

`emulator/` 是自包含的 **Qt5 原生桌面工作台**：仿真、VGA 帧重建、时间线/manifest、PNG/GIF/MP4 输出全部内置于 `backend.py`、`rtl/` 与 `testbenches.json`，在 Linux 桌面或 WSLg（Windows 11）中直接以窗口形式打开，无需浏览器与本地 HTTP 端口。录像默认保存在 `emulator/records/`（可通过 `config.ini` 或偏好设置更改），仿真运行目录位于 `emulator/runs/`。

## 亮点与体验优化

| 方面 | 原生版改进 |
| --- | --- |
| 窗口与图形 | 专业 EDA 工作台风格：面板标题栏、Fusion 原生菜单/对话框、波形查看器式时间标尺与游标读数、等宽数据表与状态栏分段读数；默认 13pt 大字号（可调）、高 DPI 适配；VGA 最近邻无模糊缩放（缩放结果缓存）、CRT 扫描线/暗角、1:1 / 2× / 全屏监视器；原生 Fusion 数字微调框（上下箭头正常显示） |
| 布局组织 | 左侧录像库顶部为「运行测试台 / 重建录像」操作区、搜索框与排序/重命名/删除工具条；**正在编译、排队与运行中的任务固定在录像库顶部**，带旋转动画、状态配色、进度条与百分比、阶段耗时/真实计数器；录像库条目按当前字体自适应行高与省略排版，完整显示 ID、时长/帧数/大小、周期/时间基准与创建时间；播放/暂停、逐秒/逐帧、速率、跟随、扫描线、全屏等传输控制固定在时间轴正上方 |
| 录像库管理 | 任务队列（编译中琥珀色 / 运行中蓝色 / 生成录像紫色 / 排队灰色 / 失败红色，动画与进度实时刷新）；录像支持**多选（Ctrl/Shift 点击、Ctrl+A）**、批量删除（确认框列出清单）、F2 重命名（标题与录像 ID 目录名，自动同步收藏与最近打开）、收藏、复制 ID、打开目录；按创建时间/名称/时长/周期数/画面数/占用空间/结果升序或降序排序并持久化 |
| 播放引擎 | 60 Hz 平滑 cycle 推进（0.25×–4×）、图像 LRU 缓存消除拖动闪烁；点击吸附整秒、拖动连续定位、Shift 反选；滚轮按秒或按 VGA 帧步进；热路径缓存（帧二分查找、状态快照变更才刷新、UART 增量拼接与按需着色、事件前景色二分增量更新、时间轴标记预计算、缩略图分批解码） |
| 时间轴与胶片条 | 自适应秒刻度、事件类型着色标记、VGA 变化刻度、悬停时间与 cycle 提示；唯一画面缩略图胶片条分批异步解码，点击直达该帧起始 cycle |
| 信息面板 | 回放检查器仅保留独有信息：录像标题/判定/Testbench、回放时刻大号秒数与本秒 cycle 区间、当前周期最近的状态快照字段表；分辨率/帧号/时间/周期等已在监视器标题、时间轴与状态栏显示，不再在检查器重复；概览/事件/UART/状态/日志/输出 6 个可搜索标签（状态完整表按需惰性填充） |
| 运行体验 | 预设与自定义 TB 启动器、plusargs 表格编辑、阶段进度与实时日志尾部、**监视器内 LIVE 最新 VGA 帧预览**；支持连续提交多个测试台，任务自动排队依次编译/运行/生成录像；任务行双击查看完整进度与日志；成功后自动打开回放与桌面通知，失败任务保留红色记录可查看错误或移除 |
| WSL 集成 | Windows 双击 `launch_wsl.bat` 或 `launch_wsl.ps1` 直接打开 WSLg 原生窗口；自动探测 `DISPLAY`、按需安装 PyQt5/中文字体；MP4/GIF/目录可直接用 Windows 默认程序打开 |
| 个性化 | 默认 **浅色经典 EDA 工作台主题**（原生 Fusion 菜单/控件，杜绝弹窗菜单文字消失），可选深色经典主题；默认 13pt 字体并可在偏好设置调整；所有配置（主题、扫描线、缩放、吸附、自动打开回放、录像保存目录 `records_dir`、窗口几何、收藏等）统一保存在 `emulator/config.ini`；收藏与录像库搜索；完整快捷键与 F1 帮助、环境诊断 `doctor` |

## 快速开始

### 状态与内存查看的当前支持

共享 SoC 测试台每 65,536 个仿真周期采样 CPU、部分芯片组和总线状态；独立 VGA 测试卡每 50,000 周期或画面变化时采样。运行中显示最新完整采样，回放时显示所选周期之前最近的采样。短于采样间隔的变化可能不会显示。

运行共享 SoC 测试台时，「内存」标签支持按物理、CPU 线性地址或段寄存器加偏移查看 RAM、VGA 和 BIOS，未映射或无法转换的区域显示为 `??`。地址转换和字节读取均使用同一个仿真周期的状态，读取不会触发设备寄存器副作用；分页与当前 RTL 一致，使用两级 4 KiB 页表，尚未实现大页。独立 VGA 测试卡可从 `0xA0000` 查看其 VRAM；其他测试台的内存接口尚未接入。界面支持十六进制、ASCII、选中字节二进制和连续二进制，实时内存按采样周期刷新。

预设仿真会生成 `cycles.dat`：保存初始内存、逐周期状态变化和存储写入，采用压缩分块与检查点支持前后跳转。SoC 记录 SDRAM、VGA 和 BIOS shadow；独立 VGA 测试卡记录完整 VRAM。写入或关闭录像失败时仿真报告失败。录像库只显示带逐周期数据的新格式；原有旧录像文件不会被删除。

共享 SoC 和独立 VGA 预设已接入逐周期录像。自定义测试台需要调用 `emu_cycle_capture_pkg` 的录制接口，否则无法生成可回放的新录像。构建录制器需要 C++ 编译器和 zlib 开发文件（Ubuntu 包 `zlib1g-dev`）。

### Windows → WSL 直接打开原生 GUI（推荐）

前提：WSL2 + Ubuntu（或其他 Linux 发行版）、Windows 11 的 WSLg、WSL 内 Verilator 5.x。

- **双击** `emulator/launch_wsl.bat`（或在 PowerShell 中运行 `.\emulator\launch_wsl.ps1`）
- 或从 Windows 命令行运行：

```bat
python emulator\emulator.py wsl
powershell -ExecutionPolicy Bypass -File emulator\launch_wsl.ps1 -Recording vga_testcard
```

首次启动若缺少 PyQt5 / 中文字体/Pillow，启动脚本会自动尝试安装（可通过 `--no-install` 关闭，或先手动执行 `./emulator/scripts/install_deps.sh`）。指定发行版可设置环境变量 `WSL_DISTRO=Ubuntu` 或传递 `-Distro Ubuntu`。

### Linux / WSL 终端内启动

```sh
# 一键启动（自动检查 DISPLAY 与依赖）
./emulator/launch.sh

# 仅安装原生 GUI 依赖（PyQt5 / Pillow / Noto CJK 字体 / Verilator）
./emulator/scripts/install_deps.sh

# 启动指定录像并定位到第 2 秒附近（cycle 600000）
python3 emulator/emulator.py gui --recording vga_testcard --cycle 600000

# 环境诊断 / 工具链检查
python3 emulator/emulator.py doctor
```

在 WSL 内直接执行时，若未设置 `DISPLAY` 但检测到 WSLg 的 `/tmp/.X11-unix/X0`，脚本会自动设置 `DISPLAY=:0`。原生 GUI 不占用任何 TCP 端口。

## CLI 命令

`emulator/emulator.py` 的 `run` / `rebuild` / `list` 由 `emulator/emulator_cli.py` 实现：

```sh
python3 emulator/emulator.py gui [--recording ID] [--cycle N] [--theme dark|light]
python3 emulator/emulator.py run --preset vga_testcard --name my_run --force
python3 emulator/emulator.py run --preset changwei --name changwei_boot
python3 emulator/emulator.py run --preset msdos622 --name dos_boot
python3 emulator/emulator.py run --preset post --name seabios_post
python3 emulator/emulator.py run --tb tb/device/vga/vga_testcard_emulator_tb.sv \
  --plusarg MAX_CYCLES=1680000 --cps 300000 --fps 12 --name my_card
python3 emulator/emulator.py rebuild emulator/runs/job_... --name my_rec --cps 1000000
python3 emulator/emulator.py list
python3 emulator/emulator.py doctor
python3 emulator/emulator.py wsl [--distro Ubuntu]   # Windows 主机专用
```

SoC presets load `bios/seabios/out/bios.bin` and
`bios/seabios/out/vgabios.bin` by default. Build the SD-aware system BIOS with
`sh scripts/build_openx86_sd_bios.sh` in WSL. This uses the local
`bios/seabios` Git checkout and its `openx86-seabios.config`. The BIOS
exposes a 2880-sector, 80/2/18 ATA image as drive A: for DOS boot. Other
geometries remain hard disks. The existing VGA BIOS is retained when present.
The template accepts `+BIOS_BIN`, `+VGABIOS_BIN` and `+SD_IMAGE` overrides.
or override `BIOS_BIN` and `VGABIOS_BIN` in the launcher. The template accepts
`SD_IMAGE` as an explicit path. The Changwei and DOS presets supply their
respective disk images. Recordings include VGA frames and the UART stream.

To run without the GUI, use the same testbenches with the Verilator runner
from the repository root.

```sh
./scripts/sim_tb_verilator.sh --tb tb/soc/changwei_tb.sv
./scripts/sim_tb_verilator.sh --tb tb/soc/msdos622_tb.sv -- +MAX_CYCLES=100000000
./scripts/sim_tb_verilator.sh --tb tb/soc/tpl_tb.sv -- +SD_IMAGE=images/disk/changwei/changwei.bin
```

`./emulator/launch.sh [doctor|list|run|rebuild|gui] [参数...]` 同样支持上述子命令；默认子命令为 `gui`。

## 快捷键

| 按键 | 功能 |
| --- | --- |
| `Space` / `K` | 播放 / 暂停 |
| `[` / `]` | 上一周期 / 下一周期 |
| `←` / `→` | 上一秒 / 下一秒 |
| `Shift+←` / `Shift+→` | 上一帧 / 下一帧 |
| `Ctrl+←` / `Ctrl+→` | 后退 / 前进 10 秒 |
| `Home` / `End` | 起点 / 终点 |
| `0`–`9` | 跳到第 N 秒 |
| `J` / `L` | 快退 / 快进 1 秒 |
| `↑` / `↓` | 播放速度 ×2 / ÷2 |
| `F11` | VGA 监视器全屏 |
| `Ctrl+R` / `Ctrl+B` | 运行测试台 / 重建录像 |
| `Ctrl+F` | 搜索当前标签内容 |
| `Ctrl+1`…`Ctrl+6` | 切换详情标签 |
| `Ctrl+,` / `F1` | 偏好设置 / 快捷键列表 |
| `F2` | 重命名所选录像（录像库） |
| `Del` / `Backspace` | 删除所选录像，或取消排队 / 移除失败任务 |
| `Ctrl` / `Shift` + 点击 | 多选录像库条目 |
| `Ctrl+A` | 全选录像库条目 |

## 目录结构

```text
emulator/
├── README.md
├── emulator.py       # CLI 入口：gui / run / rebuild / list / doctor / wsl
├── emulator_cli.py          # run / rebuild / list 命令实现
├── backend.py               # Verilator 仿真调度、VGA 帧重建、manifest 与 PNG/GIF/MP4 编码
├── config.ini               # 全部原生配置（[paths] records_dir + [settings] 主题/字体/几何/收藏等）
├── records/                 # 默认录像保存目录（可用 config.ini 或偏好设置修改）
├── runs/                    # 仿真工作目录（自动生成，可忽略）
├── core.py                  # backend 桥接、JobQueue 任务队列与进度、录像重命名/删除、INI 设置、帧缓存、WSL/显示诊断
├── testbenches.json         # 预设注册表
├── rtl/                     # emu_trace_pkg.sv 与 emu_vga_recorder.sv
├── tb/                      # 兼容的系统级测试台与录制辅助文件
├── ui/
│   ├── theme.py             # 浅色经典/深色经典 Fusion 调色板与克制 QSS、事件配色、任务状态配色
│   ├── widgets.py           # VGA 监视器、时间轴、胶片条、录像库委托（含任务动画/进度条）、日志高亮、通知
│   ├── dialogs.py           # 运行启动器、重建、重命名、偏好、快捷键、环境诊断对话框
│   └── main_window.py       # 主窗口与播放引擎
├── launch.sh                # Linux/WSL 原生启动器（自动探测 DISPLAY 与依赖）
├── launch_wsl.bat           # Windows 双击启动器（通过 WSL 打开原生 GUI）
├── launch_wsl.ps1           # PowerShell 启动器（支持 -Distro / -Recording / -Theme）
└── scripts/
    └── install_deps.sh      # PyQt5 / Pillow / Noto CJK 字体 / Verilator 安装脚本
```

原生版 MP4 导出优先使用 `ffmpeg`（PATH 或 `imageio-ffmpeg` 内置静态二进制），无 ffmpeg 时回退 OpenCV `mp4v`。

## 故障排查

- **双击 `launch_wsl.bat` 后提示无 DISPLAY**：确认 Windows 11 已安装 WSLg（执行 `wsl --update`），或在 WSL 内启动 VcXsrv / Xvfb 并设置 `DISPLAY`。
- **中文显示为方框**：WSL 缺少中文字体，执行 `./emulator/scripts/install_deps.sh` 安装 `fonts-noto-cjk`。
- **提示 PyQt5 缺失**：执行 `./emulator/scripts/install_deps.sh`（或 `launch.sh --install`）。
- **能回放但无法运行新仿真**：需安装 Verilator 5.x 与 `build-essential`，执行 `python3 emulator/emulator.py doctor` 查看详细诊断。
- **生成录像缺少 MP4**：安装 `ffmpeg` 或执行 `./emulator/scripts/install_deps.sh`（自动安装 `imageio-ffmpeg`），再用 `rebuild` 重新生成原有录像；历史录像不会自动补生成 MP4。
- **后台任务与队列说明**：`后台运行` 指关闭启动器对话框后任务继续；可连续提交多个测试台，队列在当前原生进程内按顺序逐个执行（同一时刻只有一个 Verilator 任务，与后端契约一致）；主窗口关闭时运行中的仿真与排队任务会随进程退出。
