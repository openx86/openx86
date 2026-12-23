# Emulator Studio — VGA 实时预览与仿真回放

`emulator/` 是 OpenX86 的仿真预览与回放工作台。运行期间可单向查看已完成的 VGA 帧，结束后按周期回放 VGA、UART 和 PS/2 输入记录。工作台通过 Verilator 运行接入轻量采集协议的 SystemVerilog testbench，重建 VGA 帧，生成仿真状态时间线，并在带 GUI 的本地 Web 工作台中回放、逐秒拖动、查看对应 cycle 与详细运行信息，同时输出 MP4/GIF 录像。

![SeaBIOS POST 回放界面](docs/screenshot-seabios.png)

![VGA 测试卡回放界面](docs/screenshot-testcard.png)

当前提供以下预设；仓库附带两条历史演示录像：

| 录像 | Testbench | 内容 |
| --- | --- | --- |
| `seabios_post` | `emulator/tb/seabios_post_tb.sv` | SeaBIOS POST 检查，记录 SoC 实际 VGA 和 UART 输出；固件未输出 VGA 时画面可能为空 |
| `freedos_boot` | `emulator/tb/freedos_boot_tb.sv` | FreeDOS 启动和 PS/2 按键记录；缺少 COMMAND.COM 时使用测试回退 |
| `changwei_boot` | `emulator/tb/changwei_boot_tb.sv` | 从软盘启动 `changwei.bin`，检查 `www.changwei.me` 并录制完整的 SoC VGA 画面 |
| `vga_testcard` | `emulator/tbs/vga_testcard_emulator_tb.sv` | 独立的 `vga_graphics_adapter` 动态测试卡（RGB332 测试卡、四相换色）；不依赖 CPU/BIOS，用于验证“换一个 testbench 也能接入同一套录制与回放” |

## 亮点

- **通用 testbench 输入**：内置预设选择，也可直接填写仓库内任意 `.sv` 路径与 `top`、`+KEY=VALUE`，后端统一调用 `scripts/sim_tb_verilator.sh`。
- **VGA 画面与录像**：`emu_vga_recorder` 从 VGA 引脚/像素流重建完整 640×480 帧，按画面变化去重保存；后端输出 PNG 帧、MP4（OpenCV `mp4v`）、GIF 预览、海报。
- **秒级进度条**：时间轴以整数秒为刻度，拖动/点击自动吸附最近的整秒并暂停，显示该秒对应的 `cycle = 秒数 × cycles_per_second` 以及该秒的 cycle 区间；播放时底部气泡实时显示 `第 N 秒 · cycle X`。
- **详细信息 GUI**：
  - 当前时刻卡片：整秒、对应 cycle、本秒范围、当前画面帧、总时长/总周期；
  - 状态快照卡片：展示测试台提供的 `INFO` 字段；历史录像仍可显示其 CPU 状态快照；
  - 事件时间线、关键里程碑、VGA 帧列表、关键帧胶片条；
  - UART 终端（只显示当前回放 cycle 之前收到的字节，含光标与行记录）；
  - 仿真日志查看器（PASS/TRACE/告警着色）；
  - 运行详情、Plusargs、告警、输出下载与工具链信息。
- **一键运行新仿真**：GUI 内弹出启动器，选择预设或自定义 TB，编辑 cps/fps/plusargs，查看阶段进度与运行中的 VGA 帧，完成后直接打开回放；支持后台运行。
- **无需前端构建**：后端仅用 Python 标准库起本地 HTTP 服务，前端零 npm 依赖；Windows 主机后端自动通过 `wsl.exe` 在 WSL 内运行 Verilator。

## 快速开始

环境前提：

