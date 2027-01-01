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
//  File       : ps2_host_phy.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PS/2 host physical-layer transceiver handling open-collector clock/data
//  lines, byte framing, parity and acknowledge timing.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_ps2_host_phy_clk_in, i_ps2_host_phy_dat_in, i_tx_req and
//  i_tx_byte.
//
//  The output interface includes o_ps2_host_phy_clk_out, o_ps2_host_phy_clk_oe, o_ps2_host_phy_dat_out,
//  o_ps2_host_phy_dat_oe, o_tx_busy, o_tx_done, o_tx_err, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates clk_s1, clk_s2, dat_s1 and dat_s2.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates clk_prev.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates ps2_state, cnt_inhibit, bit_index, shift_tx, shift_rx,
//  cnt_ack_timeout, o_ps2_host_phy_clk_oe, o_ps2_host_phy_clk_out, o_ps2_host_phy_dat_oe, o_ps2_host_phy_dat_out,
//  among others.
//
//  Selection logic uses case decoding on ps2_state.
//
//  Continuous assignments include o_tx_busy = (ps2_state != S_IDLE).
//
//  Clocked updates include clk_s1 <= i_ps2_host_phy_clk_in; clk_s2 <= clk_s1; dat_s1 <=
//  i_ps2_host_phy_dat_in; dat_s2 <= dat_s1; clk_prev <= clk_s2; ps2_state <= S_IDLE.
// ============================================================================

// ============================================================================
// PS/2 host-side physical layer (single port)
// Location: rtl/periph - instantiated by rtl/chipset/chip_i8042_ps2
//
// Electrical model: open-drain with external pull-ups. Each line uses (out, oe): oe=1 and out=0 pulls the line low;
// oe=0 is high-impedance, held high by the pull-up (readback via i_ps2_*_in, typically tied to the same PAD).
//
// Frame format: start bit 0, 8 data bits LSB first, odd parity bit, stop bit 1.
// ============================================================================

