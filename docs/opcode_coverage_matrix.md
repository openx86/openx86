# Opcode coverage

The architectural target is described in the [80486DX roadmap](win95_boot_roadmap.md).
The [ISA conformance review](isa-conformance.md) records verification commands,
reference material and remaining limitations.

The [vector index](../references/intrinsics/isa-vector-mnemonics.csv) lists
instructions statically present in generated test programs. The
[decoder index](../references/intrinsics/decoder-form-index.csv) lists candidate
testbenches for each decoder output. The
[SIMD index](../references/intrinsics/rtl-simd-guide-index.csv) links RTL
suboperation names to Intel intrinsics. These indexes include setup instructions
and name matches. They cannot establish complete semantic coverage.

| Area | Evidence and remaining work |
| --- | --- |
| Scalar arithmetic, shifts and bit operations | Generated result, flag and memory vectors cover selected operand widths and boundary counts. Undefined flags are masked. |
| Transfers, stack and strings | Directed real-mode and protected-mode vectors exercise selected paths. Fault ordering and restart behavior need broader system tests. |
| Privileged instructions | Directed control-register, interrupt, descriptor and fast-system-call tests exist. Full virtual-8086 transitions and paging fault ordering remain unverified. |
| x87 | Native-reference arithmetic, conversion, unary, remainder and transcendental fixtures complement directed stack, exception and environment tests. Transcendental numerical checks allow eight ulps. |
| MMX and FXSR | Original MMX operations and x87/MMX state transfers have directed and unit tests. SSE and its MMX extensions are disabled. |
| Bus locking | Instruction-level tests do not establish external bus atomicity. |
| System integration | The CI list includes boot and peripheral benches that require the artifacts documented in AGENTS.md. |

The checked-in [JSONL export](../references/intrinsics/isa-vector-details.jsonl)
contains generated programs and expected checks. Use `make test` in WSL to run
the registered benches.
