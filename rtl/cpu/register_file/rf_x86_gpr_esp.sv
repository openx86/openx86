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
//  File   : rf_x86_gpr_esp.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  General-purpose register ESP (32-bit ESP with 16-bit SP view) with
//  independent write enables for each view.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable_ESP, i_write_enable_SP,
//  i_write_data_ESP and i_write_data_SP.
//
//  The output interface includes o_ESP.
//
//  Continuous assignments include o_ESP = register_data; write_enable =
//  i_write_enable_ESP | i_write_enable_SP.
//
//  The module instantiates register (u_register).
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

assign write_enable = i_write_enable_ESP | i_write_enable_SP;

// 按全宽/16 位/8 位写使能优先级合成下一拍写入数据
always_comb begin : comb_write_data
    write_data = register_data;
    if (i_write_enable_ESP) begin
        write_data = i_write_data_ESP;
    end else if (i_write_enable_SP) begin
        write_data[15: 0] = i_write_data_SP;
    end
end

assign o_ESP = register_data;

endmodule
