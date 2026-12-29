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
//  File       : rf_x86_idtr.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Interrupt descriptor table register (IDTR) storing the table limit and
//  linear base address.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes idtr_write_enable, idtr_write_data_limit and
//  idtr_write_data_base.
//
//  The output interface includes idtr_limit and idtr_base.
//
//  Continuous assignments include write_data = {idtr_write_data_base,
//  idtr_write_data_limit}; idtr_limit = register_data[15: 0]; idtr_base =
//  register_data[47: 16].
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_idtr (
    input  logic         idtr_write_enable,      // IDTR write enable
    input  logic [15: 0] idtr_write_data_limit,  // Write: IDT limit
    input  logic [31: 0] idtr_write_data_base,   // Write: IDT linear base address
    output logic [15: 0] idtr_limit,             // Current IDT limit
    output logic [31: 0] idtr_base,              // Current IDT base address
    input  logic         clk,                    // clock signal
    input  logic         rst_n                   // reset signal
);

// Real-mode reset default: IDTR base=0, limit=03FFh; snapshot for SIDT read / LIDT write
logic [47: 0] register_data;
logic [47: 0] write_data;

register #(
    .P_WIDTH       (48),
    .P_RESET_VALUE (48'h0000_0000_03FF)
) u_register (
    .i_write_enable (idtr_write_enable),
    .i_write_data   (write_data),
    .o_data         (register_data),
    .clk            (clk),
    .rst_n          (rst_n)
);

assign write_data = {idtr_write_data_base, idtr_write_data_limit};
assign idtr_limit = register_data[15: 0];
assign idtr_base  = register_data[47: 16];

endmodule
