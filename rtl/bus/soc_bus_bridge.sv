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
//  File       : soc_bus_bridge.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Bridge converting the 80486 burst bus protocol to the openx86 SoC
//  valid/ready single-beat bus.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_ads_n, i_address, i_data_out, i_data_oe,
//  i_be_n, i_wr_n, i_mio_n, among others.
//
//  The output interface includes o_data_in, o_bready_n, o_bus_valid,
//  o_bus_write_enable, o_bus_io_access, o_bus_address, o_bus_write_data, among
//  others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates bridge_state, o_bready_n, o_bus_valid, o_bus_write_enable,
//  o_bus_io_access, o_bus_address, o_bus_write_data, o_bus_be_n,
//  latched_write, latched_io, among others.
//
//  Selection logic uses case decoding on bridge_state.
//
//  Continuous assignments include o_data_in = latched_rdata.
//
//  Bridge handshake FSM: latch a CPU bus request, drive the downstream bus,
//  and register read data with bready.
//
//  Clocked updates include bridge_state <= S_IDLE; latched_write <= ~i_wr_n;
//  latched_io <= i_mio_n; latched_addr <= i_address; latched_wdata <=
//  i_data_out; o_bus_write_enable <= ~i_wr_n.
//
//  Bridge handshake FSM: latch a CPU bus request, drive the downstream bus,
//  and register read data with bready.
// ============================================================================

module soc_bus_bridge (
    // =========================
    // 80486 CPU bus (master)
    // =========================
    input  logic         i_ads_n, // Ads (active-low)
    input  logic [31: 0] i_address, // Input address
    input  logic [31: 0] i_data_out, // Data out
    input  logic         i_data_oe, // Data output enable
    output logic [31: 0] o_data_in, // Data in
    input  logic [3: 0]  i_be_n, // Byte enable (active-low)
    input  logic         i_wr_n, // Write (active-low)
    input  logic         i_mio_n, // Mio (active-low)
    input  logic         i_blast_n, // Active-low burst last indication
    output logic         o_bready_n, // Bready (active-low)
    // =========================
    // SoC simplified bus
    // =========================
    output logic         o_bus_valid, // Indicates a valid bus transfer
    input  logic         i_bus_ready, // Indicates readiness for bus
    input  logic         i_bus_busy, // Indicates bus is busy
    output logic         o_bus_write_enable, // Enables bus write
    output logic         o_bus_io_access, // Bus I/O access
    output logic [31: 0] o_bus_address, // Bus address
    input  logic [31: 0] i_bus_read_data, // Bus read data
    output logic [31: 0] o_bus_write_data, // Bus write data
    output logic [3: 0]  o_bus_be_n, // Bus byte enable (active-low)
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    typedef enum logic [ 1: 0] {
        S_IDLE,
        S_WAIT_SOC,
        S_DONE
    } bridge_state_t;

    bridge_state_t bridge_state;
    logic          latched_write;
    logic          latched_io;
    logic [31: 0]  latched_addr;
    logic [31: 0]  latched_wdata;
    // BRDY is registered one cycle after i_bus_ready, when o_bus_valid is already
    // low. Chipset IO then drives idle 0xFF — latch the beat while valid is high.
    logic [31: 0]  latched_rdata;

    assign o_data_in = latched_rdata;

    // Functional block: Bridge handshake FSM: latch a CPU bus request, drive the downstream bus, and register read data with bready.
    always_ff @(posedge clk or negedge rst_n) begin : ff_bridge
        if (~rst_n) begin
            bridge_state             <= S_IDLE;
            o_bready_n        <= 1'b1;
            o_bus_valid       <= 1'b0;
            o_bus_write_enable <= 1'b0;
            o_bus_io_access   <= 1'b0;
            o_bus_address     <= 32'h0;
            o_bus_write_data  <= 32'h0;
            o_bus_be_n        <= 4'h0;
            latched_write     <= 1'b0;
            latched_io        <= 1'b0;
            latched_addr      <= 32'h0;
            latched_wdata     <= 32'h0;
            latched_rdata     <= 32'h0;
        end else begin
            o_bready_n <= 1'b1;

            unique case (bridge_state)
                S_IDLE: begin
                    o_bus_valid <= 1'b0;
                    if (~i_ads_n) begin
                        latched_write    <= ~i_wr_n;
                        latched_io       <= i_mio_n;
                        latched_addr     <= i_address;
                        latched_wdata    <= i_data_out;
                        o_bus_valid      <= 1'b1;
                        o_bus_write_enable <= ~i_wr_n;
                        o_bus_io_access  <= i_mio_n;
                        o_bus_address    <= i_address;
                        o_bus_write_data <= i_data_out;
                        o_bus_be_n       <= i_be_n;
                        o_bready_n       <= 1'b1;
                        bridge_state            <= S_WAIT_SOC;
                    end
                end
                S_WAIT_SOC: begin
                    // Retire on ready alone. SDRAM asserts ready in ST_DONE while
                    // historically also busy; requiring ~busy dropped the pulse.
                    if (i_bus_ready) begin
                        latched_rdata <= i_bus_read_data;
                        o_bus_valid   <= 1'b0;
                        // Do NOT assert BRDY in this cycle. Burst samples
                        // i_data_in (= latched_rdata) when BRDY falls; a
                        // same-cycle latch+BRDY NBA race delivers the previous
                        // beat's data (often 0), so cache fills saw zeros while
                        // SDRAM already held the correct word (e.g. CALL return
                        // addr at 6ffc). Assert BRDY only in S_DONE.
                        bridge_state <= S_DONE;
                    end
                end
                S_DONE: begin
                    // BRDY with stable latched_rdata. Hold until BLAST# rises so
                    // the burst FSM cannot miss a 1-cycle pulse.
                    o_bready_n <= 1'b0;
                    if (i_blast_n) begin
                        o_bready_n <= 1'b1;
                        // Always return to IDLE. Do NOT accept back-to-back ADS#
                        // here: the burst controller holds ADS# for two cycles, so
                        // a same-pulse re-accept issued a second IDE data read and
                        // skipped every other ATA word (boot got 3ceb|4452).
                        bridge_state <= S_IDLE;
                    end
                end
                default: bridge_state <= S_IDLE;
            endcase
        end
    end

endmodule
