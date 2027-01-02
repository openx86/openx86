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
//  File       : exu_memory_control.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Control data translation and memory transactions.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_exu_data_io, i_exu_lsu_seg_force,
//  i_exu_lsu_seg_index, i_exu_mem_addr, i_exu_mem_valid, i_exu_mem_wdata,
//  i_exu_mem_we, among others.
//
//  The output interface includes o_mem_busy, o_mem_done, o_mem_rdata,
//  o_lsu_mmu_effective_address, o_lsu_mmu_is_write, o_lsu_mmu_segment_index,
//  o_lsu_mmu_start, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates lsu_result_hold_r, lsu_hold_eff_addr_r and lsu_seg_hold_r.
//
//  Continuous assignments include o_lsu_mmu_start = lsu_mmu_start;
//  o_lsu_mmu_is_write = i_exu_mem_we; o_lsu_mmu_effective_address =
//  i_exu_mem_addr; o_lsu_mmu_segment_index = lsu_seg_index;
//  lsu_hold_addr_match = lsu_result_hold_r & (i_exu_mem_addr ==
//  lsu_hold_eff_addr_r) & (lsu_seg_req == lsu_seg_hold_r).
//
//  Hold the LSU/MMU result while the writeback path is stalled, then release
//  it once consumed.
//
//  Clocked updates include lsu_seg_hold_r <= lsu_seg_req; lsu_hold_eff_addr_r
//  <= i_exu_mem_addr.
//
//  The module instantiates exu_lsu_access_memory (u_mem).
//
//  Hold the LSU/MMU result while the writeback path is stalled, then release
//  it once consumed.
// ============================================================================

