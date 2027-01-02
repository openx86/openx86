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
//  File       : rf_x86_msr_sysenter_eip.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-30 20:04:30 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Architectural msr sysenter eip register.
// ----------------------------------------------------------------------------
//  Description:
//  Stores the register value on the rising clock edge when enabled for writing.
//  Active-low reset loads the architectural model reset value. The output
//  reflects the stored value continuously.
// ============================================================================

module rf_x86_msr_sysenter_eip (
    input  logic               i_write_enable, // Enables write
    input  logic [63: 0] i_write_data, // Write data
    output logic [63: 0] o_data, // Output data
    input  logic               clk, // Module clock
    input  logic               rst_n // Active-low reset
);
    register #(
        .P_WIDTH       (64),
        .P_RESET_VALUE (64'h0)
    ) u_register (
        .i_write_enable (i_write_enable),
        .i_write_data   (i_write_data),
        .o_data         (o_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );
endmodule
