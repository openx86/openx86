# OpenX86 — Agent Rules

**Scope:** synthesizable `rtl/**/*.sv` and testbenches `tb/**/*.sv`.

**SystemVerilog header:** begin every `*.sv` with this license and metadata.

```systemverilog
// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : <filename>.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Overview    : <concise module description>
//  Description : <detail function, internal logic, datapath, FSM (states/transitions/reset), protocol (handshake/backpressure/arbitration), and timing (latency/throughput/pipeline/CDC). For execution units, explain semantics using the corresponding Intel Intrinsics Guide entry (operand layout, element width, rounding/saturation/masking, exception flags, equivalent intrinsic).>
// ============================================================================
```

**Ports and formatting:** use `logic` ports with `i_`/`o_`/`b_` prefixes. PHY ports use `{dir}_{module}_phy_{name}`. Place `clk`, `rst_n` last. Use one port or connection per line, align declaration columns and related assignment operators, and use widths such as `[31: 0]`. Format connections as `.port_name (signal)` and align opening parentheses within each instantiation.

**Internals:** use `logic` instead of `reg`. Declare each continuously driven signal and drive it with a single `assign`. In `rtl/cpu/pipeline/stage_2_dec/`, `wire logic x = expr;` is also permitted. A declaration such as `logic x = expr;` initializes once and must not be used for combinational logic.

**Naming:** use `P_*` for parameters, `LP_*` for localparams, `<n>_state_t` for FSM types, `<n>_state` / `<n>_state_n` for state registers, and `*_n` for active-low signals. Use `typedef enum logic [...]` for FSMs.

**Synthesizability:** use `always_ff` with `<=` and `always_comb` with `=`, defaults and complete branches. Avoid `initial` behavior (ROM initialization wrappers require review), timing controls, `force`, procedural assign/deassign, DPI and ad hoc gated clocks. Prefer clock enables. Use sized literals and width-safe operations with explicit signedness where needed.

**Reset and CDC:** use active-low `rst_n` and `always_ff @(posedge clk or negedge rst_n)` for resettable state. Reset all architectural state; avoid resetting pure datapath unless needed and documented. Use approved synchronizers with at least two flops for single bits and handshakes, FIFOs or Gray coding for multi-bit CDC. Avoid deep combinational logic on asynchronous inputs.

**Files and layering:** use one main module per RTL file, with matching filename; wrapper exceptions require review. Put shared definitions in `rtl/common/` or `include/` and include packages explicitly. `rtl/device/` contains CPU-bus controllers. `rtl/peripheral/` contains PHY/protocol logic without direct CPU-bus access. Add a controller and bus decode for new bus-visible logic. Map devices in `rtl/bus_controller.sv` or the designated top.

**Testbenches:** mirror the RTL directory structure under `tb/` and name each file `{module_name}_tb.sv` using the exact RTL module name. Each RTL module should have a TB. Keep non-synthesizable test logic in `tb/`, use deterministic startup and reset, and continuously assign bus strobes and decodes.

**Quality:** lint and run relevant TB regressions. Avoid meaningful new synthesis warnings and add assertions for invariants.

**Verification on Windows:** run all lint and simulation inside WSL using `wsl.exe -e bash -lc "cd /mnt/d/GitHub/openx86/openx86 && <cmd>"`. Use Verilator 5.x, Python 3, make and g++. Run long jobs in the background.

- Lint with `./scripts/verilator_lint.sh`; it collects RTL automatically.
- Run one TB with `./scripts/sim_tb_verilator.sh --tb tb/<path>/<name>_tb.sv [--top MODULE] [-- +PLUSARGS...]`.
- Run regressions with `./scripts/test_cpu.sh` and register new TBs in `sim/filelists/ci_verilator_tbs.txt`.
- Print `PASS` at the start of a line or `<name>_tb PASS`, then call `$finish`. The runner rejects FAIL, %Error, %Fatal and Assertion failed.
- SoC boot TBs require SeaBIOS and FreeDOS artifacts. See `scripts/fetch_build_seabios.sh`, `scripts/build_openx86_dos_bios.py` and `scripts/fetch_freedos_img.sh`. FreeDOS is active; Win95 boot is paused.

**Source hygiene:** use LF for `*.sh`; keep at most one blank line between logical sections and one trailing newline. Do not insert blank lines within port lists, assignments or case items. Chinese is allowed in comments only in `*.sv` and `*.sh`. Keep identifiers, strings, directives, commands and paths in English.