`include "openx86_defs.h.sv"

module exu_memory_control (
    input  logic              i_exu_data_io, // Execution unit data I/O
    input  logic              i_exu_lsu_seg_force, // Execution unit load/store unit segment force
    input  logic      [2: 0]  i_exu_lsu_seg_index, // Execution unit load/store unit segment index
    input  logic      [31: 0] i_exu_mem_addr, // Execution unit memory address
    input  logic              i_exu_mem_valid, // Indicates a valid execution unit memory transfer
    input  logic      [31: 0] i_exu_mem_wdata, // Execution unit memory write data
    input  logic              i_exu_mem_we, // Execution unit memory write enable
    input  logic      [31: 0] i_data_data_read, // Data read data
    input  logic              i_lsu_mmu_busy, // Indicates load/store unit MMU is busy
    input  logic              i_lsu_mmu_done, // Load/store unit MMU done
    input  logic              i_lsu_mmu_page_fault, // Load/store unit MMU page fault
    input  logic      [31: 0] i_lsu_mmu_physical_address, // Load/store unit MMU physical address
    input  logic              i_lsu_mmu_segment_fault, // Load/store unit MMU segment fault
    input  logic              i_pipe_mem_ready, // Indicates readiness for pipe memory
    input  micro_op_t         i_reg_uop, // Register micro-operation
    input  logic              i_reg_uop_is_misc, // Register micro-operation is misc
    output logic              o_mem_busy, // Indicates memory is busy
    output logic              o_mem_done, // Memory done
    output logic      [31: 0] o_mem_rdata, // Memory read data
    output logic      [31: 0] o_lsu_mmu_effective_address, // Load/store unit MMU effective address
    output logic              o_lsu_mmu_is_write, // Load/store unit MMU is write
    output logic      [2: 0]  o_lsu_mmu_segment_index, // Load/store unit MMU segment index
    output logic              o_lsu_mmu_start, // Load/store unit MMU start
    output logic      [31: 0] o_pipe_mem_addr, // Pipe memory address
    output logic              o_pipe_mem_valid, // Indicates a valid pipe memory transfer
    output logic      [31: 0] o_pipe_mem_wdata, // Pipe memory write data
    output logic              o_pipe_mem_we, // Pipe memory write enable
    input  logic              clk, // Module clock
    input  logic              rst_n // Active-low reset
);

    logic [31: 0]             lsu_hold_eff_addr_r;
    logic                     lsu_result_hold_r;
    logic [ 2: 0]             lsu_seg_hold_r;
    logic [ 2: 0]             lsu_seg_req;
    wire logic [31: 0]             mem_phys_addr = i_exu_data_io ? i_exu_mem_addr :
                                                                   i_lsu_mmu_physical_address;
    logic                     mem_start;

    // Requested segment for this EXU mem op (before hold override).
    // MOVS load (DS) → store (ES) often keeps the same SI/DI offset; matching on
    // offset alone would reuse the DS phys addr for the ES store and hang/corrupt.

    assign lsu_seg_req            = i_exu_lsu_seg_force ? i_exu_lsu_seg_index :
                         (((i_reg_uop.uop_opcode == `UOP_PUSH) && !i_reg_uop.uop_mem_access) |
                          ((i_reg_uop.uop_opcode == `UOP_POP) && !i_reg_uop.uop_mem_access) |
                          ((i_reg_uop.uop_opcode == `UOP_CALL) && !i_reg_uop.uop_mem_access) |
                          (i_reg_uop.uop_opcode == `UOP_RET)  |
                          ((i_reg_uop_is_misc) &
                           ((i_reg_uop.uop_immediate[ 7: 0] == `MISC_SUB_PUSH_SEG) |
                            (i_reg_uop.uop_immediate[ 7: 0] == `MISC_SUB_POP_SEG) |
                            (i_reg_uop.uop_immediate[ 7: 0] == `MISC_SUB_FAR_RET)))
                          ? `index_reg_seg__SS : i_reg_uop.uop_seg_index);
    wire logic                     lsu_hold_addr_match = lsu_result_hold_r &
                                    (i_exu_mem_addr == lsu_hold_eff_addr_r) &
                                    (lsu_seg_req == lsu_seg_hold_r);
    wire logic                     lsu_hold_addr_mismatch = lsu_result_hold_r &
                                    ((i_exu_mem_addr != lsu_hold_eff_addr_r) |
                                     (lsu_seg_req != lsu_seg_hold_r));

    wire logic                     lsu_mmu_start = i_exu_mem_valid & ~i_exu_data_io & ~i_lsu_mmu_busy &
                           ~i_lsu_mmu_done &
                           (~lsu_result_hold_r | lsu_hold_addr_mismatch);
    assign o_lsu_mmu_start             = lsu_mmu_start;
    assign o_lsu_mmu_is_write          = i_exu_mem_we;
    assign o_lsu_mmu_effective_address = i_exu_mem_addr;

    // Latch segment for the outstanding data access so a later uop (default DS)
    // cannot change LSU translation while CMP/LGDT still holds mem_valid.
    // A replacement request must present its new segment on the start cycle,
    // even while the previous translation result is still held.
    wire logic [ 2: 0]             lsu_seg_index = lsu_mmu_start                        ? lsu_seg_req    :
                                                   (i_lsu_mmu_busy | lsu_result_hold_r) ? lsu_seg_hold_r :
                                                                                          lsu_seg_req;
    assign o_lsu_mmu_segment_index = lsu_seg_index;

    assign mem_start     = i_exu_data_io ? i_exu_mem_valid :
                            (i_exu_mem_valid & lsu_hold_addr_match &
                             ~i_lsu_mmu_segment_fault & ~i_lsu_mmu_page_fault);

    // Functional block: Hold the LSU/MMU result while the writeback path is stalled, then release it once consumed.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            lsu_result_hold_r   <= 1'b0;
            lsu_hold_eff_addr_r <= 32'h0;
            lsu_seg_hold_r      <= 3'b0;
        end else begin
            if (lsu_mmu_start) begin
                lsu_seg_hold_r      <= lsu_seg_req;
                lsu_hold_eff_addr_r <= i_exu_mem_addr;
            end
            if (i_lsu_mmu_done) begin
                lsu_result_hold_r <= 1'b1;
            end else if (lsu_hold_addr_mismatch |
                         (mem_start & ~i_exu_data_io & ~o_mem_busy) |
                         // Keep translate hold until EXU drops the request; clearing on
                         // o_mem_done while i_exu_mem_valid is still high restarts LSU and
                         // re-fires lsu_access_memory (POP then increments ESP forever).
                         (o_mem_done & ~i_exu_mem_valid) |
                         (~i_exu_mem_valid & ~i_lsu_mmu_busy)) begin
                lsu_result_hold_r <= 1'b0;
            end
        end
    end
    exu_lsu_access_memory u_mem (
        .i_start     (mem_start),
        .i_is_store  (i_exu_mem_we),
        .i_addr      (mem_phys_addr),
        .i_wdata     (i_exu_mem_wdata),
        .o_rdata     (o_mem_rdata),
        .o_done      (o_mem_done),
        .o_busy      (o_mem_busy),
        .o_mem_valid (o_pipe_mem_valid),
        .o_mem_we    (o_pipe_mem_we),
        .o_mem_addr  (o_pipe_mem_addr),
        .o_mem_wdata (o_pipe_mem_wdata),
        .i_mem_rdata (i_data_data_read),
        .i_mem_ready (i_pipe_mem_ready),
        .clk         (clk),
        .rst_n       (rst_n)
    );

endmodule
