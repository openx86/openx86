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
//  File       : floppy_flash_media_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:49 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for floppy_flash_media verifying sector journal
//  persistence and recovery after interrupted writes.
// ----------------------------------------------------------------------------
//  Description:
//  Sector journal persistence and interrupted-write recovery
// ============================================================================

`include "devices_model/flash/parallel_nor_flash_model.svh"
module floppy_flash_media_tb;

    logic clk, rst_n, req, we, ready, present, writable, done, error, byte_we;
    logic [12: 0] lba;
    logic [ 8: 0] byte_addr;
    logic [ 7: 0] wdata, rdata;
    logic nor_req, nor_ready, nor_writable, nor_done, nor_error;
    logic [ 1: 0] nor_op;
    logic [22: 0] nor_addr, phy_addr;
    logic [ 7: 0] nor_d, nor_q, phy_d, phy_q;
    logic phy_drive, phy_ready, ce_n, oe_n, we_n, reset_n;

    floppy_flash_media dut (
        .i_req          (req),
        .i_we           (we),
        .i_lba          (lba),
        .o_ready        (ready),
        .o_present      (present),
        .o_writable     (writable),
        .o_done         (done),
        .o_error        (error),
        .i_byte_addr    (byte_addr),
        .i_byte_we      (byte_we),
        .i_wdata        (wdata),
        .o_rdata        (rdata),
        .o_nor_req      (nor_req),
        .o_nor_op       (nor_op),
        .o_nor_addr     (nor_addr),
        .o_nor_wdata    (nor_d),
        .i_nor_ready    (nor_ready),
        .i_nor_writable (nor_writable),
        .i_nor_done     (nor_done),
        .i_nor_error    (nor_error),
        .i_nor_rdata    (nor_q),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    parallel_nor_flash #(
        .P_ACCESS_CYCLES  (4),
        .P_RESET_CYCLES   (4),
        .P_TIMEOUT_CYCLES (48)
    ) controller (
        .i_req                          (nor_req),
        .i_op                           (nor_op),
        .i_addr                         (nor_addr),
        .i_wdata                        (nor_d),
        .o_ready                        (nor_ready),
        .o_writable                     (nor_writable),
        .o_done                         (nor_done),
        .o_error                        (nor_error),
        .o_rdata                        (nor_q),
        .o_parallel_nor_flash_phy_addr  (phy_addr),
        .o_parallel_nor_flash_phy_d     (phy_d),
        .o_parallel_nor_flash_phy_d_oe  (phy_drive),
        .i_parallel_nor_flash_phy_d     (phy_q),
        .i_parallel_nor_flash_phy_ready (phy_ready),
        .o_parallel_nor_flash_phy_ce_n  (ce_n),
        .o_parallel_nor_flash_phy_oe_n  (oe_n),
        .o_parallel_nor_flash_phy_we_n  (we_n),
        .o_parallel_nor_flash_phy_rst_n (reset_n),
        .o_parallel_nor_flash_phy_wp_n  (),
        .clk                            (clk),
        .rst_n                          (rst_n)
    );

    parallel_nor_flash_model flash (
        .i_addr       (phy_addr),
        .i_data       (phy_d),
        .i_drive      (phy_drive),
        .i_ce_n       (ce_n),
        .i_oe_n       (oe_n),
        .i_we_n       (we_n),
        .i_rst_n      (reset_n),
        .i_wp_n       (1'b1),
        .i_force_busy (1'b0),
        .o_data       (phy_q),
        .o_ready      (phy_ready)
    );

    always #5 clk = !clk;

    task automatic start_request(input bit write_sector, input logic [12: 0] sector);
        while (!ready)
            @(negedge clk);
        req = 1'b1;
        we  = write_sector;
        lba = sector;
        @(negedge clk);
        req = 1'b0;
    endtask

    task automatic wait_success();
        while (!done)
            @(negedge clk);
        if (error)
            $fatal(1, "Media request failed for sector %0d", lba);
        @(negedge clk);
    endtask

    task automatic fill_buffer(input logic [ 7: 0] first, input logic [ 7: 0] last);
        while (!ready)
            @(negedge clk);
        for (int i = 0; i < 512; i++) begin
            byte_addr = 9'(i);
            wdata     = i == 0 ? first : i == 511 ? last : 8'hFF;
            byte_we   = 1'b1;
            @(negedge clk);
        end
        byte_we = 1'b0;
    endtask

    task automatic check_sector(input logic [12: 0] sector, input logic [ 7: 0] first,
                                input logic [ 7: 0] last);
        start_request(1'b0, sector);
        wait_success();
        byte_addr = 9'd0;
        @(negedge clk);
        if (rdata != first)
            $fatal(1, "Sector %0d start=%h, expected %h", sector, rdata, first);
        byte_addr = 9'd511;
        @(negedge clk);
        if (rdata != last)
            $fatal(1, "Sector %0d end=%h, expected %h", sector, rdata, last);
    endtask

    task automatic reboot();
        rst_n = 1'b0;
        repeat (8) @(negedge clk);
        rst_n = 1'b1;
        while (!ready)
            @(negedge clk);
        if (!present || !writable)
            $fatal(1, "NOR floppy failed to mount");
    endtask

    initial begin : main_test
        logic [63: 0] magic;
        logic [ 7: 0] last_saved;
        int erase_before;
        bit interrupted;
        clk = 1'b0;
        rst_n = 1'b0;
        req = 1'b0;
        we = 1'b0;
        lba = 13'd0;
        byte_we = 1'b0;
        byte_addr = 9'd0;
        wdata = 8'hFF;
        @(negedge clk);
        magic = 64'h3143_4446_3638_584F;
        for (int i = 0; i < 8; i++)
            flash.mem[23'h01_0000 + 23'(i)] = magic[8*i +: 8];
        flash.mem[23'h01_0200] = 8'h71;
        flash.mem[23'h01_03FF] = 8'h72;
        flash.mem[23'h01_0400] = 8'h73;
        flash.mem[23'h01_05FF] = 8'h74;
        flash.mem[23'h17_8000] = 8'h75;
        flash.mem[23'h17_81FF] = 8'h76;
        reboot();
        check_sector(13'd0, 8'h71, 8'h72);
        check_sector(13'd2879, 8'h75, 8'h76);
        start_request(1'b0, 13'd2880);
        while (!done)
            @(negedge clk);
        if (!error)
            $fatal(1, "Out-of-range 13-bit sector was accepted");
        @(negedge clk);
        fill_buffer(8'h22, 8'h44);
        start_request(1'b1, 13'd0);
        wait_success();
        fill_buffer(8'h55, 8'h66);
        start_request(1'b1, 13'd2879);
        wait_success();
        reboot();
        check_sector(13'd0, 8'h22, 8'h44);
        check_sector(13'd1, 8'h73, 8'h74);
        check_sector(13'd2879, 8'h55, 8'h66);
        fill_buffer(8'h99, 8'h88);
        start_request(1'b1, 13'd0);
        // Remove power before the new record's commit byte is programmed.
        wait (nor_req && nor_op == 2'd1 && nor_d == 8'h69 && nor_addr[4:0] == 5'd31);
        @(negedge clk);
        reboot();
        check_sector(13'd0, 8'h22, 8'h44);
        for (int i = 0; i < 120; i++) begin
            fill_buffer(8'(i), 8'h61);
            start_request(1'b1, 13'd0);
            wait_success();
        end
        if (flash.erase_count < 2)
            $fatal(1, "Did not exercise journal rotation");
        reboot();
        check_sector(13'd0, 8'd119, 8'h61);
        check_sector(13'd1, 8'h73, 8'h74);

        erase_before = flash.erase_count;
        last_saved   = 8'd119;
        interrupted  = 1'b0;
        for (int i = 0; i < 121; i++) begin
            fill_buffer(8'(i), 8'h61);
            start_request(1'b1, 13'd0);
            wait (done || (nor_req && nor_op == 2'd1 && nor_d == 8'hA5 && nor_addr[15:0] == 16'd0));
            if (!done) begin
                // The new generation has been copied but its commit is still pending.
                @(negedge clk);
                reboot();
                if (flash.erase_count == erase_before)
                    $fatal(1, "Did not reach erase and copy for journal rotation");
                check_sector(13'd0, last_saved, 8'h61);
                check_sector(13'd1, 8'h73, 8'h74);
                interrupted = 1'b1;
                break;
            end
            if (error)
                $fatal(1, "Journal write failed before interruption");
            last_saved = 8'(i);
            @(negedge clk);
        end
        if (!interrupted)
            $fatal(1, "Did not interrupt the new generation commit");
        $display("PASS floppy_flash_media_tb");
        $finish;
    end

    initial begin
        #75000000;
        $fatal(1, "Floppy media test timed out");
    end

endmodule
