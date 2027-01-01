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
//  File       : rf_x86_gpr_ecx.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  General-purpose register ECX (32-bit ECX with 16-bit CX and 8-bit CH/CL
//  views) with independent write enables for each view.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable_ECX, i_write_enable_CX,
//  i_write_enable_CL, i_write_enable_CH, i_write_data_ECX, i_write_data_CX,
//  i_write_data_CL, among others.
//
//  The output interface includes o_ECX, o_CX, o_CH and o_CL.
//
//  Continuous assignments include o_ECX = register_data; o_CX =
//  register_data[15: 0]; o_CH = register_data[15: 8]; o_CL = register_data[ 7:
//  0]; write_enable = i_write_enable_ECX | i_write_enable_CX |
//  i_write_enable_CL | i_write_enable_CH.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_gpr_ecx (
    // Write ports
    input  logic         i_write_enable_ECX, // Write enable ecx
    input  logic         i_write_enable_CX, // Write enable cx
    input  logic         i_write_enable_CL, // Write enable count low
    input  logic         i_write_enable_CH, // Write enable ch
    input  logic [31: 0] i_write_data_ECX, // Write data ecx
    input  logic [15: 0] i_write_data_CX, // Write data cx
    input  logic [7: 0]  i_write_data_CL, // Write data count low
    input  logic [7: 0]  i_write_data_CH, // Write data ch
    // Read ports (natural widths)
    output logic [31: 0] o_ECX, // Ecx
    output logic [15: 0] o_CX, // Cx
    output logic [7: 0]  o_CH, // Ch
    output logic [7: 0]  o_CL, // Count low
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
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

assign write_enable = i_write_enable_ECX | i_write_enable_CX | i_write_enable_CL | i_write_enable_CH;

// 按全宽/16 位/8 位写使能优先级合成下一拍写入数据
always_comb begin : comb_write_data
    write_data = register_data;
    if (i_write_enable_ECX) begin
        write_data = i_write_data_ECX;
    end else if (i_write_enable_CX) begin
        write_data[15: 0] = i_write_data_CX;
    end else if (i_write_enable_CL) begin
        write_data[ 7: 0] = i_write_data_CL;
    end else if (i_write_enable_CH) begin
        write_data[15: 8] = i_write_data_CH;
    end
end

assign o_ECX = register_data;
assign o_CX  = register_data[15: 0];
assign o_CH  = register_data[15: 8];
assign o_CL  = register_data[ 7: 0];

endmodule
