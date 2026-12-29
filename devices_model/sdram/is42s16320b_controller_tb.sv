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
//  File       : is42s16320b_controller_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench exercising the SDRAM controller against the
//  IS42S16320B device model across single and burst transfers.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise the SDRAM controller against a physical device model
// ============================================================================

`include "devices_model/sdram/is42s16320b_model.svh"
module is42s16320b_controller_tb;

    logic clk, rst_n, en, we, ready, busy;
    logic [23: 0] addr;
    logic [31: 0] wdata, rdata;
    logic [ 3: 0] be_n;
    logic phy_clk, cke, cs_n, ras_n, cas_n, we_n, dq_oe;
    logic [ 1: 0] ba, dqm, model_oe;
    logic [12: 0] phy_addr;
    logic [15: 0] dq_out, dq_in;

    sdram_controller #(
        .P_CLK_HZ           (50_000_000),
        .P_INIT_WAIT_CYCLES (4),
        .P_BEHAVIORAL_MEM   (1'b0),
        .P_REFRESH_CYCLES   (80)
    ) controller (
        .i_en                          (en),
        .i_we                          (we),
        .i_addr_off                    (addr),
        .i_wdata                       (wdata),
        .i_be_n                        (be_n),
        .o_rdata                       (rdata),
        .o_ready                       (ready),
        .o_busy                        (busy),
        .o_sdram_controller_phy_clk    (phy_clk),
        .o_sdram_controller_phy_cke    (cke),
        .o_sdram_controller_phy_cs_n   (cs_n),
        .o_sdram_controller_phy_ras_n  (ras_n),
        .o_sdram_controller_phy_cas_n  (cas_n),
        .o_sdram_controller_phy_we_n   (we_n),
        .o_sdram_controller_phy_ba     (ba),
        .o_sdram_controller_phy_a      (phy_addr),
        .o_sdram_controller_phy_dqm    (dqm),
        .o_sdram_controller_phy_dq_out (dq_out),
        .o_sdram_controller_phy_dq_oe  (dq_oe),
        .i_sdram_controller_phy_dq_in  (dq_in),
        .clk                           (clk),
        .rst_n                         (rst_n)
    );

    is42s16320b_model #(
        .P_TRCD (1),
        .P_TRP  (1),
        .P_TRAS (3),
        .P_TRC  (3),
        .P_TRFC (3),
        .P_TWR  (1),
        .P_TMRD (2)
    ) memory (
        .i_addr  (phy_addr),
        .i_ba    (ba),
        .i_cke   (cke),
        .i_cs_n  (cs_n),
        .i_ras_n (ras_n),
        .i_cas_n (cas_n),
        .i_we_n  (we_n),
        .i_dqm   (dqm),
        .i_dq    (dq_out),
        .i_dq_oe (dq_oe),
        .o_dq    (dq_in),
        .o_dq_oe (model_oe),
        .clk     (phy_clk),
        .rst_n   (rst_n)
    );

    always #10 clk = ~clk;

    int refresh_age;
    int refresh_count;
    always @(posedge clk) begin
        if (!rst_n) begin
            refresh_age   = 0;
            refresh_count = 0;
        end else begin
            refresh_age = refresh_age + 1;
            if (!cs_n && {ras_n, cas_n, we_n} == 3'b001) begin
                refresh_age = 0;
                refresh_count = refresh_count + 1;
            end
            if (memory.mode_loaded && refresh_age > 80)
                $fatal(1, "SDRAM refresh interval exceeded during traffic");
            if (dq_oe && model_oe != 2'b00)
                $fatal(1, "SDRAM bus contention");
        end
    end

    task automatic transfer(
        input  logic         write_access,
        input  logic [23: 0] address,
        input  logic [31: 0] data,
        input  logic [3: 0]  byte_mask,
        output logic [31: 0] result
    );
        int timeout;
        @(negedge clk);
        while (busy) @(negedge clk);
        en    = 1'b1;
        we    = write_access;
        addr  = address;
        wdata = data;
        be_n  = byte_mask;
        @(negedge clk);
        timeout = 0;
        while (!ready && timeout < 200) begin
            @(negedge clk);
            timeout = timeout + 1;
        end
        if (!ready) $fatal(1, "SDRAM controller transaction timed out");
        result = rdata;
        en = 1'b0;
        @(negedge clk);
    endtask

    task automatic write_with_changed_host_address(
        input  logic [23: 0] accepted_address,
        input  logic [23: 0] next_address,
        input  logic [31: 0] data
    );
        int timeout;
        @(negedge clk);
        while (busy) @(negedge clk);
        en    = 1'b1;
        we    = 1'b1;
        addr  = accepted_address;
        wdata = data;
        be_n  = 4'b0000;
        @(negedge clk);
        addr = next_address;
        timeout = 0;
        while (!ready && timeout < 200) begin
            @(negedge clk);
            timeout = timeout + 1;
        end
        if (!ready) $fatal(1, "SDRAM address-latch transaction timed out");
        en = 1'b0;
        @(negedge clk);
    endtask

    logic [31: 0] got;

    initial begin
        clk   = 1'b0;
        rst_n = 1'b0;
        en    = 1'b0;
        we    = 1'b0;
        addr  = 24'h000000;
        wdata = 32'h00000000;
        be_n  = 4'h0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        transfer(1'b1, 24'h000100, 32'h11223344, 4'b0000, got);
        transfer(1'b1, 24'h000104, 32'h89abcdef, 4'b0000, got);
        transfer(1'b0, 24'h000100, 32'h00000000, 4'b0000, got);
        if (got !== 32'h11223344)
            $fatal(1, "SDRAM full-word read mismatch: %08x", got);
        transfer(1'b1, 24'h000102, 32'h00aa0000, 4'b1011, got);
        transfer(1'b0, 24'h000100, 32'h00000000, 4'b0000, got);
        if (got !== 32'h11aa3344)
            $fatal(1, "SDRAM unaligned DMA byte lane corrupted the burst: %08x", got);
        transfer(1'b0, 24'h000102, 32'h00000000, 4'b0000, got);
        if (got !== 32'h11aacdef)
            $fatal(1, "SDRAM unaligned read did not use the next halfword: %08x", got);
        transfer(1'b1, 24'h000100, 32'h11223344, 4'b0000, got);
        transfer(1'b1, 24'h000100, 32'haabbccdd, 4'b1010, got);
        transfer(1'b0, 24'h000100, 32'h00000000, 4'b0000, got);
        if (got !== 32'h11bb33dd)
            $fatal(1, "SDRAM byte-mask read mismatch: %08x", got);
        transfer(1'b1, 24'h100100, 32'h89abcdef, 4'b0000, got);
        transfer(1'b0, 24'h100100, 32'h00000000, 4'b0000, got);
        if (got !== 32'h89abcdef)
            $fatal(1, "SDRAM high address read mismatch: %08x", got);
        transfer(1'b0, 24'h000100, 32'h00000000, 4'b0000, got);
        if (got !== 32'h11bb33dd)
            $fatal(1, "SDRAM high address aliased low address: %08x", got);
        transfer(1'b1, 24'h600040, 32'h01234567, 4'b0000, got);
        write_with_changed_host_address(24'h300040, 24'h600040, 32'hfedcba98);
        transfer(1'b0, 24'h300040, 32'h00000000, 4'b0000, got);
        if (got !== 32'hfedcba98)
            $fatal(1, "SDRAM did not retain the accepted host address: %08x", got);
        transfer(1'b0, 24'h600040, 32'h00000000, 4'b0000, got);
        if (got !== 32'h01234567)
            $fatal(1, "SDRAM later host address was corrupted: %08x", got);
        for (int i = 0; i < 20; i++) begin
            transfer(1'b1, 24'h002000 + 24'(i * 4), 32'h5a000000 + 32'(i), 4'b0000, got);
        end
        transfer(1'b0, 24'h00204c, 32'h00000000, 4'b0000, got);
        if (got !== 32'h5a000013 || refresh_count <= 8)
            $fatal(1, "SDRAM traffic or periodic refresh check failed: %08x", got);
        $display("PASS is42s16320b_controller_tb");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "SDRAM test timed out");
    end

endmodule
