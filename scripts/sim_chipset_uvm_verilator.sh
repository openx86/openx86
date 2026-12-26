#!/usr/bin/env bash
# Run all chipset UVM environments using Verilator.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
uvm_commit=656f20d087370a7c742e00188d20bbf30fa95339
uvm_home="${UVM_HOME:-$root/build/uvm-verilator}"
build_root="${UVM_BUILD_DIR:-$root/build/uvm_runs}"
module=all
seed=1
jobs=4
timeout_seconds=180
list=0
lint=0
while (($#)); do
    case "$1" in
        --module) module="${2:?Missing module}"; shift 2 ;;
        --seed) seed="${2:?Missing seed}"; shift 2 ;;
        --jobs) jobs="${2:?Missing jobs}"; shift 2 ;;
        --timeout) timeout_seconds="${2:?Missing timeout}"; shift 2 ;;
        --list) list=1; shift ;;
        --lint) lint=1; shift ;;
        *) echo "Unknown argument: $1" >&2; exit 2 ;;
    esac
done
all_modules=(bios dma fdc lpt pci pic pit ps2 rtc sysport uart)
modules=("${all_modules[@]}")
if [[ "$module" != all ]]; then
    found=0
    for m in "${all_modules[@]}"; do [[ "$m" == "$module" ]] && found=1; done
    if ((!found)); then echo "Unknown module: $module" >&2; exit 2; fi
    modules=("$module")
fi
if ((list)); then
    for m in "${modules[@]}"; do
        if [[ "$m" == fdc || "$m" == pci || "$m" == sysport ]]; then
            echo "$m: ${m}_state_test"
        else
            echo "$m: ${m}_smoke_test"
        fi
        if [[ "$m" == dma || "$m" == lpt ]]; then echo "$m: ${m}_stress_test"; fi
    done
    exit 0
fi
if [[ ! "$seed" =~ ^[0-9]+$ || ! "$jobs" =~ ^[1-9][0-9]*$ || ! "$timeout_seconds" =~ ^[1-9][0-9]*$ ]]; then
    echo "Seed, jobs and timeout must be valid integers." >&2
    exit 2
fi
command -v verilator >/dev/null || { echo "Verilator is required." >&2; exit 1; }
if [[ ! -f "$uvm_home/src/uvm_pkg.sv" ]]; then
    if [[ -n "${UVM_HOME:-}" ]]; then
        echo "UVM_HOME must contain src/uvm_pkg.sv." >&2
        exit 1
    fi
    mkdir -p "$uvm_home"
    git -C "$uvm_home" init -q
    git -C "$uvm_home" fetch --depth 1 https://github.com/verilator/uvm.git "$uvm_commit"
    git -C "$uvm_home" checkout -q --detach FETCH_HEAD
fi
declare -A rtl=(
    [bios]=chip_pc_bios_eeprom [dma]=chip_8237_dma [fdc]=chip_82077_fdc
    [lpt]=chip_centronics_lpt [pci]=chip_i440fx_pci_stub [sysport]=chip_pc_sysport
    [pic]=chip_8259_pic [pit]=chip_8254_pit [ps2]=chip_i8042_ps2
    [rtc]=chip_mc146818_rtc [uart]=chip_ns16550_com
)
sources=("$uvm_home/src/uvm_pkg.sv" tb/chipset/uvm_common/isa_if.sv
         tb/chipset/uvm_common/chipset_aux_if.sv tb/chipset/uvm_common/uvm_chipset_pkg.sv
         tb/chipset/uvm_common/uvm_chipset_extra_pkg.sv tb/chipset/uvm_bios/bios_if.sv
         rtl/device/ps2/ps2_host_phy.sv)
includes=("+incdir+$uvm_home/src" +incdir+tb/chipset/uvm_common)
for m in "${all_modules[@]}"; do
    sources+=("rtl/chipset/${rtl[$m]}.sv")
    includes+=("+incdir+tb/chipset/uvm_$m")
