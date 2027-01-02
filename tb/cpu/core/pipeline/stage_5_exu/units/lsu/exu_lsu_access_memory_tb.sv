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
//  File       : exu_lsu_access_memory_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Load/store access helper bridging the stage_4 memory request interface to
//  a single-beat EXU memory transaction.
// ----------------------------------------------------------------------------
//  Description:
//  Verify the single-beat memory transaction bridge
// ============================================================================

`timescale 1ns/1ns

module exu_lsu_access_memory_tb;
    logic        i_start;
    logic        i_is_store;
    logic [31: 0] i_addr;
    logic [31: 0] i_wdata;
    logic [31: 0] o_rdata;
    logic        o_done;
    logic        o_busy;
    logic        o_mem_valid;
    logic        o_mem_we;
    logic [31: 0] o_mem_addr;
    logic [31: 0] o_mem_wdata;
    logic [31: 0] i_mem_rdata;
    logic        i_mem_ready;
    logic        clk;
    logic        rst_n;

    exu_lsu_access_memory u_dut (
        .i_start     (i_start),
        .i_is_store  (i_is_store),
        .i_addr      (i_addr),
        .i_wdata     (i_wdata),
        .o_rdata     (o_rdata),
        .o_done      (o_done),
        .o_busy      (o_busy),
        .o_mem_valid (o_mem_valid),
        .o_mem_we    (o_mem_we),
        .o_mem_addr  (o_mem_addr),
        .o_mem_wdata (o_mem_wdata),
        .i_mem_rdata (i_mem_rdata),
        .i_mem_ready (i_mem_ready),
        .clk         (clk),
        .rst_n       (rst_n)
    );

    always #5 clk = ~clk;

    task automatic tick;
        @(posedge clk);
        #1;
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        i_start = 1'b0;
        i_is_store = 1'b0;
        i_addr = 32'h0000_0000;
        i_wdata = 32'h0000_0000;
        i_mem_rdata = 32'h0000_0000;
        i_mem_ready = 1'b0;
        repeat (2) tick();
        if (o_busy || o_done || o_mem_valid) $fatal(1, "Reset did not clear the bridge");
        @(negedge clk);
        rst_n = 1'b1;
        i_start = 1'b1;
        i_addr = 32'h1234_5678;
        tick();
        if (!o_busy || !o_mem_valid || o_mem_we || o_mem_addr != 32'h1234_5678)
            $fatal(1, "Read request was not captured");
        @(negedge clk);
        i_addr = 32'hdead_beef;
        repeat (2) begin
            tick();
            if (!o_mem_valid || o_mem_addr != 32'h1234_5678 || o_done)
                $fatal(1, "Read request changed during backpressure");
        end
        @(negedge clk);
        i_mem_rdata = 32'h89ab_cdef;
        i_mem_ready = 1'b1;
        tick();
        if (!o_done || !o_busy || o_mem_valid || o_rdata != 32'h89ab_cdef)
            $fatal(1, "Read completion mismatch");
        tick();
        if (o_done || o_mem_valid || !o_busy) $fatal(1, "Held start retriggered the bridge");
        @(negedge clk);
        i_start = 1'b0;
        i_mem_ready = 1'b0;
        tick();
        if (o_busy) $fatal(1, "Bridge did not return to idle");
        @(negedge clk);
        i_start = 1'b1;
        i_is_store = 1'b1;
        i_addr = 32'h0000_1000;
        i_wdata = 32'h55aa_33cc;
        tick();
        if (!o_mem_valid || !o_mem_we || o_mem_addr != 32'h0000_1000 || o_mem_wdata != 32'h55aa_33cc)
            $fatal(1, "Store request was not captured");
        @(negedge clk);
        i_mem_ready = 1'b1;
        i_mem_rdata = 32'hffff_ffff;
        tick();
        if (!o_done || o_mem_valid || o_rdata != 32'h89ab_cdef)
            $fatal(1, "Store completion changed read data");
        @(negedge clk);
        i_start = 1'b0;
        i_mem_ready = 1'b0;
        tick();
        @(negedge clk);
        i_start = 1'b1;
        tick();
        @(negedge clk);
        rst_n = 1'b0;
        i_start = 1'b0;
        tick();
        if (o_busy || o_done || o_mem_valid || o_rdata != 32'h0000_0000)
            $fatal(1, "Reset did not cancel the pending request");
        $display("PASS exu_lsu_access_memory_tb");
        $finish;
    end
endmodule
