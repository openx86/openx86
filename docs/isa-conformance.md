# ISA conformance review

## References

The offline [Intel Intrinsics Guide](../references/intrinsics/README.md) maps
compiler intrinsics to instructions. The
[Intel SDM Volume 1](../references/intel-sdm-vol1-2024.pdf) describes x87 state
and environment layouts. The
[Intel SDM Volume 2](../references/intel-sdm-vol2-2024.pdf) specifies instruction
encodings, results, flags and exceptions. System behavior also depends on
 [Intel SDM Volume 3](../references/intel-sdm-vol3-2024.pdf) for system behavior.
Scalar and x87 instructions often have no matching intrinsic.

The [SIMD index](../references/intrinsics/rtl-simd-guide-index.csv) matches 122
MMX suboperation names to Intel Guide entries. The
[decoder index](../references/intrinsics/decoder-form-index.csv) lists decoder
outputs and candidate test filenames. The
[vector index](../references/intrinsics/isa-vector-mnemonics.csv) disassembles
generated programs and lists the testbenches containing each mnemonic. These
indexes establish name matches or static presence. Setup instructions, skipped
branches and mode transitions can affect the vector index. They do not prove
coverage of every encoding or behavior.

## Verification

Run the following in WSL from the repository root.

```sh
python3 scripts/generate_isa_tests.py --verify-data /tmp/openx86-isa-verify
python3 scripts/audit_isa_vectors.py --details /tmp/openx86-isa-details.jsonl > /tmp/openx86-isa-index.csv
python3 scripts/audit_isa_reference.py --kind simd > /tmp/openx86-simd-guide-index.csv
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

## Current non-SSE configuration

The target is a custom P6-class IA-32 processor with original MMX and x87/FXSR
state support. SSE and SSE-introduced MMX encodings are rejected. The combined
WSL run passed 5,498 directed cases across 407 generated testbenches. This
includes real-mode and protected-mode illegal-instruction checks.
RTL lint and all 106 CPU unit testbenches passed. SeaBIOS POST, ATA FreeDOS
and Changwei boot also passed. The floppy FreeDOS timeout described below
remains a known baseline failure, so this run did not establish a clean full
CI regression.

## Earlier WSL run

Verilator 5.055 ran the complete CI list in 12 independent shards. The
[per-testbench results](isa-regression-results.csv) and [input hashes](isa-regression-inputs.sha256)
are filtered historical records: entries for removed SSE support have been
omitted, so they do not represent the complete original run or current files.
The original run recorded 642 passes and one failure out of 643 entries.
The combined bench passed 5,995 vectors and RTL lint passed.

Earlier WSL native-reference runs passed 49,152 x87
arithmetic vectors, 15,552 x87 edge vectors, 49,152 x87 vectors with unmasked
exceptions, 55,296 x87 scale and remainder vectors across eight exception
masks, 20,480 x87 store vectors and 2,048 x87 load vectors. The scale and
remainder tests exposed and corrected range-exception and denormal-operand
handling. The default x87 ALU bench also checks 5,184 masked and unmasked
boundary vectors.

`freedos_floppy_boot_tb` timed out after 180,000,000 cycles at
`F000:D6E3`, with an invalid opcode reported at `F000:5490`. An isolated
run using the committed HEAD RTL and the same testbench and artifacts produced
the same timeout and invalid-opcode address. The failure remains open. The
SeaBIOS POST, ATA FreeDOS and Changwei boot benches passed.

To summarize logs from `test_cpu.sh`, use the command below. It exits
nonzero when any listed testbench fails or has no completed run.

```sh
python3 scripts/summarize_verilator_regression.py /path/to/shard-*.log > results.csv
```

The [JSONL export](../references/intrinsics/isa-vector-details.jsonl) includes
each program, expected checks and static disassembly.
The combined bench uses the generated checks, while the individual regression
also covers unit and system benches. The offline index does not replace either
simulation.

The x87 arithmetic benches use native x86 reference fixtures. The
following commands generate larger deterministic samples on an x86 host.
The scalar arithmetic oracle used by the directed benches is also checked
against 135 native x86-64 vectors, including defined status flags.

```sh
cc -O2 -mno-red-zone scripts/generate_scalar_reference.c -o /tmp/scalar-reference
/tmp/scalar-reference > /tmp/scalar-native-reference.hex
cmp /tmp/scalar-native-reference.hex tb/cpu/isa/scalar_native_reference.hex
python3 scripts/check_scalar_reference.py
cc -O2 scripts/generate_x87_reference.c -o /tmp/x87-reference
/tmp/x87-reference 1024 > /tmp/x87-reference.hex
./scripts/sim_tb_verilator.sh --tb tb/cpu/pipeline/stage_5_exu/units/x87/exu_x87_alu_tb.sv \
  -- +X87_REFERENCE=/tmp/x87-reference.hex +X87_COUNT=49152
/tmp/x87-reference 324 edges > /tmp/x87-edges.hex
./scripts/sim_tb_verilator.sh --tb tb/cpu/pipeline/stage_5_exu/units/x87/exu_x87_alu_tb.sv \
  -- +X87_REFERENCE=/tmp/x87-edges.hex +X87_COUNT=15552
