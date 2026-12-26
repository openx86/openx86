#!/usr/bin/env python3
"""Summarize test_cpu.sh logs against the complete CI testbench list."""

import argparse
import csv
from pathlib import Path
import re
import sys


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("logs", nargs="+", type=Path)
    parser.add_argument("--list", type=Path, default=Path("sim/filelists/ci_verilator_tbs.txt"))
    args = parser.parse_args()
    expected = [line.strip() for line in args.list.read_text().splitlines()
                if line.strip() and not line.strip().startswith("#")]
    if len(expected) != len(set(expected)):
        parser.error("duplicate testbench in list")
    results = {}
    for path in args.logs:
        current = None
        for line in path.open(errors="replace"):
            line = line.rstrip()
            match = re.match(r"=== RUN (.+) ===$", line)
            if match:
                current = match[1]
                if current in results:
                    parser.error(f"duplicate run: {current}")
                results[current] = "failed"
            elif current and line.startswith("TB completed: "):
                if line.removeprefix("TB completed: ").strip() == Path(current).stem:
                    results[current] = "passed"
            elif current and line.startswith("FAIL: "):
                results[current] = "failed"
    unknown = set(results) - set(expected)
    if unknown:
        parser.error(f"unlisted testbench: {sorted(unknown)[0]}")
    writer = csv.writer(sys.stdout, lineterminator="\n")
    writer.writerow(("testbench", "result"))
    for tb in expected:
        writer.writerow((tb, results.get(tb, "not_run")))
    passed = sum(result == "passed" for result in results.values())
    print(f"Passed {passed}/{len(expected)} testbenches", file=sys.stderr)
    return int(passed != len(expected))


if __name__ == "__main__":
    raise SystemExit(main())
