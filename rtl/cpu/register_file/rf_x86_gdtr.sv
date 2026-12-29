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
//  File       : rf_x86_gdtr.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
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
