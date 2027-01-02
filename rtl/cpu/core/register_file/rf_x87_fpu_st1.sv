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
//  File       : rf_x87_fpu_st1.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  x87 FPU stack register ST1 holding an 80-bit extended-precision value with
//  write-enable control.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable and i_write_data.
//
//  The output interface includes o_data.
//
//  Continuous assignments include o_data = register_data.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x87_fpu_st1 (
    input  logic         i_write_enable, // Enables write
    input  logic [79: 0] i_write_data, // Write data
    output logic [79: 0] o_data, // Output data
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

logic [79: 0] register_data;

register #(
    .P_WIDTH       (80),
    .P_RESET_VALUE (80'b0)
) u_register (
    .i_write_enable (i_write_enable),
    .i_write_data   (i_write_data),
    .o_data         (register_data),
    .clk            (clk),
    .rst_n          (rst_n)
);

assign o_data = register_data;

endmodule
