# ISA conformance review

## References

The offline [Intel Intrinsics Guide](../references/intrinsics/README.md) maps
compiler intrinsics to instructions. The
[Intel SDM Volume 2](../references/intel-sdm-vol2-2024.pdf) specifies instruction
encodings, results, flags and exceptions. System behavior also depends on
SDM Volume 3. Scalar and x87 instructions often have no matching intrinsic.

The generated indexes contain 65 SSE suboperation names, 349 decoder outputs
and the current ISA test filenames. They match names only. A filename match
does not establish coverage of every encoding or behavior.

## Verification

Run the following in WSL from the repository root.

```sh
python3 scripts/generate_isa_tests.py --verify-data /tmp/openx86-isa-verify
VERILATOR_TB_BUILD_ARGS='-j 4' ./scripts/sim_tb_verilator.sh \
  --tb /tmp/openx86-isa-verify/isa_verify_tb.sv --top isa_verify_tb \
  -- +VECTORS=/tmp/openx86-isa-verify/vectors.hex
./scripts/verilator_lint.sh
./scripts/test_cpu.sh
```

The combined bench uses the same programs and checks as the generated
individual benches. It covers real mode and 16-bit and 32-bit protected
mode where applicable. The labels file maps vector numbers to test names.
The per-bench regression also includes unit and system benches. System
benches may require the boot artifacts described in AGENTS.md.

The combined run passed 5,579 vectors with Verilator 5.055. RTL lint passed
without warnings. The 109 non-generated CPU benches passed during development.
The final run repeated the combined bench and lint. The full 628-entry CI
regression was not run individually.

The SSE and x87 arithmetic benches use native x86 reference fixtures. The
following commands generate larger deterministic samples on an x86 host.

```sh
cc -O2 -msse2 -fno-fast-math -frounding-math scripts/generate_sse_reference.c -o /tmp/sse-reference
/tmp/sse-reference 1024 > /tmp/sse-reference.hex
./scripts/sim_tb_verilator.sh --tb tb/cpu/pipeline/stage_5_exu/exu_sse_tb.sv \
  -- +SSE_REFERENCE=/tmp/sse-reference.hex
cc -O2 scripts/generate_x87_reference.c -o /tmp/x87-reference
/tmp/x87-reference 1024 > /tmp/x87-reference.hex
./scripts/sim_tb_verilator.sh --tb tb/cpu/pipeline/stage_5_exu/exu_x87_alu_tb.sv \
  -- +X87_REFERENCE=/tmp/x87-reference.hex +X87_COUNT=49152
/tmp/x87-reference 324 edges > /tmp/x87-edges.hex
./scripts/sim_tb_verilator.sh --tb tb/cpu/pipeline/stage_5_exu/exu_x87_alu_tb.sv \
  -- +X87_REFERENCE=/tmp/x87-edges.hex +X87_COUNT=15552
/tmp/x87-reference 512 unmasked > /tmp/x87-unmasked.hex
./scripts/sim_tb_verilator.sh --tb tb/cpu/pipeline/stage_5_exu/exu_x87_alu_tb.sv \
  -- +X87_REFERENCE=/tmp/x87-unmasked.hex +X87_COUNT=49152
cc -O2 scripts/generate_x87_store_reference.c -o /tmp/x87-store-reference
cc -O2 scripts/generate_x87_load_reference.c -o /tmp/x87-load-reference
/tmp/x87-store-reference 1024 > /tmp/x87-store.hex
/tmp/x87-load-reference 1024 > /tmp/x87-load.hex
./scripts/sim_tb_verilator.sh --tb tb/cpu/pipeline/stage_5_exu/exu_x87_load_store_tb.sv \
  -- +X87_STORE_REFERENCE=/tmp/x87-store.hex +X87_STORE_COUNT=20480 \
  +X87_LOAD_REFERENCE=/tmp/x87-load.hex +X87_LOAD_COUNT=2048
```

## Reviewed behavior

- Rotate carry handling is tested at masked-count and operand-width boundaries.
- CMPXCHG8B checks both halves, the comparison flags and write-back on mismatch.
- BOUND checks signed bounds in 16-bit and 32-bit forms and delivers #BR.
- SSE checks comparison predicates, signed zero, rounding, MXCSR status and
  masks, reserved bits, and CR0/CR4 instruction gates.
- x87 checks arithmetic precision and rounding, stack tags and faults,
  register and memory forms, constants, comparisons, and 16-bit, 32-bit,
  64-bit and 80-bit memory transfers. Conversion tests check exception flags
  and rounding direction. Waiting instructions check pending exceptions.
- FXSAVE and FXRSTOR transfer x87, MMX, XMM and MXCSR state, check alignment,
  and reject invalid MXCSR values.

## Remaining limits

These checks do not establish complete architectural conformance. Unsupported
x87 encodings currently raise #UD. Some of those encodings are valid
instructions, including transcendental operations, packed BCD and environment
save and restore. The legacy FERR/IRQ13 path with CR0.NE clear needs
system-level verification. The existing 80486DX CPUID identity leaves
MMX, FXSR and SSE feature bits clear even though selected instructions are
implemented. Changing that identity requires a separate compatibility decision.
Paging, full virtual-8086 transitions, fault ordering across all memory
accesses, and bus-level LOCK atomicity remain outside the combined bench.
Undefined architectural results should not be treated as fixed values.