- 仓库内 `rtl/` 与 `scripts/` 完整；SeaBIOS 演示需要 `artifacts/seabios/bios.bin`（`./scripts/fetch_build_seabios.sh` 生成，仓库可能已有）。
- Windows：WSL2 内安装 Verilator 5.x（CI 固定 v5.046，本地 5.032 已验证）、`python3`、`make`、`g++`；宿主机 Python 3.10+。
- Linux/macOS：直接在本机运行，需要 `verilator`、`bash`、`python3`。
- Python 包：`Pillow`（PNG/GIF/海报）、`opencv-python` + `numpy`（MP4 导出，可选；缺失时只跳过 MP4）。

```sh
# 启动 GUI（自动打开默认浏览器；服务器先探测 WSL/Verilator）
python emulator/emulator.py gui
# http://127.0.0.1:8765/
```

打开即可回放随仓库附带的 `seabios_post` 与 `vga_testcard` 录像，无需等待编译。

重新录制演示（会覆盖已有录像）：

```sh
# SeaBIOS POST：完成检查后至少采集一个完整 VGA 帧
python emulator/emulator.py run --preset seabios_post --name seabios_post --force

# 软盘启动：先在 WSL 构建 BIOS，并用 NASM 生成缺失的启动镜像
# SEABIOS_BOOT_PROFILE=floppy SEABIOS_OUT_DIR=artifacts/seabios-changwei ./scripts/fetch_build_seabios.sh
# mkdir -p artifacts/changwei
# nasm -f bin emulator/assets/changwei_boot.asm -o artifacts/changwei/changwei.bin
python emulator/emulator.py run --preset changwei_boot --name changwei_boot

# VGA 测试卡：1,680,000 cycles，1 s = 300,000 cycles → 5.600 s，整秒 0..5
python emulator/emulator.py run --preset vga_testcard --name vga_testcard --force
```

其他命令：

```sh
python emulator/emulator.py list
python emulator/emulator.py run --tb emulator/tbs/vga_testcard_emulator_tb.sv \
  --plusarg MAX_CYCLES=1680000 --cps 300000 --fps 12 --name my_card
python emulator/emulator.py rebuild emulator/runs/<run_dir> --name my_recording --cps 1000000 --fps 12
python emulator/emulator.py gui --port 8765 --no-browser
```

`run` 在 Windows 上自动执行等价于以下 WSL 命令（仓库路径自动通过 `wslpath` 解析）：

```sh
wsl.exe -e bash -lc 'cd /mnt/d/.../openx86 && ./scripts/sim_tb_verilator.sh --tb <tb> --top <top> -- +K=V ... +EMU_RUN_DIR=emulator/runs/<job_id>'
```

## GUI 使用说明

| 区域 | 说明 |
| --- | --- |
| 顶部栏 | 录像选择（标题/时长/判定）、PASS/FAIL 标识、后台任务胶囊、刷新、运行测试台 |
| VGA 监视器 | 640×480 画布（扫描线/边缘暗角仅作展示），HUD 显示分辨率、帧号、`T+ 秒` 与当前 cycle |
| 回放时刻卡片 | 大号整秒数、`对应 CYCLE`、本秒 cycle 范围、当前画面帧信息、总时长/总周期 |
| 状态快照卡片 | 该时刻之前最近的周期采样快照（CPU 寄存器等；内部可滚动） |
| 时间轴 | 整秒刻度标签 + 分段轨道 + 事件标记 + 播放头；拖动/点击吸附整秒；点击标记精确跳到事件 cycle |
| 播放控制 | 播放/暂停、上一整秒/下一整秒、0.5×/1×/2×、当前整秒/总秒数 |
| 关键帧胶片条 | 每个唯一画面一个缩略图；点击跳到该画面开始生效的 cycle |
| 概览 | 执行摘要、关键里程碑（点击定位）、VGA 帧表（点击定位）、时序告警 |
| 事件时间线 | 所有标记 + 自动生成的 VGA 画面更新事件，按 cycle 排序；当前秒与最近事件高亮 |
| UART 终端 | 仅显示当前回放 cycle 之前收到的字节；右侧行记录可点击定位；无 UART 的 TB 显示空态 |
| 仿真日志 | 已保存的 `sim.log`，对 PASS/FAIL/TRACE/emulator/g++ 日志着色 |
| 右侧输出栏 | 海报、MP4/GIF/海报/日志下载、时间与 VGA 规格、TB/Top/Plusargs/告警/说明 |

