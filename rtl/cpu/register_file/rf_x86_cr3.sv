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
//  File       : rf_x86_cr3.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Control register CR3 storage exposing the page-directory base address.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable and i_write_data.
//
//  The output interface includes o_data and o_page_directory_base.
//
//  Continuous assignments include o_data = register_data;
//  o_page_directory_base = register_data[31: 12].
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_cr3 (
    input  logic         i_write_enable, // Enables write
    input  logic [31: 0] i_write_data, // Write data
    output logic [31: 0] o_data, // Output data
    output logic [19: 0] o_page_directory_base, // Page directory base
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

assign o_data                = register_data;
assign o_page_directory_base = register_data[31: 12];

endmodule
