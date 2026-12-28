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
//  File   : rf_x86_gdtr.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Global descriptor table register (GDTR) storing the table limit and linear
//  base address.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes gdtr_write_enable, gdtr_write_data_limit and
//  gdtr_write_data_base.
//
//  The output interface includes gdtr_limit and gdtr_base.
//
//  Continuous assignments include write_data = {gdtr_write_data_base,
//  gdtr_write_data_limit}; gdtr_limit = register_data[15: 0]; gdtr_base =
//  register_data[47: 16].
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_gdtr (
    input  logic         gdtr_write_enable,      // GDTR write enable
    input  logic [15: 0] gdtr_write_data_limit,  // Write: GDT limit
    input  logic [31: 0] gdtr_write_data_base,   // Write: GDT linear base address
    output logic [15: 0] gdtr_limit,             // Current GDT limit
    output logic [31: 0] gdtr_base,              // Current GDT base address
    input  logic         clk,                    // clock signal
    input  logic         rst_n                   // reset signal
);

// Architectural register snapshot for SGDT read / LGDT write
logic [47: 0] register_data;
logic [47: 0] write_data;

register #(
    .P_WIDTH       (48),
    .P_RESET_VALUE ('0)
) u_register (
    .i_write_enable (gdtr_write_enable),
    .i_write_data   (write_data),
    .o_data         (register_data),
    .clk            (clk),
    .rst_n          (rst_n)
);

assign write_data = {gdtr_write_data_base, gdtr_write_data_limit};
assign gdtr_limit = register_data[15: 0];
assign gdtr_base  = register_data[47: 16];

endmodule
