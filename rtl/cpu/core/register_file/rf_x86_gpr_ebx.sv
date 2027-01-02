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
//  File       : rf_x86_gpr_ebx.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  General-purpose register EBX (32-bit EBX with 16-bit BX and 8-bit BH/BL
//  views) with independent write enables for each view.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable_EBX, i_write_enable_BX,
//  i_write_enable_BL, i_write_enable_BH, i_write_data_EBX, i_write_data_BX,
//  i_write_data_BL, among others.
//
//  The output interface includes o_EBX, o_BX, o_BH and o_BL.
//
//  Continuous assignments include o_EBX = register_data; o_BX =
//  register_data[15: 0]; o_BH = register_data[15: 8]; o_BL = register_data[ 7:
//  0]; write_enable = i_write_enable_EBX | i_write_enable_BX |
//  i_write_enable_BL | i_write_enable_BH.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_gpr_ebx (
    // Write ports
    input  logic         i_write_enable_EBX, // Write enable ebx
    input  logic         i_write_enable_BX, // Write enable bx
    input  logic         i_write_enable_BL, // Write enable bl
    input  logic         i_write_enable_BH, // Write enable bh
    input  logic [31: 0] i_write_data_EBX, // Write data ebx
    input  logic [15: 0] i_write_data_BX, // Write data bx
    input  logic [7: 0]  i_write_data_BL, // Write data bl
    input  logic [7: 0]  i_write_data_BH, // Write data bh
    // Read ports (natural widths)
    output logic [31: 0] o_EBX, // Ebx
    output logic [15: 0] o_BX, // Bx
    output logic [7: 0]  o_BH, // Bh
    output logic [7: 0]  o_BL, // Bl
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

assign write_enable = i_write_enable_EBX | i_write_enable_BX | i_write_enable_BL | i_write_enable_BH;

// 按全宽/16 位/8 位写使能优先级合成下一拍写入数据
always_comb begin : comb_write_data
    write_data = register_data;
    if (i_write_enable_EBX) begin
        write_data = i_write_data_EBX;
    end else if (i_write_enable_BX) begin
        write_data[15: 0] = i_write_data_BX;
    end else if (i_write_enable_BL) begin
        write_data[ 7: 0] = i_write_data_BL;
    end else if (i_write_enable_BH) begin
        write_data[15: 8] = i_write_data_BH;
    end
end

assign o_EBX = register_data;
assign o_BX  = register_data[15: 0];
assign o_BH  = register_data[15: 8];
assign o_BL  = register_data[ 7: 0];

endmodule
