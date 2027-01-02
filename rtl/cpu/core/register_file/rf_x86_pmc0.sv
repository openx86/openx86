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
//  File       : rf_x86_pmc0.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-30 20:04:29 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Architectural pmc0 register.
// ----------------------------------------------------------------------------
//  Description:
//  The 40-bit counter increments on enabled clock edges. Writes sign-extend
//  the 32-bit input and take priority over incrementing. Active-low reset
//  clears the count. The output reflects the stored count continuously.
// ============================================================================

module rf_x86_pmc0 (
    input  logic         i_enable, // Enables the interface
    input  logic         i_write_enable, // Enables write
    input  logic [31: 0] i_write_data, // Write data
    output logic [39: 0] o_data, // Output data
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);
    logic [39: 0] count;
    always_ff @(posedge clk or negedge rst_n) begin : ff_count
        if (!rst_n) begin
            count <= 40'd0;
        end else if (i_write_enable) begin
            count <= {{8{i_write_data[31]}}, i_write_data};
        end else if (i_enable) begin
            count <= count + 40'd1;
        end
    end
    assign o_data = count;
endmodule
