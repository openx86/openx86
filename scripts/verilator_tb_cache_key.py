#!/usr/bin/env python3
"""Calculate a conservative cache key for the standard Verilator TB build."""

import hashlib
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys

INCLUDE_RE = re.compile(r"`include\s+\"([^\"]+)\"")
INCLUDE_DIRS = (
    Path("."),
    Path("include"),
    Path("rtl/cpu"),
    Path("rtl/cpu/include"),
    Path("rtl/cpu/core/pipeline/stage_5_exu"),
)
HDL_SUFFIXES = {".sv", ".svh", ".v", ".vh", ".inc", ".hex", ".mem"}


def add(digest, value):
    data = value if isinstance(value, bytes) else str(value).encode("utf-8")
    digest.update(len(data).to_bytes(8, "big"))
    digest.update(data)


def included_hdl_paths(start):
    """Return HDL files reachable via `include, or None if any include is unresolved."""
    seen = {start}
    queue = [start]
    while queue:
        current = queue.pop()
        for name in INCLUDE_RE.findall(current.read_text(errors="replace")):
            for base in (current.parent, *INCLUDE_DIRS):
                candidate = base / name
                if candidate.is_file():
                    if candidate not in seen:
                        seen.add(candidate)
                        queue.append(candidate)
                    break
            else:
                return None
    return seen


def main():
    command_file, testbench, top = sys.argv[1:]
    digest = hashlib.sha256()
    add(digest, "openx86-verilator-tb-cache-v1")
    add(digest, top)
    add(digest, Path(command_file).read_bytes())
    for name in ("PATH", "VERILATOR_ROOT", "CC", "CXX", "CFLAGS", "CXXFLAGS", "LDFLAGS", "CPPFLAGS", "MAKEFLAGS", "OBJCACHE", "SYSTEMC", "SYSTEMC_INCLUDE", "SYSTEMC_LIBDIR"):
        add(digest, name)
        add(digest, os.environ.get(name, ""))
    for command in (["verilator", "--version"], shlex.split(os.environ.get("CXX", "g++")) + ["--version"], ["make", "--version"]):
        add(digest, subprocess.check_output(command, stderr=subprocess.STDOUT))
    paths = {Path(testbench), Path(__file__), Path("scripts/sim_tb_verilator.sh")}
    uses_emulator = (Path(testbench).parts[0] == "emulator" or
                     Path(testbench).parent == Path("tb/soc") or
                     testbench == "tb/device/vga/vga_testcard_emulator_tb.sv")
    if uses_emulator:
        paths.update(path for path in Path("emulator/capture").rglob("*")
                     if path.is_file() and path.suffix.lower() in {".c", ".cc", ".cpp", ".h", ".hpp"})
    # Hash all HDL sources and headers in the supported include trees. Including
    # names as well as content catches additions and deletions of dependencies.
    roots = [Path("rtl"), Path("include"), Path("tb"), Path("emulator/rtl"), Path("emulator/tb"), Path(testbench).parent]
    for root in roots:
        if root.is_dir():
            paths.update(path for path in root.rglob("*") if path.is_file() and path.suffix.lower() in HDL_SUFFIXES)
    # Hash only the device models reachable from this TB so that unrelated TBs
    # keep their cache entries when a single device model is updated.
    deps = included_hdl_paths(Path(testbench))
    if uses_emulator:
        template_deps = included_hdl_paths(Path("tb/soc/tpl_tb.sv"))
        deps = (deps | template_deps) if deps is not None and template_deps is not None else None
    if deps is None:
        if Path("devices_model").is_dir():
            paths.update(path for path in Path("devices_model").rglob("*")
                         if path.is_file() and path.suffix.lower() in HDL_SUFFIXES)
    else:
        paths.update(path for path in deps if str(path).startswith("devices_model/"))
    for path in sorted(paths, key=lambda item: str(item)):
        add(digest, str(path))
        add(digest, path.read_bytes())
    print(digest.hexdigest())


if __name__ == "__main__":
    main()
