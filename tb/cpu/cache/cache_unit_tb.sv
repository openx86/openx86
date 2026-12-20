// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : cache_unit_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Read operands spanning two cache lines
// ----------------------------------------------------------------------------
//  Module Overview:
//  Testbench: Read operands spanning two cache lines.
// ============================================================================

`timescale 1ns/1ns

module cache_unit_tb;

    logic         clk;
    logic         rst_n;
    logic         data_valid;
    logic         data_ready;
    logic         data_write;
    logic [31: 0] data_wdata;
    logic [ 1: 0] data_size;
    logic [31: 0] data_address;
    logic [31: 0] data_rdata;
    logic         mem_valid;
    logic         mem_ready;
    logic         mem_seen;
    logic         mem_write;
    logic [ 1: 0] mem_size;
    logic [31: 0] mem_address;
    logic [31: 0] mem_rdata;
    logic [31: 0] mem_wdata;
    logic [31: 0] backing [ 0: 15];
    int           requests;

    cache_unit dut (
        .i_code_valid        (1'b0),
        .o_code_ready        (),
        .i_code_address      (32'h0),
        .o_code_data         (),
        .i_data_valid        (data_valid),
        .o_data_ready        (data_ready),
        .i_data_write_enable (data_write),
        .i_data_io_access    (1'b0),
        .i_data_size         (data_size),
        .i_data_address      (data_address),
        .i_data_wdata        (data_wdata),
        .o_data_rdata        (data_rdata),
        .o_mem_valid         (mem_valid),
        .i_mem_ready         (mem_ready),
        .o_mem_write         (mem_write),
        .o_mem_io            (),
        .o_mem_code          (),
        .o_mem_size          (mem_size),
        .o_mem_address       (mem_address),
        .o_mem_wdata         (mem_wdata),
        .i_mem_rdata         (mem_rdata),
        .i_invalidate_all    (1'b0),
        .i_wbinvd            (1'b0),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    always #1 clk = ~clk;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_seen  <= 1'b0;
            mem_ready <= 1'b0;
            mem_rdata <= 32'h0;
            requests  <= 0;
        end else begin
            mem_seen  <= mem_valid;
            mem_ready <= mem_valid && !mem_seen;
            if (mem_valid && !mem_seen) begin
                if (mem_address < 32'h0100 || mem_address > 32'h013F)
                    $fatal(1, "FAIL unexpected backing-memory address %08h", mem_address);
                if (mem_write) begin
                    case (mem_size)
                        2'b00: backing[mem_address[ 5: 2]][mem_address[ 1: 0] * 8 +: 8] <= mem_wdata[ 7: 0];
                        2'b01: backing[mem_address[ 5: 2]][mem_address[ 1: 0] * 8 +: 16] <= mem_wdata[15: 0];
                        default: backing[mem_address[ 5: 2]] <= mem_wdata;
                    endcase
                end else begin
                    if (mem_size != 2'b10 || mem_address[ 1: 0] != 2'b00)
                        $fatal(1, "FAIL expected an aligned backing-memory read");
                    mem_rdata <= backing[mem_address[ 5: 2]];
                end
                requests <= requests + 1;
            end
        end
    end

    task automatic check_access(input logic write, input logic [31: 0] addr,
                                input logic [ 1: 0] size, input logic [31: 0] value,
                                input int expected_requests);
        int initial_requests;
        initial_requests = requests;
        data_address     = addr;
        data_size        = size;
        data_write       = write;
        data_wdata       = value;
        data_valid       = 1'b1;
        repeat (128) begin
            @(negedge clk);
            if (data_ready) begin
                if ((!write && data_rdata !== value) ||
                    requests != initial_requests + expected_requests)
                    $fatal(1, "FAIL access %08h returned %08h using %0d beats, expected %08h in %0d beats",
                           addr, data_rdata, requests - initial_requests, value, expected_requests);
                data_valid = 1'b0;
                @(negedge clk);
                return;
            end
        end
        $fatal(1, "FAIL access %08h timed out", addr);
    endtask

    initial begin
        clk          = 1'b0;
        rst_n        = 1'b0;
        data_valid   = 1'b0;
        data_write   = 1'b0;
        data_wdata   = 32'h0;
        data_size    = 2'b00;
        data_address = 32'h0;
        for (int word_index = 0; word_index < 16; word_index++)
            backing[word_index] = 32'h0;
        backing[7] = 32'h6433_2211;
        backing[8] = 32'hBBAA_0049;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        check_access(1'b0, 32'h011F, 2'b01, 32'h0000_4964, 2);
        check_access(1'b0, 32'h011D, 2'b10, 32'h4964_3322, 2);
        check_access(1'b0, 32'h011F, 2'b10, 32'hAA00_4964, 2);
        check_access(1'b1, 32'h011F, 2'b01, 32'h0000_5678, 2);
        if (backing[7] !== 32'h7833_2211 || backing[8] !== 32'hBBAA_0056)
            $fatal(1, "FAIL cross-line word store did not update backing memory");
        check_access(1'b0, 32'h011C, 2'b10, 32'h7833_2211, 8);
        check_access(1'b0, 32'h0120, 2'b10, 32'hBBAA_0056, 8);
        check_access(1'b1, 32'h011D, 2'b10, 32'hABCD_EF12, 4);
        check_access(1'b0, 32'h011C, 2'b10, 32'hCDEF_1211, 0);
        check_access(1'b0, 32'h0120, 2'b10, 32'hBBAA_00AB, 0);
        check_access(1'b1, 32'h011E, 2'b10, 32'h1234_5678, 2);
        check_access(1'b0, 32'h011C, 2'b10, 32'h5678_1211, 0);
        check_access(1'b0, 32'h0120, 2'b10, 32'hBBAA_1234, 0);
        check_access(1'b1, 32'h0123, 2'b01, 32'h0000_027F, 2);
        check_access(1'b0, 32'h0123, 2'b01, 32'h0000_027F, 0);
        if (backing[7] !== 32'h5678_1211 || backing[8] !== 32'h7FAA_1234 ||
            backing[9] !== 32'h0000_0002)
            $fatal(1, "FAIL stores left stale or incorrect backing memory");
        $display("PASS cache_unit_tb");
        $finish;
    end

endmodule
