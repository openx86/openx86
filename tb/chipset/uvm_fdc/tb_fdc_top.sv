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
//  File       : tb_fdc_top.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:49 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM testbench top binding chip_82077_fdc to isa_if and fdc_media_if and
//  starting the chipset FDC tests when selected by plusarg.
// ----------------------------------------------------------------------------
//  Description:
//  UVM top for the fdc controller
// ============================================================================

`timescale 1ns / 1ps

module tb_fdc_top;
    import uvm_pkg::*;
    import uvm_chipset_extra_pkg::*;
    logic clk, rst_n;
    isa_if u_if (.*);
    fdc_media_if media ();
    chip_82077_fdc u_dut (
        .i_cs_n            (u_if.cs_n),
        .i_rd_n            (u_if.rd_n),
        .i_wr_n            (u_if.wr_n),
        .i_a               (u_if.addr[2:0]),
        .i_d               (u_if.d_in),
        .o_d               (u_if.d_out),
        .o_irq             (),
        .o_drq             (),
        .o_dma_data        (),
        .i_dack            (1'b0),
        .i_tc              (1'b0),
        .i_dma_data        (8'h00),
        .o_media_req       (),
        .o_media_we        (),
        .o_media_lba       (),
        .i_media_ready     (media.ready),
        .i_media_present   (media.present),
        .i_media_writable  (media.writable),
        .i_media_done      (media.done),
        .i_media_error     (media.error),
        .o_media_byte_addr (),
        .o_media_byte_we   (),
        .o_media_wdata     (),
        .i_media_rdata     (8'h00),
        .clk               (clk),
        .rst_n             (rst_n)
    );
    initial begin
        if ($test$plusargs("CHIPSET_UVM_FDC")) begin
            uvm_config_db#(virtual isa_if)::set(null, "*", "vif", u_if);
            uvm_config_db#(virtual fdc_media_if)::set(null, "*", "media", media);
            run_test();
        end
    end
    always #5 begin
        if ($test$plusargs("CHIPSET_UVM_FDC"))
            clk = ~clk;
    end
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        repeat (5) @(negedge clk);
        rst_n = 1'b1;
    end
endmodule
