#!/usr/bin/env bash
# Run the chipset UVM testbenches with Verilator and an Accellera UVM source tree.
set -euo pipefail

if [[ ! -f ${UVM_SRC:-}/uvm_pkg.sv ]]; then
    echo 'Set UVM_SRC to the Accellera UVM src directory (tested with UVM 2020.3.1).' >&2
    exit 2
fi
uvm_src=$(realpath "$UVM_SRC")
cd -- "$(dirname -- "$0")/.."
common=tb/chipset/uvm_common
log_dir=$(mktemp -d "${TMPDIR:-/tmp}/openx86-uvm.XXXXXX")
echo "UVM logs and builds: $log_dir"
trap 'find "$log_dir" -mindepth 2 -maxdepth 2 -type d -name obj -exec rm -rf -- {} +' EXIT

mapfile -t packages < <(find rtl -type f -name '*_pkg.sv' | LC_ALL=C sort)
mapfile -t modules < <(find rtl -type f -name '*.sv' ! -name '*_pkg.sv' | LC_ALL=C sort)
if (($# == 0)); then
    set -- pic uart rtc ps2 pit lpt eeprom dma bios
fi

failures=0
for suite; do
    case "$suite" in
        pic|uart|rtc|ps2|pit|lpt|eeprom|dma|bios) ;;
        *) echo "Unknown UVM suite: $suite" >&2; exit 2 ;;
    esac

    area="tb/chipset/uvm_$suite"
    top="tb_${suite}_top"
    run_dir="$log_dir/$suite"
    mkdir -p "$run_dir"
    interfaces=("$common/isa_if.sv")
    case "$suite" in
        bios) interfaces+=("$area/bios_if.sv") ;;
        eeprom) interfaces+=("$area/i2c_if.sv") ;;
    esac

    if ! verilator --binary --assert --timescale 1ns/1ps --converge-limit 10000 \
        --output-split 3000 --output-split-cfuncs 1500 -CFLAGS -O0 \
        -Wno-fatal -DUVM_NO_DPI -j "${VERILATOR_UVM_JOBS:-1}" --top-module "$top" \
        -I"$uvm_src" -I"$common" -I"$area" -Iinclude -Irtl/cpu -Irtl/cpu/include \
        -Irtl/cpu/pipeline/stage_5_exu/include --Mdir "$run_dir/obj" \
        "$uvm_src/uvm_pkg.sv" "${interfaces[@]}" "$common/uvm_chipset_pkg.sv" \
        "${packages[@]}" "${modules[@]}" "$area/uvm_${suite}_pkg.sv" "$area/$top.sv" \
        >"$run_dir/build.log" 2>&1; then
        echo "FAIL $suite build ($run_dir/build.log)"
        failures=$((failures + 1))
        continue
    fi

    test_types=(smoke)
    case "$suite" in
        dma|lpt) test_types+=(stress) ;;
    esac
    for kind in "${test_types[@]}"; do
        test_name="${suite}_${kind}_test"
        sim_log="$run_dir/$kind.log"
        if timeout "${VERILATOR_UVM_TIMEOUT:-60}" "$run_dir/obj/V$top" "+UVM_TESTNAME=$test_name" >"$sim_log" 2>&1 &&
           grep -Fq '[RESULT] *** TEST PASSED ***' "$sim_log" &&
           grep -Eq '^UVM_ERROR[[:space:]]*:[[:space:]]*0[[:space:]]*$' "$sim_log" &&
           grep -Eq '^UVM_FATAL[[:space:]]*:[[:space:]]*0[[:space:]]*$' "$sim_log"; then
            echo "PASS $test_name"
        else
            echo "FAIL $test_name ($sim_log)"
            failures=$((failures + 1))
        fi
    done
done

((failures == 0))
