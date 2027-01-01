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
//  File       : rf_x86_gpr_edx.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  General-purpose register EDX (32-bit EDX with 16-bit DX and 8-bit DH/DL
//  views) with independent write enables for each view.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable_EDX, i_write_enable_DX,
//  i_write_enable_DL, i_write_enable_DH, i_write_data_EDX, i_write_data_DX,
//  i_write_data_DL, among others.
//
//  The output interface includes o_EDX, o_DX, o_DH and o_DL.
//
//  Continuous assignments include o_EDX = register_data; o_DX =
//  register_data[15: 0]; o_DH = register_data[15: 8]; o_DL = register_data[ 7:
//  0]; write_enable = i_write_enable_EDX | i_write_enable_DX |
//  i_write_enable_DL | i_write_enable_DH.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_gpr_edx (
    // Write ports
    input  logic         i_write_enable_EDX, // Write enable edx
    input  logic         i_write_enable_DX, // Write enable dx
    input  logic         i_write_enable_DL, // Write enable dl
    input  logic         i_write_enable_DH, // Write enable dh
    input  logic [31: 0] i_write_data_EDX, // Write data edx
    input  logic [15: 0] i_write_data_DX, // Write data dx
    input  logic [7: 0]  i_write_data_DL, // Write data dl
    input  logic [7: 0]  i_write_data_DH, // Write data dh
    // Read ports (natural widths)
    output logic [31: 0] o_EDX, // Edx
    output logic [15: 0] o_DX, // Dx
    output logic [7: 0]  o_DH, // Dh
    output logic [7: 0]  o_DL, // Dl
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

assign write_enable = i_write_enable_EDX | i_write_enable_DX | i_write_enable_DL | i_write_enable_DH;

// 按全宽/16 位/8 位写使能优先级合成下一拍写入数据
always_comb begin : comb_write_data
    write_data = register_data;
    if (i_write_enable_EDX) begin
        write_data = i_write_data_EDX;
    end else if (i_write_enable_DX) begin
        write_data[15: 0] = i_write_data_DX;
    end else if (i_write_enable_DL) begin
        write_data[ 7: 0] = i_write_data_DL;
    end else if (i_write_enable_DH) begin
        write_data[15: 8] = i_write_data_DH;
    end
end

assign o_EDX = register_data;
assign o_DX  = register_data[15: 0];
assign o_DH  = register_data[15: 8];
assign o_DL  = register_data[ 7: 0];

endmodule
