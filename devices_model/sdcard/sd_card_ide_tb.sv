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
//  File       : sd_card_ide_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:28:52 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for the ATA-style SD bridge checking sector reads,
//  writes, persistence and card error propagation.
// ----------------------------------------------------------------------------
//  Description:
//  ATA sector reads, writes, persistence and SD error propagation
// ============================================================================

`include "devices_model/sdcard/sd_card_model.svh"
module sd_card_ide_tb;

    logic clk, rst_n, cs_n, rd_n, wr_n;
    logic [15: 0] addr, wdata, rdata;
    logic sd_clk, host_cmd, host_cmd_oe, bus_cmd, card_cmd, card_cmd_oe;
    logic [ 3: 0] host_dat, card_dat, bus_dat;
    logic host_dat_oe, card_dat_oe, corrupt_crc;

    assign bus_cmd = host_cmd_oe ? host_cmd : card_cmd_oe ? card_cmd : 1'b1;
    assign bus_dat = host_dat_oe ? host_dat : card_dat_oe ? card_dat : 4'hf;

    ide_controller #(
        .P_SECTOR_COUNT                    (2),
        .P_USE_SDIO_DISK                   (1'b1)
    ) dut (
        .i_cs_n                            (cs_n),
        .i_rd_n                            (rd_n),
        .i_wr_n                            (wr_n),
        .i_addr                            (addr),
        .i_wdata                           (wdata),
        .o_rdata                           (rdata),
        .o_ide_controller_phy_sdio_clk     (sd_clk),
        .o_ide_controller_phy_sdio_cmd_out (host_cmd),
        .o_ide_controller_phy_sdio_cmd_oe  (host_cmd_oe),
        .i_ide_controller_phy_sdio_cmd_in  (bus_cmd),
        .o_ide_controller_phy_sdio_dat_out (host_dat),
        .o_ide_controller_phy_sdio_dat_oe  (host_dat_oe),
        .i_ide_controller_phy_sdio_dat_in  (bus_dat),
        .o_irq                             (),
        .o_command_busy                    (),
        .o_dma_request                     (),
        .o_dma_error                       (),
        .o_dma_to_memory                   (),
        .o_dma_bytes                       (),
        .o_dma_disk_valid                  (),
        .o_dma_disk_word                   (),
        .i_dma_disk_ready                  (1'b0),
        .i_dma_memory_valid                (1'b0),
        .i_dma_memory_word                 (16'h0000),
        .o_dma_memory_ready                (),
        .i_dma_fault                       (1'b0),
        .clk                               (clk),
        .rst_n                             (rst_n)
    );

    sd_card_model #(
        .P_SECTORS (2)
    ) card (
        .i_sd_clk           (sd_clk),
        .i_cmd              (bus_cmd),
        .i_host_cmd_oe      (host_cmd_oe),
        .i_dat              (bus_dat),
        .i_host_dat_oe      (host_dat_oe),
        .i_corrupt_data_crc (corrupt_crc),
        .o_cmd              (card_cmd),
        .o_cmd_oe           (card_cmd_oe),
        .o_dat              (card_dat),
        .o_dat_oe           (card_dat_oe),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    always #10 clk = ~clk;

    task automatic write_port(input logic [15: 0] port, input logic [15: 0] value);
        @(negedge clk);
        addr  = port;
        wdata = value;
        cs_n  = 1'b0;
        wr_n  = 1'b0;
        @(negedge clk);
        cs_n = 1'b1;
        wr_n = 1'b1;
        @(negedge clk);
    endtask

    task automatic read_port(input logic [15: 0] port, output logic [15: 0] value);
        @(negedge clk);
        addr = port;
        cs_n = 1'b0;
        rd_n = 1'b0;
        #1;
        value = rdata;
        @(negedge clk);
        cs_n = 1'b1;
        rd_n = 1'b1;
        @(negedge clk);
    endtask

    task automatic start_sector(input logic [ 7: 0] lba, input logic [ 7: 0] command);
        write_port(16'h01f2, 16'h0001);
        write_port(16'h01f3, {8'h00, lba});
        write_port(16'h01f4, 16'h0000);
        write_port(16'h01f5, 16'h0000);
        write_port(16'h01f6, 16'h00e0);
        write_port(16'h01f7, {8'h00, command});
    endtask

    task automatic wait_status(input logic [ 7: 0] mask, input logic [ 7: 0] expected);
        logic [15: 0] value;
        int count;
        count = 0;
        value = 16'hffff;
        while ((value[ 7: 0] & mask) != expected && count < 250000) begin
            read_port(16'h01f7, value);
            count = count + 1;
        end
        if ((value[ 7: 0] & mask) != expected)
            $fatal(1, "ATA status timeout: %02x expected mask %02x value %02x", value[ 7: 0], mask, expected);
    endtask

    task automatic read_sector(input logic [ 7: 0] lba, input logic [ 7: 0] pattern);
        logic [15: 0] value;
        logic [15: 0] expected;
        start_sector(lba, 8'h20);
        wait_status(8'h89, 8'h08);
        for (int i = 0; i < 256; i++) begin
            expected = {8'(2*i + 1) ^ pattern, 8'(2*i) ^ pattern};
            read_port(16'h01f0, value);
            if (value !== expected) $fatal(1, "ATA read word %0d mismatch: %04x", i, value);
        end
        wait_status(8'hc9, 8'h40);
    endtask

    initial begin
        logic [15: 0] value;
        clk         = 1'b0;
        rst_n       = 1'b0;
        cs_n        = 1'b1;
        rd_n        = 1'b1;
        wr_n        = 1'b1;
        addr        = 16'h0000;
        wdata       = 16'h0000;
        corrupt_crc = 1'b0;
        repeat (4) @(negedge clk);
        for (int i = 0; i < 1024; i++) card.image[i] = 8'(i) ^ 8'h5a;
        rst_n = 1'b1;
        read_sector(8'h01, 8'h5a);
        start_sector(8'h00, 8'h30);
        wait_status(8'h89, 8'h08);
        for (int i = 0; i < 256; i++) begin
            value = {8'(2*i + 1) ^ 8'ha5, 8'(2*i) ^ 8'ha5};
            write_port(16'h01f0, value);
        end
        wait_status(8'hc9, 8'h40);
        for (int i = 0; i < 512; i++) begin
            if (card.image[i] !== (8'(i) ^ 8'ha5))
                $fatal(1, "ATA write did not persist SD byte %0d", i);
        end
        rst_n = 1'b0;
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        read_sector(8'h00, 8'ha5);
        corrupt_crc = 1'b1;
        start_sector(8'h01, 8'h20);
        wait_status(8'hc9, 8'h41);
        read_port(16'h01f1, value);
        if (value[ 7: 0] !== 8'h04) $fatal(1, "ATA did not report an aborted SD transfer");
        $display("PASS sd_card_ide_tb");
        $finish;
    end

    initial begin
        #30000000;
        $fatal(1, "ATA/SD integration test timed out");
    end

endmodule