快捷键（焦点不在输入框且弹窗关闭时）：`Space` 播放/暂停；`←`/`→` 按整秒步进；`Home`/`End` 跳到起点/终点；`Esc` 关闭弹窗。

运行期间可在任务面板查看最新完整 VGA 帧。UART 输入和 PS/2 按键事件记录在事件时间线，UART 输出按字节周期回放；没有输入时界面显示为空。

### 秒与 cycle 的换算

时间轴使用**回放时间基准** `cycles_per_second`（cps，运行时可在启动器修改）：

```text
第 N 秒起点 cycle = N × cps
第 N 秒范围      = [N × cps, min(total_cycles, (N+1) × cps − 1)]
播放头 cycle(t)  = clamp(t × cps, 0, total_cycles)
```

- 例如 SeaBIOS 演示 `cps = 1,000,000`：第 3 秒 → cycle `3,000,000`，本秒范围 `3,000,000 – 3,999,999`，总周期 `5,000,000`，整秒刻度 `0..5`。
- cps 是回放/录像时间映射，不等同于 CPU 时钟；CPU 时钟（本设计 100 MHz）单独在“运行详情/规格”中显示。
- 精确总时长可能不是整数秒（如 `5.6 s`）：整秒刻度 `0..5` 仍可拖动，末端余下的 0.6 s 由播放或 `End` 到达；`第 5 秒` 的范围显示为 `1,500,000 – 1,680,000`。
- 拖动时吸附最近的整秒；播放时在秒内连续推进，大号整秒每秒跳变，cycle 和气泡持续更新。
- URL 支持深链定位，例如 `#rec=seabios_post&sec=3`，或精确 `#rec=seabios_post&sec=1&cycle=146091`、`&tab=uart`。

### 在 GUI 中运行 Testbench

1. 点击右上角“运行测试台”。
2. 选择预设（SeaBIOS POST / FreeDOS / Changwei Floppy Boot / VGA 动态测试卡）或“自定义 Testbench 路径…”，填写仓库相对 `.sv` 路径、Top Module（留空则取文件名）。
3. 设置录像名称、回放时间基准（cycles/秒）与 MP4 帧率（1–60）。
4. 编辑 Plusargs 行（预设参数名只读、值可改；可移除/添加）。
5. 提交后弹窗切换为任务面板：阶段条、已用时间、实时日志尾部；可“后台运行”，顶部出现任务胶囊。
6. 成功后出现“打开回放”，自动刷新录像列表；失败会显示错误摘要与日志尾部，并可“返回修改”。

## 接入任意 Testbench

只要 testbench 在 `emulator/` 以外也能按普通 CI 方式编译，并满足下面两点，即可被本 GUI 录制：

1. `import emu_trace_pkg::*;`，调用 `emu_trace_open/emu_mark/emu_info/emu_uart/emu_finish`（时间线、状态、UART、结果）。
2. 实例化 `emu_vga_recorder` 并接入 VGA 像素流/帧结束/同步信号（VGA 帧重建与去重）。

`scripts/sim_tb_verilator.sh` 在 `TB` 路径以 `emulator/` 开头时会自动把 `emulator/rtl/*_pkg.sv` 与其余 `emulator/rtl/*.sv` 加入 Verilator 编译列表；普通 `tb/` 用例不受影响。

该脚本默认将成功的编译结果缓存到 `build/verilator_tb_cache/`，重复运行时可复用；源文件、构建配置或工具链变化会使缓存失效，运行时 plusargs 不影响缓存。可通过 `--rebuild` 强制重新编译，或设置 `VERILATOR_TB_CACHE_DIR` 指定缓存目录。为确保外部依赖不会被遗漏，设置 `VERILATOR_TB_BUILD_ARGS` 时会暂时禁用缓存。删除缓存目录即可释放空间。

### 最小接入片段

