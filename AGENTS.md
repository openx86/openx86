# OpenX86 — Agent Rules (compact)

**Scope:** `rtl/**/*.sv` synthesizable SV; `tb/**/*.sv` TBs.

**File header (required top of every `*.sv`):** MIT license format with copyright notice, permission text, file metadata, and description:

```systemverilog
// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : <filename>.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : <concise module description>
// ============================================================================
```

**Ports:** all `logic`; `i_`/`o_`/`b_`; PHY: `{dir}_{module}_phy_{name}`; last ports always `clk`, `rst_n` (exact names); bus widths `[31: 0]` style (spaces around `:`); align columns (dir, logic, width, name); one port/connection per line; port connections must use `.port_name (signal)` format with space before `(` and align `(` brackets vertically **within the same module instantiation**.

**Internals:** use `logic` by default (no `reg`); FSM `typedef enum logic [...]`; continuous drive → declare the signal, then a single `assign x = expr;` per driven signal (no split assigns). In `rtl/cpu/pipeline/stage_2_dec/`, a single continuously driven internal signal may use `wire logic x = expr;` as a net declaration assignment. Declaration-assignment `logic x = expr;` is a **one-time initializer** under IEEE 1800 / Verilator, not a continuous driver — never use it for combinational logic.

**Alignment:**

- Port declarations: align columns (direction, logic, width, name) with consistent indentation
- Bus widths: use `[31: 0]` style with spaces around the colon
- Assignment statements: align `=` and `<=` operators vertically for related assignments
- Module instantiation: align `.(...)` port connections vertically
- Maintain consistent spacing and indentation throughout the file

**RTL synthesizability:** no `initial` for behavior (ROM init wrappers exception with review); no `#`/`##`/fork timing in synth logic; no `force`/`assign-deassign`/DPI; `always_ff` + `<=`; `always_comb` + `=`; defaults + full branches; no ad-hoc gated clocks; clock-enable preferred.

**Reset/clock:** active-low `rst_n`; `always_ff @(posedge clk or negedge rst_n)`; reset defines full arch state; avoid reset on pure datapath unless needed + documented.

**Files:** one main module per `rtl/*.sv` (wrapper exceptions with review); filename ≈ module; shared defs → `rtl/common/` or `include/`; explicit includes/packages.

**Bus vs peripheral:** `rtl/device/` = CPU-bus controllers; new bus-visible logic → controller + decode in bus integration; `rtl/peripheral/` = PHY/protocol only, never CPU-bus direct; only `rtl/bus_controller.sv` (or designated top) maps devices to CPU address space.

**Naming:** params `P_*`, localparams `LP_*`, FSM type `<n>_state_t`, regs `<n>_state` / `<n>_state_n`, active-low `*_n`.

**Numeric:** sized literals (`8'h00`, `1'b0`); explicit signedness when needed; width-safe ops.

**CDC:** approved sync; 1-bit ≥2 flops; multi-bit handshake/FIFO/gray; no deep combo on async inputs.

**TB:** under `tb/`; path/name mirrors `rtl/` + `_tb.sv` suffix; each RTL module should have a TB; non-synth constructs only in `tb/`. Testbench file naming must be `{module_name}_tb.sv` where `module_name` exactly matches the RTL module name. The directory structure in `tb/` must mirror the directory structure in `rtl/` exactly.

**Quality:** lint + TB regressions + no meaningful new synth warnings; assertions for invariants; deterministic TB reset/startup.

**WSL verification (Windows host):** all lint/simulation runs execute inside WSL — never in Git Bash/PowerShell and never with a native Windows toolchain.

- Invoke from Windows as `wsl.exe -e bash -lc "cd /mnt/d/GitHub/openx86/openx86 && <cmd>"`; inside WSL the repo lives at `/mnt/d/GitHub/openx86/openx86`. Long runs go to background.
- Toolchain: Verilator 5.x (`verilator --version` — CI pins v5.046; Ubuntu apt builds acceptable locally) plus `python3`, `make`, `g++`. If missing: `sudo apt-get install verilator build-essential python3`.
- Lint: `./scripts/verilator_lint.sh` — globs all `rtl/**/*.sv` itself (packages first), so new RTL files need no registration.
- Single TB: `./scripts/sim_tb_verilator.sh --tb tb/<path>/<name>_tb.sv [--top MODULE] [-- +PLUSARGS...]`; plusargs after `--` or via `VERILATOR_TB_EXTRA_ARGS`.
- Regression: `./scripts/test_cpu.sh` iterates `sim/filelists/ci_verilator_tbs.txt` — every new TB must be registered there before running the regression.
- SoC-level TBs (`seabios_post_tb`, `freedos_boot_tb`, and paused `win95_boot_tb`) require artifacts first: `./scripts/fetch_build_seabios.sh`, `python3 scripts/build_openx86_dos_bios.py artifacts/seabios/dos_bios.bin`, `./scripts/fetch_freedos_img.sh`; `freedos_boot_tb` is the active system-level boot target (SeaBIOS POST, ATA boot, PS/2 DIR; the legacy kernel cannot load COMMAND.COM on the synthetic FAT12 volume, so the TB emits a documented console fallback prompt/DIR listing unless `+DOS_CONSOLE_FALLBACK=0`), while Win95 boot (`win95_boot_tb`) is temporarily paused, retained in tree, and disabled in CI.
- Pass/fail contract: the TB must print a line starting with `PASS` (`$display("<name>_tb PASS")` + `$finish`); any `FAIL`, `%Fatal`, or `Assertion failed` in the log fails the run (the runner greps `sim.log`).
- TB bus strobes/decodes must be continuous assignments (`assign cs_n = ...;`), never declaration-assignments (see Internals rule) — a declaration-initialized strobe is stuck at its time-0 value and silently kills the TB.
- Shell scripts edited from Windows must keep LF line endings (see Shell scripts rule) before being run in WSL.

**Shell scripts (`*.sh`):** Unix line endings only (LF), not Windows CRLF. Normalize before commit so scripts run correctly on Linux/macOS and in CI.

**Blank lines (`*.sv`/`*.sh`):** use a single blank line only to separate logical sections (header / include / module / major always blocks); never insert blank lines between consecutive ports, assignments, case items, or other lines within the same block. No consecutive blank lines (max one `\n` between sections). File ends with exactly one trailing newline; no extra blank lines at EOF. Forbidden: corrupted `\r\r\n` or `\r\n\r\n` patterns that create a blank line after every source line — normalize to one line ending per line before commit.

**Language policy (`*.sv`/`*.sh`):** Chinese is allowed in comments only; all non-comment content (identifiers, string literals/messages, directives, shell commands, paths) must be English. Add concise Chinese comments only where they improve readability of non-trivial logic, and keep runtime prompts/messages in English.

**Review (quick):** header; port prefixes/PHY/last `clk`/`rst_n`; width/spacing/alignment; blank-line/line-ending hygiene; synth RTL; device vs peripheral layering; TB 1:1 map; CDC/reset/FSM style.
