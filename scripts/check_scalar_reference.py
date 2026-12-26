#!/usr/bin/env python3
"""Compare the directed scalar test oracle against native x86 results."""

from pathlib import Path
import sys

from generate_isa_tests import arithmetic

reference = Path(__file__).resolve().parents[1] / "tb/cpu/isa/scalar_native_reference.hex"
count = 0
for line in reference.read_text(encoding="ascii").splitlines():
    op, width, a, b, carry, result, flags, mask = line.split()
    width, carry = int(width), int(carry)
    a, b, result, flags, mask = (int(value, 16) for value in (a, b, result, flags, mask))
    expected, expected_flags, expected_mask = arithmetic(op, a, b, width, carry)
    if op in ("cmp", "test"):
        expected = a
    if (expected != result or (expected_flags & mask) != (flags & mask)
            or expected_mask != mask):
        print(f"Mismatch: {line}", file=sys.stderr)
        raise SystemExit(1)
    count += 1
if count != 135:
    raise SystemExit(f"Expected 135 vectors, got {count}")
print(f"Native scalar reference PASS ({count} vectors)")
