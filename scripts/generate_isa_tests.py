#!/usr/bin/env python3
"""Generate directed CPU ISA testbenches. Requires GNU as and objcopy."""

import argparse
import functools
import pathlib
import re
import struct
import subprocess
import tempfile
import textwrap

ROOT = pathlib.Path(__file__).resolve().parents[1]
DEST = ROOT / "tb/cpu/isa"
HEADER = """// ============================================================================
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
//  File        : {filename}
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : {description}
// ============================================================================
"""


@functools.lru_cache(maxsize=None)
def assemble(source, bits=16):
    with tempfile.TemporaryDirectory() as directory:
        path = pathlib.Path(directory)
        (path / "program.s").write_text(
            f".intel_syntax noprefix\n.code{bits}\n.text\n" + source + "\n",
            encoding="ascii",
        )
        subprocess.run(["as", "--32", "-o", str(path / "program.o"),
                        str(path / "program.s")], check=True)
        subprocess.run(["objcopy", "-O", "binary", "-j", ".text",
                        str(path / "program.o"), str(path / "program.bin")], check=True)
        return (path / "program.bin").read_bytes()


REGS = {
    name: f"dut.u_rf_gpr_{name}.register"
    for name in ("eax", "ebx", "ecx", "edx", "esp", "ebp", "esi", "edi")
}
REGS["flags"] = "dut.u_rf_eflags.flags_reg"
VECTOR_RECORDS = []
WRITE_TESTBENCHES = True


def pack_vector(program, checks, mode, end32=False, enable_sse=False):
    locations = list(REGS) + ["data_mem[128]"]
    record = ((mode << 2720) | (int.from_bytes(program, "little") << 32) |
              (int(enable_sse) << 17) | (int(end32) << 16) | len(program))
    for location, value, mask in checks:
        slot = locations.index(location)
        record |= ((mask << 32) | (value & mask)) << (2080 + 64 * slot)
    return record


def generate(name, target, cases, modes=(0, 1, 2), check_cmpxchg_write=False):
    filename = f"isa_test_{name}_{target}_tb.sv"
    module = filename[:-3]
    overview = textwrap.wrap(
        f"End-to-end ISA regression for {name.upper()} {target}: runs encoded instruction "
        "vectors through cpu_core and checks GPR, EFLAGS and memory results.", width=74)
    header = HEADER.format(filename=filename, description=f"End-to-end {name.upper()} {target} tests")
    header = header.rsplit("// ============================================================================", 1)[0]
    header += "// ----------------------------------------------------------------------------\n//  Module Overview:\n"
    header += "".join(f"//  {line}\n" for line in overview)
    header += "// ============================================================================\n"
    lines = [header,
             "`timescale 1ns/1ns", f"module {module};",
             '    `include "tb/cpu/isa/isa_test_harness.svh"',
             f"    logic [2721: 0] vectors [0: {len(cases) * len(modes) - 1}];",
             f"    string labels [0: {len(cases) * len(modes) - 1}];",
             "", "    initial begin", "        clk = 1'b0;", "        rst_n = 1'b0;"]
    if check_cmpxchg_write:
        lines.insert(lines.index("    initial begin"), "    logic [1: 0] cmpxchg_write_seen;")
    index = 0
    for label, source, checks in cases:
        enable_sse = bool(re.search(r"\bxmm[0-7]\b|\b(?:ldmxcsr|stmxcsr)\b", source, re.I))
        for mode in modes:
            program = assemble(source, 32 if mode == 2 else 16)
            if len(program) > 256:
                raise ValueError(f"{label}: program exceeds 256 bytes")
            if mode == modes[0]:
                lines.extend(f"        // {line}" for line in source.splitlines())
            mode_label = f"{label}_mode{mode}"
            end32 = mode == 1 and ".code32" in source
            VECTOR_RECORDS.append((f"{module}:{mode_label}", program, checks, mode, end32, enable_sse))
            lines.append(f"        vectors[{index}] = 2722'h{pack_vector(program, checks, mode, end32, enable_sse):x};")
            lines.append(f'        labels[{index}] = "{mode_label}";')
            index += 1
    if check_cmpxchg_write:
        lines.extend([f"        for (int i = 0; i < {index}; i++) begin",
                      "            run_vector(vectors[i], labels[i]);",
                      '            check_value({labels[i], "_write_cycles"}, {30\'h0, cmpxchg_write_seen}, 32\'h3);',
                      "        end"])
    else:
        lines.extend([f"        for (int i = 0; i < {index}; i++)",
                      "            run_vector(vectors[i], labels[i]);"])
    lines.extend([f'        $display("{module} PASS");', "        $finish;", "    end"])
    if check_cmpxchg_write:
        lines.extend(["    always_ff @(posedge clk or negedge rst_n) begin",
                      "        if (!rst_n)",
                      "            cmpxchg_write_seen <= 2'b00;",
                      "        else if (data_valid && data_write_enable &&",
                      "                 dut.u_pipeline.u_exu.cmpxchg8b_store_r) begin",
                      "            if (data_address[31: 2] == 30'h0000_0080)",
                      "                cmpxchg_write_seen[0] <= 1'b1;",
                      "            if (data_address[31: 2] == 30'h0000_0081)",
                      "                cmpxchg_write_seen[1] <= 1'b1;",
                      "        end",
                      "    end"])
    lines.extend(["endmodule", ""])
    if WRITE_TESTBENCHES:
        (DEST / filename).write_text("\n".join(lines), encoding="ascii", newline="\n")
    return f"tb/cpu/isa/{filename}"


def arithmetic(op, a, b, width, carry):
    mask = (1 << width) - 1
    sign = 1 << (width - 1)
    if op in ("add", "adc"):
        raw = a + b + (carry if op == "adc" else 0)
        result = raw & mask
        cf = raw > mask
        of = bool((~(a ^ b) & (a ^ result)) & sign)
    elif op in ("sub", "sbb", "cmp"):
        raw = a - b - (carry if op == "sbb" else 0)
        result = raw & mask
        cf = raw < 0
        of = bool(((a ^ b) & (a ^ result)) & sign)
    else:
        result = {"and": a & b, "test": a & b, "or": a | b, "xor": a ^ b}[op]
        cf = of = False
    flags = (int(cf) | (int((result & 255).bit_count() % 2 == 0) << 2)
             | (int(bool((a ^ b ^ result) & 16)) << 4)
             | (int(result == 0) << 6) | (int(bool(result & sign)) << 7)
             | (int(of) << 11))
    flag_mask = 0x8d5 if op in ("add", "adc", "sub", "sbb", "cmp") else 0x8c5
    return result, flags, flag_mask


def binary_tests():
    paths = []
    for op in ("add", "adc", "sub", "sbb", "cmp", "and", "or", "xor", "test"):
        targets = {"result": [], "flags": [], "memory": []}
        for width, ra, rb, size in ((8, "al", "bl", "byte"),
                                     (16, "ax", "bx", "word"),
                                     (32, "eax", "ebx", "dword")):
            mask = (1 << width) - 1
            vectors = [(0, 0, 0), (mask, 1, 0), ((mask >> 1), 1, 1),
                       (1 << (width - 1), mask, 1), (0x55 & mask, 0xaa & mask, 0)]
            for index, (a, b, carry) in enumerate(vectors):
                result, flags, fm = arithmetic(op, a, b, width, carry)
                setup = f"mov eax, 0x12340000\nmov ebx, 0x56780000\nmov {ra}, {a}\nmov {rb}, {b}\n"
                setup += "stc\n" if carry else "clc\n"
                source = setup + f"{op} {ra}, {rb}"
                old = (0x12340000 & ~mask) | a
                expected = old if op in ("cmp", "test") else (old & ~mask) | result
                label = f"{op}_{width}_{index}"
                targets["result"].append((label, source, [("eax", expected, 0xffffffff)]))
                targets["flags"].append((label, source, [("flags", flags, fm)]))
                mem_source = setup + f"mov {size} ptr [0x200], {ra}\n{op} {size} ptr [0x200], {rb}"
                mem_expected = a if op in ("cmp", "test") else result
                targets["memory"].append((label, mem_source,
                                           [("data_mem[128]", mem_expected, mask),
                                            ("flags", flags, fm)]))
        for target, cases in targets.items():
            paths.append(generate(op, target, cases))
    return paths


def unary_tests():
    paths = []
    for op in ("inc", "dec", "neg", "not"):
        results, flags = [], []
        for width, reg in ((8, "al"), (16, "ax"), (32, "eax")):
            mask = (1 << width) - 1
            sign = 1 << (width - 1)
            for index, value in enumerate((0, 1, mask, sign, sign - 1)):
                carry = index & 1
                setup = f"mov eax, 0x12340000\nmov {reg}, {value}\n"
                setup += "stc\n" if carry else "clc\n"
                source = setup + f"{op} {reg}"
                if op in ("inc", "dec", "neg"):
                    if op == "inc":
                        result, f, fm = arithmetic("add", value, 1, width, 0)
                    elif op == "dec":
                        result, f, fm = arithmetic("sub", value, 1, width, 0)
                    else:
                        result, f, fm = arithmetic("sub", 0, value, width, 0)
                    if op != "neg":
                        f = (f & ~1) | carry
                else:
                    result, f, fm = (~value) & mask, carry, 1
                expected = ((0x12340000 & ~mask) | result) & 0xffffffff
                label = f"{op}_{width}_{index}"
                results.append((label, source, [("eax", expected, 0xffffffff)]))
                flags.append((label, source, [("flags", f, fm)]))
        paths.append(generate(op, "result", results))
        paths.append(generate(op, "flags", flags))
    return paths


def shift_tests():
    paths = []
    for op in ("shl", "shr", "sar", "rol", "ror", "rcl", "rcr"):
        results, flags = [], []
        for width, reg in ((8, "al"), (16, "ax"), (32, "eax")):
            mask = (1 << width) - 1
            sign = 1 << (width - 1)
            for index, value in enumerate((0, 1, mask, sign, sign - 1)):
                carry = index & 1
                if op in ("shl", "rol", "rcl"):
                    cf = int(bool(value & sign))
                    result = ((value << 1) | (cf if op == "rol" else carry if op == "rcl" else 0)) & mask
                    of = int(bool(result & sign)) ^ cf
                else:
                    cf = value & 1
                    top = (value & sign) if op == "sar" else (cf * sign if op == "ror" else carry * sign if op == "rcr" else 0)
                    result = (value >> 1) | top
                    of = 0 if op == "sar" else int(bool(value & sign)) if op == "shr" else int(bool(result & sign)) ^ int(bool(result & (sign >> 1)))
                f = cf | (of << 11)
                fm = 0x801
                if op in ("shl", "shr", "sar"):
                    f |= (int((result & 255).bit_count() % 2 == 0) << 2) | (int(result == 0) << 6) | (int(bool(result & sign)) << 7)
                    fm |= 0xc4
                setup = f"mov eax, 0x12340000\nmov {reg}, {value}\n"
                setup += "stc\n" if carry else "clc\n"
                source = setup + f"{op} {reg}, 1"
                label = f"{op}_{width}_{index}"
                expected = ((0x12340000 & ~mask) | result) & 0xffffffff
                results.append((label, source, [("eax", expected, 0xffffffff)]))
                flags.append((label, source, [("flags", f, fm)]))
        paths.append(generate(op, "result", results))
        paths.append(generate(op, "flags", flags))
    return paths


def directed_tests():
    paths = []
    full = 0xffffffff
    cases = {
        ("mov", "register"): [
            ("byte", "mov eax, 0x12345678\nmov ah, 0xab", [("eax", 0x1234ab78, full)]),
            ("word", "mov eax, 0x12345678\nmov ax, 0xabcd", [("eax", 0x1234abcd, full)]),
            ("dword", "mov ebx, 0xdeadbeef\nmov eax, ebx", [("eax", 0xdeadbeef, full)]),
        ],
        ("movsx", "extend"): [
            ("byte", "mov bl, 0x80\nmovsx eax, bl", [("eax", 0xffffff80, full)]),
            ("word", "mov bx, 0x8001\nmovsx eax, bx", [("eax", 0xffff8001, full)]),
        ],
        ("movzx", "extend"): [
            ("byte", "mov bl, 0x80\nmovzx eax, bl", [("eax", 0x80, full)]),
            ("word", "mov bx, 0x8001\nmovzx eax, bx", [("eax", 0x8001, full)]),
        ],
        ("xchg", "register"): [
            ("word", "mov ax, 0x1234\nmov bx, 0xabcd\nxchg ax, bx", [("eax", 0xabcd, 0xffff), ("ebx", 0x1234, 0xffff)]),
            ("dword", "mov eax, 0x12345678\nmov ebx, 0xabcdef01\nxchg eax, ebx", [("eax", 0xabcdef01, full), ("ebx", 0x12345678, full)]),
        ],
        ("lea", "address"): [
            ("addr16", "mov bx, 0x200\nmov si, 0x30\nlea ax, [bx+si+7]", [("eax", 0x237, 0xffff)]),
            ("addr32", "mov ebx, 0x200\nmov ecx, 3\nlea eax, [ebx+ecx*4+7]", [("eax", 0x213, full)]),
        ],
        ("bswap", "bytes"): [
            ("pattern", "mov eax, 0x12345678\nbswap eax", [("eax", 0x78563412, full)]),
            ("edge", "mov eax, 0x80000001\nbswap eax", [("eax", 0x01000080, full)]),
        ],
        ("cbw", "extend"): [("negative", "mov ax, 0x1280\ncbw", [("eax", 0xff80, 0xffff)])],
        ("cwde", "extend"): [("negative", "mov ax, 0x8001\ncwde", [("eax", 0xffff8001, full)])],
        ("cwd", "extend"): [("negative", "mov ax, 0x8001\ncwd", [("edx", 0xffff, 0xffff)]),
                             ("positive", "mov ax, 1\ncwd", [("edx", 0, 0xffff)])],
        ("cdq", "extend"): [("negative", "mov eax, 0x80000001\ncdq", [("edx", full, full)]),
                             ("positive", "mov eax, 1\ncdq", [("edx", 0, full)])],
        ("xadd", "exchange"): [("word", "mov ax, 0x1234\nmov bx, 2\nxadd ax, bx", [("eax", 0x1236, 0xffff), ("ebx", 0x1234, 0xffff)])],
        ("cmpxchg", "exchange"): [
            ("equal", "mov ax, 5\nmov bx, 5\nmov cx, 9\ncmpxchg bx, cx", [("eax", 5, 0xffff), ("ebx", 9, 0xffff), ("flags", 0x40, 0x40)]),
            ("unequal", "mov ax, 4\nmov bx, 5\nmov cx, 9\ncmpxchg bx, cx", [("eax", 5, 0xffff), ("ebx", 5, 0xffff), ("flags", 0, 0x40)]),
        ],
    }
    for (op, target), vectors in cases.items():
        paths.append(generate(op, target, vectors))
    return paths


