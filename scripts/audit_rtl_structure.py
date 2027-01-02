#!/usr/bin/env python3
"""Inventory project-owned RTL and check module integration conventions."""

from __future__ import annotations

import argparse
import csv
import re
from collections import Counter, defaultdict
from dataclasses import dataclass
from pathlib import Path


@dataclass
class RtlModule:
    name: str
    path: str
    body: str
    ports: list[tuple[str, str]]
    parameters: list[str]
    localparams: list[str]
    testbench: str


def identifiers(text: str, keyword: str) -> list[str]:
    return [
        re.findall(r"\b\w+\b", match.group(1))[-1]
        for match in re.finditer(rf"\b{keyword}\s+([^=,\n]*?)\s*=", text)
    ]


def scan_modules(root: Path) -> list[RtlModule]:
    modules: list[RtlModule] = []
    for path in sorted((root / "rtl").rglob("*.sv")):
        if path.name.endswith(".h.sv"):
            continue
        source = re.sub(r"/\*.*?\*/|//[^\n]*", "", path.read_text(encoding="utf-8"), flags=re.S)
        relative = path.relative_to(root)
        for declaration in re.finditer(r"^\s*module\s+(\w+)\s*(.*?);", source, re.M | re.S):
            name, header = declaration.groups()
            body = source[declaration.end():].split("endmodule", 1)[0]
            ports = [
                (direction, re.findall(r"\b\w+\b", field)[-1])
                for direction, field in re.findall(
                    r"\b(input|output|inout)\b\s+([^,\n]+)", header
                )
            ]
            testbench = Path("tb", *relative.parts[1:-1], name + "_tb.sv")
            modules.append(RtlModule(
                name, relative.as_posix(), body, ports,
                identifiers(header, "parameter"), identifiers(body, "localparam"),
                testbench.as_posix(),
            ))
    return modules


def read_list(path: Path) -> list[str]:
    return [
        line.strip() for line in path.read_text(encoding="utf-8").splitlines()
        if line.strip() and not line.lstrip().startswith("#")
    ]


def check(root: Path, modules: list[RtlModule]) -> list[str]:
    issues: list[str] = []
    ci = set(read_list(root / "sim/filelists/ci_verilator_tbs.txt"))
    listed = {
        line for line in read_list(root / "sim/filelists/rtl.f")
        if line.startswith("rtl/")
    }
    expected = {module.path for module in modules}
    expected.update(
        path.relative_to(root).as_posix()
        for path in (root / "rtl").rglob("*_pkg.sv")
    )
    for name, count in Counter(module.name for module in modules).items():
        if count != 1:
            issues.append(f"Duplicate module name: {name}")
    for module in modules:
        port_names = [name for _, name in module.ports]
        if Path(module.path).stem != module.name:
            issues.append(f"{module.path}: module/file name mismatch")
        if len(set(port_names)) != len(port_names):
            issues.append(f"{module.path}: duplicate port declarations")
        for direction, name in module.ports:
            prefix = {"input": "i_", "output": "o_", "inout": "b_"}[direction]
            if name not in {"clk", "rst_n"} and not name.startswith(prefix):
                issues.append(f"{module.path}: invalid {direction} port name {name}")
        if "clk" in port_names and "rst_n" in port_names and port_names[-2:] != ["clk", "rst_n"]:
            issues.append(f"{module.path}: clk/rst_n are not the last ports")
        for names, prefix in ((module.parameters, "P_"), (module.localparams, "LP_")):
            for name in names:
                if not name.startswith(prefix):
                    issues.append(f"{module.path}: parameter {name} lacks {prefix} prefix")
        if re.search(r"^\s*logic\b[^;\n]*?\b\w+\s*=", module.body, re.M):
            issues.append(f"{module.path}: logic declaration initializer")
        if not (root / module.testbench).is_file():
            issues.append(f"{module.path}: missing mirrored {module.testbench}")
        elif module.testbench not in ci:
            issues.append(f"{module.path}: testbench missing from CI")
    for missing in sorted(expected - listed):
        issues.append(f"RTL source missing from rtl.f: {missing}")
    for stale in sorted(listed - expected):
        issues.append(f"Stale rtl.f entry: {stale}")
    for testbench in sorted(ci):
        if not (root / testbench).is_file():
            issues.append(f"Stale CI testbench entry: {testbench}")
    return issues


def write_inventory(path: Path, modules: list[RtlModule]) -> None:
    names = "|".join(re.escape(module.name) for module in modules)
    instance = re.compile(rf"\b({names})\s*(?:#\s*\(|\w+\s*\()")
    children = {module.name: Counter(instance.findall(module.body)) for module in modules}
    parents: dict[str, set[str]] = defaultdict(set)
    for parent, instances in children.items():
        for child in instances:
            parents[child].add(parent)
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow([
            "module", "rtl_file", "input_ports", "output_ports", "inout_ports",
            "parameters", "localparams", "instantiated_by", "child_instances",
            "testbench",
        ])
        for module in modules:
            count = Counter(direction for direction, _ in module.ports)
            writer.writerow([
                module.name, module.path, count["input"], count["output"], count["inout"],
                " ".join(module.parameters), " ".join(module.localparams),
                " ".join(sorted(parents[module.name])),
                " ".join(f"{name}:{quantity}" for name, quantity in sorted(children[module.name].items())),
                module.testbench,
            ])


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--csv", type=Path, help="Optional module inventory output")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    modules = scan_modules(root)
    issues = check(root, modules)
    if args.csv:
        write_inventory(args.csv, modules)
    print(f"RTL modules: {len(modules)}")
    print(f"Mirrored testbenches: {sum((root / m.testbench).is_file() for m in modules)}")
    for issue in issues:
        print(issue)
    print(f"Structural issues: {len(issues)}")
    return int(bool(issues))


if __name__ == "__main__":
    raise SystemExit(main())
