#!/usr/bin/env bash
# Run every chipset testbench listed in the Verilator CI file list.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root" || exit 1
log_dir="${CHIPSET_LOG_DIR:-$root/build/chipset_directed}"
mkdir -p "$log_dir" || exit 1
failures=0
count=0
while IFS= read -r tb || [[ -n "$tb" ]]; do
    [[ "$tb" == tb/chipset/* ]] || continue
    name="$(basename "$tb" .sv)"
    count=$((count + 1))
    echo "Running $name"
    if bash scripts/sim_tb_verilator.sh --tb "$tb" >"$log_dir/$name.log" 2>&1; then
        echo "PASS $name"
    else
        echo "FAIL $name, see $log_dir/$name.log" >&2
        failures=$((failures + 1))
    fi
done < sim/filelists/ci_verilator_tbs.txt
echo "Chipset directed tests $count, failures $failures"
((count > 0 && failures == 0))
