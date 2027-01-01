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
//  File       : true_dual_port_ram.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  True dual-port synchronous RAM supporting independent read/write access on
//  both ports.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_wea, i_addra, i_wdataa, i_web, i_addrb and
//  i_wdatab.
//
//  The output interface includes o_rdataa and o_rdatab.
//
//  On the rising edge of clk, the sequential logic updates mem.
//
//  On the rising edge of clk, the sequential logic updates o_rdataa.
//
//  On the rising edge of clk, the sequential logic updates mem.
//
//  On the rising edge of clk, the sequential logic updates o_rdatab.
//
//  Clocked updates include mem[i_addra] <= i_wdataa; o_rdataa <= mem[i_addra];
//  mem[i_addrb] <= i_wdatab; o_rdatab <= mem[i_addrb].
// ============================================================================

module true_dual_port_ram #(
    parameter int P_DATA_WIDTH = 8,    // Data width in bits
    parameter int P_ADDR_WIDTH = 10,   // Address width; default depth is 2^P_ADDR_WIDTH
    parameter int P_DEPTH      = 1 << P_ADDR_WIDTH  // Override the default depth when needed
) (
    // =========================
    // port A (typically for CPU access)
    // =========================
    input  logic                       i_wea, // Wea
    input  logic [P_ADDR_WIDTH - 1: 0] i_addra, // Addra
    input  logic [P_DATA_WIDTH - 1: 0] i_wdataa, // Wdataa
    output logic [P_DATA_WIDTH - 1: 0] o_rdataa, // Rdataa

    // =========================
    // port B (typically for VGA access)
    // =========================
    input  logic                       i_web, // Web
    input  logic [P_ADDR_WIDTH - 1: 0] i_addrb, // Addrb
    input  logic [P_DATA_WIDTH - 1: 0] i_wdatab, // Wdatab
    output logic [P_DATA_WIDTH - 1: 0] o_rdatab, // Rdatab

    // =========================
    // clock and reset
    // =========================
    input  logic                       clk, // Module clock
    input  logic                       rst_n // Active-low reset
);

    // ============================================================
    // shared memory bank (dual-port conflict behavior depends on device)
    // ============================================================
    logic [P_DATA_WIDTH-1: 0] mem [0:P_DEPTH-1];

    // ============================================================
    // port A write: synchronous write to addra
    // ============================================================
    always_ff @(posedge clk) begin : ff_port_a_write
        if (~rst_n) begin
            // Preserve memory contents and suppress writes while reset is asserted.
        end else begin
            if (i_wea) begin
                mem[i_addra] <= i_wdataa;
            end
        end
    end

    // ============================================================
    // port A read: one-cycle synchronous read from addra
    // ============================================================
    always_ff @(posedge clk) begin : ff_port_a_read
        if (~rst_n) begin
            o_rdataa <= '0;
        end else begin
            o_rdataa <= mem[i_addra];
        end
    end

    // ============================================================
    // port B write: synchronous write to addrb
    // ============================================================
    always_ff @(posedge clk) begin : ff_port_b_write
        if (~rst_n) begin
            // Preserve memory contents and suppress writes while reset is asserted.
        end else begin
            if (i_web) begin
                mem[i_addrb] <= i_wdatab;
            end
        end
    end

    // ============================================================
    // port B read: one-cycle synchronous read from addrb
    // ============================================================
    always_ff @(posedge clk) begin : ff_port_b_read
        if (~rst_n) begin
            o_rdatab <= '0;
        end else begin
            o_rdatab <= mem[i_addrb];
        end
    end

endmodule
