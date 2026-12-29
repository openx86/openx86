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
//  File       : ide_bus_master_dma_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking PCI IDE descriptor transfers.
// ----------------------------------------------------------------------------
//  Description:
//  A delayed RAM model verifies multi-descriptor transfers in both
//  directions, interrupt acknowledgement, boundary rejection and bus master
//  disable. The ATA side supplies and consumes 16-bit words.
// ============================================================================

`timescale 1ns/1ps
module ide_bus_master_dma_tb;
    logic clk, rst_n;
    logic reg_valid, reg_write, reg_select;
    logic [3: 0] reg_be;
    logic [31: 0] reg_wdata, reg_rdata;
    logic master_enable, ata_request, ata_irq, ata_error, ata_to_memory;
    logic [23: 0] ata_bytes;
    logic disk_valid, disk_ready, memory_valid, memory_ready, direction, done, fault;
    logic [15: 0] disk_word, memory_word;
    logic mem_valid, mem_write, mem_ready, mem_error;
    logic [31: 0] mem_addr, mem_wdata, mem_rdata;
    logic [3: 0] mem_be;
    logic [31: 0] ram [0:1023];
    logic [1: 0] delay_count;
    logic [15: 0] received [0:3];
    int sent, received_count;
    logic inject_error;

    ide_bus_master_dma dut (
        .i_reg_valid           (reg_valid),
        .i_reg_write           (reg_write),
        .i_reg_select          (reg_select),
        .i_reg_be              (reg_be),
        .i_reg_wdata           (reg_wdata),
        .o_reg_rdata           (reg_rdata),
        .i_bus_master_enable   (master_enable),
        .i_ata_request         (ata_request),
        .i_ata_to_memory       (ata_to_memory),
        .i_ata_bytes           (ata_bytes),
        .i_ata_irq             (ata_irq),
        .i_ata_error           (ata_error),
        .i_disk_word_valid     (disk_valid),
        .i_disk_word           (disk_word),
        .o_disk_word_ready     (disk_ready),
        .o_memory_word_valid   (memory_valid),
        .o_memory_word         (memory_word),
        .i_memory_word_ready   (memory_ready),
        .o_disk_to_memory      (direction),
        .o_done                (done),
        .o_fault               (fault),
        .o_mem_valid           (mem_valid),
        .o_mem_write           (mem_write),
        .o_mem_addr            (mem_addr),
        .o_mem_wdata           (mem_wdata),
        .o_mem_be              (mem_be),
        .i_mem_ready           (mem_ready),
        .i_mem_error           (mem_error),
        .i_mem_rdata           (mem_rdata),
        .clk                   (clk),
        .rst_n                 (rst_n)
    );

    assign mem_ready = mem_valid && delay_count == 2'd2;
    assign mem_error = inject_error;
    assign mem_rdata = ram[mem_addr[11: 2]];
    assign disk_valid = sent < 4;
    assign disk_word = 16'hA100 + 16'(sent);
    assign memory_ready = delay_count != 2'd1;
    always #5 clk = !clk;
    always @(posedge clk) begin
        if (!rst_n || !mem_valid || mem_ready)
            delay_count <= 2'd0;
        else
            delay_count <= delay_count + 1'b1;
        if (!rst_n) begin
            sent <= 0;
            received_count <= 0;
        end else begin
            if (disk_valid && disk_ready)
                sent <= sent + 1;
            if (memory_valid && memory_ready) begin
                received[received_count] <= memory_word;
                received_count <= received_count + 1;
            end
            if (mem_ready && mem_write && !mem_error)
                for (int lane = 0; lane < 4; lane++)
                    if (mem_be[lane])
                        ram[mem_addr[11: 2]][lane * 8 +: 8] <= mem_wdata[lane * 8 +: 8];
        end
    end

    task automatic reg_wr(input bit select_prdt, input logic [31: 0] data, input logic [3: 0] be);
        @(negedge clk);
        reg_valid = 1'b1;
        reg_write = 1'b1;
        reg_select = select_prdt;
        reg_wdata = data;
        reg_be = be;
        @(negedge clk);
        reg_valid = 1'b0;
        reg_write = 1'b0;
    endtask

    task automatic wait_done;
        do @(negedge clk); while (!done && !fault);
        if (fault)
            $fatal(1, "FAIL DMA fault");
        ata_request = 1'b0;
        @(negedge clk);
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        reg_valid = 1'b0;
        reg_write = 1'b0;
        reg_select = 1'b0;
        reg_be = '0;
        reg_wdata = '0;
        master_enable = 1'b1;
        ata_request = 1'b0;
        ata_to_memory = 1'b1;
        ata_irq = 1'b0;
        ata_error = 1'b0;
        ata_bytes = 24'd8;
        inject_error = 1'b0;
        ram[64] = 32'h0000_0200;
        ram[65] = 32'h0000_0004;
        ram[66] = 32'h0000_0300;
        ram[67] = 32'h8000_0004;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        reg_wr(1'b1, 32'h0000_0100, 4'hF);
        reg_wr(1'b0, 32'h0000_0009, 4'h1);
        ata_request = 1'b1;
        wait_done();
        if (ram[128] !== 32'hA101_A100 || ram[192] !== 32'hA103_A102)
            $fatal(1, "FAIL DMA disk to memory %h %h", ram[128], ram[192]);
        ata_irq = 1'b1;
        @(negedge clk);
        ata_irq = 1'b0;
        reg_select = 1'b0;
        #1;
        if (!reg_rdata[18])
            $fatal(1, "FAIL DMA interrupt status");
        reg_wr(1'b0, 32'h0004_0000, 4'h4);
        #1;
        if (reg_rdata[18])
            $fatal(1, "FAIL DMA interrupt acknowledgement");
        ata_to_memory = 1'b0;
        ram[128] = 32'h1122_3344;
        ram[192] = 32'h5566_7788;
        reg_wr(1'b0, 32'h0000_0001, 4'h1);
        ata_request = 1'b1;
        wait_done();
        if (received_count != 4 || received[0] !== 16'h3344 || received[1] !== 16'h1122 ||
            received[2] !== 16'h7788 || received[3] !== 16'h5566)
            $fatal(1, "FAIL DMA memory to disk");
        ata_to_memory = 1'b1;
        ram[64] = 32'h0000_FFFE;
        ram[65] = 32'h8000_0008;
        reg_wr(1'b0, 32'h0000_0009, 4'h1);
        ata_request = 1'b1;
        do @(negedge clk); while (!fault);
        ata_request = 1'b0;
        reg_select = 1'b0;
        #1;
        if (!reg_rdata[17])
            $fatal(1, "FAIL DMA boundary error status");
        reg_wr(1'b0, 32'h0002_0000, 4'h4);
        ram[64] = 32'h0000_0200;
        ram[65] = 32'h8000_0008;
        reg_wr(1'b0, 32'h0000_0009, 4'h1);
        ata_request = 1'b1;
        do @(negedge clk); while (!mem_valid);
        ata_error = 1'b1;
        do @(negedge clk); while (!fault);
        ata_request = 1'b0;
        ata_error = 1'b0;
        reg_select = 1'b0;
        #1;
        if (!reg_rdata[17] || reg_rdata[16])
            $fatal(1, "FAIL DMA ATA error did not abort");
        reg_wr(1'b0, 32'h0002_0000, 4'h4);
        master_enable = 1'b0;
        reg_wr(1'b0, 32'h0000_0009, 4'h1);
        ata_request = 1'b1;
        repeat (10) @(negedge clk);
        if (mem_valid)
            $fatal(1, "FAIL disabled bus master issued memory request");
        $display("PASS ide_bus_master_dma_tb");
        $finish;
    end

    initial begin
        repeat (5000) @(posedge clk);
        $fatal(1, "FAIL DMA timeout");
    end
endmodule
