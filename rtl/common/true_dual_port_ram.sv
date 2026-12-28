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
//  File   : true_dual_port_ram.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  True dual-port synchronous RAM supporting independent read/write access on
//  both ports.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_wea, i_addra, i_wdataa, i_web, i_addrb and
//  i_wdatab.
//
//  The output interface includes o_rdataa and o_rdatab.
//
//  On the rising edge of clk, the sequential logic updates mem.
//
//  On the rising edge of clk, the sequential logic updates o_rdataa.
//
//  On the rising edge of clk, the sequential logic updates mem.
//
//  On the rising edge of clk, the sequential logic updates o_rdatab.
//
//  Clocked updates include mem[i_addra] <= i_wdataa; o_rdataa <= mem[i_addra];
//  mem[i_addrb] <= i_wdatab; o_rdatab <= mem[i_addrb].
// ============================================================================

module true_dual_port_ram #(
    parameter int P_DATA_WIDTH = 8,    // Data width in bits
    parameter int P_ADDR_WIDTH = 10,   // Address width; default depth is 2^P_ADDR_WIDTH
    parameter int P_DEPTH      = 1 << P_ADDR_WIDTH  // Override the default depth when needed
) (
    // =========================
    // port A (typically for CPU access)
    // =========================
    input  logic                       i_wea,
    input  logic [P_ADDR_WIDTH - 1: 0] i_addra,
    input  logic [P_DATA_WIDTH - 1: 0] i_wdataa,
    output logic [P_DATA_WIDTH - 1: 0] o_rdataa,

    // =========================
    // port B (typically for VGA access)
    // =========================
    input  logic                       i_web,
    input  logic [P_ADDR_WIDTH - 1: 0] i_addrb,
    input  logic [P_DATA_WIDTH - 1: 0] i_wdatab,
    output logic [P_DATA_WIDTH - 1: 0] o_rdatab,

    // =========================
    // clock and reset
    // =========================
    input  logic                       clk,
    input  logic                       rst_n
);

    // ============================================================
    // shared memory bank (dual-port conflict behavior depends on device)
    // ============================================================
    logic [P_DATA_WIDTH-1: 0] mem [0:P_DEPTH-1];

    // ============================================================
    // port A write: synchronous write to addra
    // ============================================================
    always_ff @(posedge clk) begin : ff_port_a_write
        if (~rst_n) begin
            // Preserve memory contents and suppress writes while reset is asserted.
        end else begin
            if (i_wea) begin
                mem[i_addra] <= i_wdataa;
            end
        end
    end

    // ============================================================
    // port A read: one-cycle synchronous read from addra
    // ============================================================
    always_ff @(posedge clk) begin : ff_port_a_read
        if (~rst_n) begin
            o_rdataa <= '0;
        end else begin
            o_rdataa <= mem[i_addra];
        end
    end

    // ============================================================
    // port B write: synchronous write to addrb
    // ============================================================
    always_ff @(posedge clk) begin : ff_port_b_write
        if (~rst_n) begin
            // Preserve memory contents and suppress writes while reset is asserted.
        end else begin
            if (i_web) begin
                mem[i_addrb] <= i_wdatab;
            end
        end
    end

    // ============================================================
    // port B read: one-cycle synchronous read from addrb
    // ============================================================
    always_ff @(posedge clk) begin : ff_port_b_read
        if (~rst_n) begin
            o_rdatab <= '0;
        end else begin
            o_rdatab <= mem[i_addrb];
        end
    end

endmodule
