# ============================================================================
#  sim_questa.tcl
#  Description : QuestaSim compile/run script for chipset UVM verification
#  Usage       : vsim -c -do "set MODULE pic; do uvm_common/sim_questa.tcl"
#  Variables   :
#    MODULE    - module name (lpt|dma|pic|pit|uart|rtc|ps2|bios)
#    TESTNAME  - UVM test name (default: {module}_smoke_test)
# ============================================================================

if {[info exists MODULE]} {
    set module $MODULE
} else {
    puts "Usage: set MODULE <name>; do uvm_common/sim_questa.tcl"
    puts "  where name is: lpt|dma|pic|pit|uart|rtc|ps2|bios"
    puts "Example: vsim -c -do "set MODULE lpt; do uvm_common/sim_questa.tcl""
    exit
}

set script_dir [file dirname [file normalize [info script]]]
cd [file dirname $script_dir]
if {![file exists work]} { vlib work }
proc compile_sv {args} {
    if {[catch {vlog {*}$args} message]} {
        error $message
    }
}

# UVM library (adjust path to your installation)
if {[info exists env(UVM_HOME)]} {
    set UVM_HOME $env(UVM_HOME)
} else {
    set UVM_HOME [file join $env(MODEL_TECH) .. verilog_src uvm-1.2]
}
if {![file exists [file join $UVM_HOME src uvm_pkg.sv]]} {
    error "UVM source not found. Set UVM_HOME to the UVM 1.2 installation directory."
}
compile_sv -sv +define+UVM_NO_DPI +incdir+$UVM_HOME/src $UVM_HOME/src/uvm_pkg.sv

# -- 1. Common UVM infrastructure --
compile_sv -sv +incdir+uvm_common uvm_common/isa_if.sv
compile_sv -sv +incdir+$UVM_HOME/src +incdir+uvm_common +define+UVM_CMDLINE_NO_DPI uvm_common/uvm_chipset_pkg.sv

# -- 2. DUT RTL --
switch -exact $module {
    lpt {
        set rtl_file ../../rtl/chipset/chip_centronics_lpt.sv
        set pkg_dir uvm_lpt
        set pkg_file uvm_lpt_pkg.sv
        set tb_file tb_lpt_top.sv
        set top tb_lpt_top
    }
    dma {
        set rtl_file ../../rtl/chipset/chip_8237_dma.sv
        set pkg_dir uvm_dma
        set pkg_file uvm_dma_pkg.sv
        set tb_file tb_dma_top.sv
        set top tb_dma_top
    }
    pic {
        set rtl_file ../../rtl/chipset/chip_8259_pic.sv
        set pkg_dir uvm_pic
        set pkg_file uvm_pic_pkg.sv
        set tb_file tb_pic_top.sv
        set top tb_pic_top
    }
    pit {
        set rtl_file ../../rtl/chipset/chip_8254_pit.sv
        set pkg_dir uvm_pit
        set pkg_file uvm_pit_pkg.sv
        set tb_file tb_pit_top.sv
        set top tb_pit_top
    }
    uart {
        set rtl_file ../../rtl/chipset/chip_ns16550_com.sv
        set pkg_dir uvm_uart
        set pkg_file uvm_uart_pkg.sv
        set tb_file tb_uart_top.sv
        set top tb_uart_top
    }
    rtc {
        set rtl_file ../../rtl/chipset/chip_mc146818_rtc.sv
        set pkg_dir uvm_rtc
        set pkg_file uvm_rtc_pkg.sv
        set tb_file tb_rtc_top.sv
        set top tb_rtc_top
    }
    ps2 {
        set rtl_file ../../rtl/chipset/chip_i8042_ps2.sv
        set pkg_dir uvm_ps2
        set pkg_file uvm_ps2_pkg.sv
        set tb_file tb_ps2_top.sv
        set top tb_ps2_top
    }
    bios {
        set rtl_file ../../rtl/chipset/chip_pc_bios_eeprom.sv
        set pkg_dir uvm_bios
        set pkg_file uvm_bios_pkg.sv
        set tb_file tb_bios_top.sv
        set top tb_bios_top
    }
    default {
        puts "Unknown module: $module"
        exit
    }
}

if {$module eq "bios"} { compile_sv -sv uvm_bios/bios_if.sv }
compile_sv -sv +incdir+../../rtl/chipset $rtl_file

# -- 3. Module-specific UVM package --
compile_sv -sv +incdir+$UVM_HOME/src +incdir+$pkg_dir +incdir+uvm_common $pkg_dir/$pkg_file

# -- 4. Top-level testbench --
compile_sv -sv +incdir+$UVM_HOME/src +incdir+uvm_common +incdir+$pkg_dir $pkg_dir/$tb_file

# -- 5. Elaborate and run --
if {![info exists TESTNAME]} {
    set TESTNAME "${module}_smoke_test"
}

puts "========================================"
puts " Running: MODULE=$module TEST=$TESTNAME"
puts "========================================"

vsim -voptargs=+acc work.$top +UVM_TESTNAME=$TESTNAME
run -all
quit
