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
//  File       : rf_x86_gpr_eax.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  General-purpose register EAX (32-bit EAX with 16-bit AX and 8-bit AH/AL
//  views) with independent write enables for each view.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable_EAX, i_write_enable_AX,
//  i_write_enable_AL, i_write_enable_AH, i_write_data_EAX, i_write_data_AX,
//  i_write_data_AL, among others.
//
//  The output interface includes o_EAX, o_AX, o_AH and o_AL.
//
//  Continuous assignments include o_EAX = register_data; o_AX =
//  register_data[15: 0]; o_AH = register_data[15: 8]; o_AL = register_data[ 7:
//  0]; write_enable = i_write_enable_EAX | i_write_enable_AX |
//  i_write_enable_AL | i_write_enable_AH.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_gpr_eax (
    // Write ports
    input  logic         i_write_enable_EAX, // Write enable eax
    input  logic         i_write_enable_AX, // Write enable ax
    input  logic         i_write_enable_AL, // Write enable al
    input  logic         i_write_enable_AH, // Write enable ah
    input  logic [31: 0] i_write_data_EAX, // Write data eax
    input  logic [15: 0] i_write_data_AX, // Write data ax
    input  logic [7: 0]  i_write_data_AL, // Write data al
    input  logic [7: 0]  i_write_data_AH, // Write data ah
    // Read ports (natural widths)
    output logic [31: 0] o_EAX, // Eax
    output logic [15: 0] o_AX, // Ax
    output logic [7: 0]  o_AH, // Ah
    output logic [7: 0]  o_AL, // Al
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

assign write_enable = i_write_enable_EAX | i_write_enable_AX | i_write_enable_AL | i_write_enable_AH;

// 按全宽/16 位/8 位写使能优先级合成下一拍写入数据
always_comb begin : comb_write_data
    write_data = register_data;
    if (i_write_enable_EAX) begin
        write_data = i_write_data_EAX;
    end else if (i_write_enable_AX) begin
        write_data[15: 0] = i_write_data_AX;
    end else if (i_write_enable_AL) begin
        write_data[ 7: 0] = i_write_data_AL;
    end else if (i_write_enable_AH) begin
        write_data[15: 8] = i_write_data_AH;
    end
end

assign o_EAX = register_data;
assign o_AX  = register_data[15: 0];
assign o_AH  = register_data[15: 8];
assign o_AL  = register_data[ 7: 0];

endmodule
