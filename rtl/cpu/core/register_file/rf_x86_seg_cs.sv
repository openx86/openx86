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
//  File       : rf_x86_seg_cs.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  CS segment register storing the selector and cached code-segment
//  descriptor.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable, i_write_selector and
//  i_write_descriptor.
//
//  The output interface includes o_selector and o_descriptor.
//
//  Continuous assignments include o_selector = register_data[79: 64];
//  o_descriptor = register_data[63: 0]; write_data = {i_write_selector,
//  i_write_descriptor}.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_seg_cs (
    input  logic         i_write_enable, // Enables write
    input  logic [15: 0] i_write_selector, // Write selector
    input  logic [63: 0] i_write_descriptor, // Write descriptor
    output logic [15: 0] o_selector, // Selector
    output logic [63: 0] o_descriptor, // Descriptor
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

// PC 兼容复位: CS=F000 配合 EIP=FFF0 指向 FFFF0; 隐藏描述符缓存对应实模式代码段
logic [79: 0] register_data;
wire logic [79: 0] write_data = {i_write_selector, i_write_descriptor};

register #(
    .P_WIDTH       (80),
    .P_RESET_VALUE (80'hF000_0000_FFFF_0000_9B0F)
) u_register (
    .i_write_enable (i_write_enable),
    .i_write_data   (write_data),
    .o_data         (register_data),
    .clk            (clk),
    .rst_n          (rst_n)
);

assign o_selector   = register_data[79: 64];
assign o_descriptor = register_data[63: 0];

endmodule