/tmp/x87-reference 512 unmasked > /tmp/x87-unmasked.hex
./scripts/sim_tb_verilator.sh --tb tb/cpu/pipeline/stage_5_exu/units/x87/exu_x87_alu_tb.sv \
  -- +X87_REFERENCE=/tmp/x87-unmasked.hex +X87_COUNT=49152
cc -O2 scripts/generate_x87_store_reference.c -o /tmp/x87-store-reference
cc -O2 scripts/generate_x87_load_reference.c -o /tmp/x87-load-reference
/tmp/x87-store-reference 1024 > /tmp/x87-store.hex
/tmp/x87-load-reference 1024 > /tmp/x87-load.hex
./scripts/sim_tb_verilator.sh --tb tb/cpu/pipeline/stage_5_exu/units/x87/exu_x87_load_store_tb.sv \
  -- +X87_STORE_REFERENCE=/tmp/x87-store.hex +X87_STORE_COUNT=20480 \
  +X87_LOAD_REFERENCE=/tmp/x87-load.hex +X87_LOAD_COUNT=2048
```

The checked-in unary, BCD and scale/remainder fixtures are consumed by the
corresponding x87 unit benches. Their generators execute native x87 instructions
on an x86 host. To regenerate the fixtures, use the following commands.

```sh
cc -O2 scripts/generate_x87_unary_reference.c -o /tmp/x87-unary-reference
/tmp/x87-unary-reference > /tmp/x87-unary.hex
cc -O2 scripts/generate_x87_bcd_reference.c -o /tmp/x87-bcd-reference
/tmp/x87-bcd-reference > /tmp/x87-bcd.hex
/tmp/x87-reference 192 scale_rem > /tmp/x87-scale-rem.hex
for mask in 3f 3e 3d 3b 37 2f 1f 00; do
  /tmp/x87-reference 192 scale_rem_mask "$mask"
done > /tmp/x87-scale-masks.hex
./scripts/sim_tb_verilator.sh --tb tb/cpu/pipeline/stage_5_exu/units/x87/exu_x87_alu_tb.sv \
  -- +X87_SCALE_REFERENCE=/tmp/x87-scale-masks.hex +X87_SCALE_COUNT=55296
```

To regenerate the checked-in scale mask fixture, use 18 samples per mask.
The high six bits of each vector's first byte encode the inverted exception
mask. Its low two bits select FPREM, FPREM1 or FSCALE.

## Reviewed behavior

- Rotate carry handling is tested at masked-count and operand-width boundaries.
- CMPXCHG8B checks both halves, the comparison flags and write-back on mismatch.
- BOUND checks signed bounds in 16-bit and 32-bit forms and delivers #BR.
- SSE encodings and SSE-introduced MMX operations raise #UD. The directed
  tests exercise real and protected modes, including mandatory SIMD prefixes.
- x87 checks arithmetic precision and rounding, stack tags and faults,
  register and memory forms, constants, comparisons, and 16-bit, 32-bit,
  64-bit and 80-bit memory transfers. Conversion tests check exception flags
  and rounding direction. Waiting instructions check pending exceptions.
- FSQRT, FRNDINT, FPREM, FPREM1, FSCALE, FXTRACT, FXAM, FCMOV and packed BCD
  conversions have directed or native-reference checks. FISTTP is disabled
  with SSE3 and is covered by the illegal-instruction tests.
- F2XM1, FYL2X, FYL2XP1, FPTAN, FPATAN, FSIN, FCOS and FSINCOS use a
  multi-cycle arithmetic unit. Directed pipeline tests cover stack results and
  range handling. Native x87 fixtures check numerical results within eight ulps,
  exception flags and range status across four rounding modes. The checked-in
  fixture contains 6,288 vectors, including special values and selected
  unmasked exceptions.
- MMX and EMMS check pending x87 exceptions. Variable MMX shifts also check
  counts with nonzero high bits.
- FLDENV, FNSTENV, FRSTOR and FNSAVE have round-trip, control-word, tag-word,
  register-layout and reset checks in 16-bit and 32-bit operand sizes.
- FXSAVE and FXRSTOR transfer x87/MMX state and check alignment. XMM and
  MXCSR state is unused in this configuration.

## Remaining limits

These checks do not establish complete architectural conformance. The
transcendental unit uses fixed-point CORDIC and serial arithmetic. Its numerical
checks do not establish bit-for-bit agreement with every x87 implementation.
To regenerate and run the native x87 fixtures on an x86 host in WSL, use

```sh
cc -O0 scripts/generate_x87_trans_reference.c -o /tmp/x87-trans-reference
/tmp/x87-trans-reference > /tmp/x87-trans.hex
./scripts/sim_tb_verilator.sh --tb tb/cpu/pipeline/stage_5_exu/units/x87/exu_x87_trans_tb.sv \
  -- +X87_TRANS_REFERENCE=/tmp/x87-trans.hex
```

The legacy
FERR/IRQ13 path with CR0.NE clear needs system-level verification. The
[80486DX roadmap](win95_boot_roadmap.md) records the earlier target. The
current CPUID identity is a custom P6-class model with MMX, FXSR, CMOV and
CMPXCHG8B advertised. SSE feature bits are clear. RDPMC implements two
40-bit counters for the unhalted-clock event (79H). Other performance events
are not modeled.
Paging, full virtual-8086 transitions, fault ordering across all memory
accesses, and bus-level LOCK atomicity remain outside the combined bench's
exhaustive verification.
Undefined architectural results should not be treated as fixed values.
