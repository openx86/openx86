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
//  File       : chip_8237_dma_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for chip_8237_dma that applies directed stimulus,
//  checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  chip_8237_dma_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify programming and readback of 8237 DMA controller channel registers
//    - Verify address/count loading and DMA request/acknowledge behavior
//  Test Flow:
//    1. Write and read back each channel register via io_write/io_read
//    2. Compare readback values against expectations item by item
//    3. Summarize results with expect_eq and report PASS/FAIL
//  Key Checkpoints:
//    - Channel register readback values are correct
//    - No failing items
// ============================================================================

// ============================================================================
// chip_8237_dma register-model testbench (ISA host-side accesses)
// ============================================================================
`timescale 1ns/1ps
module chip_8237_dma_tb;

    // ============================================================
    // test signals
    // ============================================================
    logic         clk;
    logic         rst_n;
    logic         valid;
    logic         we;
    logic [15: 0] addr;
    logic [ 7: 0] wdata;
    logic [ 7: 0] rdata;

    integer fail_count;
    logic         drq, dack, tc, master_valid, master_ready, master_we;
    logic [31: 0] master_addr;
    logic [ 7: 0] master_data, device_data;

    // ============================================================
    // internal signals
    // ============================================================
    logic hit_lo;
    logic hit_page;
    logic hit_hi;
    logic hit;
    logic cs_n;
    logic wr_n;
    logic rd_n;

    // Concurrent combinational logic driving hit_lo, addr, hit_page, hit_hi for the verification environment.
    // Operation:
    //   - Drive hit_lo from (addr <= 16'h000F).
    //   - Drive hit_page from (addr >= 16'h0080) && (addr <= 16'h008F).
    //   - Drive hit_hi from (addr >= 16'h00C0) && (addr <= 16'h00DF).
    //   - Drive hit from hit_lo | hit_page | hit_hi.
    //   - Drive cs_n from !(valid && hit).
    //   - Drive wr_n from !(valid && we && hit).
    //   - Drive rd_n from !(valid && !we && hit).
    always_comb begin : decode_chip_select
        hit_lo   = (addr <= 16'h000F);
        hit_page = (addr >= 16'h0080) && (addr <= 16'h008F);
        hit_hi   = (addr >= 16'h00C0) && (addr <= 16'h00DF);
        hit      = hit_lo | hit_page | hit_hi;
        cs_n     = !(valid && hit);
        wr_n     = !(valid && we && hit);
        rd_n     = !(valid && !we && hit);
    end

    // ============================================================
    // DUT instantiation
    // ============================================================
    chip_8237_dma dut (
        .i_cs_n         ( cs_n ),
        .i_rd_n         ( rd_n ),
        .i_wr_n         ( wr_n ),
        .i_addr         ( addr ),
        .i_d            ( wdata ),
        .o_d            ( rdata ),
        .i_drq          (drq),
        .o_dack         (dack),
        .o_tc           (tc),
        .i_device_data  (8'hA7),
        .o_device_data  (device_data),
        .o_master_valid (master_valid),
        .i_master_ready (master_ready),
        .o_master_we    (master_we),
        .o_master_addr  (master_addr),
        .o_master_wdata (master_data),
        .i_master_rdata (8'h6C),
        .clk            ( clk ),
        .rst_n          ( rst_n )
    );

    // ============================================================
    // clock generation
    // ============================================================
    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // ============================================================
    // tasks
    // ============================================================
    // Verification task io_write: perform a verification helper operation.
    // Operation:
    //   - Advance to the next falling edge of the clock.
    //   - Drive the stimulus/control signals valid, we, addr, wdata to their programmed values.
    //   - Advance to the next rising edge of the clock.
    task automatic io_write(input logic [15: 0] i_a, input logic [ 7: 0] i_d);
        @(negedge clk);
        valid = 1'b1;
        we    = 1'b1;
        addr  = i_a;
        wdata = i_d;
        @(posedge clk);
        @(negedge clk);
        valid = 1'b0;
        we    = 1'b0;
    endtask

    // Drive an I/O read cycle on the negedge clock and sample the returned byte.
    // Operation:
    //   - Advance to the next falling edge of the clock.
    //   - Drive the stimulus/control signals valid, we, addr to their programmed values.
    //   - Advance to the next rising edge of the clock.
    //   - Drive o_q from rdata.
    task automatic io_read(input logic [15: 0] i_a, output logic [ 7: 0] o_q);
        @(negedge clk);
        valid = 1'b1;
        we    = 1'b0;
        addr  = i_a;
        @(posedge clk);
        o_q = rdata;
        @(negedge clk);
        valid = 1'b0;
    endtask

    // Compare an 8-bit readback with an expected value and report a tagged result.
    // Operation:
    //   - Check i_got !== i_exp; raise a failure if the condition is violated.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a labeled PASS diagnostic when the checked condition holds.
    task automatic expect_eq(
        input  string        i_tag,
        input  logic  [7: 0] i_got,
        input  logic  [7: 0] i_exp
    );
        if (i_got !== i_exp) begin
            fail_count = fail_count + 1;
            $display("FAIL %s got=%02h exp=%02h", i_tag, i_got, i_exp);
        end else begin
            $display("PASS %s value=%02h", i_tag, i_got);
        end
    endtask

    logic [7: 0] rb;

    // Main stimulus: verify reset defaults, channel programming, mask handling, and transfer behavior.
    // Verification objectives:
    //   - Verify programming and readback of 8237 DMA controller channel registers
    //   - Verify address/count loading and DMA request/acknowledge behavior
    // Key checkpoints:
    //   - Channel register readback values are correct
    //   - No failing items
    // Test sequence:
    //   - Drive the stimulus/control signals fail_count, rst_n, valid, we to their programmed values.
    //   - Drive addr from 16'h0000.
    //   - Drive wdata from 8'h00.
    //   - Wait for 3 posedge clk events before proceeding.
    //   - Wait for 2 posedge clk events before proceeding.
    //   - Invoke io_read to drive an I/O read cycle on the negedge clock and sample the returned byte.
    //   - Invoke expect_eq to compare an 8-bit readback with an expected value and report a tagged result.
    //   - Invoke io_write to perform a verification helper operation.
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    initial begin
        clk = 1'b0;
        fail_count = 0;
        rst_n    = 1'b0;
        valid      = 1'b0;
        we         = 1'b0;
        addr       = 16'h0000;
        wdata      = 8'h00;

        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);

        drq = 1'b0;
        master_ready = 1'b0;
        io_read(16'h000A, rb);
        expect_eq("reset mask", rb, 8'h0F);

        io_read(16'h0008, rb);
        expect_eq("reset status", rb, 8'h00);

        io_write(16'h0000, 8'h34);
        io_write(16'h0000, 8'h12);
        io_write(16'h000C, 8'h00);
        io_read(16'h0000, rb);
        expect_eq("ch0 addr lo", rb, 8'h34);
        io_read(16'h0000, rb);
        expect_eq("ch0 addr hi", rb, 8'h12);

        io_write(16'h0001, 8'h78);
        io_write(16'h0001, 8'h56);
        io_write(16'h000C, 8'h00);
        io_read(16'h0001, rb);
        expect_eq("ch0 count lo", rb, 8'h78);
        io_read(16'h0001, rb);
        expect_eq("ch0 count hi", rb, 8'h56);

        io_write(16'h000E, 8'h00);
        io_read(16'h000A, rb);
        expect_eq("clear mask", rb, 8'h00);

        io_write(16'h000F, 8'h05);
        io_read(16'h000A, rb);
        expect_eq("write all mask", rb, 8'h05);

        io_write(16'h000A, 8'h00);
        io_read(16'h000A, rb);
        expect_eq("single mask clear ch0", rb, 8'h04);

        io_write(16'h0009, 8'h05);
        io_read(16'h0008, rb);
        expect_eq("status request ch1", rb, 8'h20);

        io_write(16'h0009, 8'h01);
        io_read(16'h0008, rb);
        expect_eq("status request clear", rb, 8'h00);

        io_write(16'h000B, 8'hAB);
        io_read(16'h000B, rb);
        expect_eq("mode readback", rb, 8'hAB);

        io_write(16'h0080, 8'h11);
        io_write(16'h0088, 8'h22);
        io_read(16'h0080, rb);
        expect_eq("page 80h", rb, 8'h11);
        io_read(16'h0088, rb);
        expect_eq("page 88h", rb, 8'h22);

        io_write(16'h00C0, 8'h33);
        io_write(16'h00DF, 8'h44);
        io_read(16'h00C0, rb);
        expect_eq("dma16 c0", rb, 8'h33);
        io_read(16'h00DF, rb);
        expect_eq("dma16 df", rb, 8'h44);

        io_write(16'h0008, 8'h9A);
        io_write(16'h000D, 8'h00);
        io_read(16'h000A, rb);
        expect_eq("master clear mask", rb, 8'h0F);
        io_read(16'h0008, rb);
        expect_eq("master clear status", rb, 8'h00);
        io_write(16'h000C, 8'h00);
        io_read(16'h0000, rb);
        expect_eq("master clear addr lo", rb, 8'h00);

        // A count of zero means one byte, with correct AT page routing and no early DACK.
        io_write(16'h000C, 8'h00);
        io_write(16'h0004, 8'hFF);
        io_write(16'h0004, 8'hFF);
        io_write(16'h0005, 8'h01);
        io_write(16'h0005, 8'h00);
        io_write(16'h0081, 8'h12);
        io_write(16'h000B, 8'h46);
        drq = 1'b1;
        repeat (2) @(negedge clk);
        if (master_valid)
            $fatal(1, "Masked DMA channel transferred");
        io_write(16'h000A, 8'h02);
        repeat (2) @(negedge clk);
        if (!master_valid || dack || !master_we || master_addr != 32'h0012_FFFF || master_data != 8'hA7)
            $fatal(1, "DMA address, direction, data, or backpressure mismatch");
        master_ready = 1'b1;
        #1;
        if (!dack || tc)
            $fatal(1, "First byte incorrectly signaled terminal count");
        @(negedge clk);
        if (!dack || !tc || master_addr != 32'h0012_0000)
            $fatal(1, "DMA did not wrap within its 64 KiB page");
        @(negedge clk);
        if (master_valid)
            $fatal(1, "DMA continued after terminal count");
        drq = 1'b0;
        io_read(16'h0008, rb);
        expect_eq("terminal count", rb, 8'h04);
        io_read(16'h0008, rb);
        expect_eq("terminal count clears on read", rb, 8'h00);

        io_write(16'h000C, 8'h00);
        io_write(16'h0005, 8'h00);
        io_write(16'h0005, 8'h00);
        io_write(16'h000B, 8'h4A);
        drq = 1'b1;
        #1;
        if (!dack || !tc || master_we || device_data != 8'h6C)
            $fatal(1, "DMA RAM-to-floppy direction failed");
        @(negedge clk);
        drq = 1'b0;

        // Decrement mode wraps the low address without changing the page.
        io_write(16'h000C, 8'h00);
        io_write(16'h0004, 8'h00);
        io_write(16'h0004, 8'h00);
        io_write(16'h0005, 8'h01);
        io_write(16'h0005, 8'h00);
        io_write(16'h000B, 8'h6A);
        drq = 1'b1;
        #1;
        if (!dack || tc || master_addr != 32'h0012_0000)
            $fatal(1, "DMA decrement first byte");
        @(negedge clk);
        if (!dack || !tc || master_addr != 32'h0012_FFFF)
            $fatal(1, "DMA decrement page wrap");
        @(negedge clk);
        if (master_valid)
            $fatal(1, "DMA decrement continued after terminal count");
        drq = 1'b0;
        @(negedge clk);
        // Auto-initialize reloads both address and count at terminal count.
        io_write(16'h000C, 8'h00);
        io_write(16'h0004, 8'h34);
        io_write(16'h0004, 8'h12);
        io_write(16'h0005, 8'h00);
        io_write(16'h0005, 8'h00);
        io_write(16'h000B, 8'h5A);
        drq = 1'b1;
        #1;
        if (!dack || !tc || master_addr != 32'h0012_1234)
            $fatal(1, "DMA auto-init first terminal count");
        @(negedge clk);
        if (!dack || !tc || master_addr != 32'h0012_1234)
            $fatal(1, "DMA auto-init failed to reload");
        drq = 1'b0;
        // Cross all channel-2 mode bits with mask, disable, request and backpressure.
        drq = 1'b0;
        io_write(16'h000C, 8'h00);
        io_write(16'h0005, 8'h00);
        io_write(16'h0005, 8'h00);
        for (int mode = 2; mode < 256; mode += 4)
            for (int masked = 0; masked < 2; masked++)
                for (int disabled = 0; disabled < 2; disabled++) begin
                    io_write(16'h000B, 8'(mode));
                    io_write(16'h000A, (masked != 0) ? 8'h06 : 8'h02);
                    io_write(16'h0008, (disabled != 0) ? 8'h04 : 8'h00);
                    for (int request = 0; request < 2; request++)
                        for (int ready = 0; ready < 2; ready++) begin
                            logic expected;
                            @(negedge clk);
                            drq = 1'(request);
                            master_ready = 1'(ready);
                            #1;
                            expected = 1'((request != 0) && (masked == 0) && (disabled == 0) &&
                                       (((mode >> 2) & 3) == 1 || ((mode >> 2) & 3) == 2));
                            if (master_valid !== expected || dack !== (expected && 1'(ready)) ||
                                tc !== (expected && 1'(ready)) ||
                                master_we !== (((mode >> 2) & 3) == 1))
                                $fatal(1, "DMA mode=%h mask=%0d disable=%0d request=%0d ready=%0d",
                                       8'(mode), masked, disabled, request, ready);
                            drq = 1'b0;
                        end
                end
        if (fail_count == 0)
            $display("PASS i8237_dma_tb");
        else
            $display("FAIL i8237_dma_tb fail_count=%0d", fail_count);

        $finish;
    end

endmodule
