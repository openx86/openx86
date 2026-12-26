#!/usr/bin/env python3
"""Summarize Verilator covergroup bins from chipset UVM coverage files."""

import argparse
from collections import defaultdict
from pathlib import Path
import re


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-dir", type=Path, default=Path("build/uvm_runs"))
    parser.add_argument("--seed", type=int)
    parser.add_argument("--missing", action="store_true")
    parser.add_argument("--require-complete", action="store_true",
                        help="Fail if a chipset covergroup or any declared bin is missing")
    args = parser.parse_args()
    suffix = f"_seed{args.seed}.dat" if args.seed is not None else "_seed*.dat"
    files = sorted(args.build_dir.glob(f"*/*{suffix}"))
    if not files:
        parser.error("No UVM coverage files found")
    bins = defaultdict(int)
    for path in files:
        with path.open(encoding="utf-8", errors="replace") as stream:
            for line in stream:
                if not line.startswith("C '"):
                    continue
                record, sep, count = line.rstrip().rpartition("' ")
                if not sep or not count.isdigit():
                    continue
                fields = {}
                for field in record.split("\x01"):
                    key, sep, value = field.partition("\x02")
                    if sep:
                        fields[key] = value
                if fields.get("t") == "covergroup" and "h" in fields:
                    bins[fields["h"]] += int(count)
    if not bins:
        parser.error("No covergroup bins found in the selected files")
    groups = defaultdict(list)
    for name, count in bins.items():
        group = name.rsplit(".", 2)[0]
        groups[group].append((name, count))
    print(f"Coverage files: {len(files)}")
    for group, entries in sorted(groups.items()):
        hit = sum(count > 0 for _, count in entries)
        print(f"{group}: {hit}/{len(entries)} bins hit")
        if args.missing:
            for name, count in sorted(entries):
                if not count:
                    print(f"  {name}")
    if args.require_complete:
        expected = {
            "uvm_bios_pkg::bios_smoke_test::cg_bios_windows",
            "uvm_chipset_extra_pkg::fdc_state_test::cg_fdc_decode",
            "uvm_chipset_extra_pkg::pci_state_test::cg_pci_decode",
            "uvm_chipset_extra_pkg::sysport_state_test::cg_sysport",
            "uvm_dma_pkg::dma_coverage::cg_dma_window",
            "uvm_lpt_pkg::lpt_coverage::cg_lpt_access",
            "uvm_pic_pkg::pic_coverage::cg_pic_access",
            "uvm_pit_pkg::pit_coverage::cg_pit_access",
            "uvm_ps2_pkg::ps2_coverage::cg_ps2_access",
            "uvm_rtc_pkg::rtc_coverage::cg_rtc_access",
            "uvm_uart_pkg::uart_coverage::cg_uart_access",
        }
        missing_groups = expected - groups.keys()
        missing_bins = sum(count == 0 for entries in groups.values() for _, count in entries)
        if missing_groups or missing_bins:
            print(f"Missing groups: {len(missing_groups)}, missing bins: {missing_bins}")
            for group in sorted(missing_groups):
                print(f"  {group}")
            return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
