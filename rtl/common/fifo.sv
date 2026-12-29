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
//  File       : fifo.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  The FIFO exposes a configurable data window and accepts variable sized
//  pushes and pops.
// ----------------------------------------------------------------------------
//  Description:
//  The push and pop interfaces use valid and ready signals. Push readiness
//  checks the requested byte count against available space and P_PUSH_MAX. Pop
//  readiness requires a nonzero count no greater than the current occupancy.
//  Accepted transfers advance the corresponding ring pointers with explicit
//  wraparound.
//
//  The combinational window reads entries from the head in order and returns
//  zero beyond the current count. Full, empty and count reflect occupancy. On
//  a rising clock edge, asynchronous active-low reset or synchronous clear
//  empties the queue by resetting the pointers and count. Concurrent push and
//  pop update the count by their net byte change. Clear leaves the storage
//  array unchanged.
//
//  Clocked updates include tail_ptr <= f_wrap_index(tail_ptr, i_push_bytes);
//  head_ptr <= f_wrap_index(head_ptr, i_pop_bytes); count <= count +
//  i_push_bytes; count <= count - i_pop_bytes; count <= count + i_push_bytes -
//  i_pop_bytes.
//
//  Wrap a base index plus offset around the FIFO depth to yield a valid ring
//  address.
//
//  Interface control equations include o_push_ready = (i_push_bytes <=
//  free_count) & (i_push_bytes <= LP_COUNT_WIDTH'(P_PUSH_MAX)); o_pop_ready =
//  (i_pop_bytes != LP_COUNT_WIDTH'(0)) & (i_pop_bytes <= count).
// ============================================================================

module fifo #(
    parameter int P_DEPTH      = 16,
    parameter int P_DATA_WIDTH = 8,
    parameter int P_WINDOW     = P_DEPTH,
    parameter int P_PUSH_MAX   = P_DEPTH
) (
    // =========================
    // push interface
    // =========================
    input  logic                                          i_push_valid,
    input  logic [P_PUSH_MAX - 1: 0][P_DATA_WIDTH - 1: 0] i_push_data,
    input  logic [$clog2(P_DEPTH + 1) - 1: 0]             i_push_bytes,
    output logic                                          o_push_ready,

    // =========================
    // pop interface
    // =========================
    input  logic                                          i_pop_valid,
    input  logic [$clog2(P_DEPTH + 1) - 1: 0]             i_pop_bytes,
    output logic                                          o_pop_ready,

    // =========================
    // status interface
    // =========================
    output logic [P_WINDOW - 1: 0][P_DATA_WIDTH - 1: 0]   o_window_data,
    output logic [$clog2(P_DEPTH + 1) - 1: 0]             o_count,
    output logic                                          o_full,
    output logic                                          o_empty,

    // =========================
    // clear (synchronous; empties queue without touching mem contents)
    // =========================
    input  logic                                          i_clear,

    // =========================
    // clock and reset
    // =========================
    input  logic                                          clk,
    input  logic                                          rst_n
);

    localparam int LP_ADDR_WIDTH  = $clog2(P_DEPTH);
    localparam int LP_COUNT_WIDTH = $clog2(P_DEPTH + 1);

    localparam logic [LP_COUNT_WIDTH - 1: 0] LP_DEPTH_W = LP_COUNT_WIDTH'(P_DEPTH);

    // ============================================================
    // FIFO storage and pointers
    // ============================================================
    logic [P_DATA_WIDTH - 1: 0] fifo_mem [0: P_DEPTH - 1];
    logic [LP_ADDR_WIDTH - 1: 0] push_index [0: P_PUSH_MAX - 1];
    logic [LP_ADDR_WIDTH - 1: 0] head_ptr;
    logic [LP_ADDR_WIDTH - 1: 0] tail_ptr;
    logic [LP_COUNT_WIDTH - 1: 0] count;

    // ============================================================
    // control signals
    // ============================================================
    logic [LP_COUNT_WIDTH - 1: 0] free_count;
    logic                         do_push;
    logic                         do_pop;

    // Functional block: Wrap a base index plus offset around the FIFO depth to yield a valid ring address.
    function automatic logic [LP_ADDR_WIDTH - 1: 0] f_wrap_index (
        input  logic [LP_ADDR_WIDTH - 1: 0]  i_base,
        input  logic [LP_COUNT_WIDTH - 1: 0] i_offset
    );
        logic [LP_COUNT_WIDTH: 0] sum;
        logic [LP_COUNT_WIDTH: 0] sum_sub;
        begin
            sum = {1'b0, i_base} + {1'b0, i_offset};
            if (sum >= {1'b0, LP_DEPTH_W}) begin
                sum_sub      = sum - {1'b0, LP_DEPTH_W};
                f_wrap_index = sum_sub[LP_ADDR_WIDTH - 1: 0];
            end else begin
                f_wrap_index = sum[LP_ADDR_WIDTH - 1: 0];
            end
        end
    endfunction

    assign free_count   = LP_DEPTH_W - count;
    assign o_push_ready = (i_push_bytes <= free_count) & (i_push_bytes <= LP_COUNT_WIDTH'(P_PUSH_MAX));
    assign o_pop_ready  = (i_pop_bytes != LP_COUNT_WIDTH'(0)) & (i_pop_bytes <= count);

    assign do_push = i_push_valid & o_push_ready & (i_push_bytes != LP_COUNT_WIDTH'(0)) & ~i_clear;
    assign do_pop  = i_pop_valid & o_pop_ready & ~i_clear;

    assign o_count = count;
    assign o_empty = (count == LP_COUNT_WIDTH'(0));
    assign o_full  = (count == LP_DEPTH_W);

    generate
        genvar g_push_index_index;
        for (g_push_index_index = 0; g_push_index_index < P_PUSH_MAX; g_push_index_index++) begin : g_push_index
            assign push_index[g_push_index_index] = f_wrap_index(tail_ptr, LP_COUNT_WIDTH'(g_push_index_index));
        end
    endgenerate

    // ============================================================
    // window data generation
    // ============================================================
    always_comb begin : comb_window_data
        for (int i = 0; i < P_WINDOW; i++) begin
            if (LP_COUNT_WIDTH'(i) < count) begin
                o_window_data[i] = fifo_mem[f_wrap_index(head_ptr, LP_COUNT_WIDTH'(i))];
            end else begin
                o_window_data[i] = '0;
            end
        end
    end

    // ============================================================
    // sequential logic
    // ============================================================
    always_ff @(posedge clk or negedge rst_n) begin : ff_fifo_control
        if (~rst_n) begin
            head_ptr <= '0;
            tail_ptr <= '0;
            count    <= '0;
        end else if (i_clear) begin
            head_ptr <= '0;
            tail_ptr <= '0;
            count    <= '0;
        end else begin
            if (do_push) begin
                for (int i = 0; i < P_PUSH_MAX; i++) begin
                    if (LP_COUNT_WIDTH'(i) < i_push_bytes) begin
                        fifo_mem[push_index[i]] <= i_push_data[i];
                    end
                end
                tail_ptr <= f_wrap_index(tail_ptr, i_push_bytes);
            end

            if (do_pop) begin
                head_ptr <= f_wrap_index(head_ptr, i_pop_bytes);
            end

            unique case ({do_push, do_pop})
                2'b10: count <= count + i_push_bytes;
                2'b01: count <= count - i_pop_bytes;
                2'b11: count <= count + i_push_bytes - i_pop_bytes;
                default: begin
                end
            endcase
        end
    end

endmodule