```systemverilog
module my_emulator_tb;
    import emu_trace_pkg::*;

    localparam int LP_CLOCK_HZ = 100000000;
    logic clk, rst_n;
    // ... 你的 DUT 产生 VGA 像素流：valid/x/y/r/g/b(frame_end 与同步信号见下)

    emu_vga_recorder #(.P_FRAME_W(640), .P_FRAME_H(480)) u_vga_recorder (
        .i_pix_valid        (pix_valid),
        .i_pix_x            (pix_x),          // [9:0]
        .i_pix_y            (pix_y),          // [9:0]
        .i_pix_r            (vga_r),          // [3:0] RGB444
        .i_pix_g            (vga_g),
        .i_pix_b            (vga_b),
        .i_frame_end        (frame_end),      // 最后一个 blanking cycle 的单周期脉冲
        .i_hsync            (vga_hsync),
        .i_vsync            (vga_vsync),
        .o_completed_frames (completed_frames),
        .o_saved_frames     (saved_frames),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    initial begin
        emu_trace_open("my_emulator_tb", LP_CLOCK_HZ, 640, 480);
        // 复位、运行 ...
        emu_mark(cycle, "milestone", "Something happened", "detail text");
        emu_info(cycle, "pc", "f000:0000fff0");     // 任意 key/value 进入状态快照
        emu_info(cycle, "my_signal", "deadbeef");
        emu_uart(cycle, 8'h41);                    // UART 字节（按 cycle 回放）
        emu_trace_flush();                         // 每次快照结束
        emu_finish(cycle, "PASS", "summary text");
        $display("PASS my_emulator_tb ...");
        $finish;
    end
endmodule
```

运行器会传入 `+EMU_RUN_DIR=emulator/runs/<job_id>`（目录已预先创建，含 `frames/`）。请保持输出目录为空目录，不要覆盖该 plusarg。

### 采集协议（文件）

`<run_dir>/trace.log`（TAB 分隔，`emu_trace_pkg` 自动写出）：

```text
META    tb               my_emulator_tb
META    clock_hz         100000000
META    frame_width      640
META    frame_height     480
META    pixel_format     rgb444
MARK    <cycle> <kind> <title> <detail>       # kind: system/milestone/checkpoint/frame/...
INFO    <cycle> <key> <value>                 # 同一 cycle 的多行合并为一个快照
UART    <cycle> <2-hex-digit byte>
RUN     <total_cycles> PASS <summary>
```

`<run_dir>/frames.log`（`emu_vga_recorder` 自动写出）：

```text
FRAME <no> <end_cycle> <changed|unchanged> <file|-> <hsync_falls> <vsync_falls> <pixels> <period_cycles>
```

`<run_dir>/frames/vga_XXXX.hex` 为 640×480 行、每行 3 位十六进制 RGB444 像素（由 `$writememh` 写出）。后端生成录像时会转成 PNG 并按画面去重，高级后可清理 `emulator/runs/`（已加入 `.gitignore`）。

### 预设注册表

`emulator/testbenches.json` 描述内置 TB 的显示名、路径、Top、默认 cps/fps、默认 Plusargs、`clock_hz` 与可选的 `vga_timing` 期望值（帧周期/HSYNC/VSYNC/最少帧数）。后端在 `vga_timing` 存在时会校验并写入告警（不阻断 PASS），同时在录像“概览/输出栏”显示告警。

## 输出与目录结构

```text
emulator/
├── README.md
├── emulator.py              # CLI 入口：gui / run / rebuild / list
├── backend.py               # 运行器、trace/frames 解析、PNG/GIF/MP4、manifest
├── server.py                # 本地 HTTP + JSON API + 静态文件
├── testbenches.json         # 测试台预设注册表
├── gui/
│   ├── index.html           # 单页 GUI
│   ├── styles.css           # 深色“播出控制台”主题
│   └── app.js               # 播放/拖动/时间轴/详情/启动器
├── rtl/
│   ├── emu_trace_pkg.sv     # TAB 分隔 trace 协议
│   └── emu_vga_recorder.sv  # 可复用 VGA 帧重建/去重/落盘
├── tbs/
│   └── vga_testcard_emulator_tb.sv
├── recordings/              # 已完成录像（随仓库提供演示；manifest 可重建 GUI）
│   ├── seabios_post/
│   └── vga_testcard/
└── runs/                    # 仿真工作目录（.gitignore）
    └── job_.../{sim.log, trace.log, frames.log, frames/*.hex}
```

