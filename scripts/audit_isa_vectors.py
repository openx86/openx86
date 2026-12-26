#!/usr/bin/env python3
"""Index instructions present in generated ISA vectors using GNU objdump.

The index records static presence, including setup instructions. It does not
prove execution or that an instruction's effects are checked.
"""

import argparse
import collections
import contextlib
import csv
import io
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile

import generate_isa_tests as vectors


def collect_vectors():
    vectors.WRITE_TESTBENCHES = False
    previous = sys.argv
    try:
        with tempfile.TemporaryDirectory() as directory, contextlib.redirect_stdout(io.StringIO()):
            sys.argv = ["generate_isa_tests.py", "--verify-data", directory]
            vectors.main()
    finally:
        sys.argv = previous
    return vectors.VECTOR_RECORDS


def disassemble(records, directory):
    instructions = [[] for _ in records]
    for bits in (16, 32):
        image = bytearray()
        positions = []
        for index, (_, program, _, mode, _, _) in enumerate(records):
            if (32 if mode == 2 else 16) != bits:
                continue
            positions.append((len(image), len(image) + len(program), index))
            image.extend(program)
            image.extend(b"\x90" * (16 + (-len(image) % 16)))
        if not image:
            continue
        path = Path(directory) / f"vectors{bits}.bin"
        path.write_bytes(image)
        output = subprocess.check_output([
            "objdump", "-D", "-z", "-b", "binary", "-m", "i386", "-M",
            f"intel,addr{bits},data{bits}", "--insn-width=16", str(path),
        ], text=True)
        position = 0
        for line in output.splitlines():
            match = re.match(r"\s*([0-9a-f]+):\s+([0-9a-f ]+)\t\s*(.+)", line)
            if not match:
                continue
            address = int(match[1], 16)
            while position < len(positions) and address >= positions[position][1]:
                position += 1
            if position == len(positions):
                break
            start, _, index = positions[position]
            if address >= start:
                words = match[3].lower().split()
                prefixes = []
                while len(words) > 1 and words[0] in {
                    "rep", "repz", "repnz", "lock", "data16", "addr16", "bnd", "notrack",
                    "cs", "ds", "ss", "es", "fs", "gs",
                }:
                    prefixes.append(words.pop(0))
                instructions[index].append({"offset": address - start, "mnemonic": words[0],
                                            "prefixes": prefixes,
                                            "bytes": match[2].strip()})
    return instructions


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--details", type=Path, help="Write per-vector disassembly and checks as JSONL")
    args = parser.parse_args()
    records = collect_vectors()
    with tempfile.TemporaryDirectory() as directory:
        instructions = disassemble(records, directory)
    index = collections.defaultdict(set)
    counts = collections.Counter()
    details = args.details.open("w", encoding="utf-8") if args.details else None
    try:
        for (label, program, checks, mode, end32, enable_sse), decoded in zip(records, instructions):
            for mnemonic in {entry["mnemonic"] for entry in decoded}:
                counts[mnemonic] += 1
                index[mnemonic].add(label.split(":", 1)[0])
            if details:
                details.write(json.dumps({"label": label, "mode": mode, "end32": end32,
                                          "enable_sse": enable_sse, "program": program.hex(),
                                          "checks": checks,
                                          "instructions": decoded}) + "\n")
    finally:
        if details:
            details.close()
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(("mnemonic", "vectors_containing_mnemonic", "testbenches"))
    for mnemonic in sorted(index):
        writer.writerow((mnemonic, counts[mnemonic], " ".join(sorted(index[mnemonic]))))


if __name__ == "__main__":
    main()
