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
//  File       : single_port_rom.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Single-port synchronous ROM with registered read data.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_addr.
//
//  The output interface includes o_rdata.
//
//  On the rising edge of clk, the sequential logic updates o_rdata.
//
//  Clocked updates include o_rdata <= rom[i_addr].
// ============================================================================

module single_port_rom #(
    parameter int    P_DATA_WIDTH = 8,    // Data width in bits
    parameter int    P_ADDR_WIDTH = 10,   // Address width; default depth is 2^P_ADDR_WIDTH
    parameter int    P_DEPTH      = 1 << P_ADDR_WIDTH,  // Override the default depth when needed
    parameter string P_INIT_FILE  = ""    // Optional hex init file (ROM initialization only)
) (
    // =========================
    // read port
    // =========================
    input  logic [P_ADDR_WIDTH - 1: 0] i_addr, // Address
    output logic [P_DATA_WIDTH - 1: 0] o_rdata, // Read data

    // =========================
    // clock and reset
    // =========================
    input  logic                       clk, // Module clock
    input  logic                       rst_n // Active-low reset
);

    // ============================================================
    // read-only content array (initialized externally or by IP)
    // ============================================================
    /* verilator lint_off UNDRIVEN */
    logic [P_DATA_WIDTH - 1: 0] rom [0: P_DEPTH - 1];
    /* verilator lint_on UNDRIVEN */

    integer rom_init_i;
    initial begin : init_rom_content
        for (rom_init_i = 0; rom_init_i < P_DEPTH; rom_init_i = rom_init_i + 1)
            rom[rom_init_i] = '0;
        if (P_INIT_FILE != "")
            $readmemh(P_INIT_FILE, rom);
    end

    // ============================================================
    // synchronous read: reset clears output
    // ============================================================
    always_ff @(posedge clk) begin : ff_synchronous_read
        if (~rst_n) begin
            o_rdata <= '0;
        end else begin
            o_rdata <= rom[i_addr];
        end
    end

endmodule