done
for m in bios dma lpt pic pit ps2 rtc uart; do sources+=("tb/chipset/uvm_$m/uvm_${m}_pkg.sv"); done
for m in "${all_modules[@]}"; do sources+=("tb/chipset/uvm_$m/tb_${m}_top.sv"); done
sources+=(tb/chipset/uvm_common/tb_chipset_uvm_top.sv)
flags=(--timing --assert --coverage --timescale 1ns/1ps -Wno-fatal -Wno-TIMESCALEMOD
       +define+UVM_NO_DPI +define+OPENX86_UVM_COMBINED)
dir="$build_root/combined"
mkdir -p "$dir"
if ((lint)); then
    verilator --lint-only "${flags[@]}" "${includes[@]}" "${sources[@]}" --top-module tb_chipset_uvm_top
    exit
fi
key="$({
    printf '%s\0' "$(verilator --version)|$jobs|$uvm_home|${flags[*]}"
    find "$uvm_home/src" tb/chipset/uvm_common tb/chipset/uvm_{bios,dma,fdc,lpt,pci,pic,pit,ps2,rtc,sysport,uart} -type f \( -name '*.sv' -o -name '*.svh' \) -print0
    printf '%s\0' "${sources[@]}"
} | python3 -c '
import hashlib, pathlib, sys
parts = sys.stdin.buffer.read().split(b"\0")
h = hashlib.sha256(parts[0])
for name in sorted(set(parts[1:])):
    if name:
        p = pathlib.Path(name.decode())
        h.update(str(p).encode())
        h.update(p.read_bytes())
print(h.hexdigest())
')"
binary="$dir/Vtb_chipset_uvm_top"
if [[ ! -x "$binary" || ! -f "$dir/.build-key" || "$(cat "$dir/.build-key")" != "$key" ]]; then
    echo "Building combined chipset UVM"
    rm -f "$dir/.build-key"
    if ! verilator --binary -j "$jobs" --output-split 20000 --output-split-cfuncs 500 \
        "${flags[@]}" "${includes[@]}" "${sources[@]}" --top-module tb_chipset_uvm_top \
        --Mdir "$dir" >"$dir/build.log" 2>&1; then
        echo "Build failed, see $dir/build.log" >&2
        exit 1
    fi
    printf '%s\n' "$key" >"$dir/.build-key"
fi
failures=0
for m in "${modules[@]}"; do
    mkdir -p "$build_root/$m"
    tests=("${m}_smoke_test")
    if [[ "$m" == fdc || "$m" == pci || "$m" == sysport ]]; then tests=("${m}_state_test"); fi
    if [[ "$m" == dma || "$m" == lpt ]]; then tests+=("${m}_stress_test"); fi
    for test in "${tests[@]}"; do
        log="$build_root/$m/${test}_seed${seed}.log"
        coverage="$build_root/$m/${test}_seed${seed}.dat"
        echo "Running $test seed=$seed"
        if ! timeout "$timeout_seconds" "$binary" "+CHIPSET_UVM_${m^^}" "+UVM_TESTNAME=$test" \
            "+verilator+seed+$seed" "+verilator+coverage+file+$coverage" >"$log" 2>&1; then
            echo "Simulation failed for $test, see $log" >&2
            failures=$((failures + 1))
        elif ! grep -Eq 'UVM_ERROR[[:space:]]*:[[:space:]]*0([[:space:]]|$)' "$log" ||
             ! grep -Eq 'UVM_FATAL[[:space:]]*:[[:space:]]*0([[:space:]]|$)' "$log" ||
             grep -Eq 'UVM_(ERROR|FATAL)[[:space:]]+@' "$log"; then
            echo "UVM reported errors or did not finish for $test, see $log" >&2
            failures=$((failures + 1))
        else
            echo "PASS $test seed=$seed"
        fi
    done
done
if ((failures)); then echo "UVM failures: $failures" >&2; exit 1; fi
echo "PASS chipset UVM regression"