单个录像目录：

```text
recordings/<id>/
├── manifest.json            # 完整时间线：frames/events/states/uart/seconds/run/hardware/timebase/outputs
├── frames/vga_0000.png ...  # 去重后的唯一 VGA 画面
├── poster.png               # 时间轴末端海报帧
├── preview.gif              # 按画面变化点合成的预览动画
├── video.mp4                # 按 fps 采样时间线编码（OpenCV mp4v）
└── sim.log                  # 仿真日志副本（用于 GUI 日志标签与下载）
```

HTTP API（由 `server.py` 提供，默认仅监听 `127.0.0.1`）：

- `GET /api/state`：录像摘要、测试台注册表、工具链探测、当前活动任务
- `GET /api/recordings/<id>`：完整 manifest
- `GET /recordings/<id>/<file>`：帧 PNG、MP4、GIF、海报、`sim.log`
- `POST /api/run`：`{tb, top?, name?, cycles_per_second, video_fps, plusargs}`；同一时刻只允许一个任务（冲突返回 409 + `active_job_id`）
- `GET /api/jobs/<job_id>`：阶段/阶段索引、耗时、日志尾部、结果摘要或错误

## 说明与边界

- **MP4 编码**：使用 OpenCV 内置 FFmpeg 的 `mp4v`（MPEG-4 Part 2）。若 OpenCV 的 `mp4v` 不可用或未安装 `opencv-python`，仍会生成 PNG/GIF/海报，并在 manifest 中记录告警。GUI 内回放不依赖浏览器对 MP4 编码的支持（直接播放 PNG 帧）；下载的 MP4 可用系统播放器/VLC 等打开。
- **帧与时间轴的映射**：录制器只在帧边界捕获完整画面；回放时按帧的扫描区间起点 `start_cycle = 完成 cycle − 帧周期` 映射，第 0 帧从 cycle 0 起显示，后续帧在各自 `start_cycle` 处切换，实际完成 cycle 记录在 manifest/帧列表/胶片条中。若某个录像尚未产生任何完整帧（理论上不会通过后端构建），画布显示 `NO SIGNAL` 空态。
- **画面来源**：活动启动测试只采集 SoC 实际 VGA 输出，不将 UART 文本代写到显存；历史演示录像可能包含旧版测试台的合成画面。
- **WSL/端口**：Windows 下要求 WSL 内 Verilator 可用；默认端口被占用时自动顺序尝试后续端口。仅绑定回环地址，无鉴权，供本机使用。
- **验证记录**：`emulator/rtl` 与两个 TB 已用 WSL 内 Verilator 5.032 + `scripts/sim_tb_verilator.sh` 无告警编译运行通过；后端构建、MP4 可解码性、GUI 启动、时间轴拖动/播放/键盘步进、标签页、启动器运行新仿真（`vga_testcard` 由 GUI 端到端生成）与失败提示均已验证。

## 修改的文件

- 新增整个 `emulator/` 目录（见上）。
- `scripts/sim_tb_verilator.sh`：仅新增 `emulator/*` testbench 自动追加 `emulator/rtl` 源码的分支；其他 TB 构建路径不变（该 9 行挂接已包含在仓库提交中）。
- `.gitignore`：新增忽略 `emulator/runs/`，保留 `emulator/recordings/` 以随仓库提供演示回放。
- 随仓库提供 `emulator/recordings/seabios_post/` 与 `emulator/recordings/vga_testcard/` 两份可直接回放的演示录像。
