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
//  File        : parallel_nor_flash_model.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : DE2-115 parallel NOR pin model for floppy tests
// ============================================================================

`ifndef OPENX86_PARALLEL_NOR_FLASH_MODEL
`define OPENX86_PARALLEL_NOR_FLASH_MODEL
module parallel_nor_flash_model #(
    parameter int P_BOOT_LAYOUT = 0,
    parameter bit P_PROTECT_TOP = 1'b1,
    parameter bit P_CHECK_WRITE_TIMING = 1'b1
) (
    input  logic [22: 0] i_addr,
    input  logic [ 7: 0] i_data,
    input  logic         i_drive,
    input  logic         i_ce_n,
    input  logic         i_oe_n,
    input  logic         i_we_n,
    input  logic         i_rst_n,
    input  logic         i_wp_n,
    input  logic         i_force_busy,
    output logic [ 7: 0] o_data,
    output logic         o_ready
);

    timeunit 1ns;
    timeprecision 1ps;
    logic [7:0] mem [0:8388607];
    logic       query;
    logic       write_cycle;
    int         sequence_step;
    int         program_count;
    int         erase_count;
    int         erase_size;
    logic [22:0] erase_base;
    realtime write_start, data_change;

    initial begin
        for (int i = 0; i < 8388608; i++)
            mem[i] = 8'hFF;
        program_count = 0;
        erase_count = 0;
        write_cycle = 1'b0;
        write_start = 0.0;
        data_change = 0.0;
    end

    always @(i_data) data_change = $realtime;

    function automatic logic protected_address(input logic [22: 0] address);
        if (P_BOOT_LAYOUT == 1)
            protected_address = address < 23'h004000;
        else if (P_BOOT_LAYOUT == 2)
            protected_address = address >= 23'h7fc000;
        else if (P_PROTECT_TOP)
            protected_address = address >= 23'h7f0000;
        else
            protected_address = address < 23'h010000;
    endfunction

    assign o_ready = !i_force_busy;
    always_comb begin
        o_data = 8'hFF;
        if (i_rst_n && !i_ce_n && !i_oe_n && i_we_n) begin
            if (query) begin
                case (i_addr)
                    23'h20: o_data = 8'h51;
                    23'h22: o_data = 8'h52;
                    23'h24: o_data = 8'h59;
                    23'h26: o_data = 8'h02;
                    23'h28: o_data = 8'h00;
                    23'h4E: o_data = 8'h17;
                    23'h58: o_data = P_BOOT_LAYOUT == 0 ? 8'h01 : 8'h02;
                    23'h5A: o_data = P_BOOT_LAYOUT == 1 ? 8'h07 :
                                             P_BOOT_LAYOUT == 2 ? 8'h7E : 8'h7F;
                    23'h5C: o_data = 8'h00;
                    23'h5E: o_data = P_BOOT_LAYOUT == 1 ? 8'h20 : 8'h00;
                    23'h60: o_data = P_BOOT_LAYOUT == 1 ? 8'h00 : 8'h01;
                    23'h62: o_data = P_BOOT_LAYOUT == 1 ? 8'h7E : 8'h07;
                    23'h64: o_data = 8'h00;
                    23'h66: o_data = P_BOOT_LAYOUT == 2 ? 8'h20 : 8'h00;
                    23'h68: o_data = P_BOOT_LAYOUT == 1 ? 8'h01 : 8'h00;
                    default: o_data = 8'h00;
                endcase
            end else begin
                o_data = mem[i_addr];
            end
        end
    end

    always @(negedge i_rst_n or negedge i_we_n or negedge i_ce_n or posedge i_we_n or posedge i_ce_n) begin
        if (!i_rst_n) begin
            query = 1'b0;
            sequence_step = 0;
            write_cycle = 1'b0;
        end else if (!i_ce_n && !i_we_n && i_oe_n && i_drive) begin
            if (!write_cycle) write_start = $realtime;
            write_cycle = 1'b1;
        end else if (write_cycle && (i_ce_n || i_we_n)) begin
            if (P_CHECK_WRITE_TIMING && $realtime - write_start < 35.0)
                $fatal(1, "NOR write pulse is shorter than 35 ns");
            if (P_CHECK_WRITE_TIMING &&
                $realtime - data_change < ((i_ce_n && !i_we_n) ? 45.0 : 35.0))
                $fatal(1, "NOR data setup to write end is too short");
            write_cycle = 1'b0;
            if (sequence_step == 3) begin
                if (!i_force_busy && (i_wp_n || !protected_address(i_addr))) begin
                    mem[i_addr] = mem[i_addr] & i_data;
                    program_count = program_count + 1;
                end
                sequence_step = 0;
            end else if (sequence_step == 6 && i_data == 8'h30) begin
                if (!i_force_busy && (i_wp_n || !protected_address(i_addr))) begin
                    if ((P_BOOT_LAYOUT == 1 && i_addr < 23'h010000) ||
                        (P_BOOT_LAYOUT == 2 && i_addr >= 23'h7f0000)) begin
                        erase_base = {i_addr[22:13], 13'h0000};
                        erase_size = 8192;
                    end else begin
                        erase_base = {i_addr[22:16], 16'h0000};
                        erase_size = 65536;
                    end
                    for (int i = 0; i < erase_size; i++)
                        mem[erase_base + 23'(i)] = 8'hFF;
                    erase_count = erase_count + 1;
                end
                sequence_step = 0;
            end else if (i_data == 8'hF0) begin
                query = 1'b0;
                sequence_step = 0;
            end else if (i_addr == 23'hAA && i_data == 8'h98) begin
                query = 1'b1;
            end else begin
                case (sequence_step)
                    0: if (i_addr == 23'hAAA && i_data == 8'hAA) sequence_step = 1;
                    1: sequence_step = i_addr == 23'h555 && i_data == 8'h55 ? 2 : 0;
                    2: begin
                        if (i_addr == 23'hAAA && i_data == 8'hA0)
                            sequence_step = 3;
                        else
                            sequence_step = i_addr == 23'hAAA && i_data == 8'h80 ? 4 : 0;
                    end
                    4: sequence_step = i_addr == 23'hAAA && i_data == 8'hAA ? 5 : 0;
                    5: sequence_step = i_addr == 23'h555 && i_data == 8'h55 ? 6 : 0;
                    default: sequence_step = 0;
                endcase
            end
        end
    end

endmodule
`endif
