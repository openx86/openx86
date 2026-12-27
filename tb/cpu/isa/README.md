# CPU 指令端到端测试

每个 `isa_test_{指令}_{测试目标}_tb.sv` 通过 `cpu_core` 执行机器码，检查寄存器、标志位或内存。测试使用确定性初始状态，失败时输出向量名称并终止。共享 CPU、存储器、I/O 和中断环境位于 `isa_test_harness.svh`。

## 运行

在 WSL 中进入仓库根目录后运行单项测试。

```sh
./scripts/sim_tb_verilator.sh --tb tb/cpu/isa/isa_test_add_result_tb.sv
```

全部测试通过 `./scripts/test_cpu.sh` 运行，新增测试已加入 `sim/filelists/ci_verilator_tbs.txt`。各测试独立编译，完整回归可能耗时较长。

## 生成与维护

测试向量和预期值由 `scripts/generate_isa_tests.py` 维护。生成时需要 GNU `as` 和 `objcopy`，运行已生成的测试不需要汇编工具。

```sh
python3 scripts/generate_isa_tests.py
```

可生成共用编译入口以快速验证全部向量，避免逐个编译。此入口使用与独立测试相同的 CPU 环境和预期值。

```sh
python3 scripts/generate_isa_tests.py --verify-data /tmp/openx86-isa-verify
VERILATOR_TB_BUILD_ARGS='-j 4' ./scripts/sim_tb_verilator.sh \
  --tb /tmp/openx86-isa-verify/isa_verify_tb.sv --top isa_verify_tb \
  -- +VECTORS=/tmp/openx86-isa-verify/vectors.hex
```

`labels.txt` 按零起始向量编号记录测试名。可用 `+FIRST=N +LAST=M` 限定范围，结束编号不包含在内。

## 覆盖范围

模式 0 为实模式，模式 1 和 2 分别为保护模式的 16 位和 32 位代码段。模式 3 为带外部中断唤醒的实模式 HLT 测试。仅在适用的模式下执行特权指令。测试环境使用低地址别名和直接内存映射，未覆盖分页及完整虚拟 8086 模式切换。浮点测试采用定向输入，未穷举 IEEE 754 特殊值、舍入及异常组合。

BOUND、FXSAVE、FXRSTOR、已移除指令的非法指令异常及 x87 栈和等待异常均有定向测试。保护模式远调用和返回使用 32 位操作数，实模式另有 16 位操作数测试。测试未穷举所有编码、浮点转换和异常组合，剩余范围见 [ISA conformance review](../../../docs/isa-conformance.md)。

修改生成器后请重新生成测试，检查 CI 清单，并在 WSL 中运行 lint 和相关测试。
