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
//  File       : exu_lsu_access_memory.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Load/store access helper bridging the stage_4 memory request interface to a
//  single-beat EXU memory transaction.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_start, i_is_store, i_addr, i_wdata,
//  i_mem_rdata and i_mem_ready.
//
//  The output interface includes o_rdata, o_done, o_busy, o_mem_valid,
//  o_mem_we, o_mem_addr and o_mem_wdata.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates am_state, o_done, o_rdata, o_mem_valid, o_mem_we, o_mem_addr and
//  o_mem_wdata.
//
//  Selection logic uses case decoding on am_state.
//
//  Continuous assignments include o_busy = (am_state == S_WAIT) || (am_state ==
//  S_COOLDOWN) || ((am_state == S_IDLE) && i_start).
//
//  Memory access FSM: issue the bus request for a load/store and capture the
//  returned read data.
//
//  Clocked updates include am_state <= S_IDLE; o_mem_addr <= i_addr; o_mem_wdata
//  <= i_wdata; o_mem_we <= i_is_store; am_state <= S_WAIT; o_rdata <=
//  i_mem_rdata.
//
//  Memory access FSM: issue the bus request for a load/store and capture the
//  returned read data.
// ============================================================================

// Thin wrapper for the MEM submodule: forwards the stage_4 interface to the EXE-stage LSU, reusing existing load/store timing

module exu_lsu_access_memory (
    // =========================
    // access interface
    // =========================
    input  logic         i_start, // Start
    input  logic         i_is_store, // Indicates whether store
    input  logic [31: 0] i_addr, // Address
    input  logic [31: 0] i_wdata, // Write data
    output logic [31: 0] o_rdata, // Read data
    output logic         o_done, // Done
    output logic         o_busy, // Indicates the module is busy
    // =========================
    // downstream memory port
    // =========================
    output logic         o_mem_valid, // Indicates a valid memory transfer
    output logic         o_mem_we, // Memory write enable
    output logic [31: 0] o_mem_addr, // Memory address
    output logic [31: 0] o_mem_wdata, // Memory write data
    input  logic [31: 0] i_mem_rdata, // Memory read data
    input  logic         i_mem_ready, // Indicates readiness for memory
    // =========================
    // clock and reset
    // =========================
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    typedef enum logic [ 1: 0] {
        S_IDLE,
        S_WAIT,
        S_COOLDOWN
    } am_state_t;

    am_state_t am_state;

    assign o_busy = (am_state == S_WAIT) || (am_state == S_COOLDOWN) ||
                    ((am_state == S_IDLE) && i_start);

    // Functional block: Memory access FSM: issue the bus request for a load/store and capture the returned read data.
    always_ff @(posedge clk or negedge rst_n) begin : ff_access_memory
        if (~rst_n) begin
            am_state       <= S_IDLE;
            o_done      <= 1'b0;
            o_rdata     <= 32'h0;
            o_mem_valid <= 1'b0;
            o_mem_we    <= 1'b0;
            o_mem_addr  <= 32'h0;
            o_mem_wdata <= 32'h0;
        end else begin
            o_done <= 1'b0;
            unique case (am_state)
                S_IDLE: begin
                    if (i_start) begin
                        o_mem_addr  <= i_addr;
                        o_mem_wdata <= i_wdata;
                        o_mem_we    <= i_is_store;
                        o_mem_valid <= 1'b1;
                        am_state       <= S_WAIT;
                    end
                end
                S_WAIT: begin
                    if (i_mem_ready) begin
                        o_mem_valid <= 1'b0;
                        if (~o_mem_we) begin
                            o_rdata <= i_mem_rdata;
                        end
                        o_done <= 1'b1;
                        // Require start to fall before the next accept so a
                        // level-held master cannot immediately re-fire.
                        am_state  <= S_COOLDOWN;
                    end
                end
                S_COOLDOWN: begin
                    if (~i_start)
                        am_state <= S_IDLE;
                end
                default: begin
                    am_state <= S_IDLE;
                end
            endcase
        end
    end

endmodule
