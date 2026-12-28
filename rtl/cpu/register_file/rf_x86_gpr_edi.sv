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
//  File   : rf_x86_gpr_edi.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  General-purpose register EDI (32-bit EDI with 16-bit DI view) with
//  independent write enables for each view.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable_EDI, i_write_enable_DI,
//  i_write_data_EDI and i_write_data_DI.
//
//  The output interface includes o_EDI.
//
//  Continuous assignments include o_EDI = register_data; write_enable =
//  i_write_enable_EDI | i_write_enable_DI.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_gpr_edi (
    // Write ports
    input  logic         i_write_enable_EDI,
    input  logic         i_write_enable_DI,
    input  logic [31: 0] i_write_data_EDI,
    input  logic [15: 0] i_write_data_DI,
    // Read port (natural width)
    output logic [31: 0] o_EDI,
    input  logic         clk,
    input  logic         rst_n
);

logic [31: 0] register_data;
logic [31: 0] write_data;
logic         write_enable;

register #(
    .P_WIDTH       (32),
    .P_RESET_VALUE (32'h0)
) u_register (
    .i_write_enable (write_enable),
    .i_write_data   (write_data),
    .o_data         (register_data),
    .clk            (clk),
    .rst_n          (rst_n)
);

assign write_enable = i_write_enable_EDI | i_write_enable_DI;

// 按全宽/16 位/8 位写使能优先级合成下一拍写入数据
always_comb begin : comb_write_data
    write_data = register_data;
    if (i_write_enable_EDI) begin
        write_data = i_write_data_EDI;
    end else if (i_write_enable_DI) begin
        write_data[15: 0] = i_write_data_DI;
    end
end

assign o_EDI = register_data;

endmodule