module ps2_host_phy #(
    parameter int P_CLK_HZ = 50_000_000 // Clock frequency in Hz
) (
    // =========================
    // PS/2 PHY interface (open-drain model)
    // =========================
    input  logic        i_ps2_host_phy_clk_in, // Clock in
    input  logic        i_ps2_host_phy_dat_in, // Data in
    output logic        o_ps2_host_phy_clk_out, // Clock out
    output logic        o_ps2_host_phy_clk_oe, // Clock output enable
    output logic        o_ps2_host_phy_dat_out, // Data out
    output logic        o_ps2_host_phy_dat_oe, // Data output enable
    // =========================
    // host to device transmit interface
    // =========================
    input  logic        i_tx_req, // Tx request
    input  logic [7: 0] i_tx_byte, // Tx byte
    output logic        o_tx_busy, // Indicates tx is busy
    output logic        o_tx_done, // Tx done
    output logic        o_tx_err, // Tx err
    // =========================
    // device to host receive interface
    // =========================
    output logic        o_rx_strobe, // Rx strobe
    output logic [7: 0] o_rx_byte, // Rx byte
    output logic        o_rx_err, // Rx err
    // =========================
    // clock and reset
    // =========================
    input  logic        clk, // Module clock
    input  logic        rst_n // Active-low reset
);

    // ============================================================
    // timing constants (proportional to P_CLK_HZ)
    // ============================================================
    localparam int LP_CYCLES_INHIBIT_150US =
        (P_CLK_HZ / 1_000) * 150 / 1000 > 0 ? (P_CLK_HZ / 1_000) * 150 / 1000 : 64; // Number of clock cycles for inhibit 150 user/supervisor
    localparam int LP_CYCLES_ACK_TIMEOUT_MS2 =
        (P_CLK_HZ / 1000) * 2 > 0 ? (P_CLK_HZ / 1000) * 2 : 100_000; // Number of clock cycles for acknowledge timeout ms2

    localparam int LP_INHIBIT_COUNT_WIDTH = $clog2(LP_CYCLES_INHIBIT_150US + 1); // Width of inhibit count in bits

    // ============================================================
    // input synchronization (double-flop + edge detection)
    // ============================================================
    logic clk_s1, clk_s2, dat_s1, dat_s2;
    logic clk_prev;

    // ============================================================
    // double-flop sync PS/2 clock and data to reduce metastability
    // ============================================================
    always_ff @(posedge clk or negedge rst_n) begin : ff_input_sync
        if (~rst_n) begin
            clk_s1 <= 1'b1;
            clk_s2 <= 1'b1;
            dat_s1 <= 1'b1;
            dat_s2 <= 1'b1;
        end else begin
            clk_s1 <= i_ps2_host_phy_clk_in;
            clk_s2 <= clk_s1;
            dat_s1 <= i_ps2_host_phy_dat_in;
            dat_s2 <= dat_s1;
        end
    end

    // ============================================================
    // delay one cycle synchronized CLK for edge detection
    // ============================================================
    always_ff @(posedge clk or negedge rst_n) begin : ff_clk_prev
        if (~rst_n)
            clk_prev <= 1'b1;
        else
            clk_prev <= clk_s2;
    end

    // ============================================================
    // PS/2 clock falling edge (in synchronous domain)
    // ============================================================
    logic ps2_clk_falling;

    always_comb begin : comb_edge_detect
        ps2_clk_falling = clk_prev & ~clk_s2;
    end

    // ============================================================
    // main ps2_state machine
    // ============================================================
    typedef enum logic [ 3: 0] {
        S_IDLE,             // Idle: may initiate transmission or watch for a device start bit
        S_TX_INHIBIT_CLK,   // Pull CLK low to inhibit device transmission
        S_TX_ASSERT_REQ,    // Pull DATA low to request transmission and wait for CLK to be released high
        S_TX_SHIFT,         // Shift out the 11-bit frame on device CLK edges
        S_TX_WAIT_ACK,      // Wait for the device to pull DATA low on the 12th beat (ACK)
        S_TX_RELEASE_BUS,   // Release the bus and wait for CLK/DAT to return to idle
        S_RX_SAMPLE         // Sample the 11-bit frame from device to host
    } ps2_state_t;

    // PS/2 host transmit/receive ps2_state
    ps2_state_t ps2_state;
    logic [LP_INHIBIT_COUNT_WIDTH-1: 0] cnt_inhibit;   // counter for CLK inhibit duration
    logic [ 3: 0]  bit_index;    // bit index (transmit/receive)
    logic [10: 0] shift_tx;      // transmit shift register (start, data, parity, stop)
    logic [10: 0] shift_rx;      // receive shift register
    logic [31: 0] cnt_ack_timeout; // ACK wait timeout down-counter

    assign o_tx_busy = (ps2_state != S_IDLE);

    // Main FSM: host transmit and device receive frame handling
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            ps2_state           <= S_IDLE;
            cnt_inhibit     <= '0;
            bit_index       <= '0;
            shift_tx        <= '0;
            shift_rx        <= '0;
            cnt_ack_timeout <= '0;
            o_ps2_host_phy_clk_oe    <= 1'b0;
            o_ps2_host_phy_clk_out   <= 1'b1;
            o_ps2_host_phy_dat_oe    <= 1'b0;
            o_ps2_host_phy_dat_out   <= 1'b1;
            o_rx_strobe     <= 1'b0;
            o_rx_byte       <= '0;
            o_rx_err        <= 1'b0;
            o_tx_done       <= 1'b0;
            o_tx_err        <= 1'b0;
        end else begin
            o_rx_strobe <= 1'b0;
            o_tx_done   <= 1'b0;
            o_tx_err    <= 1'b0;
            o_rx_err    <= 1'b0;

            unique case (ps2_state)
                // Idle: may start a transmission or detect a device start bit (CLK falling with DATA=0)
                S_IDLE: begin
                    o_ps2_host_phy_clk_oe    <= 1'b0;
                    o_ps2_host_phy_clk_out   <= 1'b1;
                    o_ps2_host_phy_dat_oe    <= 1'b0;
                    o_ps2_host_phy_dat_out   <= 1'b1;
                    cnt_inhibit     <= '0;
                    bit_index       <= '0;
                    cnt_ack_timeout <= LP_CYCLES_ACK_TIMEOUT_MS2[31: 0];
                    shift_rx        <= '0;

                    if (i_tx_req) begin
                        ps2_state    <= S_TX_INHIBIT_CLK;
                        shift_tx <= { 1'b1, ~(^i_tx_byte), i_tx_byte, 1'b0 };
                    end else if (ps2_clk_falling && !dat_s2) begin
                        ps2_state     <= S_RX_SAMPLE;
                        bit_index <= 4'd1;
                    end
                end

                // Hold CLK low for at least 100 us to inhibit device transmission
                S_TX_INHIBIT_CLK: begin
                    o_ps2_host_phy_clk_oe  <= 1'b1;
                    o_ps2_host_phy_clk_out <= 1'b0;
                    o_ps2_host_phy_dat_oe  <= 1'b0;
                    o_ps2_host_phy_dat_out <= 1'b1;
                    if (cnt_inhibit < LP_INHIBIT_COUNT_WIDTH'(LP_CYCLES_INHIBIT_150US))
                        cnt_inhibit <= cnt_inhibit + 1'b1;
                    else
                        ps2_state <= S_TX_ASSERT_REQ;
                end

                // Pull DATA low, release CLK, and wait for the pull-up to bring CLK high
                S_TX_ASSERT_REQ: begin
                    o_ps2_host_phy_clk_oe  <= 1'b0;
                    o_ps2_host_phy_clk_out <= 1'b1;
                    o_ps2_host_phy_dat_oe  <= 1'b1;
                    o_ps2_host_phy_dat_out <= 1'b0;
                    bit_index     <= '0;
                    if (clk_s2)
                        ps2_state <= S_TX_SHIFT;
                end

                // Shift out on each device-generated CLK falling edge
                S_TX_SHIFT: begin
                    o_ps2_host_phy_dat_oe  <= 1'b1;
                    o_ps2_host_phy_dat_out <= shift_tx[bit_index];
                    if (ps2_clk_falling) begin
                        if (bit_index < 4'd10)
                            bit_index <= bit_index + 4'd1;
                        else begin
                            o_ps2_host_phy_dat_oe    <= 1'b0;
                            ps2_state           <= S_TX_WAIT_ACK;
                            cnt_ack_timeout <= LP_CYCLES_ACK_TIMEOUT_MS2[31: 0];
                        end
                    end
                end

                // On the 12th beat the device should pull DATA low (ACK)
                S_TX_WAIT_ACK: begin
                    o_ps2_host_phy_dat_oe <= 1'b0;
                    if (!dat_s2) begin
                        ps2_state     <= S_TX_RELEASE_BUS;
                        o_tx_done <= 1'b1;
                    end else if (cnt_ack_timeout != 32'd0)
                        cnt_ack_timeout <= cnt_ack_timeout - 32'd1;
                    else begin
                        ps2_state    <= S_IDLE;
                        o_tx_err <= 1'b1;
                    end
                end

                S_TX_RELEASE_BUS: begin
                    o_ps2_host_phy_dat_oe <= 1'b0;
                    if (clk_s2 && dat_s2)
                        ps2_state <= S_IDLE;
                end

                // The start edge was consumed in S_IDLE. Sample data bits 1 through 8 next.
                S_RX_SAMPLE: begin
                    if (ps2_clk_falling) begin
                        if (bit_index < 4'd10) begin
                            shift_rx[bit_index] <= dat_s2;
                            bit_index           <= bit_index + 4'd1;
                        end else if (bit_index == 4'd10) begin
                            if (shift_rx[0] == 1'b0 && dat_s2 == 1'b1
                                && (^{ shift_rx[ 9: 1] })) begin
                                o_rx_byte   <= shift_rx[ 8: 1];
                                o_rx_strobe <= 1'b1;
                            end else
                                o_rx_err <= 1'b1;
                            ps2_state     <= S_IDLE;
                            bit_index <= '0;
                        end
                    end
                end

                default: ps2_state <= S_IDLE;
            endcase
        end
    end

endmodule
