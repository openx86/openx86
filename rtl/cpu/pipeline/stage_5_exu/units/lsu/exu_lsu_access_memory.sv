// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File   : exu_lsu_access_memory.sv
//  Author : Chang Wei <changwei1006@gmail.com>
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
//  logic updates state, o_done, o_rdata, o_mem_valid, o_mem_we, o_mem_addr and
//  o_mem_wdata.
//
//  Selection logic uses case decoding on state.
//
//  Continuous assignments include o_busy = (state == S_WAIT) || (state ==
//  S_COOLDOWN) || ((state == S_IDLE) && i_start).
//
//  Memory access FSM: issue the bus request for a load/store and capture the
//  returned read data.
//
//  Clocked updates include state <= S_IDLE; o_mem_addr <= i_addr; o_mem_wdata
//  <= i_wdata; o_mem_we <= i_is_store; state <= S_WAIT; o_rdata <=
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
    input  logic         i_start,
    input  logic         i_is_store,
    input  logic [31: 0] i_addr,
    input  logic [31: 0] i_wdata,
    output logic [31: 0] o_rdata,
    output logic         o_done,
    output logic         o_busy,
    // =========================
    // downstream memory port
    // =========================
    output logic         o_mem_valid,
    output logic         o_mem_we,
    output logic [31: 0] o_mem_addr,
    output logic [31: 0] o_mem_wdata,
    input  logic [31: 0] i_mem_rdata,
    input  logic         i_mem_ready,
    // =========================
    // clock and reset
    // =========================
    input  logic         clk,
    input  logic         rst_n
);

    typedef enum logic [ 1: 0] {
        S_IDLE,
        S_WAIT,
        S_COOLDOWN
    } am_state_e;

    am_state_e state;

    assign o_busy = (state == S_WAIT) || (state == S_COOLDOWN) ||
                    ((state == S_IDLE) && i_start);

    // Functional block: Memory access FSM: issue the bus request for a load/store and capture the returned read data.
    always_ff @(posedge clk or negedge rst_n) begin : ff_access_memory
        if (~rst_n) begin
            state       <= S_IDLE;
            o_done      <= 1'b0;
            o_rdata     <= 32'h0;
            o_mem_valid <= 1'b0;
            o_mem_we    <= 1'b0;
            o_mem_addr  <= 32'h0;
            o_mem_wdata <= 32'h0;
        end else begin
            o_done <= 1'b0;
            unique case (state)
                S_IDLE: begin
                    if (i_start) begin
                        o_mem_addr  <= i_addr;
                        o_mem_wdata <= i_wdata;
                        o_mem_we    <= i_is_store;
                        o_mem_valid <= 1'b1;
                        state       <= S_WAIT;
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
                        state  <= S_COOLDOWN;
                    end
                end
                S_COOLDOWN: begin
                    if (~i_start)
                        state <= S_IDLE;
                end
                default: begin
                    state <= S_IDLE;
                end
            endcase
        end
    end

endmodule
