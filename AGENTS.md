# OpenX86 — Agent Rules

**Scope:** synthesizable `rtl/**/*.sv` and testbenches `tb/**/*.sv`.

**SystemVerilog header:** begin every project-owned `*.sv` in the formal source tree with the Apache License 2.0 notice and metadata below. Exclude generated files, third-party files and `_todo/`. Preserve third-party notices.

```systemverilog
// ============================================================================
//  Copyright (c) 2026 OpenX86
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//
// ----------------------------------------------------------------------------
//  File       : <filename>.sv
//  Author     : <author name and email>
//  Updated at : YYYY-MM-DD HH:MM:SS (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  <concise module description>
// ----------------------------------------------------------------------------
//  Description:
//  <detail function, internal logic, datapath, FSM (states/transitions/reset), protocol (handshake/backpressure/arbitration), and timing (latency/throughput/pipeline/CDC). For execution units, explain semantics using the corresponding Intel Intrinsics Guide entry (operand layout, element width, rounding/saturation/masking, exception flags, equivalent intrinsic).>
// ============================================================================
```

Use the latest Git commit timestamp for the file, converted to UTC+0. For a confirmed move, use the history of the original path. For files without history, use the current UTC time.

**Ports and formatting:** use `logic` ports with `i_`/`o_`/`b_` prefixes. PHY ports use `{dir}_{module}_phy_{name}`. Place `clk`, `rst_n` last. Use one port or connection per line, align declaration columns and related assignment operators, and use widths such as `[31: 0]`. Format connections as `.port_name (signal)` and align opening parentheses within each instantiation.

**Expression alignment:** remove redundant parentheses such as `((a == b))` when a single pair preserves precedence. Keep parentheses required for grouping, casts and function arguments. Use aligned `?:` chains for multi-level combinational selections in procedural blocks that assign the same target. Leave selection logic inside functions in its existing form. Align `?` and `:` in columns and align corresponding branch expressions. Preserve priority, defaults, widths and the original X/Z behavior of `if` conditions. Keep procedural branches with state updates or independent side effects. Align assignment operators in related statements.

**Case alignment:** for adjacent single-line case items, align the case-label colons, assignment targets, assignment operators and right-hand-side signals in columns. Align `default:` with the other labels. Preserve block case items and expression semantics.

**Internals:** use `logic` instead of `reg`. In project-owned `rtl/**/*.sv` and `tb/**/*.sv`, prefer `wire logic x = expr;` for internal signals with a single continuous driver. Keep separate `logic` and `assign` statements where merging would change semantics. Preserve port declarations and their assignments. A declaration such as `logic x = expr;` initializes once and must not be used for combinational logic.

**Naming:** use `P_*` for parameters, `LP_*` for localparams, `<n>_state_t` for FSM types, `<n>_state` / `<n>_state_n` for state registers, and `*_n` for active-low signals. Use `typedef enum logic [...]` for FSMs.

**Combinational logic and timing:** extract complex Boolean conditions and shared intermediate expressions into named `wire logic` signals with a single continuous driver. Keep each name descriptive of its meaning. Select results with an explicit `case`, `priority case` or aligned ternary chain when this improves readability. Preserve branch priority, defaults, exception flags and independent side effects. Extract complex `always_comb` conditions, including comparisons, reductions and compound expressions, into descriptive `wire logic` signals or continuous `assign` statements. Reuse existing signals and keep simple single-signal tests inline. Preserve X/Z behavior and keep conditions with procedural dependencies or loop-local indices in their original scope. Keep combinational assignments in `always_comb` where procedural dependencies require them.

**Pipeline analysis:** identify long arithmetic, normalization, shift, division and result selection paths. Comment candidate register boundaries and the data, control and exception signals that must travel together. Verify timing with synthesis and static timing analysis before claiming improvement. Changes to actual pipeline latency require coordinated valid, stall, flush and writeback handling.

**Synthesizability:** use `always_ff` with `<=` and `always_comb` with `=`, defaults and complete branches. Avoid `initial` behavior (ROM initialization wrappers require review), timing controls, `force`, procedural assign/deassign, DPI and ad hoc gated clocks. Prefer clock enables. Use sized literals and width-safe operations with explicit signedness where needed.

**Reset and CDC:** use active-low `rst_n` and `always_ff @(posedge clk or negedge rst_n)` for resettable state. Reset all architectural state; avoid resetting pure datapath unless needed and documented. Use approved synchronizers with at least two flops for single bits and handshakes, FIFOs or Gray coding for multi-bit CDC. Avoid deep combinational logic on asynchronous inputs.

**Files and layering:** use one main module per RTL file, with matching filename; wrapper exceptions require review. Put shared definitions in `rtl/common/` or `include/` and include packages explicitly. `rtl/device/` contains CPU-bus controllers. `rtl/peripheral/` contains PHY/protocol logic without direct CPU-bus access. Add a controller and bus decode for new bus-visible logic. Map devices in `rtl/bus/bus_controller.sv` or the designated top.

**Testbenches:** mirror the RTL directory structure under `tb/` and name each file `{module_name}_tb.sv` using the exact RTL module name. Each RTL module should have a TB. Keep non-synthesizable test logic in `tb/`, use deterministic startup and reset, and continuously assign bus strobes and decodes.

**Quality:** lint and run relevant TB regressions. Avoid meaningful new synthesis warnings and add assertions for invariants.

**Verification on Windows:** run all lint and simulation inside WSL using `wsl.exe -e bash -lc "cd /mnt/d/GitHub/openx86/openx86 && <cmd>"`. Use Verilator 5.x, Python 3, make and g++. Run long jobs in the background.

- Lint with `./scripts/verilator_lint.sh`; it collects RTL automatically.
- Run one TB with `./scripts/sim_tb_verilator.sh --tb tb/<path>/<name>_tb.sv [--top MODULE] [-- +PLUSARGS...]`.
- Run regressions with `./scripts/test_cpu.sh` and register new TBs in `sim/filelists/ci_verilator_tbs.txt`.
- Print `PASS` at the start of a line or `<name>_tb PASS`, then call `$finish`. The runner rejects FAIL, %Error, %Fatal and Assertion failed.
- SoC boot TBs require SeaBIOS artifacts. See `scripts/fetch_build_seabios.sh` and `scripts/build_openx86_dos_bios.py`. Win95 boot is paused.

**Source hygiene:** use LF for `*.sh`; keep at most one blank line between logical sections and one trailing newline. Do not insert blank lines within port lists, assignments or case items. Chinese is allowed in comments only in `*.sv` and `*.sh`. Keep identifiers, strings, directives, commands and paths in English.
