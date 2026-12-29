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
//  File       : cpu_top_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:10 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify the CPU pin-level bus and execution integration.
// ----------------------------------------------------------------------------
//  Description:
//  Uses the SoC bus bridge to supply a register-immediate instruction stream.
// ============================================================================

`timescale 1ns/1ps
module cpu_top_tb;
    logic clk, rst_n;
    logic ads_n, data_oe, wr_n, mio_n, blast_n, bready_n;
    logic [31:0] address, data_out, data_in;
    logic [3:0] be_n;
    logic bus_valid, bus_ready, bus_write, bus_io;
    logic [31:0] bus_address, bus_wdata, bus_rdata;
    logic [3:0] bus_be_n;
    cpu_top dut (
        .o_ads_n       (ads_n),
        .o_address     (address),
        .o_data_out    (data_out),
        .o_data_oe     (data_oe),
        .i_data_in     (data_in),
        .o_be_n        (be_n),
        .o_wr_n        (wr_n),
        .o_mio_n       (mio_n),
        .o_blast_n     (blast_n),
        .i_bready_n    (bready_n),
        .i_intr        ('0),
        .i_nmi         ('0),
        .i_inta_vector ('0),
        .o_inta        (),
        .clk           (clk),
        .rst_n         (rst_n)
    );
    soc_bus_bridge bridge (
        .i_ads_n            (ads_n),
        .i_address          (address),
        .i_data_out         (data_out),
        .i_data_oe          (data_oe),
        .o_data_in          (data_in),
        .i_be_n             (be_n),
        .i_wr_n             (wr_n),
        .i_mio_n            (mio_n),
        .i_blast_n          (blast_n),
        .o_bready_n         (bready_n),
        .o_bus_valid        (bus_valid),
        .i_bus_ready        (bus_ready),
        .i_bus_busy         ('0),
        .o_bus_write_enable (bus_write),
        .o_bus_io_access    (bus_io),
        .o_bus_address      (bus_address),
        .i_bus_read_data    (bus_rdata),
        .o_bus_write_data   (bus_wdata),
        .o_bus_be_n         (bus_be_n),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    assign bus_ready = bus_valid;
    assign bus_rdata = 32'h901234B8;
    initial clk = 1'b0;
    always #5 clk = ~clk;
    initial begin
        bit saw_fetch;
        rst_n = 1'b0;
        saw_fetch = 1'b0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        repeat (2000) begin
            @(negedge clk);
            if (bus_valid) begin
                if (bus_write || bus_io || bus_be_n !== 4'h0)
                    $fatal(1, "FAIL: instruction fetch bus attributes");
                saw_fetch = 1'b1;
            end
            if (dut.cpu_core_0.gpr_read_data[0][15:0] == 16'h1234)
                break;
        end
        if (!saw_fetch || dut.cpu_core_0.gpr_read_data[0][15:0] !== 16'h1234)
            $fatal(1, "FAIL: CPU pin bus instruction did not retire");
        $display("cpu_top_tb PASS");
        $finish;
    end
endmodule
