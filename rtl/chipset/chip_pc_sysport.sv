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
//  File       : chip_pc_sysport.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PC/AT system control port model implementing Port B (0x61) speaker/timer
//  gate/parity bits and Port A (0x92) fast-reset and A20 control.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cs_n, i_rd_n, i_wr_n, i_addr, i_d and
//  i_pit_out2.
//
//  The output interface includes o_d, o_a20_en, o_fast_reset and o_speaker.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates port_b_latch, port_a92_latch and refresh_toggle.
//
//  Continuous assignments include o_a20_en = port_a92_latch[1]; o_fast_reset =
//  port_a92_latch[0]; o_speaker = i_pit_out2 && port_b_latch[1];
//  io_write_strobe = !i_cs_n && !i_wr_n; io_read_strobe = !i_cs_n && !i_rd_n.
//
//  Latch Port B and Port 0x92 writes; toggle the refresh state on each Port B
//  read.
//
//  Clocked updates include port_b_latch <= i_d; port_a92_latch <= i_d[1: 0];
//  refresh_toggle <= ~refresh_toggle.
//
//  Latch Port B and Port 0x92 writes; toggle the refresh state on each Port B
//  read.
// ============================================================================

// ============================================================================
// Motherboard system control ports (IBM PC/AT semantics equivalent to the QEMU pc machine):
// 0x92 System Control Port A: bit 1 = A20 gate enable (default 1 after reset), bit 0 = fast reset;
// Only bits 1:0 are writable (remaining bits read as 0, matching QEMU)
// 0x61 Port B: bit 0 = latched PIT CH2 GATE, bit 1 = speaker data enable, bits 2/3 latched,
// bit 4 = refresh toggle (toggles on each read), bit 5 = T2 OUT readback; bits 6/7 latched
// o_speaker = T2 OUT & PortB.bit 1; o_fast_reset is a latched level (interpretation left to the upper level)
// ============================================================================

module chip_pc_sysport (
    // =========================
    // CPU bus interface
    // =========================
    input  logic         i_cs_n, // Chip select (active-low)
    input  logic         i_rd_n, // Read (active-low)
    input  logic         i_wr_n, // Write (active-low)
    input  logic [15: 0] i_addr, // Address
    input  logic [7: 0]  i_d, // Data
    output logic [7: 0]  o_d, // Data

    // =========================
    // speaker / A20 / fast reset
    // =========================
    input  logic         i_pit_out2, // Pit channel 2 output
    output logic         o_a20_en, // Enables a20
    output logic         o_fast_reset, // Fast reset
    output logic         o_speaker, // Speaker

    // =========================
    // clock and reset
    // =========================
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    localparam logic [15: 0] LP_PORT_B   = 16'h0061; // Port b constant
    localparam logic [15: 0] LP_PORT_A92 = 16'h0092; // Port a92 constant

    // ============================================================
    // bus transaction signals
    // ============================================================
    wire logic io_write_strobe = !i_cs_n && !i_wr_n;
    wire logic io_read_strobe = !i_cs_n && !i_rd_n;
    wire logic wr_port_b = io_write_strobe && (i_addr == LP_PORT_B);
    wire logic rd_port_b = io_read_strobe && (i_addr == LP_PORT_B);
    wire logic wr_port_a92 = io_write_strobe && (i_addr == LP_PORT_A92);
    wire logic rd_port_a92 = io_read_strobe && (i_addr == LP_PORT_A92);



    // ============================================================
    // latched registers
    // ============================================================
    logic [ 7: 0] port_b_latch;
    logic [ 1: 0] port_a92_latch;
    logic         refresh_toggle;

    assign o_a20_en     = port_a92_latch[1];
    assign o_fast_reset = port_a92_latch[0];
    assign o_speaker    = i_pit_out2 && port_b_latch[1];

    // Read data: 0x61 synthesizes the refresh toggle (bit 4) and T2 OUT (bit 5); unmatched ports return 0xFF
    always_comb begin
        o_d = ((|(rd_port_b)) === 1'b1)   ? {port_b_latch[ 7: 6], i_pit_out2, refresh_toggle, port_b_latch[ 3: 0]} :
              ((|(rd_port_a92)) === 1'b1) ? {6'h00, port_a92_latch}                                                :
                                            8'hFF;
    end

    // Functional block: Latch Port B and Port 0x92 writes; toggle the refresh state on each Port B read.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            port_b_latch   <= 8'h00;
            port_a92_latch <= 2'b10;  // A20 enabled by default
            refresh_toggle <= 1'b0;
        end else begin
            if (wr_port_b)
                port_b_latch <= i_d;
            if (wr_port_a92)
                port_a92_latch <= i_d[1: 0];
            if (rd_port_b)
                refresh_toggle <= ~refresh_toggle;
        end
    end

endmodule