def bit_tests():
    paths = []
    for op in ("bt", "bts", "btr", "btc"):
        results, flags = [], []
        for width, reg, index_reg in ((16, "ax", "bx"), (32, "eax", "ebx")):
            mask = (1 << width) - 1
            for index, (value, bit_index) in enumerate(((0, 0), (mask, 1), (0x8000, 15), (1, width + 1))):
                bit = 1 << (bit_index % width)
                carry = int(bool(value & bit))
                result = {"bt": value, "bts": value | bit,
                          "btr": value & ~bit, "btc": value ^ bit}[op]
                source = f"mov {reg}, {value}\nmov {index_reg}, {bit_index}\n{op} {reg}, {index_reg}"
                label = f"{op}_{width}_{index}"
                results.append((label, source, [("eax", result, mask)]))
                flags.append((label, source, [("flags", carry, 1)]))
        paths.append(generate(op, "result", results))
        paths.append(generate(op, "flags", flags))
    for op in ("bsf", "bsr"):
        results, flags = [], []
        for width, reg in ((16, "ax"), (32, "eax")):
            for index, value in enumerate((1, 0x8000, 0x1020, (1 << width) - 1)):
                result = (value & -value).bit_length() - 1 if op == "bsf" else value.bit_length() - 1
                source = f"mov {reg}, {value}\n{op} {reg}, {reg}"
                label = f"{op}_{width}_{index}"
                results.append((label, source, [("eax", result, (1 << width) - 1)]))
                flags.append((label, source, [("flags", 0, 0x40)]))
            flags.append((f"{op}_{width}_zero", f"mov {reg}, 0\n{op} {reg}, {reg}", [("flags", 0x40, 0x40)]))
        paths.append(generate(op, "result", results))
        paths.append(generate(op, "flags", flags))
    return paths


def multiply_tests():
    paths = []
    for op in ("mul", "imul", "div", "idiv"):
        cases, flags = [], []
        for width, acc, src, high in ((8, "al", "bl", "ah"), (16, "ax", "bx", "dx"),
                                     (32, "eax", "ebx", "edx")):
            mask = (1 << width) - 1
            sign = 1 << (width - 1)
            signed = lambda x: x - (1 << width) if x & sign else x
            vectors = ((0, 1), (7, 3), (mask, 2), (sign, 1)) if op in ("mul", "imul") else ((0, 1), (7, 3), (mask, 2), (sign, 3))
            for index, (a, b) in enumerate(vectors):
                setup = f"mov {acc}, {a}\nmov {src}, {b}\n"
                if op in ("div", "idiv"):
                    hi = mask if op == "idiv" and a & sign else 0
                    setup += f"mov {high}, {hi}\n"
                    dividend = signed(a) if op == "idiv" else a
                    divisor = signed(b) if op == "idiv" else b
                    quotient = abs(dividend) // abs(divisor)
                    if (dividend < 0) != (divisor < 0):
                        quotient = -quotient
                    remainder = dividend - quotient * divisor
                    lo, hi = quotient & mask, remainder & mask
                else:
                    product = signed(a) * signed(b) if op == "imul" else a * b
                    lo, hi = product & mask, (product >> width) & mask
                source = setup + f"{op} {src}"
                label = f"{op}_{width}_{index}"
                if width == 8:
                    checks = [("eax", lo | (hi << 8), 0xffff)]
                else:
                    checks = [("eax", lo, mask), ("edx", hi, mask)]
                cases.append((label, source, checks))
                if op in ("mul", "imul"):
                    overflow = (hi != (mask if lo & sign else 0)) if op == "imul" else hi != 0
                    flags.append((label, source, [("flags", 0x801 if overflow else 0, 0x801)]))
        paths.append(generate(op, "result", cases))
        if flags:
            paths.append(generate(op, "flags", flags))
    return paths


def condition_tests():
    paths = []
    conditions = {
        "o": lambda c, z, s, o, p: o, "no": lambda c, z, s, o, p: not o,
        "b": lambda c, z, s, o, p: c, "ae": lambda c, z, s, o, p: not c,
        "e": lambda c, z, s, o, p: z, "ne": lambda c, z, s, o, p: not z,
        "be": lambda c, z, s, o, p: c or z, "a": lambda c, z, s, o, p: not c and not z,
        "s": lambda c, z, s, o, p: s, "ns": lambda c, z, s, o, p: not s,
        "p": lambda c, z, s, o, p: p, "np": lambda c, z, s, o, p: not p,
        "l": lambda c, z, s, o, p: s != o, "ge": lambda c, z, s, o, p: s == o,
        "le": lambda c, z, s, o, p: z or s != o, "g": lambda c, z, s, o, p: not z and s == o,
    }
    for cc, predicate in conditions.items():
        branch, set_cases, move = [], [], []
        for index, (a, b) in enumerate(((0, 0), (0, 1), (0x8000, 1), (0x7fff, 0xffff), (3, 0))):
            _, f, _ = arithmetic("cmp", a, b, 16, 0)
            taken = bool(predicate(bool(f & 1), bool(f & 64), bool(f & 128), bool(f & 2048), bool(f & 4)))
            setup = f"mov ax, {a}\nmov bx, {b}\ncmp ax, bx\n"
            label = f"{cc}_{index}"
            branch.append((label, setup + f"j{cc} taken\nmov cx, 0x1111\njmp done\ntaken: mov cx, 0x2222\ndone:",
                           [("ecx", 0x2222 if taken else 0x1111, 0xffff)]))
            set_cases.append((label, "mov cx, 0xffff\n" + setup + f"set{cc} cl",
                              [("ecx", 0xff00 | int(taken), 0xffff)]))
            move.append((label, "mov cx, 0x1111\nmov dx, 0x2222\n" + setup + f"cmov{cc} cx, dx",
                         [("ecx", 0x2222 if taken else 0x1111, 0xffff)]))
        paths.append(generate("j" + cc, "branch", branch))
        paths.append(generate("set" + cc, "condition", set_cases))
        paths.append(generate("cmov" + cc, "condition", move))
    return paths


def stack_string_tests():
    paths = []
    full = 0xffffffff
    cases = {
        ("mov", "memory"): [
            ("byte", "mov byte ptr [0x200], 0xa5", [("data_mem[128]", 0xa5, 0xff)]),
            ("word", "mov word ptr [0x200], 0xabcd", [("data_mem[128]", 0xabcd, 0xffff)]),
            ("dword", "mov dword ptr [0x200], 0x12345678", [("data_mem[128]", 0x12345678, full)]),
        ],
        ("push", "stack"): [
            ("word", "mov sp, 0x202\nmov ax, 0xabcd\npush ax", [("data_mem[128]", 0xabcd, 0xffff), ("esp", 0x200, 0xffff)]),
            ("dword", "mov sp, 0x204\nmov eax, 0x12345678\npush eax", [("data_mem[128]", 0x12345678, full), ("esp", 0x200, 0xffff)]),
        ],
        ("pop", "stack"): [
            ("word", "mov sp, 0x200\nmov word ptr [0x200], 0xabcd\npop ax", [("eax", 0xabcd, 0xffff), ("esp", 0x202, 0xffff)]),
            ("dword", "mov sp, 0x200\nmov dword ptr [0x200], 0x12345678\npop eax", [("eax", 0x12345678, full), ("esp", 0x204, 0xffff)]),
        ],
        ("pushf", "stack"): [
            ("carry", "mov sp, 0x202\nstc\npushfw", [("data_mem[128]", 1, 1), ("esp", 0x200, 0xffff)]),
        ],
        ("popf", "flags"): [
            ("carry_zero", "mov sp, 0x800\npushw 0x43\npopfw", [("flags", 0x41, 0x41)]),
        ],
        ("call", "near"): [
            ("return", "mov sp, 0x800\nmov ax, 1\ncall subroutine\njmp done\nsubroutine: add ax, 2\nret\ndone:", [("eax", 3, 0xffff), ("esp", 0x800, 0xffff)]),
        ],
        ("jmp", "near"): [
            ("short", "mov ax, 1\njmp done\nmov ax, 2\ndone:", [("eax", 1, 0xffff)]),
        ],
        ("loop", "branch"): [
            ("count", "mov cx, 3\nmov ax, 0\nagain: inc ax\nloop again", [("eax", 3, 0xffff), ("ecx", 0, 0xffff)]),
        ],
        ("jcxz", "branch"): [
            ("zero", "mov cx, 0\nmov ax, 1\njcxz done\nmov ax, 2\ndone:", [("eax", 1, 0xffff)]),
            ("nonzero", "mov cx, 1\nmov ax, 1\njcxz done\nmov ax, 2\ndone:", [("eax", 2, 0xffff)]),
        ],
        ("movs", "repeat"): [
            ("word", "mov word ptr [0x204], 0xabcd\nmov si, 0x204\nmov di, 0x200\nmov cx, 1\ncld\nrep movsw", [("data_mem[128]", 0xabcd, 0xffff), ("esi", 0x206, 0xffff), ("edi", 0x202, 0xffff), ("ecx", 0, 0xffff)]),
        ],
        ("stos", "repeat"): [
            ("word", "mov ax, 0xabcd\nmov di, 0x200\nmov cx, 1\ncld\nrep stosw", [("data_mem[128]", 0xabcd, 0xffff), ("edi", 0x202, 0xffff), ("ecx", 0, 0xffff)]),
        ],
        ("lods", "load"): [
            ("word", "mov word ptr [0x200], 0xabcd\nmov si, 0x200\ncld\nlodsw", [("eax", 0xabcd, 0xffff), ("esi", 0x202, 0xffff)]),
        ],
        ("cmps", "compare"): [
            ("equal", "mov word ptr [0x200], 0xabcd\nmov word ptr [0x204], 0xabcd\nmov si, 0x200\nmov di, 0x204\ncld\ncmpsw", [("flags", 0x40, 0x40), ("esi", 0x202, 0xffff), ("edi", 0x206, 0xffff)]),
        ],
        ("scas", "compare"): [
            ("equal", "mov word ptr [0x200], 0xabcd\nmov ax, 0xabcd\nmov di, 0x200\ncld\nscasw", [("flags", 0x40, 0x40), ("edi", 0x202, 0xffff)]),
        ],
    }
    for op, instruction, mask in (("clc", "clc", 1), ("stc", "stc", 1),
                                   ("cmc", "cmc", 1), ("cld", "cld", 0x400),
                                   ("std", "std", 0x400), ("cli", "cli", 0x200),
                                   ("sti", "sti", 0x200)):
        expected = mask if op in ("stc", "std", "sti") else 0
        setup = "stc\n" if op in ("clc", "cmc") else "std\n" if op == "cld" else "sti\n" if op == "cli" else "clc\n"
        cases[(op, "flags")] = [("state", setup + instruction, [("flags", expected, mask)])]
    for (op, target), vectors in cases.items():
        paths.append(generate(op, target, vectors))
    return paths


