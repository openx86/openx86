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
//  File       : rf_x86_tsc.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Time-stamp counter register. Maintains a free-running 64-bit cycle
//  counter (incrementing while enabled) and exposes its 64-bit value for
//  RDTSC and MSR reads.
// ----------------------------------------------------------------------------
//  Description:
//  The 64-bit counter supplies the value read by RDTSC. In this
//  implementation, an enabled clock edge increments the counter, a write takes
//  priority over incrementing, and active-low reset clears it.
//
//  Intel Intrinsics Guide reference: _rdtsc (RDTSC).
// ============================================================================

module rf_x86_tsc (
    input  logic         i_enable, // Enables the interface
    input  logic         i_write, // Write
    input  logic [63: 0] i_write_data, // Write data
    output logic [63: 0] o_tsc, // Tsc
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    logic [63: 0] tsc_r;

    always_ff @(posedge clk or negedge rst_n) begin : ff_tsc
        if (~rst_n) begin
            tsc_r <= 64'd0;
        end else if (i_write) begin
            tsc_r <= i_write_data;
        end else if (i_enable) begin
            tsc_r <= tsc_r + 64'd1;
        end
    end

    assign o_tsc = tsc_r;

endmodule
