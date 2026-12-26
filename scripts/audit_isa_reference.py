#!/usr/bin/env python3
"""Index textual Intel Intrinsics Guide matches for RTL subops or ISA tests."""

import argparse
import collections
import csv
import json
import pathlib
import re
import sys
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parents[1]
GUIDE = ROOT / "references/intrinsics/Intel Intrinsics Guide/files/data.js"
DEFINES = ROOT / "include/openx86_defs.h.sv"


def read_guide(path):
    source = path.read_text(encoding="utf-8-sig")
    source = re.sub(r"\\\r?\n", "", source).strip()
    match = re.fullmatch(r"var data_js\s*=\s*(.*);", source, re.S)
    if not match:
        raise ValueError("Unexpected Intel Guide JavaScript format")
    return ET.fromstring(json.loads(match.group(1), strict=False))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--guide", type=pathlib.Path, default=GUIDE)
    parser.add_argument("--kind", choices=("mmx", "simd", "tests", "decode"), default="mmx")
    args = parser.parse_args()
    root = read_guide(args.guide)
    instructions = {}
    for intrinsic in root.findall("intrinsic"):
        for instruction in intrinsic.findall("instruction"):
            name = instruction.get("name", "").upper()
            instructions.setdefault(name, set()).add(intrinsic.get("name", ""))
    definitions = DEFINES.read_text(encoding="utf-8")
    writer = csv.writer(sys.stdout, lineterminator="\n")
    if args.kind in ("mmx", "simd"):
        mmx_ops = re.findall(r"`define\s+(MMX_OP_(\w+))\s+8'd\d+", definitions)
        entries = [(source, op.removesuffix("_IMM")) for source, op in mmx_ops]
    elif args.kind == "tests":
        paths = sorted((ROOT / "tb/cpu/isa").glob("isa_test_*_tb.sv"))
        entries = [(str(path.relative_to(ROOT)).replace("\\", "/"),
                    path.name.removeprefix("isa_test_").split("_", 1)[0].upper())
                   for path in paths]
    else:
        decoder = (ROOT / "rtl/cpu/pipeline/stage_2_dec/dec.sv").read_text(encoding="utf-8")
        forms = re.findall(r"output\s+logic(?:\s*\[[^]]+\])?\s+o_opcode_(\w+)", decoder)
        tests = collections.defaultdict(list)
        for path in sorted((ROOT / "tb/cpu/isa").glob("isa_test_*_tb.sv")):
            mnemonic = path.name.removeprefix("isa_test_").split("_", 1)[0].upper()
            tests[mnemonic].append(path.name)
        writer = csv.writer(sys.stdout, lineterminator="\n")
        writer.writerow(("decoder_output", "name_candidate", "test_filename_candidates"))
        condition_codes = ("a", "ae", "b", "be", "e", "g", "ge", "l",
                           "le", "ne", "no", "np", "ns", "o", "p", "s")
        families = {
            "CMOVCC": ["CMOV" + cc.upper() for cc in condition_codes],
            "JCC": ["J" + cc.upper() for cc in condition_codes],
            "SETCC": ["SET" + cc.upper() for cc in condition_codes],
        }
        for form in forms:
            parts = form.split("_")
            family = parts[0].lower() in ("x87", "mmx", "x86")
            mnemonic = (parts[1] if family and len(parts) > 1 else parts[0]).upper()
            candidates = [name for key in families.get(mnemonic, [mnemonic])
                          for name in tests[key]]
            writer.writerow(("o_opcode_" + form, mnemonic, " ".join(candidates)))
        return
    writer.writerow(("source", "mnemonic", "guide_intrinsics", "match_status"))
    for source, mnemonic in entries:
        matches = sorted(instructions.get(mnemonic, ()))
        writer.writerow((source, mnemonic, " ".join(matches),
                         "name match" if matches else "consult SDM"))


if __name__ == "__main__":
    main()