def additional_tests():
    paths = []
    full = 0xffffffff
    cases = {
        ("imul", "three_operand"): [
            ("negative", "mov bx, 7\nimul ax, bx, -3", [("eax", 0xffeb, 0xffff)]),
            ("positive", "mov ebx, 12345\nimul eax, ebx, 4", [("eax", 49380, full)]),
        ],
        ("imul", "two_operand"): [
            ("word", "mov ax, 7\nmov bx, -3\nimul ax, bx", [("eax", 0xffeb, 0xffff)]),
        ],
        ("shld", "result"): [
            ("word", "mov ax, 0x1234\nmov bx, 0xabcd\nshld ax, bx, 4", [("eax", 0x234a, 0xffff)]),
            ("dword", "mov eax, 0x12345678\nmov ebx, 0xabcdef01\nmov cl, 8\nshld eax, ebx, cl",
             [("eax", 0x345678ab, full)]),
        ],
        ("shrd", "result"): [
            ("word", "mov ax, 0x1234\nmov bx, 0xabcd\nshrd ax, bx, 4", [("eax", 0xd123, 0xffff)]),
            ("dword", "mov eax, 0x12345678\nmov ebx, 0xabcdef01\nmov cl, 8\nshrd eax, ebx, cl",
             [("eax", 0x01123456, full)]),
        ],
        ("lahf", "flags"): [
            ("carry", "mov al, 0\nsub al, 1\nlahf", [("eax", 0x9700, 0xff00)]),
        ],
        ("sahf", "flags"): [
            ("carry_zero", "mov ah, 0x41\nsahf", [("flags", 0x41, 0xd5)]),
        ],
        ("aaa", "adjust"): [
            ("adjust", "mov ax, 0x000b\nadd al, 0\naaa", [("eax", 0x0101, 0xffff), ("flags", 0x11, 0x11)]),
        ],
        ("aas", "adjust"): [
            ("adjust", "mov ax, 0x010b\nadd al, 0\naas", [("eax", 0x0005, 0xffff), ("flags", 0x11, 0x11)]),
        ],
        ("aam", "adjust"): [
            ("decimal", "mov ax, 42\naam", [("eax", 0x0402, 0xffff)]),
        ],
        ("aad", "adjust"): [
            ("decimal", "mov ax, 0x0402\naad", [("eax", 42, 0xffff)]),
        ],
        ("daa", "adjust"): [
            ("decimal", "mov al, 0x09\nadd al, 0x09\ndaa", [("eax", 0x18, 0xff)]),
        ],
        ("das", "adjust"): [
            ("decimal", "mov al, 0x15\nsub al, 0x06\ndas", [("eax", 0x09, 0xff)]),
        ],
        ("xlat", "lookup"): [
            ("byte", "mov byte ptr [0x203], 0x7a\nmov bx, 0x200\nmov al, 3\nxlatb",
             [("eax", 0x7a, 0xff)]),
        ],
        ("movbe", "byte_order"): [
            ("load", "mov dword ptr [0x200], 0x12345678\nmovbe eax, dword ptr [0x200]",
             [("eax", 0x78563412, full)]),
            ("store", "mov eax, 0x12345678\nmovbe dword ptr [0x200], eax",
             [("data_mem[128]", 0x78563412, full)]),
        ],
        ("enter", "frame"): [
            ("level_zero", "mov sp, 0x800\nmov bp, 0x900\nenterw 16, 0",
             [("esp", 0x7ee, 0xffff), ("ebp", 0x7fe, 0xffff)]),
        ],
        ("leave", "frame"): [
            ("restore", "mov sp, 0x800\nmov bp, 0x900\nenterw 0, 0\nleavew",
             [("esp", 0x800, 0xffff), ("ebp", 0x900, 0xffff)]),
        ],
        ("loopz", "branch"): [
            ("stop", "mov cx, 3\nmov ax, 0\nagain: inc ax\ncmp ax, 2\nloopz again",
             [("eax", 1, 0xffff), ("ecx", 2, 0xffff)]),
        ],
        ("loopnz", "branch"): [
            ("stop", "mov cx, 3\nmov ax, 0\nagain: inc ax\ncmp ax, 2\nloopnz again",
             [("eax", 2, 0xffff), ("ecx", 1, 0xffff)]),
        ],
        ("nop", "state"): [
            ("preserve", "mov ax, 0x1234\nstc\nnop", [("eax", 0x1234, 0xffff), ("flags", 1, 1)]),
        ],
    }
    for (op, target), vectors in cases.items():
        paths.append(generate(op, target, vectors))
    return paths


