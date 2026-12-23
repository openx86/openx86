#!/usr/bin/env python3
"""Calculate a conservative cache key for the standard Verilator TB build."""

import hashlib
import os
from pathlib import Path
import shlex
import subprocess
import sys


def add(digest, value):
    data = value if isinstance(value, bytes) else str(value).encode("utf-8")
    digest.update(len(data).to_bytes(8, "big"))
    digest.update(data)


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
    # Hash all HDL sources and headers in the supported include trees. Including
    # names as well as content catches additions and deletions of dependencies.
    roots = [Path("rtl"), Path("include"), Path("tb"), Path("emulator/rtl"), Path("emulator/tb"), Path(testbench).parent]
    for root in roots:
        if root.is_dir():
            paths.update(path for path in root.rglob("*") if path.is_file() and path.suffix.lower() in {".sv", ".svh", ".v", ".vh", ".inc"})
    for path in sorted(paths, key=lambda item: str(item)):
        add(digest, str(path))
        add(digest, path.read_bytes())
    print(digest.hexdigest())


if __name__ == "__main__":
    main()
