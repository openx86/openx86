// ============================================================================
//  Copyright (c) 2026 OpenX86
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//
// ----------------------------------------------------------------------------
//  File       : tpl_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 19:12:23 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Reusable emulator SoC platform that instantiates the CPU, memory, chipset,
//  VGA, PS/2 and flash models behind a common clock, reset and trace
//  interface.
// ----------------------------------------------------------------------------
//  Description:
//  Shared SoC platform for emulator boot scenarios
// ============================================================================

`include "devices_model/sdcard/sd_card_model.svh"
`include "devices_model/ps2/ps2_keyboard_model.svh"

module tpl_tb #(
    parameter bit P_STANDALONE = 1'b1, // Standalone
    parameter int P_SCENARIO = 0, // Scenario
    parameter string P_DEFAULT_SD = "", // Default SD
    parameter bit P_USE_SDIO_DISK     = 1'b0, // Selects the SDIO disk interface
    parameter bit P_USE_PS2_PHY       = 1'b1, // Selects the use ps2 phy option
    parameter bit P_BEHAVIORAL_MEM    = 1'b1, // Behavioral memory
    parameter int P_DISK_SECTOR_COUNT = 2880, // Number of disk sectors
    parameter int P_CLK_HZ            = 50_000_000, // Clock frequency in Hz
    parameter int P_PS2_CLK_HZ        = P_CLK_HZ, // PS/2 clock frequency in Hz
    parameter int P_RTC_CLK_HZ        = 8192, // RTC clock frequency in Hz
    parameter int P_PIT_TICK_DIV      = 1 // Clock division factor for PIT tick
) (
    output logic         o_vga_hsync, // VGA horizontal sync
    output logic         o_vga_vsync, // VGA vertical sync
    output logic [ 3: 0] o_vga_r, // VGA red channel
    output logic [ 3: 0] o_vga_g, // VGA green channel
    output logic [ 3: 0] o_vga_b, // VGA blue channel
    output logic         o_ps2_kbd_clk_out, // PS/2 keyboard clock out
    output logic         o_ps2_kbd_clk_oe, // PS/2 keyboard clock output enable
    input  logic         i_ps2_kbd_clk_in, // PS/2 keyboard clock in
    output logic         o_ps2_kbd_dat_out, // PS/2 keyboard data out
    output logic         o_ps2_kbd_dat_oe, // PS/2 keyboard data output enable
    input  logic         i_ps2_kbd_dat_in, // PS/2 keyboard data in
    output logic         o_ps2_aux_clk_out, // PS/2 auxiliary clock out
    output logic         o_ps2_aux_clk_oe, // PS/2 auxiliary clock output enable
    input  logic         i_ps2_aux_clk_in, // PS/2 auxiliary clock in
    output logic         o_ps2_aux_dat_out, // PS/2 auxiliary data out
    output logic         o_ps2_aux_dat_oe, // PS/2 auxiliary data output enable
    input  logic         i_ps2_aux_dat_in, // PS/2 auxiliary data in
    output logic         o_sdio_clk, // SDIO clock
    inout  logic         io_sdio_cmd, // I/O SDIO command
    inout  logic [ 3: 0] io_sdio_dat, // I/O SDIO data
    output logic         o_sdram_clk, // SDRAM clock
    output logic         o_sdram_cke, // SDRAM clock enable
    output logic         o_sdram_cs_n, // SDRAM chip select (active-low)
    output logic         o_sdram_ras_n, // SDRAM row address strobe (active-low)
    output logic         o_sdram_cas_n, // SDRAM column address strobe (active-low)
    output logic         o_sdram_we_n, // SDRAM write enable (active-low)
    output logic [ 1: 0] o_sdram_ba, // SDRAM bank address
    output logic [12: 0] o_sdram_a, // SDRAM address
    output logic [ 1: 0] o_sdram_dqm, // SDRAM data mask
    inout  logic [15: 0] io_sdram_dq, // I/O SDRAM data bus
    input  logic         i_clk, // Clock
    input  logic         i_rst_n // Reset (active-low)
);

    import emu_trace_pkg::*;
    logic clk;
    logic rst_n;
    logic boot_clk;
    logic boot_rst_n;
    logic kbd_clk_in;
    logic kbd_dat_in;
    assign clk = P_STANDALONE ? boot_clk : i_clk;
    assign rst_n = P_STANDALONE ? boot_rst_n : i_rst_n;
    logic  [31:0] capture_frames;
    logic  [31:0] saved_frames;
    logic         capture_enabled;
    logic         capture_seen_posedge;
    logic  [31:0] capture_cycle;
    string        capture_dir;
    logic  [16:0] bios_addr;
    logic         bios_we;
    logic [ 3: 0] bios_wstrb;
    logic  [31:0] bios_wdata;
    logic  [31:0] bios_rdata;
    logic         bios_ready;
    logic  [16:0] ext_bios_addr;
    logic  [31:0] ext_bios_rdata;
    logic         ext_bios_ready;
    logic         ext_bios_we;
    logic         ext_bios_rom;
    logic [ 3: 0] ext_bios_wstrb;
    logic [31: 0] ext_bios_wdata;

    `include "emulator/tb/emu_soc_cycle_monitor.svh"

    initial begin
        capture_enabled = $value$plusargs("EMU_RUN_DIR=%s", capture_dir);
        if (capture_enabled) begin
            emu_trace_open("soc_boot", 100000000, 640, 480);
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            capture_seen_posedge <= 1'b0;
        end else begin
            capture_seen_posedge <= 1'b1;
        end
    end

    always @(negedge clk or negedge rst_n) begin
        if (!rst_n) begin
            capture_cycle = 0;
        end else begin
            if (capture_enabled && capture_seen_posedge) begin
                capture_cycle = capture_cycle + 1;
                if ((capture_cycle == 32'd1) || (capture_cycle[15:0] == 16'h0000)) begin
                    emu_info(capture_cycle, "capture.interval_cycles", "65536");
                    emu_info(capture_cycle, "cpu.eax", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.gpr_read_data[0]));
                    emu_info(capture_cycle, "cpu.ebx", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.gpr_read_data[3]));
                    emu_info(capture_cycle, "cpu.ecx", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.gpr_read_data[1]));
                    emu_info(capture_cycle, "cpu.edx", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.gpr_read_data[2]));
                    emu_info(capture_cycle, "cpu.esp", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.gpr_read_data[4]));
                    emu_info(capture_cycle, "cpu.ebp", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.gpr_read_data[5]));
                    emu_info(capture_cycle, "cpu.esi", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.gpr_read_data[6]));
                    emu_info(capture_cycle, "cpu.edi", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.gpr_read_data[7]));
                    emu_info(capture_cycle, "cpu.eip", $sformatf("%08h", u_soc.u_cpu.cpu_core_0.EIP
                             ));
                    emu_info(capture_cycle, "cpu.eflags", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.EFLAGS));
                    emu_info(capture_cycle, "cpu.a20", $sformatf(
                             "%0h", u_soc.u_chipset.u_bus_controller.sysport_a20_en));
                    emu_info(capture_cycle, "cpu.gdtr.base", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.GDTR_base));
                    emu_info(capture_cycle, "cpu.gdtr.limit", $sformatf(
                             "%04h", u_soc.u_cpu.cpu_core_0.GDTR_limit));
                    emu_info(capture_cycle, "cpu.idtr.base", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.IDTR_base));
                    emu_info(capture_cycle, "cpu.idtr.limit", $sformatf(
                             "%04h", u_soc.u_cpu.cpu_core_0.IDTR_limit));
                    emu_info(capture_cycle, "cpu.cr0", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.cr0_data));
                    emu_info(capture_cycle, "cpu.cr1", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.cr1_data));
                    emu_info(capture_cycle, "cpu.cr2", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.cr2_data));
                    emu_info(capture_cycle, "cpu.cr3", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.cr3_data));
                    emu_info(capture_cycle, "cpu.cr4", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.cr4_data));
                    emu_info(capture_cycle, "cpu.cr5", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.cr5_data));
                    emu_info(capture_cycle, "cpu.cr6", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.cr6_data));
                    emu_info(capture_cycle, "cpu.cr7", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.cr7_data));
                    emu_info(capture_cycle, "cpu.dr0", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_dr_data[0]));
                    emu_info(capture_cycle, "cpu.dr1", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_dr_data[1]));
                    emu_info(capture_cycle, "cpu.dr2", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_dr_data[2]));
                    emu_info(capture_cycle, "cpu.dr3", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_dr_data[3]));
                    emu_info(capture_cycle, "cpu.dr4", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_dr_data[4]));
                    emu_info(capture_cycle, "cpu.dr5", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_dr_data[5]));
                    emu_info(capture_cycle, "cpu.dr6", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_dr_data[6]));
                    emu_info(capture_cycle, "cpu.dr7", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_dr_data[7]));
                    emu_info(capture_cycle, "cpu.tr0", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_testreg_data[0]));
                    emu_info(capture_cycle, "cpu.tr1", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_testreg_data[1]));
                    emu_info(capture_cycle, "cpu.tr2", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_testreg_data[2]));
                    emu_info(capture_cycle, "cpu.tr3", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_testreg_data[3]));
                    emu_info(capture_cycle, "cpu.tr4", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_testreg_data[4]));
                    emu_info(capture_cycle, "cpu.tr5", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_testreg_data[5]));
                    emu_info(capture_cycle, "cpu.tr6", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_testreg_data[6]));
                    emu_info(capture_cycle, "cpu.tr7", $sformatf(
                             "%08h", u_soc.u_cpu.cpu_core_0.sr_testreg_data[7]));
                    emu_info(capture_cycle, "cpu.cs.selector", $sformatf(
                             "%04h", u_soc.u_cpu.cpu_core_0.seg_cs_selector));
                    emu_info(capture_cycle, "cpu.cs.descriptor", $sformatf(
                             "%016h", u_soc.u_cpu.cpu_core_0.seg_cs_descriptor));
                    emu_info(capture_cycle, "cpu.ds.selector", $sformatf(
                             "%04h", u_soc.u_cpu.cpu_core_0.seg_ds_selector));
                    emu_info(capture_cycle, "cpu.ds.descriptor", $sformatf(
                             "%016h", u_soc.u_cpu.cpu_core_0.seg_ds_descriptor));
                    emu_info(capture_cycle, "cpu.es.selector", $sformatf(
                             "%04h", u_soc.u_cpu.cpu_core_0.seg_es_selector));
                    emu_info(capture_cycle, "cpu.es.descriptor", $sformatf(
                             "%016h", u_soc.u_cpu.cpu_core_0.seg_es_descriptor));
                    emu_info(capture_cycle, "cpu.fs.selector", $sformatf(
                             "%04h", u_soc.u_cpu.cpu_core_0.seg_fs_selector));
                    emu_info(capture_cycle, "cpu.fs.descriptor", $sformatf(
                             "%016h", u_soc.u_cpu.cpu_core_0.seg_fs_descriptor));
                    emu_info(capture_cycle, "cpu.gs.selector", $sformatf(
                             "%04h", u_soc.u_cpu.cpu_core_0.seg_gs_selector));
                    emu_info(capture_cycle, "cpu.gs.descriptor", $sformatf(
                             "%016h", u_soc.u_cpu.cpu_core_0.seg_gs_descriptor));
                    emu_info(capture_cycle, "cpu.ss.selector", $sformatf(
                             "%04h", u_soc.u_cpu.cpu_core_0.seg_ss_selector));
                    emu_info(capture_cycle, "cpu.ss.descriptor", $sformatf(
                             "%016h", u_soc.u_cpu.cpu_core_0.seg_ss_descriptor));
                    emu_info(capture_cycle, "cpu.st0", $sformatf(
                             "%020h", u_soc.u_cpu.cpu_core_0.fpu_st_data[0]));
                    emu_info(capture_cycle, "cpu.st1", $sformatf(
                             "%020h", u_soc.u_cpu.cpu_core_0.fpu_st_data[1]));
                    emu_info(capture_cycle, "cpu.st2", $sformatf(
                             "%020h", u_soc.u_cpu.cpu_core_0.fpu_st_data[2]));
                    emu_info(capture_cycle, "cpu.st3", $sformatf(
                             "%020h", u_soc.u_cpu.cpu_core_0.fpu_st_data[3]));
                    emu_info(capture_cycle, "cpu.st4", $sformatf(
                             "%020h", u_soc.u_cpu.cpu_core_0.fpu_st_data[4]));
                    emu_info(capture_cycle, "cpu.st5", $sformatf(
                             "%020h", u_soc.u_cpu.cpu_core_0.fpu_st_data[5]));
                    emu_info(capture_cycle, "cpu.st6", $sformatf(
                             "%020h", u_soc.u_cpu.cpu_core_0.fpu_st_data[6]));
                    emu_info(capture_cycle, "cpu.st7", $sformatf(
                             "%020h", u_soc.u_cpu.cpu_core_0.fpu_st_data[7]));
                    emu_info(capture_cycle, "cpu.fcw", $sformatf(
                             "%04h", u_soc.u_cpu.cpu_core_0.fpu_fcw));
                    emu_info(capture_cycle, "cpu.fsw", $sformatf(
                             "%04h", u_soc.u_cpu.cpu_core_0.fpu_fsw));
                    emu_info(capture_cycle, "soc.bus_valid", $sformatf("%0h", u_soc.bus_valid));
                    emu_info(capture_cycle, "soc.bus_ready", $sformatf("%0h", u_soc.bus_ready));
                    emu_info(capture_cycle, "soc.bus_busy", $sformatf("%0h", u_soc.bus_busy));
                    emu_info(capture_cycle, "soc.bus_we", $sformatf("%0h", u_soc.bus_we));
                    emu_info(capture_cycle, "soc.bus_io", $sformatf("%0h", u_soc.bus_io));
                    emu_info(capture_cycle, "soc.bus_addr", $sformatf("%0h", u_soc.bus_addr));
                    emu_info(capture_cycle, "soc.bus_rdata", $sformatf("%0h", u_soc.bus_rdata));
                    emu_info(capture_cycle, "soc.bus_wdata", $sformatf("%0h", u_soc.bus_wdata));
                    emu_info(capture_cycle, "soc.bus_be_n", $sformatf("%0h", u_soc.bus_be_n));
                    emu_info(capture_cycle, "soc.pic_intr", $sformatf("%0h", u_soc.pic_intr));
                    emu_info(capture_cycle, "soc.pic_inta", $sformatf("%0h", u_soc.pic_inta));
                    emu_info(capture_cycle, "soc.pic_inta_vector", $sformatf(
                             "%0h", u_soc.pic_inta_vector));
                    emu_info(capture_cycle, "soc.vga_mem_en_w", $sformatf("%0h", u_soc.vga_mem_en_w
                             ));
                    emu_info(capture_cycle, "soc.vga_mem_en_r", $sformatf("%0h", u_soc.vga_mem_en_r
                             ));
                    emu_info(capture_cycle, "soc.vga_mem_addr", $sformatf("%0h", u_soc.vga_mem_addr
                             ));
                    emu_info(capture_cycle, "soc.vga_mem_data_w", $sformatf(
                             "%0h", u_soc.vga_mem_data_w));
                    emu_info(capture_cycle, "soc.vga_mem_data_r", $sformatf(
                             "%0h", u_soc.vga_mem_data_r));
                    emu_info(capture_cycle, "soc.o_sdram_en", $sformatf("%0h", u_soc.o_sdram_en));
                    emu_info(capture_cycle, "soc.o_sdram_we", $sformatf("%0h", u_soc.o_sdram_we));
                    emu_info(capture_cycle, "soc.o_sdram_addr_off", $sformatf(
                             "%0h", u_soc.o_sdram_addr_off));
                    emu_info(capture_cycle, "soc.i_sdram_ready", $sformatf(
                             "%0h", u_soc.i_sdram_ready));
                    emu_info(capture_cycle, "soc.i_sdram_busy", $sformatf("%0h", u_soc.i_sdram_busy
                             ));
                    emu_info(capture_cycle, "pic.m.imr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pic_m.imr));
                    emu_info(capture_cycle, "pic.m.irr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pic_m.irr));
                    emu_info(capture_cycle, "pic.m.isr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pic_m.isr));
                    emu_info(capture_cycle, "pic.m.icw2_vec", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pic_m.icw2_vec));
                    emu_info(capture_cycle, "pic.s.imr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pic_s.imr));
                    emu_info(capture_cycle, "pic.s.irr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pic_s.irr));
                    emu_info(capture_cycle, "pic.s.isr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pic_s.isr));
                    emu_info(capture_cycle, "pic.s.icw2_vec", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pic_s.icw2_vec));
                    emu_info(capture_cycle, "pit.0.count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.count[0]));
                    emu_info(capture_cycle, "pit.0.reload", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.reload[0]));
                    emu_info(capture_cycle, "pit.0.mode", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.mode[0]));
                    emu_info(capture_cycle, "pit.0.out_r", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.out_r[0]));
                    emu_info(capture_cycle, "pit.1.count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.count[1]));
                    emu_info(capture_cycle, "pit.1.reload", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.reload[1]));
                    emu_info(capture_cycle, "pit.1.mode", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.mode[1]));
                    emu_info(capture_cycle, "pit.1.out_r", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.out_r[1]));
                    emu_info(capture_cycle, "pit.2.count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.count[2]));
                    emu_info(capture_cycle, "pit.2.reload", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.reload[2]));
                    emu_info(capture_cycle, "pit.2.mode", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.mode[2]));
                    emu_info(capture_cycle, "pit.2.out_r", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_pit.out_r[2]));
                    emu_info(capture_cycle, "dma.command", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.command));
                    emu_info(capture_cycle, "dma.request", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.request));
                    emu_info(capture_cycle, "dma.mask", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.mask));
                    emu_info(capture_cycle, "dma.status_tc", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.status_tc));
                    emu_info(capture_cycle, "com1.ier", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com1.ier));
                    emu_info(capture_cycle, "com1.lcr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com1.lcr));
                    emu_info(capture_cycle, "com1.mcr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com1.mcr));
                    emu_info(capture_cycle, "com1.lsr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com1.lsr));
                    emu_info(capture_cycle, "com1.msr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com1.msr));
                    emu_info(capture_cycle, "com2.ier", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com2.ier));
                    emu_info(capture_cycle, "com2.lcr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com2.lcr));
                    emu_info(capture_cycle, "com2.mcr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com2.mcr));
                    emu_info(capture_cycle, "com2.lsr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com2.lsr));
                    emu_info(capture_cycle, "com2.msr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com2.msr));
                    emu_info(capture_cycle, "com3.ier", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com3.ier));
                    emu_info(capture_cycle, "com3.lcr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com3.lcr));
                    emu_info(capture_cycle, "com3.mcr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com3.mcr));
                    emu_info(capture_cycle, "com3.lsr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com3.lsr));
                    emu_info(capture_cycle, "com3.msr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com3.msr));
                    emu_info(capture_cycle, "com4.ier", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com4.ier));
                    emu_info(capture_cycle, "com4.lcr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com4.lcr));
                    emu_info(capture_cycle, "com4.mcr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com4.mcr));
                    emu_info(capture_cycle, "com4.lsr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com4.lsr));
                    emu_info(capture_cycle, "com4.msr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_com4.msr));
                    emu_info(capture_cycle, "dma.0.current_addr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.current_addr[0]));
                    emu_info(capture_cycle, "dma.0.current_count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.current_count[0]));
                    emu_info(capture_cycle, "dma.0.base_addr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.base_addr[0]));
                    emu_info(capture_cycle, "dma.0.base_count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.base_count[0]));
                    emu_info(capture_cycle, "dma.0.mode", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.mode[0]));
                    emu_info(capture_cycle, "dma.1.current_addr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.current_addr[1]));
                    emu_info(capture_cycle, "dma.1.current_count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.current_count[1]));
                    emu_info(capture_cycle, "dma.1.base_addr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.base_addr[1]));
                    emu_info(capture_cycle, "dma.1.base_count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.base_count[1]));
                    emu_info(capture_cycle, "dma.1.mode", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.mode[1]));
                    emu_info(capture_cycle, "dma.2.current_addr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.current_addr[2]));
                    emu_info(capture_cycle, "dma.2.current_count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.current_count[2]));
                    emu_info(capture_cycle, "dma.2.base_addr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.base_addr[2]));
                    emu_info(capture_cycle, "dma.2.base_count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.base_count[2]));
                    emu_info(capture_cycle, "dma.2.mode", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.mode[2]));
                    emu_info(capture_cycle, "dma.3.current_addr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.current_addr[3]));
                    emu_info(capture_cycle, "dma.3.current_count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.current_count[3]));
                    emu_info(capture_cycle, "dma.3.base_addr", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.base_addr[3]));
                    emu_info(capture_cycle, "dma.3.base_count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.base_count[3]));
                    emu_info(capture_cycle, "dma.3.mode", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_dma.mode[3]));
                    emu_info(capture_cycle, "rtc.index_reg", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_rtc.index_reg));
                    emu_info(capture_cycle, "rtc.sec_bin", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_rtc.sec_bin));
                    emu_info(capture_cycle, "rtc.min_bin", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_rtc.min_bin));
                    emu_info(capture_cycle, "rtc.hour_bin", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_rtc.hour_bin));
                    emu_info(capture_cycle, "rtc.dom_bin", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_rtc.dom_bin));
                    emu_info(capture_cycle, "rtc.month_bin", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_rtc.month_bin));
                    emu_info(capture_cycle, "rtc.year_bin", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_rtc.year_bin));
                    emu_info(capture_cycle, "rtc.pie_en", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_rtc.pie_en));
                    emu_info(capture_cycle, "rtc.aie_en", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_rtc.aie_en));
                    emu_info(capture_cycle, "rtc.uie_en", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_rtc.uie_en));
                    emu_info(capture_cycle, "rtc.reg_c_irqf", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_rtc.reg_c_irqf));
                    emu_info(capture_cycle, "ps2.command_byte", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_ps2.command_byte));
                    emu_info(capture_cycle, "ps2.status_rd", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_ps2.status_rd));
                    emu_info(capture_cycle, "ps2.kbd_count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_ps2.kbd_count));
                    emu_info(capture_cycle, "ps2.aux_count", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_ps2.aux_count));
                    emu_info(capture_cycle, "ps2.kbd_irq_en", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_ps2.kbd_irq_en));
                    emu_info(capture_cycle, "ps2.aux_irq_en", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_ps2.aux_irq_en));
                    emu_info(capture_cycle, "lpt1.data_reg", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_lpt1.data_reg));
                    emu_info(capture_cycle, "lpt1.ctrl_reg", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_lpt1.ctrl_reg));
                    emu_info(capture_cycle, "lpt2.data_reg", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_lpt2.data_reg));
                    emu_info(capture_cycle, "lpt2.ctrl_reg", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_lpt2.ctrl_reg));
                    emu_info(capture_cycle, "ide.sector_cnt", $sformatf(
                             "%0h", u_soc.u_chipset.u_ide.u_ata.sector_cnt));
                    emu_info(capture_cycle, "ide.lba_lo", $sformatf(
                             "%0h", u_soc.u_chipset.u_ide.u_ata.lba_lo));
                    emu_info(capture_cycle, "ide.lba_mid", $sformatf(
                             "%0h", u_soc.u_chipset.u_ide.u_ata.lba_mid));
                    emu_info(capture_cycle, "ide.lba_hi", $sformatf(
                             "%0h", u_soc.u_chipset.u_ide.u_ata.lba_hi));
                    emu_info(capture_cycle, "ide.drv_head", $sformatf(
                             "%0h", u_soc.u_chipset.u_ide.u_ata.drv_head));
                    emu_info(capture_cycle, "ide.status_r", $sformatf(
                             "%0h", u_soc.u_chipset.u_ide.u_ata.status_r));
                    emu_info(capture_cycle, "ide.error_r", $sformatf(
                             "%0h", u_soc.u_chipset.u_ide.u_ata.error_r));
                    emu_info(capture_cycle, "ide.identify_active", $sformatf(
                             "%0h", u_soc.u_chipset.u_ide.u_ata.identify_active));
                    emu_info(capture_cycle, "ide.buf_ptr", $sformatf(
                             "%0h", u_soc.u_chipset.u_ide.u_ata.buf_ptr));
                    emu_info(capture_cycle, "ide.sectors_left", $sformatf(
                             "%0h", u_soc.u_chipset.u_ide.u_ata.sectors_left));
                    emu_info(capture_cycle, "sysport.port_b_latch", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_sysport.port_b_latch));
                    emu_info(capture_cycle, "sysport.port_a92_latch", $sformatf(
                             "%0h", u_soc.u_chipset.u_chip_sysport.port_a92_latch));
                    emu_info(capture_cycle, "vga.misc_out_reg", $sformatf(
                             "%0h", u_soc.u_vga.misc_out_reg));
                    emu_info(capture_cycle, "vga.vga_mode", $sformatf("%0h", u_soc.u_vga.vga_mode));
                    emu_info(capture_cycle, "vga.h_count", $sformatf("%0h", u_soc.u_vga.h_count));
                    emu_info(capture_cycle, "vga.v_count", $sformatf("%0h", u_soc.u_vga.v_count));
                    emu_info(capture_cycle, "vga.video_active", $sformatf(
                             "%0h", u_soc.u_vga.video_active));
                    emu_info(capture_cycle, "pci.cfg_addr", $sformatf(
                             "%0h", u_soc.u_chipset.u_pci_host_bridge.cfg_addr));
                    emu_info(capture_cycle, "pci.pam0", $sformatf(
                             "%0h", u_soc.u_chipset.u_pci_host_bridge.pam[0]));
                    emu_info(capture_cycle, "pci.pam1", $sformatf(
                             "%0h", u_soc.u_chipset.u_pci_host_bridge.pam[1]));
                    emu_info(capture_cycle, "pci.pam2", $sformatf(
                             "%0h", u_soc.u_chipset.u_pci_host_bridge.pam[2]));
                    emu_info(capture_cycle, "pci.pam3", $sformatf(
                             "%0h", u_soc.u_chipset.u_pci_host_bridge.pam[3]));
                    emu_info(capture_cycle, "pci.pam4", $sformatf(
                             "%0h", u_soc.u_chipset.u_pci_host_bridge.pam[4]));
                    emu_info(capture_cycle, "pci.pam5", $sformatf(
                             "%0h", u_soc.u_chipset.u_pci_host_bridge.pam[5]));
                    emu_info(capture_cycle, "pci.pam6", $sformatf(
                             "%0h", u_soc.u_chipset.u_pci_host_bridge.pam[6]));
                    emu_info(capture_cycle, "capture.complete", "1");
                    emu_trace_flush();
                    trace_memory_request();
                end
                if (u_soc.u_chipset.u_chip_com1.thr_write_pulse) begin
                    emu_uart(capture_cycle, u_soc.u_chipset.u_chip_com1.thr_shadow);
                end
                if (u_soc.u_chipset.u_chip_com1.i_rx_push) begin
                    $fdisplay(g_trace_fd, "UART_RX\t%0d\t%02x", capture_cycle,
                              u_soc.u_chipset.u_chip_com1.i_rx_data);
                    $fflush(g_trace_fd);
                end
            end
        end
    end

    task automatic trace_key(input logic [7:0] data);
        if (capture_enabled) begin
            emu_key(capture_cycle, data);
        end
    endtask

    // Peek directly at storage; return a valid bit and one byte without
    // performing a bus transaction or triggering peripheral read side effects.
    function automatic logic [8:0] trace_physical_byte(input logic [31:0] physical);
        logic [31:0] address;
        logic [23:0] ram_offset;
        logic [16:0] rom_offset;
        logic [31:0] ram_word;
        logic [ 7:0] value;
        logic        valid;
        address = physical;
        if (!u_soc.u_chipset.u_bus_controller.sysport_a20_en) begin
            address[20] = 1'b0;
        end
        value = 8'h00;
        valid = 1'b1;
        if (P_BEHAVIORAL_MEM &&
            ((address <= 32'h0009_ffff) ||
             ((address >= 32'h0010_0000) && (address <= 32'h01ff_ffff)))) begin
            ram_offset = address[23:0];
            ram_word   = u_soc.u_sdram.behav_mem[ram_offset[23:2]];
            value      = 8'(ram_word >> (8 * ram_offset[1:0]));
        end else begin
            if ((address >= 32'h000a_0000) && (address <= 32'h000b_ffff)) begin
                value = u_soc.u_vga.vram_inst.mem[address-32'h000a_0000];
            end else begin
                if (((address >= 32'h000c_0000) && (address <= 32'h000f_ffff)) ||
                     (address >= 32'hfffe_0000)) begin
                    rom_offset = address[16:0];
                    value = u_bios_24lc32.shadow_valid[rom_offset] ?
                    u_bios_24lc32.shadow_mem[rom_offset] :
                    u_bios_24lc32.mem[rom_offset];
                end else begin
                    valid = 1'b0;
                end
            end
        end
        return {valid, value};
    endfunction

    // Page-walk reads use the same safe backing-store mapping and A20 state.
    function automatic logic [32:0] trace_physical_word(input logic [31:0] physical);
        logic [32:0] extended;
        logic [ 8:0] byte_result;
        logic [31:0] value;
        logic        valid;
        valid = 1'b1;
        value = 32'h0000_0000;
        for (int i = 0; i < 4; i++) begin
            extended      = {1'b0, physical} + 33'(i);
            byte_result   = trace_physical_byte(extended[31:0]);
            valid         = valid && !extended[32] && byte_result[8];
            value[i*8+:8] = byte_result[7:0];
        end
        return {valid, value};
    endfunction

    // Modes: physical, linear, CS, DS, ES, FS, GS, SS. Translation is
    // evaluated from the CPU and memory state of this same capture cycle.
    function automatic logic [32:0] trace_translate_address(input logic [3:0] mode,
                                                            input logic [31:0] offset);
        logic [ 2:0] segment_index;
        logic [63:0] descriptor;
        logic [15:0] selector;
        logic [31:0] segment_base;
        logic [31:0] segment_limit;
        logic [31:0] linear_address;
        logic [31:0] physical_address;
        logic [31:0] cr0;
        logic [31:0] cr3;
        logic [32:0] entry;
        logic [31:0] pde;
        logic        valid;
        logic        expand_down;
        valid            = 1'b1;
        segment_index    = 3'd0;
        segment_base     = 32'h0000_0000;
        segment_limit    = 32'hffff_ffff;
        descriptor       = 64'h0000_0000_0000_0000;
        selector         = 16'h0000;
        linear_address   = offset;
        physical_address = offset;
        cr0              = u_soc.u_cpu.cpu_core_0.cr0_data;
        cr3              = u_soc.u_cpu.cpu_core_0.cr3_data;
        entry            = 33'h000000000;
        pde              = 32'h0000_0000;
        expand_down      = 1'b0;
        if (mode > 4'd7) begin
            valid = 1'b0;
        end else begin
            if (mode >= 4'd2) begin
                case (mode)
                    4'd2   : segment_index = 3'd1;
                    4'd3   : segment_index = 3'd3;
                    4'd4   : segment_index = 3'd0;
                    4'd5   : segment_index = 3'd4;
                    4'd6   : segment_index = 3'd5;
                    4'd7   : segment_index = 3'd2;
                    default: segment_index = 3'd0;
                endcase
                descriptor = u_soc.u_cpu.cpu_core_0.descriptor_cache[segment_index];
                selector   = u_soc.u_cpu.cpu_core_0.segment_selector[segment_index];
                if (cr0[0] && !u_soc.u_cpu.cpu_core_0.EFLAGS[17]) begin
                    segment_base  = {descriptor[31:24], descriptor[7:0], descriptor[63:48]};
                    segment_limit = {12'h000, descriptor[19:16], descriptor[47:32]};
                    if (descriptor[23]) begin
                        segment_limit = {descriptor[19:16], descriptor[47:32], 12'hfff};
                    end
                    expand_down = descriptor[12] && !descriptor[11] && descriptor[10];
                    valid       = descriptor[15];
                    if (expand_down) begin
                        valid = valid && (offset > segment_limit) && (descriptor[22] || (offset <= 32'h0000_ffff));
                    end else begin
                        valid = valid && (offset <= segment_limit);
                    end
                end else begin
                    segment_base = {12'h000, selector, 4'h0};
                end
                linear_address = segment_base + offset;
            end
        end
        if (valid && (mode != 4'd0) && cr0[31]) begin
            entry = trace_physical_word({cr3[31:12], 12'h000} +
                                        {20'h00000, linear_address[31:22], 2'b00});
            pde = entry[31:0];
            valid = entry[32] && pde[0];
            if (valid) begin
                entry = trace_physical_word({pde[31:12], 12'h000} +
                                            {20'h00000, linear_address[21:12], 2'b00});
                valid = entry[32] && entry[0];
                physical_address = {entry[31:12], linear_address[11:0]};
            end
        end else begin
            if (mode != 4'd0) begin
                physical_address = linear_address;
            end
        end
        return {valid, physical_address};
    endfunction

    // Read a requested window from the backing stores without a guest bus access.
    task automatic trace_memory_request();
        integer        request_fd;
        integer        response_fd;
        integer        parsed;
        logic   [31:0] request_id;
        logic   [31:0] start_addr;
        logic   [ 3:0] address_mode;
        logic   [32:0] extended_addr;
        logic   [32:0] translated;
        logic   [ 8:0] byte_result;
        request_fd = $fopen({capture_dir, "/memory_request.txt"}, "r");
        if (request_fd != 0) begin
            address_mode = 4'd0;
            parsed       = $fscanf(request_fd, "%h %h %h", request_id, start_addr, address_mode);
            $fclose(request_fd);
            if (parsed >= 2) begin
                response_fd = $fopen({capture_dir, "/memory_response.txt"}, "w");
                if (response_fd != 0) begin
                    $fdisplay(response_fd, "%08h %08h %0d", request_id, start_addr, capture_cycle);
                    for (int i = 0; i < 256; i++) begin
                        extended_addr = {1'b0, start_addr} + 33'(i);
                        translated    = trace_translate_address(address_mode, extended_addr[31:0]);
                        byte_result   = trace_physical_byte(translated[31:0]);
                        if (!extended_addr[32] && translated[32] && byte_result[8]) begin
                            $fdisplay(response_fd, "%02h", byte_result[7:0]);
                        end else begin
                            $fdisplay(response_fd, "--");
                        end
                    end
                    $fdisplay(response_fd, "END");
                    $fclose(response_fd);
                end
            end
        end
    endtask

    emu_vga_recorder u_capture (
        .i_pix_valid        (u_soc.u_vga.video_active),
        .i_pix_x            (u_soc.u_vga.h_count),
        .i_pix_y            (u_soc.u_vga.v_count),
        .i_pix_r            (o_vga_r),
        .i_pix_g            (o_vga_g),
        .i_pix_b            (o_vga_b),
        .i_frame_end        ((u_soc.u_vga.h_count == 10'd799) && (u_soc.u_vga.v_count == 10'd524)),
        .i_hsync            (o_vga_hsync),
        .i_vsync            (o_vga_vsync),
        .o_completed_frames (capture_frames),
        .o_saved_frames     (saved_frames),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    soc_top #(
        .P_USE_SDIO_DISK     (P_STANDALONE ? 1'b1 : P_USE_SDIO_DISK),
        .P_USE_PS2_PHY       (P_USE_PS2_PHY),
        .P_BEHAVIORAL_MEM    (P_BEHAVIORAL_MEM),
        .P_DISK_SECTOR_COUNT (P_DISK_SECTOR_COUNT),
        .P_CLK_HZ            (P_CLK_HZ),
        .P_PS2_CLK_HZ        (P_PS2_CLK_HZ),
        .P_RTC_CLK_HZ        (P_RTC_CLK_HZ),
        .P_PIT_TICK_DIV      (P_PIT_TICK_DIV)
    ) u_soc (
        .o_soc_top_phy_vga_hsync       (o_vga_hsync),
        .o_soc_top_phy_vga_vsync       (o_vga_vsync),
        .o_soc_top_phy_vga_r           (o_vga_r),
        .o_soc_top_phy_vga_g           (o_vga_g),
        .o_soc_top_phy_vga_b           (o_vga_b),
        .o_soc_top_phy_vga_rgb         (),
        .o_soc_top_phy_ps2_kbd_clk_out (o_ps2_kbd_clk_out),
        .o_soc_top_phy_ps2_kbd_clk_oe  (o_ps2_kbd_clk_oe),
        .i_soc_top_phy_ps2_kbd_clk_in  (P_STANDALONE ? kbd_clk_in : i_ps2_kbd_clk_in),
        .o_soc_top_phy_ps2_kbd_dat_out (o_ps2_kbd_dat_out),
        .o_soc_top_phy_ps2_kbd_dat_oe  (o_ps2_kbd_dat_oe),
        .i_soc_top_phy_ps2_kbd_dat_in  (P_STANDALONE ? kbd_dat_in : i_ps2_kbd_dat_in),
        .o_soc_top_phy_ps2_aux_clk_out (o_ps2_aux_clk_out),
        .o_soc_top_phy_ps2_aux_clk_oe  (o_ps2_aux_clk_oe),
        .i_soc_top_phy_ps2_aux_clk_in  (i_ps2_aux_clk_in),
        .o_soc_top_phy_ps2_aux_dat_out (o_ps2_aux_dat_out),
        .o_soc_top_phy_ps2_aux_dat_oe  (o_ps2_aux_dat_oe),
        .i_soc_top_phy_ps2_aux_dat_in  (i_ps2_aux_dat_in),
        .o_soc_top_phy_sdio_clk        (o_sdio_clk),
        .o_soc_top_bios_addr           (bios_addr),
        .o_soc_top_bios_req            (),
        .o_soc_top_bios_we             (bios_we),
        .o_soc_top_bios_wstrb          (bios_wstrb),
        .o_soc_top_bios_wdata          (bios_wdata),
        .i_soc_top_bios_rdata          (bios_rdata),
        .i_soc_top_bios_ready          (bios_ready),
        .o_soc_top_ext_bios_addr       (ext_bios_addr),
        .o_soc_top_ext_bios_req        (),
        .o_soc_top_ext_bios_we         (ext_bios_we),
        .o_soc_top_ext_bios_rom        (ext_bios_rom),
        .o_soc_top_ext_bios_wstrb      (ext_bios_wstrb),
        .o_soc_top_ext_bios_wdata      (ext_bios_wdata),
        .i_soc_top_ext_bios_rdata      (ext_bios_rdata),
        .i_soc_top_ext_bios_ready      (ext_bios_ready),
        .b_soc_top_phy_sdio_cmd        (io_sdio_cmd),
        .b_soc_top_phy_sdio_dat        (io_sdio_dat),
        .o_soc_top_phy_sdram_clk       (o_sdram_clk),
        .o_soc_top_phy_sdram_cke       (o_sdram_cke),
        .o_soc_top_phy_sdram_cs_n      (o_sdram_cs_n),
        .o_soc_top_phy_sdram_ras_n     (o_sdram_ras_n),
        .o_soc_top_phy_sdram_cas_n     (o_sdram_cas_n),
        .o_soc_top_phy_sdram_we_n      (o_sdram_we_n),
        .o_soc_top_phy_sdram_ba        (o_sdram_ba),
        .o_soc_top_phy_sdram_a         (o_sdram_a),
        .o_soc_top_phy_sdram_dqm       (o_sdram_dqm),
        .b_soc_top_phy_sdram_dq        (io_sdram_dq),
        .clk                                   (clk),
        .rst_n                                 (rst_n)
    );

    bios_external_model #(.P_SEPARATE_VGA_ROM(P_STANDALONE)) u_bios_24lc32 (
        .i_sys_bios_byte_off (bios_addr),
        .o_sys_bios_rdata    (bios_rdata),
        .o_sys_bios_ready    (bios_ready),
        .i_sys_bios_we       (bios_we),
        .i_sys_bios_wstrb    (bios_wstrb),
        .i_sys_bios_wdata    (bios_wdata),
        .i_ext_bios_byte_off (ext_bios_addr),
        .o_ext_bios_rdata    (ext_bios_rdata),
        .o_ext_bios_ready    (ext_bios_ready),
        .i_ext_bios_we       (ext_bios_we),
        .i_ext_bios_rom      (ext_bios_rom),
        .i_ext_bios_wstrb    (ext_bios_wstrb),
        .i_ext_bios_wdata    (ext_bios_wdata),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    `include "tb/soc/tpl_boot.svh"

endmodule