def extension_tests():
    paths = []
    float_bits = lambda value: int.from_bytes(struct.pack("<f", value), "little")
    x87 = {
        "fadd": ("fadd", 3.75), "fmul": ("fmul", 3.375),
        "fsub": ("fsub", -0.75), "fsubr": ("fsubr", 0.75),
        "fdiv": ("fdiv", 2 / 3), "fdivr": ("fdivr", 1.5),
    }
    for name, (instruction, result) in x87.items():
        source = (f"fninit\nmov dword ptr [0x220], {float_bits(1.5)}\n"
                  f"mov dword ptr [0x224], {float_bits(2.25)}\n"
                  f"fld dword ptr [0x220]\n{instruction} dword ptr [0x224]\n"
                  "fstp dword ptr [0x200]")
        paths.append(generate(name, "float", [("real", source, [("data_mem[128]", float_bits(result), 0xffffffff)])]))
    paths.append(generate("fild", "integer", [
        ("signed", "fninit\nmov word ptr [0x220], 0xfff9\nfild word ptr [0x220]\nfistp word ptr [0x200]",
         [("data_mem[128]", 0xfff9, 0xffff)]),
    ]))
    paths.append(generate("fxch", "stack", [
        ("swap", f"fninit\nmov dword ptr [0x220], {float_bits(1.5)}\n"
         f"mov dword ptr [0x224], {float_bits(2.25)}\nfld dword ptr [0x220]\n"
         "fld dword ptr [0x224]\nfxch st(1)\nfstp dword ptr [0x200]",
         [("data_mem[128]", float_bits(1.5), 0xffffffff)]),
    ]))
    a = bytes((0x01, 0x7f, 0x80, 0xff, 0x10, 0x20, 0x40, 0x80))
    b = bytes((0x03, 0x02, 0x81, 0x01, 0x04, 0x30, 0x02, 0x7f))

    def lanes(data, width, signed=False):
        n = width // 8
        return [int.from_bytes(data[i:i+n], "little", signed=signed) for i in range(0, len(data), n)]

    def pack(values, width):
        return b"".join((v & ((1 << width) - 1)).to_bytes(width // 8, "little") for v in values)

    def setup_mmx():
        return (f"mov dword ptr [0x220], {int.from_bytes(a[:4], 'little')}\n"
                f"mov dword ptr [0x224], {int.from_bytes(a[4:], 'little')}\n"
                f"mov dword ptr [0x228], {int.from_bytes(b[:4], 'little')}\n"
                f"mov dword ptr [0x22c], {int.from_bytes(b[4:], 'little')}\n"
                "movq mm0, qword ptr [0x220]\nmovq mm1, qword ptr [0x228]\n")

    mmx = {}
    for width, suffix in ((8, "b"), (16, "w"), (32, "d"), (64, "q")):
        aa, bb = lanes(a, width), lanes(b, width)
        mmx["padd" + suffix] = pack([x + y for x, y in zip(aa, bb)], width)
        mmx["psub" + suffix] = pack([x - y for x, y in zip(aa, bb)], width)
        if width < 64:
            mmx["pcmpeq" + suffix] = pack([-int(x == y) for x, y in zip(aa, bb)], width)
            sa, sb = lanes(a, width, True), lanes(b, width, True)
            mmx["pcmpgt" + suffix] = pack([-int(x > y) for x, y in zip(sa, sb)], width)
        if width in (8, 16):
            sa, sb = lanes(a, width, True), lanes(b, width, True)
            lim = 1 << (width - 1)
            for stem, sign, subtract in (("padds", True, False), ("psubs", True, True),
                                         ("paddus", False, False), ("psubus", False, True)):
                left, right = (sa, sb) if sign else (aa, bb)
                lo, hi = (-lim, lim - 1) if sign else (0, 2 * lim - 1)
                mmx[stem + suffix] = pack([min(hi, max(lo, x - y if subtract else x + y))
                                            for x, y in zip(left, right)], width)
    mmx.update({"pand": bytes(x & y for x, y in zip(a, b)),
                "pandn": bytes((~x) & y for x, y in zip(a, b)),
                "por": bytes(x | y for x, y in zip(a, b)),
                "pxor": bytes(x ^ y for x, y in zip(a, b))})
    mmx["pmullw"] = pack([x * y for x, y in zip(lanes(a, 16), lanes(b, 16))], 16)
    mmx["pmulhw"] = pack([(x * y) >> 16 for x, y in zip(lanes(a, 16, True), lanes(b, 16, True))], 16)
    mmx["pmaddwd"] = pack([sum(x*y for x, y in zip(lanes(a, 16, True)[i:i+2],
                                                    lanes(b, 16, True)[i:i+2]))
                             for i in (0, 2)], 32)
    for width, suffix in ((16, "w"), (32, "d"), (64, "q")):
        for stem in ("psll", "psrl", "psra"):
            if stem == "psra" and width == 64:
                continue
            values = lanes(a, width, stem == "psra")
            result = [v << 1 if stem == "psll" else v >> 1 for v in values]
            mmx[stem + suffix] = pack(result, width)
    for width, suffix in ((8, "bw"), (16, "wd"), (32, "dq")):
        for high in (False, True):
            left, right = lanes(a, width), lanes(b, width)
            half = len(left) // 2
            start = half if high else 0
            values = [v for pair in zip(left[start:start+half], right[start:start+half]) for v in pair]
            mmx["punpck" + ("h" if high else "l") + suffix] = pack(values, width)
    for name, result in mmx.items():
        shift = name.startswith(("psll", "psrl", "psra"))
        source = (setup_mmx() + f"{name} mm0, " + ("1" if shift else "mm1") +
                  "\nmovq qword ptr [0x200], mm0\nmov eax, dword ptr [0x204]\nemms")
        paths.append(generate(name, "packed", [("lanes", source, [
            ("data_mem[128]", int.from_bytes(result[:4], "little"), 0xffffffff),
            ("eax", int.from_bytes(result[4:], "little"), 0xffffffff)])]))
    paths.append(generate("movq", "packed", [("copy", setup_mmx() +
        "movq qword ptr [0x200], mm0\nmov eax, dword ptr [0x204]\nemms",
        [("data_mem[128]", int.from_bytes(a[:4], "little"), 0xffffffff),
         ("eax", int.from_bytes(a[4:], "little"), 0xffffffff)])]))
    paths.append(generate("movd", "packed", [("copy", "mov eax, 0x12345678\nmovd mm0, eax\n"
        "movd eax, mm0\nemms", [("eax", 0x12345678, 0xffffffff)])]))
    for name, fn in (("add", lambda x, y: x+y), ("sub", lambda x, y: x-y),
                     ("mul", lambda x, y: x*y), ("div", lambda x, y: x/y),
                     ("min", min), ("max", max)):
        for suffix in ("ps", "ss"):
            x, y = 4.0, 2.0
            source = (f"mov dword ptr [0x220], {float_bits(x)}\n"
                      f"mov dword ptr [0x230], {float_bits(y)}\n"
                      f"movss xmm0, dword ptr [0x220]\nmovss xmm1, dword ptr [0x230]\n"
                      f"{name}{suffix} xmm0, xmm1\nmovss dword ptr [0x200], xmm0")
            paths.append(generate(name + suffix, "float", [("scalar_lane", source, [
                ("data_mem[128]", float_bits(fn(x, y)), 0xffffffff)])]))
    return paths


def sse_tests():
    paths = []
    full = 0xffffffff
    bits = lambda x: int.from_bytes(struct.pack("<f", x), "little")
    regs = ("eax", "ebx", "ecx", "edx")

    def setup(a, b):
        lines = [f"mov dword ptr [{base + i * 4:#x}], {value}"
                 for base, values in ((0x220, a), (0x240, b))
                 for i, value in enumerate(values)]
        return "\n".join(lines) + "\nmovups xmm0, xmmword ptr [0x220]\nmovups xmm1, xmmword ptr [0x240]\n"

    def finish(instruction, expected):
        source = instruction + "\nmovups xmmword ptr [0x200], xmm0\n"
        source += "\n".join(f"mov {reg}, dword ptr [{0x200 + i * 4:#x}]" for i, reg in enumerate(regs))
        return source, [(reg, value, full) for reg, value in zip(regs, expected)]

    a = [bits(x) for x in (4, 9, 16, 25)]
    b = [bits(x) for x in (2, 3, 4, 5)]
    for name, fn in (("add", lambda x, y: x+y), ("sub", lambda x, y: x-y),
                     ("mul", lambda x, y: x*y), ("div", lambda x, y: x/y),
                     ("min", min), ("max", max)):
        expected = [bits(fn(x, y)) for x, y in zip((4, 9, 16, 25), (2, 3, 4, 5))]
        source, checks = finish(name + "ps xmm0, xmm1", expected)
        paths.append(generate(name + "ps", "lanes", [("packed", setup(a, b) + source, checks)]))
        expected = [bits(fn(4, 2)), *a[1:]]
        source, checks = finish(name + "ss xmm0, xmm1", expected)
        paths.append(generate(name + "ss", "lanes", [("scalar", setup(a, b) + source, checks)]))
    for name, fn in (("andps", lambda x, y: x & y), ("andnps", lambda x, y: ~x & y),
                     ("orps", lambda x, y: x | y), ("xorps", lambda x, y: x ^ y)):
        expected = [fn(x, y) & full for x, y in zip(a, b)]
        source, checks = finish(name + " xmm0, xmm1", expected)
        paths.append(generate(name, "bits", [("packed", setup(a, b) + source, checks)]))
    for name, instruction, expected in (
        ("unpcklps", "unpcklps xmm0, xmm1", [a[0], b[0], a[1], b[1]]),
        ("unpckhps", "unpckhps xmm0, xmm1", [a[2], b[2], a[3], b[3]]),
        ("shufps", "shufps xmm0, xmm1, 0x1b", [a[3], a[2], b[1], b[0]]),
        ("movhlps", "movhlps xmm0, xmm1", [b[2], b[3], a[2], a[3]]),
        ("movlhps", "movlhps xmm0, xmm1", [a[0], a[1], b[0], b[1]]),
        ("movaps", "movaps xmm0, xmm1", b),
        ("movups", "movups xmm0, xmm1", b),
        ("movss", "movss xmm0, xmm1", [b[0], *a[1:]]),
        ("movlps", "movlps xmm0, qword ptr [0x240]", [b[0], b[1], a[2], a[3]]),
        ("movhps", "movhps xmm0, qword ptr [0x240]", [a[0], a[1], b[0], b[1]]),
    ):
        source, checks = finish(instruction, expected)
        paths.append(generate(name, "lanes", [("copy", setup(a, b) + source, checks)]))
    for suffix in ("ps", "ss"):
        expected = [full] * 4 if suffix == "ps" else [full, *b[1:]]
        source, checks = finish(f"cmplt{suffix} xmm0, xmm1", expected)
        paths.append(generate("cmp" + suffix, "compare", [("less", setup(b, a) + source, checks)]))
    for name in ("comiss", "ucomiss"):
        paths.append(generate(name, "flags", [("greater", setup(a, b) + f"{name} xmm0, xmm1",
                                                [("flags", 0, 0x45)])]))
    sign_a = [0x80000000, 0, 0xbf800000, 0x3f800000]
    paths.append(generate("movmskps", "mask", [("signs", setup(sign_a, b) + "movmskps eax, xmm0",
                                                  [("eax", 5, full)])]))
    paths.append(generate("ldmxcsr", "control", [("roundtrip",
        "mov dword ptr [0x220], 0x1f80\nldmxcsr dword ptr [0x220]\nstmxcsr dword ptr [0x200]",
        [("data_mem[128]", 0x1f80, 0xffff)])]))
    paths.append(generate("stmxcsr", "control", [("default", "stmxcsr dword ptr [0x200]",
                                                 [("data_mem[128]", 0x1f80, 0xffff)])]))
    for name, values, result in (
        ("sqrt", (4, 9, 16, 64), (2, 3, 4, 8)),
        ("rcp", (1, 2, 4, 8), (1, 0.5, 0.25, 0.125)),
        ("rsqrt", (1, 4, 16, 64), (1, 0.5, 0.25, 0.125)),
    ):
        source, checks = finish(name + "ps xmm0, xmm1", [bits(x) for x in result])
        paths.append(generate(name + "ps", "lanes", [("packed", setup(a, [bits(x) for x in values]) + source, checks)]))
        source, checks = finish(name + "ss xmm0, xmm1", [bits(result[0]), *a[1:]])
        paths.append(generate(name + "ss", "lanes", [("scalar", setup(a, [bits(x) for x in values]) + source, checks)]))
    for name in ("cvtss2si", "cvttss2si"):
        paths.append(generate(name, "integer", [("convert", setup(a, b) + f"{name} eax, xmm1",
                                               [("eax", 2, full)])]))
    source, checks = finish("cvtsi2ss xmm0, eax", [bits(7), *a[1:]])
    paths.append(generate("cvtsi2ss", "float", [("convert", setup(a, b) + "mov eax, 7\n" + source, checks)]))
    for name in ("cvtps2pi", "cvttps2pi"):
        source = setup(a, b) + f"{name} mm0, xmm1\nmovq qword ptr [0x200], mm0\nmov eax, dword ptr [0x204]\nemms"
        paths.append(generate(name, "integer", [("convert", source, [
            ("data_mem[128]", 2, full), ("eax", 3, full)])]))
    source, checks = finish("cvtpi2ps xmm0, mm1", [bits(7), bits(9), *a[2:]])
    source = ("mov dword ptr [0x280], 7\nmov dword ptr [0x284], 9\n"
              "movq mm1, qword ptr [0x280]\n" + source + "\nemms")
    paths.append(generate("cvtpi2ps", "float", [("convert", setup(a, b) + source, checks)]))
    return paths


def rotate_boundary_tests():
    paths = []
    for op in ("rol", "ror", "rcl", "rcr"):
        cases = []
        for width, reg in ((8, "al"), (16, "ax"), (32, "eax")):
            mask = (1 << width) - 1
            value = 0x95a6c395 & mask
            for count in (0, 1, 8, 9, 16, 17, 24, 31, 32):
                for carry in (0, 1):
                    masked = count & 31
                    through_carry = op in ("rcl", "rcr")
                    ring_width = width + int(through_carry)
                    ring_mask = (1 << ring_width) - 1
                    ring = value | ((carry << width) if through_carry else 0)
                    effective = masked % ring_width
                    if op in ("rol", "rcl"):
                        rotated = ((ring << effective) | (ring >> (ring_width - effective))) & ring_mask
                    else:
                        rotated = ((ring >> effective) | (ring << (ring_width - effective))) & ring_mask
                    result = rotated & mask
                    cf = ((rotated >> width) & 1) if through_carry else (
                        ((result & 1) if op == "rol" else (result >> (width - 1))) if masked else carry)
                    if op in ("rol", "rcl"):
                        of = ((result >> (width - 1)) ^ cf) & 1
                    else:
                        of = ((result >> (width - 1)) ^ (result >> (width - 2))) & 1
                    flags = 0x44 | cf | ((of << 11) if masked == 1 else 0)
                    flag_mask = 0x0cd5 if masked == 1 else 0x00d5
                    source = (f"mov eax, 0x12340000\nmov {reg}, {value}\n"
                              "cmp eax, eax\n" + ("stc\n" if carry else "clc\n") +
                              f"mov cl, {count}\n{op} {reg}, cl")
                    expected = ((0x12340000 & ~mask) | result) & 0xffffffff
                    cases.append((f"{op}_{width}_{count}_carry_{carry}", source,
                                  [("eax", expected, 0xffffffff), ("flags", flags, flag_mask)]))
        paths.append(generate(op, "counts", cases))
    return paths


def sse_boundary_tests():
    paths = []
    predicates = (
        (False, True, False, False), (True, False, False, False),
        (True, True, False, False), (False, False, False, True),
        (True, False, True, True), (False, True, True, True),
        (False, False, True, True), (True, True, True, False),
    )
    comparisons = ((0x3f800000, 0x40000000), (0x3f800000, 0x3f800000),
                   (0x40000000, 0x3f800000), (0x7fc00001, 0x3f800000))
    cases = []
    for predicate, outcomes in enumerate(predicates):
        for relation, ((a, b), outcome) in enumerate(zip(comparisons, outcomes)):
            source = (f"mov dword ptr [0x220], {a}\n"
                      "mov dword ptr [0x224], 0x11223344\n"
                      f"mov dword ptr [0x240], {b}\n"
                      "movups xmm0, xmmword ptr [0x220]\n"
                      "movss xmm1, dword ptr [0x240]\n"
                      f"cmpss xmm0, xmm1, {predicate}\n"
                      "movups xmmword ptr [0x200], xmm0\n"
                      "mov eax, dword ptr [0x204]")
            cases.append((f"predicate_{predicate}_relation_{relation}", source,
                          [("data_mem[128]", 0xffffffff if outcome else 0, 0xffffffff),
                           ("eax", 0x11223344, 0xffffffff)]))
    paths.append(generate("cmpss", "predicates", cases))
    cases = []
    import math
    for rc in range(4):
        for index, value in enumerate((0.5, -0.5, 2.5, -2.5, 3.5, -3.5)):
            bits = int.from_bytes(struct.pack("<f", value), "little")
            expected = (round(value), math.floor(value), math.ceil(value), int(value))[rc]
            for truncate in (False, True):
                instruction = "cvttss2si" if truncate else "cvtss2si"
                result = int(value) if truncate else expected
                source = (f"mov dword ptr [0x220], {0x1f80 | (rc << 13)}\n"
                          "ldmxcsr dword ptr [0x220]\n"
                          f"mov dword ptr [0x224], {bits}\n"
                          "movss xmm0, dword ptr [0x224]\n"
                          f"{instruction} eax, xmm0")
                cases.append((f"rc_{rc}_value_{index}_truncate_{int(truncate)}", source,
                              [("eax", result & 0xffffffff, 0xffffffff)]))
    paths.append(generate("cvtss2si", "rounding", cases))
    return paths


def cmpxchg8b_tests():
    cases = []
    for mismatch in ("low", "high", "none"):
        for locked in (False, True):
            for offset in range(4):
                address = 0x200 + offset
                matched = mismatch == "none"
                low = 0x55667788 if mismatch == "low" else 0x11223344
                high = 0x99aabbcc
                compare_high = 0xdeadbeef if mismatch == "high" else high
                source = (f"mov dword ptr [{address:#x}], 0x11223344\n"
                          f"mov dword ptr [{address + 4:#x}], 0x99aabbcc\n"
                          "mov eax, 0\ncmp eax, 1\n"
                          f"mov eax, {low}\nmov edx, {compare_high}\n"
                          "mov ebx, 0x12345678\nmov ecx, 0xabcdef01\n"
                          + ("lock " if locked else "") + f"cmpxchg8b qword ptr [{address:#x}]\n"
                          f"mov esi, dword ptr [{address + 4:#x}]\n"
                          f"mov edi, dword ptr [{address:#x}]")
                checks = [("eax", 0x11223344, 0xffffffff), ("edx", high, 0xffffffff),
                          ("esi", 0xabcdef01 if matched else high, 0xffffffff),
                          ("edi", 0x12345678 if matched else 0x11223344, 0xffffffff),
                          ("flags", 0x95 | (0x40 if matched else 0), 0x8d5)]
                cases.append((f"mismatch_{mismatch}_locked_{int(locked)}_offset_{offset}", source, checks))
    return [generate("cmpxchg8b", "exchange", cases, check_cmpxchg_write=True)]


def bound_tests():
    paths = []
    for width, reg, unit, pair in ((16, "ax", "word", "dword"),
                                  (32, "eax", "dword", "qword")):
        mask = (1 << width) - 1
        for mode_name, modes in (("real", (0,)), ("protected", (1, 2))):
            if mode_name == "real":
                setup = ("mov sp, 0x800\ncall here\nhere: pop ax\nadd ax, handler-here\n"
                         "mov word ptr [0x14], ax\nmov ax, cs\nmov word ptr [0x16], ax\n")
                handler = (f"mov bp, sp\nadd word ptr [bp], after_bound-faulting\n"
                           "mov bx, 0x1234\niret\n")
            else:
                setup = ("mov esp, 0x800\ncallw here\nhere: pop ax\nadd ax, handler-here\n"
                         "mov word ptr [0x328], ax\nmov word ptr [0x32a], 8\n"
                         "mov word ptr [0x32c], 0x8e00\nmov word ptr [0x32e], 0\n"
                         "mov dword ptr [0x280], 0x0300002f\nmov word ptr [0x284], 0\nlidt [0x280]\n")
                handler = ("mov ebp, esp\nadd dword ptr [ebp], after_bound-faulting\n"
                           "mov bx, 0x1234\niretd\n")
            cases = []
            for lower, upper, value in ((-5, 5, -6), (-5, 5, -5), (-5, 5, 0),
                                        (-5, 5, 5), (-5, 5, 6), (5, -5, 0),
                                        (-(1 << (width - 1)), (1 << (width - 1)) - 1, -1)):
                outside = value < lower or value > upper
                source = (setup + f"mov {unit} ptr [0x220], {lower & mask}\n"
                          f"mov {unit} ptr [{0x220 + width // 8:#x}], {upper & mask}\n"
                          f"mov {reg}, {value & mask}\nmov bx, 0\nstc\n"
                          f"faulting: bound {reg}, {pair} ptr [0x220]\n"
                          "after_bound: jmp done\nhandler: " + handler + "done:")
                cases.append((f"lower_{lower}_upper_{upper}_value_{value}", source, [
                    ("eax", value & mask, mask), ("ebx", 0x1234 if outside else 0, 0xffff),
                    ("flags", 1, 1)]))
            paths.append(generate("bound", f"{unit}_{mode_name}", cases, modes))
            if width == 16:
                if mode_name == "real":
                    ud_setup = setup.replace("0x14", "0x18").replace("0x16", "0x1a")
                else:
                    ud_setup = (setup.replace("0x328", "0x330").replace("0x32a", "0x332")
                                .replace("0x32c", "0x334").replace("0x32e", "0x336")
                                .replace("0x0300002f", "0x03000037"))
                source = (ud_setup + "mov eax, 42\nmov bx, 0\nstc\n"
                          "faulting: .byte 0x62, 0xc0\nafter_bound: jmp done\nhandler: "
                          + handler + "done:")
                paths.append(generate("bound", f"register_{mode_name}", [
                    ("invalid_register", source, [("eax", 42, 0xffffffff),
                                                   ("ebx", 0x1234, 0xffff), ("flags", 1, 1)])], modes))
    return paths


def mxcsr_fault_tests():
    paths = []
    for mode_name, modes in (("real", (0,)), ("protected", (1, 2))):
        if mode_name == "real":
            setup = ("mov sp, 0x800\ncall here\nhere: pop ax\nadd ax, handler-here\n"
                     "mov word ptr [0x34], ax\nmov ax, cs\nmov word ptr [0x36], ax\n")
            handler = ("mov bp, sp\nadd word ptr [bp], after_load-faulting\n"
                       "mov bx, 0x1234\niret\n")
        else:
            setup = ("mov esp, 0x800\ncallw here\nhere: pop ax\nadd ax, handler-here\n"
                     "mov word ptr [0x368], ax\nmov word ptr [0x36a], 8\n"
                     "mov word ptr [0x36c], 0x8e00\nmov word ptr [0x36e], 0\n"
                     "mov dword ptr [0x280], 0x0300006f\nmov word ptr [0x284], 0\nlidt [0x280]\n")
            handler = ("mov ebp, esp\nadd dword ptr [ebp+4], after_load-faulting\n"
                       "add esp, 4\nmov bx, 0x1234\niretd\n")
        cases = []
        for value in (0x00000000, 0x00001f80, 0x0000ffff, 0x00010000, 0x80001f80):
            fault = bool(value >> 16)
            source = (setup + "mov dword ptr [0x224], 0x1f80\nldmxcsr [0x224]\n"
                      f"mov dword ptr [0x220], {value}\nmov bx, 0\nstc\n"
                      "faulting: ldmxcsr [0x220]\nafter_load: stmxcsr [0x200]\n"
                      "jmp done\nhandler: " + handler + "done:")
            cases.append((f"value_{value:08x}", source, [
                ("data_mem[128]", 0x1f80 if fault else value, 0xffffffff),
                ("ebx", 0x1234 if fault else 0, 0xffff), ("flags", 1, 1)]))
        paths.append(generate("ldmxcsr", f"reserved_{mode_name}", cases, modes))
    return paths


def sse_exception_tests():
    paths = []
    for vector, osxmm in ((6, False), (19, True)):
        for mode_name, modes in (("real", (0,)), ("protected", (1, 2))):
            if mode_name == "real":
                setup = (f"mov sp, 0x800\ncall here\nhere: pop ax\nadd ax, handler-here\n"
                         f"mov word ptr [{vector * 4:#x}], ax\nmov ax, cs\n"
                         f"mov word ptr [{vector * 4 + 2:#x}], ax\n")
                handler = ("mov bp, sp\nadd word ptr [bp], after_op-faulting\n"
                           "mov bx, 0x1234\niret\n")
            else:
                gate = 0x300 + vector * 8
                setup = (f"mov esp, 0x800\ncallw here\nhere: pop ax\nadd ax, handler-here\n"
                         f"mov word ptr [{gate:#x}], ax\nmov word ptr [{gate + 2:#x}], 8\n"
                         f"mov word ptr [{gate + 4:#x}], 0x8e00\nmov word ptr [{gate + 6:#x}], 0\n"
                         f"mov dword ptr [0x280], {((0x300 << 16) | (vector * 8 + 7)):#x}\n"
                         "mov word ptr [0x284], 0\nlidt [0x280]\n")
                handler = ("mov ebp, esp\nadd dword ptr [ebp], after_op-faulting\n"
                           "mov bx, 0x1234\niretd\n")
            cases = []
            for label, a, b, csr, status in (
                ("zero_divide", 0x3f800000, 0, 0x1d80, 0x04),
                ("invalid", 0, 0, 0x1f00, 0x01),
                ("precision", 0x3f800000, 0x40400000, 0x0f80, 0x20),
            ):
                source = (setup + "mov eax, cr4\n"
                          + ("or eax, 0x600\n" if osxmm else "and eax, 0xfffffbff\nor eax, 0x200\n")
                          + "mov cr4, eax\n"
                          f"mov dword ptr [0x220], {a:#x}\nmov dword ptr [0x224], {b:#x}\n"
                          f"mov dword ptr [0x228], {csr:#x}\nldmxcsr [0x228]\n"
                          "movss xmm0, dword ptr [0x220]\nmov bx, 0\nstc\n"
                          "faulting: divss xmm0, dword ptr [0x224]\n"
                          "after_op: stmxcsr [0x204]\nmovss dword ptr [0x200], xmm0\n"
                          "mov eax, dword ptr [0x204]\njmp done\nhandler: " + handler + "done:")
                cases.append((label, source, [("data_mem[128]", a, 0xffffffff),
                    ("eax", csr | status, 0xffffffff), ("ebx", 0x1234, 0xffff), ("flags", 1, 1)]))
            paths.append(generate("sse_exception", f"vector{vector}_{mode_name}", cases, modes))
    return paths


def simd_gate_tests():
    paths = []
    for vector, variants in ((6, ("osfxsr", "em")), (7, ("ts", "mmx_ts", "fx_ts"))):
        for mode_name, modes in (("real", (0,)), ("protected", (1, 2))):
            if mode_name == "real":
                setup = (f"mov sp, 0x800\ncall here\nhere: pop ax\nadd ax, handler-here\n"
                         f"mov word ptr [{vector * 4:#x}], ax\nmov ax, cs\n"
                         f"mov word ptr [{vector * 4 + 2:#x}], ax\n")
                handler = ("mov bp, sp\nadd word ptr [bp], after_op-faulting\n"
                           "mov bx, 0x1234\niret\n")
            else:
                gate = 0x300 + vector * 8
                setup = (f"mov esp, 0x800\ncallw here\nhere: pop ax\nadd ax, handler-here\n"
                         f"mov word ptr [{gate:#x}], ax\nmov word ptr [{gate + 2:#x}], 8\n"
                         f"mov word ptr [{gate + 4:#x}], 0x8e00\nmov word ptr [{gate + 6:#x}], 0\n"
                         f"mov dword ptr [0x280], {((0x300 << 16) | (vector * 8 + 7)):#x}\n"
                         "mov word ptr [0x284], 0\nlidt [0x280]\n")
                handler = ("mov ebp, esp\nadd dword ptr [ebp], after_op-faulting\n"
                           "mov bx, 0x1234\niretd\n")
            cases = []
            for variant in variants:
                control = ("mov eax, cr4\nand eax, 0xfffffdff\nmov cr4, eax\n"
                           if variant == "osfxsr" else
                           f"mov eax, cr0\nor eax, {4 if variant == 'em' else 8}\nmov cr0, eax\n")
                instruction = ("movq mm0, qword ptr [0x224]" if variant == "mmx_ts" else
                               "fxsave [0x400]" if variant == "fx_ts" else
                               "movss xmm0, dword ptr [0x224]")
                source = (setup + "mov dword ptr [0x220], 0x3fc00000\n"
                          "mov dword ptr [0x224], 0x40000000\n"
                          "mov dword ptr [0x400], 0x12345678\n"
                          "movss xmm0, dword ptr [0x220]\nmov bx, 0\n" + control +
                          f"faulting: {instruction}\nafter_op: mov eax, cr0\n"
                          "and eax, 0xfffffff3\nmov cr0, eax\nmov eax, cr4\n"
                          "or eax, 0x200\nmov cr4, eax\nmovss dword ptr [0x200], xmm0\n"
                          "mov eax, dword ptr [0x400]\njmp done\nhandler: " + handler + "done:")
                cases.append((variant, source, [("data_mem[128]", 0x3fc00000, 0xffffffff),
                                                ("eax", 0x12345678, 0xffffffff),
                                                ("ebx", 0x1234, 0xffff)]))
            paths.append(generate("simd_gate", f"vector{vector}_{mode_name}", cases, modes))
    return paths


def mmx_pack_boundary_tests():
    paths = []
    for name, source_width, dest_width, unsigned in (
        ("packsswb", 16, 8, False), ("packuswb", 16, 8, True),
        ("packssdw", 32, 16, False),
    ):
        if source_width == 16:
            a = (-129, -128, 127, 128)
            b = (-32768, -1, 0, 32767)
        else:
            a = (-32769, -32768)
            b = (32767, 32768)
        def packed(values, width):
            return sum((value & ((1 << width) - 1)) << (index * width)
                       for index, value in enumerate(values))
        lo = 0 if unsigned else -(1 << (dest_width - 1))
        hi = (1 << (dest_width if unsigned else dest_width - 1)) - 1
        result = packed([min(hi, max(lo, value)) for value in (*a, *b)], dest_width)
        data_a, data_b = packed(a, source_width), packed(b, source_width)
        source = "\n".join(f"mov dword ptr [{base + offset:#x}], {(data >> (offset * 8)) & 0xffffffff}"
                           for base, data in ((0x220, data_a), (0x228, data_b))
                           for offset in (0, 4))
        source += (f"\nmovq mm0, qword ptr [0x220]\nmovq mm1, qword ptr [0x228]\n"
                   f"{name} mm0, mm1\nmovq qword ptr [0x200], mm0\n"
                   "mov eax, dword ptr [0x204]\nemms")
        paths.append(generate(name, "saturation", [("boundaries", source, [
            ("data_mem[128]", result & 0xffffffff, 0xffffffff),
            ("eax", (result >> 32) & 0xffffffff, 0xffffffff)])]))
    return paths


def packed_integer_sse_tests():
    paths = []
    a = bytes((0x80, 0x7f, 0xff, 0x01, 0x20, 0xc0, 0x55, 0xaa))
    b = bytes((0x7f, 0x80, 0x01, 0xff, 0x10, 0x40, 0xaa, 0x55))

    def setup():
        lines = []
        for base, data in ((0x220, a), (0x228, b)):
            for i in range(2):
                value = int.from_bytes(data[i*4:i*4+4], "little")
                lines.append(f"mov dword ptr [{base + i*4:#x}], {value}")
        return "\n".join(lines) + "\nmovq mm0, qword ptr [0x220]\nmovq mm1, qword ptr [0x228]\n"

    def words(data, signed=False):
        return [int.from_bytes(data[i:i+2], "little", signed=signed) for i in range(0, 8, 2)]

    def pack(values):
        return b"".join((v & 0xffff).to_bytes(2, "little") for v in values)

    results = {
        "pavgb": bytes((x+y+1)//2 for x, y in zip(a, b)),
        "pavgw": pack((x+y+1)//2 for x, y in zip(words(a), words(b))),
        "pminub": bytes(min(x, y) for x, y in zip(a, b)),
        "pmaxub": bytes(max(x, y) for x, y in zip(a, b)),
        "pminsw": pack(min(x, y) for x, y in zip(words(a, True), words(b, True))),
        "pmaxsw": pack(max(x, y) for x, y in zip(words(a, True), words(b, True))),
        "pmulhuw": pack((x*y) >> 16 for x, y in zip(words(a), words(b))),
        "psadbw": sum(abs(x-y) for x, y in zip(a, b)).to_bytes(8, "little"),
        "pshufw": pack(words(b)[i] for i in (3, 2, 1, 0)),
    }
    for name, result in results.items():
        insn = f"{name} mm0, mm1" + (", 0x1b" if name == "pshufw" else "")
        source = setup() + insn + "\nmovq qword ptr [0x200], mm0\nmov eax, dword ptr [0x204]\nemms"
        paths.append(generate(name, "packed", [("lanes", source, [
            ("data_mem[128]", int.from_bytes(result[:4], "little"), 0xffffffff),
            ("eax", int.from_bytes(result[4:], "little"), 0xffffffff)])]))
    for name, insn, expected in (
        ("pmovmskb", "pmovmskb eax, mm0", sum((x >> 7) << i for i, x in enumerate(a))),
        ("pextrw", "pextrw eax, mm0, 2", words(a)[2]),
    ):
        paths.append(generate(name, "extract", [("value", setup() + insn + "\nemms",
                                                  [("eax", expected, 0xffffffff)])]))
    result = pack([*words(a)[:2], 0x1234, words(a)[3]])
    source = setup() + "mov eax, 0x1234\npinsrw mm0, eax, 2\nmovq qword ptr [0x200], mm0\nmov eax, dword ptr [0x204]\nemms"
    paths.append(generate("pinsrw", "insert", [("word", source, [
        ("data_mem[128]", int.from_bytes(result[:4], "little"), 0xffffffff),
        ("eax", int.from_bytes(result[4:], "little"), 0xffffffff)])]))
    return paths


def system_tests():
    paths = []
    full = 0xffffffff
    protected = (1, 2)
    cases = {
        ("cpuid", "vendor"): [("leaf_zero", "xor eax, eax\ncpuid", [
            ("eax", 1, full), ("ebx", 0x6e65704f, full),
            ("edx", 0x2d363858, full), ("ecx", 0x65657246, full)])],
        ("cpuid", "features"): [("leaf_one", "mov eax, 1\ncpuid", [
            ("eax", 0x400, full), ("edx", 1, full)])],
        ("in", "loopback"): [("fixed", "mov al, 0x5a\nout 0x80, al\nmov al, 0\nin al, 0x80",
                               [("eax", 0x5a, 0xff)]),
                              ("variable", "mov dx, 0x81\nmov al, 0xa6\nout dx, al\nmov al, 0\nin al, dx",
                               [("eax", 0xa6, 0xff)])],
        ("out", "loopback"): [("fixed", "mov al, 0x37\nout 0x80, al\nin al, 0x80",
                                [("eax", 0x37, 0xff)]),
                               ("variable", "mov dx, 0x81\nmov al, 0x92\nout dx, al\nin al, dx",
                                [("eax", 0x92, 0xff)])],
        ("mov", "control_register"): [("cr0", "mov eax, cr0\nmov cr0, eax\nmov ebx, cr0\nxor eax, ebx",
                                        [("eax", 0, full)])],
        ("mov", "debug_register"): [("dr0", "mov eax, 0x12345678\nmov dr0, eax\nmov ebx, dr0",
                                     [("ebx", 0x12345678, full)])],
        ("smsw", "control"): [("low_word", "smsw ax\nmov ebx, cr0\nxor ax, bx",
                               [("eax", 0, 0xffff)])],
        ("lmsw", "control"): [("roundtrip", "smsw ax\nlmsw ax\nsmsw bx\nxor ax, bx",
                               [("eax", 0, 0xffff)]),
                              ("preserve_cr0", "mov ebx, cr0\nsmsw ax\nlmsw ax\nmov eax, cr0\nxor eax, ebx",
                               [("eax", 0, full)])],
        ("clts", "control"): [("clear_ts", "mov eax, cr0\nor eax, 8\nmov cr0, eax\nclts\nmov eax, cr0",
                                [("eax", 0, 8)])],
        ("rdtsc", "counter"): [("increases", "rdtsc\nmov ebx, eax\nrdtsc\ncmp eax, ebx\nseta al",
                                 [("eax", 1, 0xff)])],
        ("wrmsr", "roundtrip"): [("sysenter_esp", "mov ecx, 0x175\nmov eax, 0x12345678\nmov edx, 0xabcdef01\nwrmsr\nrdmsr",
                                   [("eax", 0x12345678, full), ("edx", 0xabcdef01, full)])],
        ("rdmsr", "roundtrip"): [("sysenter_cs", "mov ecx, 0x174\nmov eax, 0x28\nxor edx, edx\nwrmsr\nrdmsr",
                                   [("eax", 0x28, full), ("edx", 0, full)])],
        ("sgdt", "table"): [("roundtrip", "mov dword ptr [0x220], 0x03000017\nmov word ptr [0x224], 0\nlgdt [0x220]\nsgdt [0x200]",
                              [("data_mem[128]", 0x03000017, full)])],
        ("lgdt", "table"): [("roundtrip", "mov dword ptr [0x220], 0x03000017\nmov word ptr [0x224], 0\nlgdt [0x220]\nsgdt [0x200]",
                              [("data_mem[128]", 0x03000017, full)])],
        ("sidt", "table"): [("roundtrip", "mov dword ptr [0x220], 0x040000ff\nmov word ptr [0x224], 0\nlidt [0x220]\nsidt [0x200]",
                              [("data_mem[128]", 0x040000ff, full)])],
        ("lidt", "table"): [("roundtrip", "mov dword ptr [0x220], 0x040000ff\nmov word ptr [0x224], 0\nlidt [0x220]\nsidt [0x200]",
                              [("data_mem[128]", 0x040000ff, full)])],
    }
    for (name, target), vectors in cases.items():
        paths.append(generate(name, target, vectors))
    for reg, value in ((2, 0x12345678), (3, 0x1000), (4, 0x10)):
        source = f"mov eax, {value}\nmov cr{reg}, eax\nmov ebx, cr{reg}"
        paths.append(generate("mov", f"cr{reg}", [("roundtrip", source, [("ebx", value, full)])]))
    paths.append(generate("mov", "test_register", [("tr6",
        "mov eax, 0x12345678\n.byte 0x0f, 0x26, 0xf0\n.byte 0x0f, 0x24, 0xf3",
        [("ebx", 0x12345678, full)])]))
    tss = ("mov dword ptr [0x318], 0x05000067\nmov dword ptr [0x31c], 0x00008900\n"
           "mov dword ptr [0x220], 0x0300001f\nmov word ptr [0x224], 0\n"
           "lgdt [0x220]\nmov ax, 0x18\nltr ax\nstr bx")
    for name in ("ltr", "str"):
        paths.append(generate(name, "task_register", [("roundtrip", tss, [("ebx", 0x18, 0xffff)])], protected))
    for name in ("invd", "wbinvd", "wait"):
        paths.append(generate(name, "state", [("preserve", f"mov eax, 0x12345678\nstc\n{name}",
                                                [("eax", 0x12345678, full), ("flags", 1, 1)])]))
    paths.append(generate("invlpg", "page", [("invalidate", "mov eax, 0x1234\ninvlpg byte ptr [0x200]",
                                               [("eax", 0x1234, full)])], protected))
    for name, source, checks in (
        ("arpl", "mov ax, 0x10\nmov bx, 0x13\narpl ax, bx", [("eax", 0x13, 0xffff), ("flags", 0x40, 0x40)]),
        ("sldt", "xor ax, ax\nlldt ax\nsldt bx", [("ebx", 0, 0xffff)]),
        ("lldt", "xor ax, ax\nlldt ax\nsldt bx", [("ebx", 0, 0xffff)]),
        ("verr", "mov ax, 0x10\nverr ax", [("flags", 0x40, 0x40)]),
        ("verw", "mov ax, 0x10\nverw ax", [("flags", 0x40, 0x40)]),
        ("lar", "mov ax, 0x10\nlar ebx, eax", [("flags", 0x40, 0x40)]),
        ("lsl", "mov ax, 0x10\nlsl ebx, eax", [("flags", 0x40, 0x40)]),
    ):
        paths.append(generate(name, "descriptor", [("valid", source, checks)], protected))
    paths.append(generate("pusha", "registers", [("restore", "mov sp, 0x800\nmov ax, 0x1234\npushaw\nxor ax, ax\npopaw",
                                                       [("eax", 0x1234, 0xffff), ("esp", 0x800, 0xffff)])]))
    paths.append(generate("popa", "registers", [("restore", "mov sp, 0x800\nmov ax, 0x1234\npushaw\nxor ax, ax\npopaw",
                                                      [("eax", 0x1234, 0xffff), ("esp", 0x800, 0xffff)])]))
    for name in ("lds", "les", "lfs", "lgs", "lss"):
        source = (f"mov word ptr [0x220], 0x1234\nmov word ptr [0x222], ds\n"
                  f"{name} ax, dword ptr [0x220]")
        paths.append(generate(name, "pointer", [("load", source, [("eax", 0x1234, 0xffff)])]))
    for name, source in (
        ("push", "mov sp, 0x800\nmov ax, ds\npush ds\npop es\nmov bx, es\nxor ax, bx"),
        ("pop", "mov sp, 0x800\nmov ax, ds\npush ds\npop es\nmov bx, es\nxor ax, bx"),
        ("mov", "mov ax, ds\nmov es, ax\nmov bx, es\nxor ax, bx"),
    ):
        paths.append(generate(name, "segment", [("copy", source, [("eax", 0, 0xffff)])]))
    return paths


def x87_control_tests():
    paths = []
    setup = ("fninit\nmov dword ptr [0x220], 0x3fc00000\n"
             "mov dword ptr [0x224], 0x40100000\nfld dword ptr [0x224]\n"
             "fld dword ptr [0x220]\n")
    for name, pop in (("fcom", False), ("fcomp", True)):
        expected = 0x3900 if pop else 0x3100
        source = setup + f"{name} st(1)\nfnstsw ax\nand ax, 0x7d00"
        paths.append(generate(name, "status", [("less", source, [("eax", expected, 0xffff)])]))
    paths.append(generate("fnstsw", "status", [("top", setup + "fnstsw ax\nand ax, 0x3800",
                                                  [("eax", 0x3000, 0xffff)])]))
    paths.append(generate("fnstcw", "control", [("default", "fninit\nfnstcw word ptr [0x200]",
                                                  [("data_mem[128]", 0x037f, 0xffff)])]))
    paths.append(generate("fldcw", "control", [("roundtrip",
        "fninit\nmov word ptr [0x220], 0x077f\nfldcw word ptr [0x220]\nfnstcw word ptr [0x200]",
        [("data_mem[128]", 0x077f, 0xffff)])]))
    paths.append(generate("fnclex", "status", [("preserve_top", setup + "fnclex\nfnstsw ax\nand ax, 0x3800",
                                                 [("eax", 0x3000, 0xffff)])]))
    paths.append(generate("fst", "stack", [("register", setup + "fst st(1)\nfxch st(1)\nfstp dword ptr [0x200]",
                                              [("data_mem[128]", 0x3fc00000, 0xffffffff)])]))
    for name, instruction, expected in (
        ("fld", "fld dword ptr [0x220]", 0x3fc00000),
        ("fstp", "fld dword ptr [0x220]\nfstp dword ptr [0x200]", 0x3fc00000),
    ):
        tail = "\nfstp dword ptr [0x200]" if name == "fld" else ""
        source = "fninit\nmov dword ptr [0x220], 0x3fc00000\n" + instruction + tail
        paths.append(generate(name, "float", [("copy", source, [("data_mem[128]", expected, 0xffffffff)])]))
    for name, store in (("fist", "fist word ptr [0x200]"), ("fistp", "fistp word ptr [0x200]")):
        source = "fninit\nmov word ptr [0x220], 7\nfild word ptr [0x220]\n" + store
        paths.append(generate(name, "integer", [("store", source, [("data_mem[128]", 7, 0xffff)])]))
    paths.append(generate("fninit", "control", [("reset", setup + "fninit\nfnstsw ax\nand ax, 0x3800",
                                                [("eax", 0, 0xffff)])]))
    for name, source, expected in (
        ("fld1", "fninit\nfld1\nfstp dword ptr [0x200]", 0x3f800000),
        ("fldz", "fninit\nfldz\nfstp dword ptr [0x200]", 0),
        ("fchs", "fninit\nfld1\nfchs\nfstp dword ptr [0x200]", 0xbf800000),
        ("fabs", "fninit\nfld1\nfchs\nfabs\nfstp dword ptr [0x200]", 0x3f800000),
    ):
        paths.append(generate(name, "float", [("value", source, [("data_mem[128]", expected, 0xffffffff)])]))
    for name, source, expected in (
        ("ftst", "fninit\nfldz\nftst\nfnstsw ax\nand ax, 0x4500", 0x4000),
        ("fincstp", "fninit\nfld1\nfincstp\nfnstsw ax\nand ax, 0x3800", 0),
        ("fdecstp", "fninit\nfdecstp\nfnstsw ax\nand ax, 0x3800", 0x3800),
    ):
        paths.append(generate(name, "status", [("value", source, [("eax", expected, 0xffff)])]))
    paths.append(generate("fnop", "state", [("preserve", "fninit\nfld1\nfnop\nfstp dword ptr [0x200]",
                                               [("data_mem[128]", 0x3f800000, 0xffffffff)])]))
    return paths


def x87_register_arithmetic_tests():
    paths = []
    setup = ("fninit\nmov dword ptr [0x220], 0x41000000\n"
             "mov dword ptr [0x224], 0x40000000\n"
             "fld dword ptr [0x220]\nfld dword ptr [0x224]\n")
    operations = (("fadd", 0x41200000), ("fmul", 0x41800000),
                  ("fsub", 0x40c00000), ("fsubr", 0xc0c00000),
                  ("fdiv", 0x40800000), ("fdivr", 0x3e800000))
    for name, expected in operations:
        for pop in (False, True):
            mnemonic = name + ("p" if pop else "")
            instruction = f"{mnemonic} st(1), st(0)\n"
            source = setup + instruction + "fnstsw ax\nand ax, 0x3800\n"
            if not pop:
                source += "fstp dword ptr [0x204]\n"
            source += "fstp dword ptr [0x200]"
            target = "pop" if pop else "sti"
            paths.append(generate(mnemonic, target, [("value", source, [
                ("data_mem[128]", expected, 0xffffffff),
                ("eax", 0x3800 if pop else 0x3000, 0xffff)])]))
    return paths


def x87_compare_tests():
    paths = []
    setup = ("fninit\nmov dword ptr [0x220], 0x3fc00000\n"
             "mov dword ptr [0x224], 0x40100000\n"
             "fld dword ptr [0x224]\nfld dword ptr [0x220]\n")
    for name, instruction, expected in (
        ("fcompp", "fcompp", 0x0100),
        ("fucom", "fucom st(1)", 0x3100),
        ("fucomp", "fucomp st(1)", 0x3900),
        ("fucompp", "fucompp", 0x0100),
    ):
        source = setup + instruction + "\nfnstsw ax\nand ax, 0x7f3f"
        paths.append(generate(name, "status", [("less", source, [("eax", expected, 0xffff)])]))
    nan_setup = ("fninit\nmov dword ptr [0x220], 0x7fc00001\n"
                 "fld1\nfld dword ptr [0x220]\nfnclex\n")
    for name, expected in (("fcom", 0x7501), ("fucom", 0x7500)):
        source = nan_setup + f"{name} st(1)\nfnstsw ax\nand ax, 0x7f3f"
        paths.append(generate(name, "nan", [("quiet", source, [("eax", expected, 0xffff)])]))
    for name, top in (("fcomi", 0x3000), ("fucomi", 0x3000),
                      ("fcomip", 0x3800), ("fucomip", 0x3800)):
        source = (setup + "mov ax, 0x7fff\nadd ax, 1\n"
                  f"{name} st, st(1)\npushf\npop cx\n"
                  "fnstsw ax\nand ax, 0x3800\nmov bx, ax\nmov ax, cx\nand ax, 0x08d5")
        paths.append(generate(name, "flags", [("less", source, [
            ("eax", 1, 0xffff), ("ebx", top, 0xffff)])]))
    return paths


def x87_wide_memory_tests():
    paths = []
    copy = ("fninit\nmov dword ptr [0x220], 0x54442d18\n"
            "mov dword ptr [0x224], 0x400921fb\nfld qword ptr [0x220]\n"
            "fstp qword ptr [0x200]\nmov eax, dword ptr [0x204]")
    paths.append(generate("fld", "double", [("roundtrip", copy, [
        ("data_mem[128]", 0x54442d18, 0xffffffff), ("eax", 0x400921fb, 0xffffffff)])]))
    for name, high in (("fadd", 0x40240000), ("fsub", 0x40180000),
                       ("fmul", 0x40300000), ("fdiv", 0x40100000)):
        source = ("fninit\nmov dword ptr [0x220], 0\nmov dword ptr [0x224], 0x40000000\n"
                  "mov dword ptr [0x228], 0\nmov dword ptr [0x22c], 0x40200000\n"
                  f"fld qword ptr [0x228]\n{name} qword ptr [0x220]\n"
                  "fstp qword ptr [0x200]\nmov eax, dword ptr [0x204]")
        paths.append(generate(name, "double", [("memory", source, [
            ("data_mem[128]", 0, 0xffffffff), ("eax", high, 0xffffffff)])]))
    for name, low, high in (("positive", 1, 1), ("negative", 0xffffffff, 0xfffffffe),
                            ("minimum", 0, 0x80000000)):
        source = (f"fninit\nmov dword ptr [0x220], {low}\nmov dword ptr [0x224], {high}\n"
                  "fild qword ptr [0x220]\nfistp qword ptr [0x200]\n"
                  "mov eax, dword ptr [0x204]")
        paths.append(generate("fild", "qword_" + name, [("roundtrip", source, [
            ("data_mem[128]", low, 0xffffffff), ("eax", high, 0xffffffff)])]))
    source = ("fninit\nmov dword ptr [0x220], 0x89abcdef\n"
              "mov dword ptr [0x224], 0xc1234567\nmov word ptr [0x228], 0x4000\n"
              "fld tbyte ptr [0x220]\nfstp tbyte ptr [0x200]\n"
              "mov eax, dword ptr [0x204]\nmovzx edx, word ptr [0x208]")
    paths.append(generate("fld", "extended", [("roundtrip", source, [
        ("data_mem[128]", 0x89abcdef, 0xffffffff), ("eax", 0xc1234567, 0xffffffff),
        ("edx", 0x4000, 0xffffffff)])]))
    return paths


def x87_integer_arithmetic_tests():
    paths = []
    operations = (("fiadd", 0x41200000), ("fimul", 0x41800000),
                  ("fisub", 0x40c00000), ("fisubr", 0xc0c00000),
                  ("fidiv", 0x40800000), ("fidivr", 0x3e800000))
    for size, width in (("word", 16), ("dword", 32)):
        setup = ("fninit\nmov dword ptr [0x220], 0x41000000\n"
                 "mov dword ptr [0x224], 2\nfld dword ptr [0x220]\n")
        for name, expected in operations:
            source = setup + f"{name} {size} ptr [0x224]\nfstp dword ptr [0x200]"
            paths.append(generate(name, f"integer{width}", [("value", source, [
                ("data_mem[128]", expected, 0xffffffff)])]))
        for name, top in (("ficom", 0x3800), ("ficomp", 0)):
            source = (setup + f"{name} {size} ptr [0x224]\n"
                      "fnstsw ax\nand ax, 0x7f3f")
            paths.append(generate(name, f"integer{width}", [("greater", source, [
                ("eax", top, 0xffff)])]))
    return paths


def x87_stack_fault_tests():
    paths = []
    for name, source, expected in (
        ("underflow", "fninit\nfadd st, st(1)\nfnstsw ax\nand ax, 0x3a7f", 0x0041),
        ("overflow", "fninit\n" + "fld1\n" * 9 + "fnstsw ax\nand ax, 0x3a7f", 0x3a41),
    ):
        paths.append(generate("x87_stack", name, [("status", source, [("eax", expected, 0xffff)])]))
    source = ("fninit\nfstp dword ptr [0x200]\nfnstsw ax\nand ax, 0x3a7f")
    paths.append(generate("fstp", "empty", [("indefinite", source, [
        ("data_mem[128]", 0xffc00000, 0xffffffff), ("eax", 0x0841, 0xffff)])]))
    source = ("fninit\nfld1\nfldz\nffree st(1)\nfxsave [0x500]\n"
              "fstp st(1)\nfxsave [0x700]\nmovzx eax, byte ptr [0x704]\n"
              "movzx ebx, byte ptr [0x504]")
    paths.append(generate("ffree", "tags", [("physical", source, [
        ("eax", 0x80, 0xffffffff), ("ebx", 0x40, 0xffffffff)])]))
    return paths


def x87_pending_exception_tests():
    paths = []
    setup = ("mov esp, 0x800\ncallw here\nhere: pop ax\nadd ax, handler-here\n"
             "mov word ptr [0x380], ax\nmov word ptr [0x382], 8\n"
             "mov word ptr [0x384], 0x8e00\nmov word ptr [0x386], 0\n"
             "mov dword ptr [0x280], 0x03000087\nmov word ptr [0x284], 0\nlidt [0x280]\n"
             "mov eax, cr0\nor eax, 0x20\nmov cr0, eax\n"
             "fninit\nmov word ptr [0x220], 0x037b\nfldcw word ptr [0x220]\n"
             "fld1\nfldz\nfdivp st(1), st(0)\nfnstsw ax\nmov word ptr [0x200], ax\n"
             "mov bx, 0\n")
    handler = ("mov ebp, esp\nadd dword ptr [ebp], after_op-faulting\n"
               "fnclex\nmov bx, 0x1234\niretd\n")
    for name, instruction in (("fwait", "fwait"), ("fld", "fld1")):
        source = (setup + f"faulting: {instruction}\nafter_op: mov eax, 0x12345678\n"
                  "jmp done\nhandler: " + handler + "done:")
        paths.append(generate(name, "pending_x87", [("deferred", source, [
            ("eax", 0x12345678, 0xffffffff), ("ebx", 0x1234, 0xffff),
            ("data_mem[128]", 0x8084, 0x8084)])], (1, 2)))
    return paths


def x87_constant_tests():
    paths = []
    constants = {
        "fldl2t": (0x4000, 0xd49a784bcd1b8afe, 0xd49a784bcd1b8aff, True),
        "fldl2e": (0x3fff, 0xb8aa3b295c17f0bb, 0xb8aa3b295c17f0bc, False),
        "fldpi":  (0x4000, 0xc90fdaa22168c234, 0xc90fdaa22168c235, False),
        "fldlg2": (0x3ffd, 0x9a209a84fbcff798, 0x9a209a84fbcff799, False),
        "fldln2": (0x3ffe, 0xb17217f7d1cf79ab, 0xb17217f7d1cf79ac, False),
    }
    for name, (exponent, lower, upper, nearest_lower) in constants.items():
        cases = []
        for rc in range(4):
            value = lower if rc in (1, 3) or (rc == 0 and nearest_lower) else upper
            source = (f"fninit\nmov word ptr [0x220], {0x037f | (rc << 10)}\n"
                      f"fldcw word ptr [0x220]\n{name}\nfstp tbyte ptr [0x200]\n"
                      "mov eax, dword ptr [0x204]\nmovzx ebx, word ptr [0x208]")
            cases.append((f"round_{rc}", source, [
                ("data_mem[128]", value & 0xffffffff, 0xffffffff),
                ("eax", value >> 32, 0xffffffff), ("ebx", exponent, 0xffff)]))
        paths.append(generate(name, "constant", cases))
    return paths


def x87_reserved_tests():
    paths = []
    setup = ("mov esp, 0x800\ncallw here\nhere: pop ax\nadd ax, handler-here\n"
             "mov word ptr [0x330], ax\nmov word ptr [0x332], 8\n"
             "mov word ptr [0x334], 0x8e00\nmov word ptr [0x336], 0\n"
             "mov dword ptr [0x280], 0x03000037\nmov word ptr [0x284], 0\nlidt [0x280]\n"
             "fninit\nmov bx, 0\n")
    handler = ("mov ebp, esp\nadd dword ptr [ebp], after_op-faulting\n"
               "mov bx, 0x1234\niretd\n")
    cases = []
    for name, encoding in (("register", "0xd9, 0xd1"), ("memory", "0xd9, 0x0e, 0x20, 0x02")):
        source = (setup + f"faulting: .byte {encoding}\nafter_op: mov eax, 0x12345678\n"
                  "jmp done\nhandler: " + handler + "done:")
        cases.append((name, source, [("eax", 0x12345678, 0xffffffff), ("ebx", 0x1234, 0xffff)]))
    paths.append(generate("x87_reserved", "invalid", cases, (1, 2)))
    return paths


def x87_conversion_exception_tests():
    paths = []
    setup = ("mov esp, 0x800\ncallw here\nhere: pop ax\nadd ax, handler-here\n"
             "mov word ptr [0x380], ax\nmov word ptr [0x382], 8\n"
             "mov word ptr [0x384], 0x8e00\nmov word ptr [0x386], 0\n"
             "mov dword ptr [0x280], 0x03000087\nmov word ptr [0x284], 0\nlidt [0x280]\n"
             "mov eax, cr0\nor eax, 0x20\nmov cr0, eax\nfninit\n"
             "mov dword ptr [0x200], 0xaaaaaaaa\n")
    handler = ("mov ebp, esp\nadd dword ptr [ebp], after_op-faulting\n"
               "fnclex\nmov bx, 0x1234\niretd\n")
    cases = []
    for name, body, value, status in (
        ("precision", "mov word ptr [0x220], 0x035f\nfldcw word ptr [0x220]\n"
         "mov dword ptr [0x224], 0x3fc00000\nfld dword ptr [0x224]\nfistp dword ptr [0x200]\n",
         2, 0x82a0),
        ("overflow", "mov word ptr [0x220], 0x0377\nfldcw word ptr [0x220]\n"
         "mov dword ptr [0x240], 0\nmov dword ptr [0x244], 0x80000000\n"
         "mov word ptr [0x248], 0x407f\nfld tbyte ptr [0x240]\nfstp dword ptr [0x200]\n",
         0xaaaaaaaa, 0xb888),
    ):
        source = (setup + body + "fnstsw ax\nmov word ptr [0x204], ax\nmov bx, 0\n"
                  "faulting: fwait\nafter_op: mov eax, 0x12345678\nmovzx edx, word ptr [0x204]\n"
                  "jmp done\nhandler: " + handler + "done:")
        cases.append((name, source, [("data_mem[128]", value, 0xffffffff),
                                    ("edx", status, 0xbabf),
                                    ("eax", 0x12345678, 0xffffffff), ("ebx", 0x1234, 0xffff)]))
    paths.append(generate("x87_conversion", "unmasked", cases, (1, 2)))
    return paths


def x87_arithmetic_exception_tests():
    cases = []
    for name, a_exp, b_exp, low, control, result_exp, status in (
        ("overflow", 0x7ffe, 0x4000, 0, 0x0377, 0x1fff, 0xb888),
        ("underflow", 0x0001, 0x3ffe, 0, 0x036f, 0x6000, 0xb890),
        ("underflow_precision", 0x0001, 0x3ffe, 1, 0x036f, 0x6000, 0xb8b0),
    ):
        source = (f"fninit\nmov dword ptr [0x240], {low}\nmov dword ptr [0x244], 0x80000000\n"
                  f"mov word ptr [0x248], {a_exp}\nmov dword ptr [0x250], {low}\n"
                  f"mov dword ptr [0x254], 0x80000000\nmov word ptr [0x258], {b_exp}\n"
                  f"fld tbyte ptr [0x240]\nfld tbyte ptr [0x250]\nmov word ptr [0x220], {control}\n"
                  "fldcw word ptr [0x220]\nfmulp st(1), st(0)\nfnstsw ax\nmovzx edx, ax\n"
                  "fnclex\nfstp tbyte ptr [0x200]\nmov eax, dword ptr [0x204]\n"
                  "movzx ebx, word ptr [0x208]")
        cases.append((name, source, [("data_mem[128]", 2 if low else 0, 0xffffffff),
                                     ("eax", 0x80000000, 0xffffffff), ("ebx", result_exp, 0xffff),
                                     ("edx", status, 0xbabf)]))
    return [generate("x87_arithmetic", "unmasked", cases)]


def fxstate_tests():
    paths = []
    setup = ("fninit\nfld1\nmov dword ptr [0x220], 0x3fc00000\n"
             "movss xmm0, dword ptr [0x220]\n"
             "mov dword ptr [0x224], 0x3f80\nldmxcsr [0x224]\n")
    paths.append(generate("fxsave", "state", [("layout",
        setup + "fxsave [0x300]\nmov eax, dword ptr [0x300]\n"
        "movzx ebx, byte ptr [0x304]\nmov edx, dword ptr [0x318]",
        [("eax", 0x3800037f, 0xffffffff), ("ebx", 0x80, 0xffffffff),
         ("edx", 0x3f80, 0xffffffff)])]))
    paths.append(generate("fxrstor", "state", [("roundtrip",
        setup + "fxsave [0x300]\nfninit\npxor xmm0, xmm0\n"
        "mov dword ptr [0x224], 0x1f80\nldmxcsr [0x224]\nfxrstor [0x300]\n"
        "fstp dword ptr [0x200]\nmovss dword ptr [0x204], xmm0\n"
        "mov eax, dword ptr [0x204]\nstmxcsr [0x208]\nmov edx, dword ptr [0x208]",
        [("data_mem[128]", 0x3f800000, 0xffffffff), ("eax", 0x3fc00000, 0xffffffff),
         ("edx", 0x3f80, 0xffffffff)])]))
    for mode_name, modes in (("real", (0,)), ("protected", (1, 2))):
        if mode_name == "real":
            setup = ("mov sp, 0x800\ncall here\nhere: pop ax\nadd ax, handler-here\n"
                     "mov word ptr [0x34], ax\nmov ax, cs\nmov word ptr [0x36], ax\n")
            handler = ("mov bp, sp\nadd word ptr [bp], after_op-faulting\n"
                       "mov bx, 0x1234\niret\n")
        else:
            setup = ("mov esp, 0x800\ncallw here\nhere: pop ax\nadd ax, handler-here\n"
                     "mov word ptr [0x368], ax\nmov word ptr [0x36a], 8\n"
                     "mov word ptr [0x36c], 0x8e00\nmov word ptr [0x36e], 0\n"
                     "mov dword ptr [0x280], 0x0300006f\nmov word ptr [0x284], 0\nlidt [0x280]\n")
            handler = ("mov ebp, esp\nadd dword ptr [ebp+4], after_op-faulting\n"
                       "add esp, 4\nmov bx, 0x1234\niretd\n")
        for name in ("fxsave", "fxrstor"):
            source = (setup + "mov bx, 0\n"
                      f"faulting: {name} [0x501]\nafter_op: mov eax, 0x12345678\n"
                      "jmp done\nhandler: " + handler + "done:")
            paths.append(generate(name, f"alignment_{mode_name}", [("fault", source, [
                ("eax", 0x12345678, 0xffffffff), ("ebx", 0x1234, 0xffff)])], modes))
        source = (setup + "fninit\nfld1\nfxsave [0x500]\n"
                  "mov dword ptr [0x518], 0x10000\nfninit\nmov bx, 0\n"
                  "faulting: fxrstor [0x500]\nafter_op: fnstsw ax\nand ax, 0x3800\n"
                  "jmp done\nhandler: " + handler + "done:")
        paths.append(generate("fxrstor", f"reserved_{mode_name}", [("fault", source, [
            ("eax", 0, 0xffff), ("ebx", 0x1234, 0xffff)])], modes))
    return paths


def remaining_transfer_tests():
    paths = []
    full = 0xffffffff
    for name in ("prefetchnta", "prefetcht0", "prefetcht1", "prefetcht2"):
        paths.append(generate(name, "state", [("preserve", f"mov eax, 0x12345678\n{name} byte ptr [0x200]",
                                              [("eax", 0x12345678, full)])]))
    paths.append(generate("sfence", "state", [("preserve", "mov eax, 0x12345678\nsfence",
                                              [("eax", 0x12345678, full)])]))
    paths.append(generate("movntps", "memory", [("store",
        "mov dword ptr [0x240], 0x12345678\nmov dword ptr [0x24c], 0xabcdef01\n"
        "movups xmm0, xmmword ptr [0x240]\nmovntps xmmword ptr [0x200], xmm0\nmov eax, dword ptr [0x20c]",
        [("data_mem[128]", 0x12345678, full), ("eax", 0xabcdef01, full)])]))
    paths.append(generate("movntq", "memory", [("store",
        "mov dword ptr [0x220], 0x12345678\nmov dword ptr [0x224], 0xabcdef01\n"
        "movq mm0, qword ptr [0x220]\nmovntq qword ptr [0x200], mm0\nmov eax, dword ptr [0x204]\nemms",
        [("data_mem[128]", 0x12345678, full), ("eax", 0xabcdef01, full)])]))
    paths.append(generate("maskmovq", "masked_store", [("alternating",
        "mov dword ptr [0x200], 0xaaaaaaaa\nmov dword ptr [0x204], 0xaaaaaaaa\n"
        "mov dword ptr [0x220], 0x44332211\nmov dword ptr [0x224], 0x88776655\n"
        "mov dword ptr [0x228], 0x80008000\nmov dword ptr [0x22c], 0x00800080\n"
        "movq mm0, qword ptr [0x220]\nmovq mm1, qword ptr [0x228]\n"
        "mov edi, 0x200\nmaskmovq mm0, mm1\nmov eax, dword ptr [0x204]\nemms",
        [("data_mem[128]", 0x44aa22aa, full), ("eax", 0xaa77aa55, full)])]))
    paths.append(generate("ins", "port", [("word",
        "mov dx, 0x80\nmov ax, 0xabcd\nout dx, ax\nmov di, 0x200\ncld\ninsw",
        [("data_mem[128]", 0xabcd, 0xffff), ("edi", 0x202, 0xffff)])]))
    paths.append(generate("outs", "port", [("word",
        "mov dx, 0x80\nmov word ptr [0x220], 0xabcd\nmov si, 0x220\ncld\noutsw\nin ax, dx",
        [("eax", 0xabcd, 0xffff), ("esi", 0x222, 0xffff)])]))
    paths.append(generate("emms", "state", [("preserve", "mov eax, 0x12345678\nemms",
                                              [("eax", 0x12345678, full)])]))
    return paths


def interrupt_tests():
    paths = []
    real = ("mov sp, 0x800\ncall here\nhere: pop ax\nadd ax, handler-here\n"
            "mov word ptr [0x80], ax\nmov ax, cs\nmov word ptr [0x82], ax\n"
            "int 0x20\njmp done\nhandler: mov bx, 0x1234\niret\ndone:")
    protected = ("mov esp, 0x800\ncallw here\nhere: pop ax\nadd ax, handler-here\n"
                 "mov word ptr [0x400], ax\nmov word ptr [0x402], 8\n"
                 "mov word ptr [0x404], 0x8e00\nmov word ptr [0x406], 0\n"
                 "mov dword ptr [0x280], 0x03000107\nmov word ptr [0x284], 0\nlidt [0x280]\n"
                 "int 0x20\njmp done\nhandler: mov bx, 0x1234\niretd\ndone:")
    for name in ("int", "iret"):
        paths.append(generate(name, "real_mode", [("return", real, [("ebx", 0x1234, 0xffff),
                                                                        ("esp", 0x800, 0xffff)])], (0,)))
        paths.append(generate(name, "protected_mode", [("return", protected, [("ebx", 0x1234, 0xffff),
                                                                                  ("esp", 0x800, 0xffff)])], (1, 2)))
    halt = ("mov sp, 0x800\ncall here\nhere: pop ax\nadd ax, handler-here\n"
            "mov word ptr [0x80], ax\nmov ax, cs\nmov word ptr [0x82], ax\n"
            "sti\nhlt\njmp done\nhandler: mov bx, 0x1234\niret\ndone:")
    paths.append(generate("hlt", "interrupt", [("resume", halt, [("ebx", 0x1234, 0xffff),
                                                                     ("esp", 0x800, 0xffff)])], (3,)))
    for name, vector, instruction in (("int3", 3, "int3"), ("into", 4, "mov al, 0x7f\nadd al, 1\ninto")):
        source = (f"mov sp, 0x800\ncall here\nhere: pop ax\nadd ax, handler-here\n"
                  f"mov word ptr [{vector * 4}], ax\nmov ax, cs\nmov word ptr [{vector * 4 + 2}], ax\n"
                  f"{instruction}\njmp done\nhandler: mov bx, 0x1234\niret\ndone:")
        paths.append(generate(name, "interrupt", [("return", source, [
            ("ebx", 0x1234, 0xffff), ("esp", 0x800, 0xffff)])], (0,)))
    paths.append(generate("into", "no_overflow", [("fallthrough", "xor ax, ax\ninto\nmov bx, 0x5678",
                                                  [("ebx", 0x5678, 0xffff)])], (0, 1, 2)))
    return paths


def far_transfer_tests():
    paths = []
    setup = ("mov sp, 0x800\ncallw here\nhere: pop ax\n"
             "add ax, target-here\nmov word ptr [0x220], ax\n"
             "mov ax, cs\nmov word ptr [0x222], ax\nmov bx, 0\n")
    paths.append(generate("jmp", "far_indirect", [("same_segment",
        setup + "ljmpw [0x220]\nmov bx, 1\ntarget: mov bx, 0x1234",
        [("ebx", 0x1234, 0xffff), ("esp", 0x800, 0xffff)])]))
    source = setup + "lcallw [0x220]\nmov bx, 0x5678\njmp done\ntarget: mov ax, 0x1234\nretfw\ndone:"
    checks = [("eax", 0x1234, 0xffff), ("ebx", 0x5678, 0xffff), ("esp", 0x800, 0xffff)]
    paths.append(generate("call", "far_indirect", [("return", source, checks)], (0,)))
    paths.append(generate("ret", "far", [("return", source, checks)], (0,)))
    protected_setup = ("mov esp, 0x800\ncallw here\nhere: pop ax\n"
                       "add ax, target-here\nmov word ptr [0x220], ax\n"
                       "mov word ptr [0x222], 0\nmov ax, cs\nmov word ptr [0x224], ax\n")
    for mode, prefix in ((1, "data32 "), (2, "")):
        protected_source = (protected_setup + f"{prefix}lcall [0x220]\nmov bx, 0x5678\njmp done\n"
                            f"target: mov ax, 0x1234\n{prefix}retf\ndone:")
        for name in ("call", "ret"):
            paths.append(generate(name, f"far_protected_{mode}", [("return", protected_source, checks)], (mode,)))
    return paths


def fast_system_call_tests():
    paths = []
    setup = ("mov esp, 0x900\nmov ecx, 0x174\nmov eax, 8\nxor edx, edx\nwrmsr\n"
             "mov ecx, 0x175\nmov eax, 0x800\nwrmsr\n"
             "callw here\nhere: pop ax\nadd ax, entered-here\nmovzx eax, ax\n"
             "mov ecx, 0x176\nwrmsr\nstc\nsti\nsysenter\nmov bx, 0xdead\njmp done\n"
             "entered: .code32\n")
    enter = setup + "mov bx, cs\nmov si, ss\nmov eax, esp\ndone:"
    paths.append(generate("sysenter", "transfer", [("selectors", enter, [
        ("ebx", 8, 0xffff), ("esi", 0x10, 0xffff), ("eax", 0x800, 0xffffffff),
        ("flags", 1, 0x201)])], (1, 2)))
    leave = (setup + "mov dword ptr [0x320], 0xffff\nmov dword ptr [0x324], 0x00cff300\n"
             "mov word ptr [0x318], 0x27\nlgdt [0x318]\nmov ax, 0x23\nmov ds, ax\n"
             "callw exit_here\nexit_here: pop ax\nadd ax, returned-exit_here\n"
             "movzx edx, ax\nmov ecx, 0x900\nsysexit\nmov bx, 0xdead\n"
             "returned: mov bx, cs\nmov si, ss\nmov eax, esp\ndone:")
    paths.append(generate("sysexit", "transfer", [("selectors", leave, [
        ("ebx", 0x1b, 0xffff), ("esi", 0x23, 0xffff), ("eax", 0x900, 0xffffffff)])], (1, 2)))
    for name in ("sysenter", "sysexit"):
        invalid = ("mov sp, 0x800\ncallw here\nhere: pop ax\nadd ax, handler-here\n"
                   "mov word ptr [0x34], ax\nmov ax, cs\nmov word ptr [0x36], ax\n"
                   f"mov ax, 0x1234\n{name}\nmov bx, 0xdead\njmp done\n"
                   "handler: mov bx, ax\ndone:")
        paths.append(generate(name, "real_mode_fault", [("general_protection", invalid, [
            ("ebx", 0x1234, 0xffff)])], (0,)))
    return paths


def write_verification_data(directory):
    """Write a single compiled bench for checking the same directed vectors."""
    directory.mkdir(parents=True, exist_ok=True)
    records = []
    labels = []
    for label, program, checks, mode, end32, enable_sse in VECTOR_RECORDS:
        record = pack_vector(program, checks, mode, end32, enable_sse)
        if label.startswith("isa_test_cmpxchg8b_exchange_tb:"):
            record |= 1 << 18
        records.append(f"{record:0681x}")
        labels.append(label)
    (directory / "vectors.hex").write_text("\n".join(records) + "\n", encoding="ascii")
    (directory / "labels.txt").write_text("\n".join(labels) + "\n", encoding="ascii")
    lines = [HEADER.format(filename="isa_verify_tb.sv", description="Combined ISA vector verification"),
             "`timescale 1ns/1ns", "module isa_verify_tb;",
             '    `include "tb/cpu/isa/isa_test_harness.svh"',
             f"    logic [2721: 0] vectors [0: {len(records) - 1}];",
             "    string vector_path;", "    int first_vector;", "    int last_vector;",
             "    int failures;", "    logic [1: 0] cmpxchg_write_seen;",
             "    always_ff @(posedge clk or negedge rst_n) begin",
             "        if (!rst_n)",
             "            cmpxchg_write_seen <= 2'b00;",
             "        else if (data_valid && data_write_enable && dut.u_pipeline.u_exu.cmpxchg8b_store_r) begin",
             "            if (data_address[31: 2] == 30'h0000_0080)",
             "                cmpxchg_write_seen[0] <= 1'b1;",
             "            if (data_address[31: 2] == 30'h0000_0081)",
             "                cmpxchg_write_seen[1] <= 1'b1;",
             "        end",
             "    end",
             "    task automatic verify_value(input string name, input logic [31: 0] got, expected);",
             "        if (got !== expected) begin",
             '            if (failures < 100) $display("FAIL %s got=%08h expected=%08h", name, got, expected);',
             "            failures++;", "        end", "    endtask",
             "    initial begin", "        clk = 1'b0;", "        rst_n = 1'b0;",
             '        if (!$value$plusargs("VECTORS=%s", vector_path))',
             '            $fatal(1, "FAIL missing VECTORS");',
             "        $readmemh(vector_path, vectors);",
             '        if (!$value$plusargs("FIRST=%d", first_vector)) first_vector = 0;',
             f'        if (!$value$plusargs("LAST=%d", last_vector)) last_vector = {len(records)};',
             "        for (int i = first_vector; i < last_vector; i++) begin",
             "            prepare_case(int'(vectors[i][2721: 2720]), vectors[i][17]);",
             "            load_program(vectors[i][2079: 32], int'(vectors[i][15: 0]));",
             '            run_case($sformatf("vector_%0d", i), 1\'b0, vectors[i][16]);',
             '            if (!case_completed) begin',
             '                if (failures < 100) $display("FAIL vector_%0d timeout", i);',
             '                failures++;',
             '            end',
             '            if (case_completed && vectors[i][18])',
             '                verify_value($sformatf("vector_%0d_write_cycles", i),',
             '                             {30\'d0, cmpxchg_write_seen}, 32\'d3);']
    for slot, location in enumerate(list(REGS) + ["data_mem[128]"]):
        lo = 2080 + 64 * slot
        expr = REGS.get(location, location)
        lines.extend([f"            if (case_completed && vectors[i][{lo + 63}: {lo + 32}] != 32'h0000_0000)",
                      f'                verify_value($sformatf("vector_%0d_{slot}", i),',
                      f"                            {expr} & vectors[i][{lo + 63}: {lo + 32}],",
                      f"                            vectors[i][{lo + 31}: {lo}]);"])
    lines.extend(["        end", '        if (failures != 0) $fatal(1, "FAIL %0d checks", failures);',
                  '        $display("isa_verify_tb PASS");',
                  "        $finish;", "    end", "endmodule", ""])
    (directory / "isa_verify_tb.sv").write_text("\n".join(lines), encoding="ascii", newline="\n")


def main():
    global WRITE_TESTBENCHES
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--verify-data", type=pathlib.Path,
                        help="Write a combined verification bench and vectors to a directory")
    args = parser.parse_args()
    WRITE_TESTBENCHES = args.verify_data is None
    paths = (binary_tests() + unary_tests() + shift_tests() + directed_tests()
             + bit_tests() + multiply_tests() + condition_tests() + stack_string_tests()
             + extension_tests() + additional_tests() + rotate_boundary_tests()
             + sse_tests() + sse_boundary_tests()
             + packed_integer_sse_tests() + mmx_pack_boundary_tests() + cmpxchg8b_tests() + bound_tests()
             + mxcsr_fault_tests() + sse_exception_tests() + simd_gate_tests()
             + system_tests() + x87_control_tests() + x87_register_arithmetic_tests() + x87_compare_tests()
             + x87_wide_memory_tests() + x87_integer_arithmetic_tests() + x87_stack_fault_tests()
             + x87_pending_exception_tests() + x87_constant_tests() + x87_reserved_tests()
             + x87_conversion_exception_tests() + x87_arithmetic_exception_tests()
             + fxstate_tests()
             + remaining_transfer_tests() + interrupt_tests()
             + far_transfer_tests() + fast_system_call_tests())
    ci_list = ROOT / "sim/filelists/ci_verilator_tbs.txt"
    entries = ci_list.read_text(encoding="ascii").splitlines()
    missing = [path for path in paths if path not in entries]
    if missing and WRITE_TESTBENCHES:
        with ci_list.open("a", encoding="ascii", newline="\n") as output:
            output.write("\n# Generated directed ISA testbenches.\n")
            output.write("\n".join(missing) + "\n")
    print(f"Generated {len(paths)} testbenches")
    if args.verify_data:
        write_verification_data(args.verify_data)


if __name__ == "__main__":
    main()
