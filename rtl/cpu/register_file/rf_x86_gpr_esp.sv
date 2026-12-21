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
//  File        : rf_x86_gpr_esp.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : ESP register module with named read port (esp) and separate write enables for 32/16-bit writes
// ----------------------------------------------------------------------------
//  Module Overview:
//  General-purpose register ESP (32-bit ESP with 16-bit SP view) with
//  independent write enables for each view.
// ============================================================================

module rf_x86_gpr_esp (
    // Write ports
    input  logic         i_write_enable_ESP,
    input  logic         i_write_enable_SP,
    input  logic [31: 0] i_write_data_ESP,
    input  logic [15: 0] i_write_data_SP,
    // Read port (natural width)
    output logic [31: 0] o_ESP,
    input  logic         clk,
    input  logic         rst_n
);

logic [31: 0] register;

// Functional block: Update ESP from the 32-bit or 16-bit write enable; reset clears the register to zero.
always_ff @(posedge clk or negedge rst_n) begin : ff_register
    if (~rst_n) begin
        register <= 32'h0;
    end else begin
        if (i_write_enable_ESP) begin
            register <= i_write_data_ESP;
        end else if (i_write_enable_SP) begin
            register[15: 0] <= i_write_data_SP;
        end
    end
end

assign o_ESP = register;

endmodule
