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
//  File       : chip_centronics_lpt.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  IBM PC parallel port (LPT1) register model providing Centronics data,
//  status and control registers at the legacy ISA port decode.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cs_n, i_rd_n, i_wr_n, i_a and i_d.
//
//  The output interface includes o_d.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates data_reg and ctrl_reg.
//
//  Selection logic uses case decoding on off.
//
//  Continuous assignments include off = i_a; io_write_strobe = !i_cs_n &&
//  !i_wr_n; io_read_strobe = !i_cs_n && !i_rd_n.
//
//  Clocked updates include data_reg <= i_d; ctrl_reg <= i_d.
// ============================================================================

// ============================================================================
// IBM PC parallel port (LPT1) - Centronics-style register-level model
// Host interface: nCS/nRD/nWR plus A[ 2: 0] relative to base address 0x378
// Status bits match the IBM PC: Busy/ACK and others are active-low (encoded as expected by typical BIOS code)
// ============================================================================

module chip_centronics_lpt (
    // =========================
    // CPU bus interface
    // =========================
    input  logic        i_cs_n, // Chip select (active-low)
    input  logic        i_rd_n, // Read (active-low)
    input  logic        i_wr_n, // Write (active-low)
    input  logic [2: 0] i_a, // Address
    input  logic [7: 0] i_d, // Data
    output logic [7: 0] o_d, // Data

    // =========================
    // clock and reset
    // =========================
    input  logic        clk, // Module clock
    input  logic        rst_n // Active-low reset
);

    // ============================================================
    // register index
    // ============================================================
    wire logic [ 2: 0] off = i_a;


    // ============================================================
    // data and control registers
    // ============================================================
    logic [ 7: 0] data_reg;
    logic [ 7: 0] ctrl_reg;

    // ============================================================
    // write strobe
    // ============================================================
    wire logic io_write_strobe = !i_cs_n && !i_wr_n;


    // ============================================================
    // write data/control registers
    // ============================================================
    always_ff @(posedge clk or negedge rst_n) begin : ff_register_write
        if (~rst_n) begin
            data_reg <= 8'h0;
            ctrl_reg <= 8'h0C;
        end else if (io_write_strobe) begin
            unique case (off)
                3'd0   : data_reg <= i_d;
                3'd2   : ctrl_reg <= i_d;
                default: ;
            endcase
        end
    end

    // ============================================================
    // fixed idle/ready status encoding
    // ============================================================
    localparam logic [ 7: 0] LP_IDLE_STATUS = 8'h7B; // Idle status constant

    // ============================================================
    // read strobe
    // ============================================================
    wire logic io_read_strobe = !i_cs_n && !i_rd_n;


    // ============================================================
    // read data/status/control ports
    // ============================================================
    always_comb begin : comb_register_read
        o_d = 8'hFF;
        if (io_read_strobe) begin
            unique case (off)
                3'd0   : o_d = data_reg;
                3'd1   : o_d = LP_IDLE_STATUS;
                3'd2   : o_d = ctrl_reg;
                default: o_d = 8'hFF;
            endcase
        end
    end

endmodule
