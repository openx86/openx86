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
//  File       : ide_controller_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:28:52 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking ATA PIO and interrupt test.
// ----------------------------------------------------------------------------
//  Description:
//  Drives command and data strobes against a small disk image and checks
//  addressing, error reporting, software reset and interrupt masking and
//  acknowledgement.
// ============================================================================


`timescale 1ns/1ps

module ide_controller_tb;

    logic        clk;
    logic        rst_n;
    logic        io_valid;
    logic        io_we;
    logic [15: 0] io_addr;
    logic [15: 0] io_wdata;
    logic [15: 0] io_rdata;

    logic irq;
    logic ide_hit;
    logic cs_n;
    logic wr_n;
    logic rd_n;
    assign ide_hit = ((io_addr >= 16'h01F0) && (io_addr <= 16'h01F7)) || (io_addr == 16'h03F6);
    assign cs_n    = !(io_valid && ide_hit);
    assign wr_n    = !(io_valid && io_we && ide_hit);
    assign rd_n    = !(io_valid && !io_we && ide_hit);

    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    ide_controller #(
        .P_SECTOR_BYTES  (512),
        .P_SECTOR_COUNT  (4),
        .P_USE_SDIO_DISK (1'b0)
    ) dut (
        .i_cs_n         (cs_n),
        .i_rd_n         (rd_n),
        .i_wr_n         (wr_n),
        .i_addr         (io_addr),
        .i_wdata        (io_wdata),
        .o_rdata        (io_rdata),
        .o_irq          (irq),
        .o_command_busy (),
        .o_dma_request (),
        .o_dma_error (),
        .o_dma_to_memory (),
        .o_dma_bytes (),
        .o_dma_disk_valid (),
        .o_dma_disk_word (),
        .i_dma_disk_ready (1'b0),
        .i_dma_memory_valid (1'b0),
        .i_dma_memory_word (16'h0000),
        .o_dma_memory_ready (),
        .i_dma_fault (1'b0),
        .o_ide_controller_phy_sdio_clk     (),
        .o_ide_controller_phy_sdio_cmd_out (),
        .o_ide_controller_phy_sdio_cmd_oe  (),
        .i_ide_controller_phy_sdio_cmd_in  (1'b1),
        .o_ide_controller_phy_sdio_dat_out (),
        .o_ide_controller_phy_sdio_dat_oe  (),
        .i_ide_controller_phy_sdio_dat_in  (4'hF),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // Drive a 16-bit IDE I/O write cycle.
    // Operation:
    //   - Advance to the next falling edge of the clock.
    //   - Drive the stimulus/control signals io_valid, io_we, io_addr to their programmed values.
    //   - Drive io_wdata from {8'h0, d}.
    task automatic wr(input logic [15: 0] a, input logic [ 7: 0] d);
        @(negedge clk);
        io_valid = 1'b1;
        io_we    = 1'b1;
        io_addr  = a;
        io_wdata = {8'h0, d};
        @(negedge clk);
        io_valid = 1'b0;
    endtask

    // Drive a 16-bit IDE I/O read cycle and capture the returned word.
    // Operation:
    //   - Advance to the next falling edge of the clock.
    //   - Drive the stimulus/control signals io_valid, io_we, io_addr to their programmed values.
    task automatic rd(input logic [15: 0] a, output logic [15: 0] d);
        @(negedge clk);
        io_valid = 1'b1;
        io_we    = 1'b0;
        io_addr  = a;
        @(negedge clk);
        d        = io_rdata;
        io_valid = 1'b0;
    endtask

    task automatic wr_word(input logic [15: 0] d);
        @(negedge clk);
        io_valid = 1'b1;
        io_we = 1'b1;
        io_addr = 16'h01F0;
        io_wdata = d;
        @(negedge clk);
        io_valid = 1'b0;
    endtask

    logic [15: 0] rb;

    // Program a disk read and verify data returned from the IDE model.
    // Verification objectives:
    //   - Verify IDE controller sector reads and LBA addressing
    //   - Verify out-of-range, zero-count, and recovery after a rejected command
    // Key checkpoints:
    //   - Sector data is correct and LBA addressing has no aliasing
    //   - Abnormal commands report errors and recover correctly
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, io_valid, io_we to their programmed values.
    //   - Drive io_addr from 16'h0.
    //   - Drive io_wdata from 16'h0.
    //   - Drive dut.u_disk.g_bram_only.image[512] from 8'hA5.
    //   - Drive dut.u_disk.g_bram_only.image[513] from 8'h5A.
    //   - Wait for 3 negedge clk events before proceeding.
    //   - Invoke wr to drive a 16-bit IDE I/O write cycle.
    //   - Invoke rd to drive a 16-bit IDE I/O read cycle and capture the returned word.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL IDE sector 1 first word %h).
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL IDE command aliased the high LBA nibble, status %h).
    initial begin
        clk                               = 1'b0;
        rst_n                             = 1'b0;
        io_valid                          = 1'b0;
        io_we                             = 1'b0;
        io_addr                           = 16'h0;
        io_wdata                          = 16'h0;
        dut.u_disk.g_bram_only.image[512] = 8'hA5;
        dut.u_disk.g_bram_only.image[513] = 8'h5A;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;

        wr(16'h01F2, 8'h01);
        wr(16'h01F3, 8'h01);
        wr(16'h01F4, 8'h00);
        wr(16'h01F5, 8'h00);
        wr(16'h01F6, 8'hE0);
        wr(16'h01F7, 8'h20);
        rd(16'h01F0, rb);
        if (rb !== 16'h5AA5)
            $fatal(1, "FAIL IDE sector 1 first word %h", rb);

        wr(16'h01F6, 8'hE1);
        wr(16'h01F7, 8'h20);
        rd(16'h01F7, rb);
        if (rb[ 7: 0] !== 8'h41)
            $fatal(1, "FAIL IDE command aliased the high LBA nibble, status %h", rb[ 7: 0]);
        rd(16'h01F1, rb);
        if (rb[ 7: 0] !== 8'h10)
            $fatal(1, "FAIL IDE out-of-range error %h", rb[ 7: 0]);

        wr(16'h01F6, 8'hE0);
        wr(16'h01F2, 8'h00);
        wr(16'h01F7, 8'h20);
        rd(16'h01F7, rb);
        if (rb[ 7: 0] !== 8'h41)
            $fatal(1, "FAIL IDE zero count should request 256 sectors, status %h", rb[ 7: 0]);

        wr(16'h01F2, 8'h01);
        wr(16'h01F7, 8'h20);
        rd(16'h01F7, rb);
        if (rb[ 7: 0] !== 8'h48)
            $fatal(1, "FAIL IDE did not recover after a rejected command, status %h", rb[ 7: 0]);

        wr(16'h03F6, 8'h04);
        rd(16'h03F6, rb);
        if (rb[7] !== 1'b1 || irq !== 1'b0)
            $fatal(1, "FAIL IDE software reset assertion");
        wr(16'h03F6, 8'h00);
        rd(16'h03F6, rb);
        if (rb[7: 0] !== 8'h40)
            $fatal(1, "FAIL IDE software reset release");
        wr(16'h01F7, 8'hEC);
        if (!irq)
            $fatal(1, "FAIL IDE identify IRQ missing");
        rd(16'h03F6, rb);
        if (!irq)
            $fatal(1, "FAIL alternate status cleared IRQ");
        rd(16'h01F7, rb);
        if (irq)
            $fatal(1, "FAIL status did not clear IRQ");
        wr(16'h03F6, 8'h02);
        wr(16'h01F7, 8'hFF);
        if (irq)
            $fatal(1, "FAIL IDE nIEN did not mask IRQ");
        rd(16'h01F1, rb);
        if (rb[7: 0] !== 8'h04)
            $fatal(1, "FAIL IDE unsupported command error");
        wr(16'h03F6, 8'h00);
        if (!irq)
            $fatal(1, "FAIL IDE pending IRQ not unmasked");
        rd(16'h01F7, rb);
        wr(16'h01F6, 8'hA0);
        wr(16'h01F3, 8'h02);
        wr(16'h01F4, 8'h00);
        wr(16'h01F5, 8'h00);
        wr(16'h01F2, 8'h02);
        wr(16'h01F7, 8'h30);
        for (int word_index = 0; word_index < 256; word_index++)
            wr_word(16'hA500 + 16'(word_index));
        for (int word_index = 0; word_index < 256; word_index++)
            wr_word(16'h5A00 + 16'(word_index));
        rd(16'h01F2, rb);
        if (rb[7: 0] !== 8'h00)
            $fatal(1, "FAIL multi-sector count did not complete");
        wr(16'h01F3, 8'h02);
        wr(16'h01F2, 8'h02);
        wr(16'h01F7, 8'h20);
        for (int word_index = 0; word_index < 256; word_index++) begin
            rd(16'h01F0, rb);
            if (rb !== (16'hA500 + 16'(word_index)))
                $fatal(1, "FAIL CHS first sector word %0d %h", word_index, rb);
        end
        for (int word_index = 0; word_index < 256; word_index++) begin
            rd(16'h01F0, rb);
            if (rb !== (16'h5A00 + 16'(word_index)))
                $fatal(1, "FAIL CHS second sector word %0d %h", word_index, rb);
        end
        wr(16'h01F3, 8'h00);
        wr(16'h01F7, 8'h20);
        rd(16'h01F1, rb);
        if (rb[7: 0] !== 8'h10)
            $fatal(1, "FAIL invalid CHS sector accepted");
        wr(16'h01F6, 8'hE0);
        wr(16'h01F7, 8'hEC);
        for (int word_index = 0; word_index <= 10; word_index++) begin
            rd(16'h01F0, rb);
            if (word_index == 0 && rb !== 16'h0040)
                $fatal(1, "FAIL identify general configuration %h", rb);
            if (word_index == 10 && rb !== 16'h4F50)
                $fatal(1, "FAIL identify serial byte order %h", rb);
        end

        wr(16'h01F2, 8'h01);
        wr(16'h01F7, 8'hC6);
        rd(16'h01F7, rb);
        if (rb[7: 0] !== 8'h40) $fatal(1, "FAIL set multiple");
        wr(16'h01F3, 8'h01);
        wr(16'h01F4, 8'h00);
        wr(16'h01F5, 8'h00);
        wr(16'h01F6, 8'hE0);
        wr(16'h01F7, 8'h40);
        rd(16'h01F7, rb);
        if (rb[7: 0] !== 8'h40) $fatal(1, "FAIL read verify");
        wr(16'h01F2, 8'h01);
        wr(16'h01F7, 8'hC4);
        rd(16'h01F0, rb);
        if (rb !== 16'hA500) $fatal(1, "FAIL read multiple %h", rb);
        wr(16'h01F2, 8'h02);
        wr(16'h01F7, 8'hC6);
        rd(16'h01F1, rb);
        if (rb[7: 0] !== 8'h04) $fatal(1, "FAIL unsupported multiple size");
        $display("PASS ide_controller_tb");
        $finish;
    end

endmodule
