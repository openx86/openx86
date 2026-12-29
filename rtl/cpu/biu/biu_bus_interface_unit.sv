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
//  File       : biu_bus_interface_unit.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Bus interface unit that arbitrates MMU, instruction-fetch and data-access
//  requests onto the external CPU bus with per-client ready handshakes.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_mmu_valid, i_mmu_address, i_code_valid,
//  i_code_address, i_data_valid, i_data_write_enable, i_data_io_access, among
//  others.
//
//  The output interface includes o_mmu_ready, o_mmu_data_read, o_code_ready,
//  o_code_data_read, o_data_ready, o_data_data_read, o_bus_valid, among
//  others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates state, biu_hold_r, o_bus_valid, o_bus_write_enable,
//  o_bus_io_access, o_bus_size, o_bus_address, o_bus_data_write, o_mmu_ready,
//  o_code_ready, among others.
//
//  Selection logic uses case decoding on state.
//
//  Continuous assignments include o_mmu_data_read = mmu_rdata_lat_r;
//  o_code_data_read = code_rdata_lat_r; o_data_data_read = data_rdata_lat_r.
//
//  Clocked updates include state <= S_IDLE; state <= S_MMU; o_bus_address <=
//  i_mmu_address; state <= S_CODE; o_bus_address <= i_code_address; state <=
//  S_DATA.
// ============================================================================

module biu_bus_interface_unit (
    // =========================
    // MMU channel
    // =========================
    input  logic         i_mmu_valid,
    output logic         o_mmu_ready,
    input  logic [31: 0] i_mmu_address,
    output logic [31: 0] o_mmu_data_read,

    // =========================
    // instruction fetch channel
    // =========================
    input  logic         i_code_valid,
    output logic         o_code_ready,
    input  logic [31: 0] i_code_address,
    output logic [31: 0] o_code_data_read,

    // =========================
    // data access channel
    // =========================
    input  logic         i_data_valid,
    output logic         o_data_ready,
    input  logic         i_data_write_enable,
    input  logic         i_data_io_access,
    input  logic [1: 0]  i_data_size,
    input  logic [31: 0] i_data_address,
    output logic [31: 0] o_data_data_read,
    input  logic [31: 0] i_data_data_write,

    // =========================
    // SoC bus interface
    // =========================
    output logic         o_bus_valid,
    input  logic         i_bus_ready,
    input  logic         i_bus_busy,
    output logic         o_bus_write_enable,
    output logic         o_bus_io_access,
    output logic [1: 0]  o_bus_size,
    output logic [31: 0] o_bus_address,
    input  logic [31: 0] i_bus_data_read,
    output logic [31: 0] o_bus_data_write,

    // =========================
    // clock and reset
    // =========================
    input  logic         clk,
    input  logic         rst_n
);

    // ============================================================
    // BIU arbitration state machine
    // ============================================================
    typedef enum logic [ 2: 0] {
        S_IDLE,
        S_MMU,
        S_CODE,
        S_DATA
    } biu_state_e;

    biu_state_e state;
    logic       biu_hold_r;
    // Registered ready is one cycle after i_bus_ready, when o_bus_valid is
    // already low. Latch rdata on the bus-ready beat so UART/chipset reads
    // (combo 0xFF when deselected) are not sampled as idle defaults.
    logic [31: 0] mmu_rdata_lat_r;
    logic [31: 0] code_rdata_lat_r;
    logic [31: 0] data_rdata_lat_r;

    assign o_mmu_data_read  = mmu_rdata_lat_r;
    assign o_code_data_read = code_rdata_lat_r;
    assign o_data_data_read = data_rdata_lat_r;

    // ============================================================
    // fixed priority arbitration with single-transaction handshake
    // ============================================================
    always_ff @(posedge clk or negedge rst_n) begin : ff_biu_arbiter
    if (~rst_n) begin  // Asynchronous reset: FSM returns to idle, bus controls and all ready signals deasserted
        state <= S_IDLE;
        biu_hold_r <= 1'b0;
        o_bus_valid <= 1'b0;
        o_bus_write_enable <= 1'b0;
        o_bus_io_access <= 1'b0;
        o_bus_size <= 2'b10;
        o_bus_address <= 32'h0;
        o_bus_data_write <= 32'h0;
        o_mmu_ready <= 1'b0;
        o_code_ready <= 1'b0;
        o_data_ready <= 1'b0;
        mmu_rdata_lat_r <= 32'h0;
        code_rdata_lat_r <= 32'h0;
        data_rdata_lat_r <= 32'h0;
    end else begin
        // Defaults: no sub-transaction completes this cycle (state branches assert the corresponding ready)
        o_mmu_ready <= 1'b0;
        o_code_ready <= 1'b0;
        o_data_ready <= 1'b0;
        biu_hold_r <= 1'b0;

        unique case (state)
            S_IDLE: begin
                o_bus_valid <= 1'b0;
                // One-cycle hold after a completed beat prevents the master from
                // immediately re-issuing with a stale address on the same edge
                // the previous transaction completes.
                if (~biu_hold_r) begin
                    if (i_mmu_valid) begin  // Highest priority: page table / MMU
                        state               <= S_MMU;
                        o_bus_valid         <= 1'b1;
                        o_bus_write_enable  <= 1'b0;
                        o_bus_io_access     <= 1'b0;
                        o_bus_size          <= 2'b10;
                        o_bus_address       <= i_mmu_address;
                        o_bus_data_write    <= 32'h0;
                    end else if (i_code_valid) begin  // Next priority: instruction fetch
                        state               <= S_CODE;
                        o_bus_valid         <= 1'b1;
                        o_bus_write_enable  <= 1'b0;
                        o_bus_io_access     <= 1'b0;
                        o_bus_size          <= 2'b10;
                        o_bus_address       <= i_code_address;
                        o_bus_data_write    <= 32'h0;
                    end else if (i_data_valid) begin  // Lowest priority: data access
                        state               <= S_DATA;
                        o_bus_valid         <= 1'b1;
                        o_bus_write_enable  <= i_data_write_enable;
                        o_bus_io_access     <= i_data_io_access;
                        o_bus_size          <= i_data_size;
                        o_bus_address       <= i_data_address;
                        o_bus_data_write    <= i_data_data_write;
                    end
                end
            end
            S_MMU: begin
                if (i_bus_ready) begin  // Bus complete: acknowledge MMU
                    mmu_rdata_lat_r <= i_bus_data_read;
                    o_mmu_ready  <= 1'b1;
                    o_bus_valid  <= 1'b0;
                    biu_hold_r   <= 1'b1;
                    state        <= S_IDLE;
                end
            end
            S_CODE: begin
                if (i_bus_ready) begin  // Bus complete: acknowledge instruction fetch
                    code_rdata_lat_r <= i_bus_data_read;
                    o_code_ready <= 1'b1;
                    o_bus_valid  <= 1'b0;
                    biu_hold_r   <= 1'b1;
                    state        <= S_IDLE;
                end
            end
            S_DATA: begin
                if (i_bus_ready) begin  // Bus complete: acknowledge data port
                    data_rdata_lat_r <= i_bus_data_read;
                    o_data_ready <= 1'b1;
                    o_bus_valid  <= 1'b0;
                    biu_hold_r   <= 1'b1;
                    state        <= S_IDLE;
                end
            end
            default: state <= S_IDLE;  // Illegal state falls back to idle
        endcase
    end
end

endmodule
