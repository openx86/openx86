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
//  File       : tb_pic_top.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: Top-level testbench for chip_8259_pic UVM
//  environment.
// ----------------------------------------------------------------------------
//  Description:
//  Top-level testbench for chip_8259_pic UVM environment
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Serve as the top level for chip_8259_pic UVM verification, connecting clocks, reset, the DUT, and the virtual interface
//    - Load the ROM/data required by the test and launch the UVM test
//  Test Flow:
//    1. Generate the clock and apply a deterministic reset sequence
//    2. Instantiate the interface and DUT and set the virtual interface through the config DB
//    3. Initialize DUT ROM/memory and call run_test to start the selected test
//  Key Checkpoints:
//    - Clock, reset, and interface connections are correct
//    - The test selected by run_test terminates normally
// ============================================================================

`timescale 1ns / 1ps

module tb_pic_top;

    import uvm_pkg::*;
    import uvm_chipset_pkg::*;
    import uvm_pic_pkg::*;

    logic clk;
    logic rst_n;

    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 begin
`ifdef OPENX86_UVM_COMBINED
        if ($test$plusargs("CHIPSET_UVM_PIC"))
`endif
            clk = ~clk;
    end

    // One-time procedural initialization and stimulus block.
    // Operation:
    //   - Wait for 5 posedge clk events before proceeding.
    initial begin
        clk   = 1'b0;
        rst_n = 1'b0;
        repeat (5) @(posedge clk);
        rst_n = 1'b1;
    end

    isa_if u_if (.*);


    chip_8259_pic u_dut (
        .i_cs_n        (u_if.cs_n),
        .i_rd_n        (u_if.rd_n),
        .i_wr_n        (u_if.wr_n),
        .i_a0          (u_if.addr[0]),
        .i_d           (u_if.d_in),
        .o_d           (u_if.d_out),
        .i_elcr        ( 8'h00 ),
        .i_ir          (u_if.irq_in),
        .i_inta        (u_if.irq_ack),
        .o_intr        (u_if.irq_out),
        .o_inta_vector (u_if.irq_vector),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    // One-time procedural initialization and stimulus block.
    // Operation:
    //   - Retrieve or publish the virtual interface / configuration object through the UVM config DB.
    initial begin
`ifdef OPENX86_UVM_COMBINED
        if ($test$plusargs("CHIPSET_UVM_PIC")) begin
`endif
            uvm_config_db#(virtual isa_if)::set(null, "*", "vif", u_if);
            run_test();
`ifdef OPENX86_UVM_COMBINED
        end
`endif
    end

endmodule
