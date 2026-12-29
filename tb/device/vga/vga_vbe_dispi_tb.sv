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
//  File       : vga_vbe_dispi_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  VBE DISPI register interface test.
// ----------------------------------------------------------------------------
//  Description:
//  Checks mode programming, virtual height, bank selection, offsets and
//  framebuffer clear backpressure.
// ============================================================================
`timescale 1ns/1ps
module vga_vbe_dispi_tb;

    logic clk;
    logic rst_n;
    logic valid;
    logic wr;
    logic [15: 0] addr;
    logic [1: 0] be;
    logic [15: 0] wdata;
    logic clear_done;
    logic ready;
    logic [15: 0] rdata;
    logic clear_req;
    logic enabled;
    logic lfb;
    logic [15: 0] xres;
    logic [15: 0] yres;
    logic [15: 0] bpp;
    logic [15: 0] bank;
    logic [15: 0] xoff;
    logic [15: 0] yoff;
    logic [17: 0] pitch;
    logic [15: 0] result;

    always #5 clk = ~clk;

    vga_vbe_dispi dut (
        .i_valid         (valid),
        .i_write         (wr),
        .i_addr          (addr),
        .i_be            (be),
        .i_wdata         (wdata),
        .i_clear_done    (clear_done),
        .o_ready         (ready),
        .o_rdata         (rdata),
        .o_clear_request (clear_req),
        .o_enabled       (enabled),
        .o_lfb_enable    (lfb),
        .o_xres          (xres),
        .o_yres          (yres),
        .o_bpp           (bpp),
        .o_bank          (bank),
        .o_x_offset      (xoff),
        .o_y_offset      (yoff),
        .o_pitch         (pitch),
        .clk             (clk),
        .rst_n           (rst_n)
    );

    task automatic write_port(input logic [15: 0] port_num, input logic [15: 0] data);
        @(negedge clk);
        valid = 1'b1;
        wr = 1'b1;
        addr = port_num;
        wdata = data;
        #1;
        while (!ready) begin
            @(negedge clk);
            #1;
        end
        @(negedge clk);
        valid = 1'b0;
    endtask

    task automatic read_port(input logic [15: 0] port_num, output logic [15: 0] data);
        @(negedge clk);
        valid = 1'b1;
        wr = 1'b0;
        addr = port_num;
        #1;
        while (!ready) begin
            @(negedge clk);
            #1;
        end
        data = rdata;
        @(negedge clk);
        valid = 1'b0;
    endtask

    task automatic write_reg(input logic [15: 0] index, input logic [15: 0] data);
        write_port(16'h01CE, index);
        write_port(16'h01CF, data);
    endtask

    task automatic check_reg(input logic [15: 0] index, input logic [15: 0] expected);
        write_port(16'h01CE, index);
        read_port(16'h01CF, result);
        if (result !== expected)
            $fatal(1, "FAIL index %h expected %h got %h", index, expected, result);
    endtask

    initial begin
        #1000000;
        $fatal(1, "FAIL timeout");
    end

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        valid = 1'b0;
        wr = 1'b0;
        addr = 16'h0;
        be = 2'b11;
        wdata = 16'h0;
        clear_done = 1'b0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        check_reg(16'd0, 16'hB0C5);
        write_reg(16'd1, 16'd1024);
        write_reg(16'd2, 16'd768);
        write_reg(16'd3, 16'd8);
        check_reg(16'd7, 16'd4096);
        write_reg(16'd3, 16'd16);
        write_reg(16'd6, 16'd1280);
        check_reg(16'd7, 16'd1638);
        if (pitch !== 18'd2560 || xres !== 16'd1024 || yres !== 16'd768 || bpp !== 16'd16)
            $fatal(1, "FAIL mode outputs");
        write_reg(16'd5, 16'd63);
        write_reg(16'd8, 16'd32);
        write_reg(16'd9, 16'd10);
        write_reg(16'd4, 16'h00C1);
        if (!enabled || !lfb || bank !== 16'd63 || xoff !== 16'd32 || yoff !== 16'd10)
            $fatal(1, "FAIL enable and offsets");
        write_reg(16'd4, 16'h0000);
        write_reg(16'd4, 16'h0041);
        #1;
        if (!clear_req || enabled)
            $fatal(1, "FAIL clear request");
        @(negedge clk);
        clear_done = 1'b1;
        @(negedge clk);
        clear_done = 1'b0;
        #1;
        if (!enabled || !lfb || clear_req)
            $fatal(1, "FAIL clear completion");
        $display("vga_vbe_dispi_tb PASS");
        $finish;
    end
endmodule
