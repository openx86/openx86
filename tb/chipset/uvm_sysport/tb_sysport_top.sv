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
//  File       : tb_sysport_top.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:49 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM testbench top binding chip_pc_sysport to isa_if and sysport_pins_if
//  and starting the chipset system port tests when selected by plusarg.
// ----------------------------------------------------------------------------
//  Description:
//  UVM top for the sysport controller
// ============================================================================

`timescale 1ns / 1ps

module tb_sysport_top;
    import uvm_pkg::*;
    import uvm_chipset_extra_pkg::*;
    logic clk, rst_n;
    isa_if u_if (.*);
    sysport_pins_if pins ();
    chip_pc_sysport u_dut (
        .i_cs_n       (u_if.cs_n),
        .i_rd_n       (u_if.rd_n),
        .i_wr_n       (u_if.wr_n),
        .i_addr       (u_if.addr),
        .i_d          (u_if.d_in),
        .o_d          (u_if.d_out),
        .i_pit_out2   (pins.timer_out),
        .o_a20_en     (pins.a20_en),
        .o_fast_reset (pins.fast_reset),
        .o_speaker    (pins.speaker),
        .clk          (clk),
        .rst_n        (rst_n)
    );
    initial begin
        if ($test$plusargs("CHIPSET_UVM_SYSPORT")) begin
            uvm_config_db#(virtual isa_if)::set(null, "*", "vif", u_if);
            uvm_config_db#(virtual sysport_pins_if)::set(null, "*", "pins", pins);
            run_test();
        end
    end
    always #5 begin
        if ($test$plusargs("CHIPSET_UVM_SYSPORT"))
            clk = ~clk;
    end
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        repeat (5) @(negedge clk);
        rst_n = 1'b1;
    end
endmodule
