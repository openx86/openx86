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
//  File       : rf_x86_eflags.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  EFLAGS register exposing arithmetic, control and system flag bits to the
//  pipeline.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable and i_write_data.
//
//  The output interface includes o_CF, o_PF, o_AF, o_ZF, o_SF, o_TF, o_IF,
//  among others.
//
//  Continuous assignments include o_EFLAGS = register_data[31: 0]; o_FLAGS =
//  register_data[15: 0]; o_CF = register_data[ 0]; o_PF = register_data[ 2];
//  o_AF = register_data[ 4].
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_eflags (
    input  logic         i_write_enable, // Enables write
    input  logic [31: 0] i_write_data, // Write data
    output logic         o_CF, // Carry flag
    output logic         o_PF, // Parity flag
    output logic         o_AF, // Auxiliary carry flag
    output logic         o_ZF, // Zero flag
    output logic         o_SF, // Sign flag
    output logic         o_TF, // Trap flag
    output logic         o_IF, // Interrupt enable flag
    output logic         o_DF, // Direction flag
    output logic         o_OF, // Overflow flag
    output logic [1: 0]  o_IOPL, // I/O privilege level
    output logic         o_NT, // Nested task flag
    output logic         o_RF, // Resume flag
    output logic         o_VM, // Virtual 8086 mode flag
    output logic [31: 0] o_EFLAGS, // Eflags
    output logic [15: 0] o_FLAGS, // Flags
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

logic [31: 0] register_data;

register #(
    .P_WIDTH       (32),
    .P_RESET_VALUE (32'b0)
) u_register (
    .i_write_enable (i_write_enable),
    .i_write_data   (i_write_data),
    .o_data         (register_data),
    .clk            (clk),
    .rst_n          (rst_n)
);

assign o_EFLAGS = register_data[31: 0];
assign o_FLAGS  = register_data[15: 0];
assign o_CF     = register_data[    0];
assign o_PF     = register_data[    2];
assign o_AF     = register_data[    4];
assign o_ZF     = register_data[    6];
assign o_SF     = register_data[    7];
assign o_TF     = register_data[    8];
assign o_IF     = register_data[    9];
assign o_DF     = register_data[   10];
assign o_OF     = register_data[   11];
assign o_IOPL   = register_data[13: 12];
assign o_NT     = register_data[   14];
assign o_RF     = register_data[   16];
assign o_VM     = register_data[   17];

endmodule
