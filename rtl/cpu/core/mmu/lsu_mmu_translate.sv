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
//  File       : lsu_mmu_translate.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Load/store-unit MMU translation front-end that resolves segment and paging
//  translation for data accesses.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_start, i_is_write, i_effective_address,
//  i_segment_index, i_protected_mode, i_virtual_8086_mode, i_segment_selector,
//  among others.
//
//  The output interface includes o_done, o_busy, o_physical_address,
//  o_segment_fault, o_segment_not_present, o_stack_segment_fault,
//  o_page_fault, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates active_r, latched_is_write, latched_eff_addr and
//  latched_seg_index.
//
//  Continuous assignments include o_busy = active_r & ~o_done; o_done =
//  active_r & mmu_ready; mmu_valid = active_r; unused_lsu_mmu = mmu_bus_we ^
//  mmu_bus_wdata[0].
//
//  Latch an MMU translation request and its attributes, clearing the active
//  flag on completion.
//
//  Clocked updates include latched_is_write <= i_is_write; latched_eff_addr <=
//  i_effective_address; latched_seg_index <= i_segment_index.
//
//  The module instantiates mmu_core (u_lsu_mmu).
//
//  Latch an MMU translation request and its attributes, clearing the active
//  flag on completion.
// ============================================================================

`include "openx86_defs.h.sv"

module lsu_mmu_translate (
    input  logic               i_start, // Start
    input  logic               i_is_write, // Indicates whether write
    input  logic [31: 0]       i_effective_address, // Effective address
    input  logic [2: 0]        i_segment_index, // Segment index
    input  logic               i_protected_mode, // Protected mode
    input  logic               i_virtual_8086_mode, // Virtual 8086 mode
    input  logic [5: 0][15: 0] i_segment_selector, // Segment selector
    input  logic [5: 0][63: 0] i_segment_descriptor, // Segment descriptor
    input  logic [1: 0]        i_cpl, // Current privilege level
    input  logic               i_paging_enable, // Enables paging
    input  logic [31: 0]       i_page_directory_base, // Page directory base
    input  logic               i_tlb_invall, // TLB invalidate all
    input  logic               i_tlb_invlpg, // TLB invalidate page
    input  logic [31: 0]       i_tlb_invlpg_linear, // TLB invalidate page linear address
    output logic               o_done, // Done
    output logic               o_busy, // Indicates the module is busy
    output logic [31: 0]       o_physical_address, // Physical address
    output logic               o_segment_fault, // Segment fault
    output logic               o_segment_not_present, // Segment not present
    output logic               o_stack_segment_fault, // Stack segment fault
    output logic               o_page_fault, // Page fault
    output logic               o_fault_present, // Fault present
    output logic [31: 0]       o_fault_linear_address, // Fault linear address
    output logic               o_mmu_bus_valid, // Indicates a valid MMU bus transfer
    input  logic               i_mmu_bus_ready, // Indicates readiness for MMU bus
    output logic [31: 0]       o_mmu_bus_addr, // MMU bus address
    input  logic [31: 0]       i_mmu_bus_rdata, // MMU bus read data
    input  logic               clk, // Module clock
    input  logic               rst_n // Active-low reset
);

    logic         mmu_valid;
    logic         mmu_ready;
    logic         mmu_bus_we;
    logic [31: 0] mmu_bus_wdata;
    logic         active_r;
    // Latch translate request: EXU may retire / change reg_uop while LSU is busy.
    logic         latched_is_write;
    logic [31: 0] latched_eff_addr;
    logic [ 2: 0] latched_seg_index;

    mmu_core #(
        .P_READ_FROM_FETCH (1'b0)
    ) u_lsu_mmu (
        .i_valid                   (mmu_valid),
        .o_ready                   (mmu_ready),
        .i_protected_mode          (i_protected_mode),
        .i_virtual_8086_mode       (i_virtual_8086_mode),
        .i_segment_selector        (i_segment_selector),
        .i_segment_descriptor      (i_segment_descriptor),
        .i_current_privilege_level (i_cpl),
        .i_segment_index           (latched_seg_index),
        .i_effective_address       (latched_eff_addr),
        .i_write_enable            (latched_is_write),
        .i_paging_enable           (i_paging_enable),
        .i_page_directory_base     (i_page_directory_base),
        .i_tlb_invall              (i_tlb_invall),
        .i_tlb_invlpg              (i_tlb_invlpg),
        .i_tlb_invlpg_linear       (i_tlb_invlpg_linear),
        .o_physical_address        (o_physical_address),
        .o_segment_fault           (o_segment_fault),
        .o_segment_not_present     (o_segment_not_present),
        .o_stack_segment_fault     (o_stack_segment_fault),
        .o_page_fault              (o_page_fault),
        .o_fault_present           (o_fault_present),
        .o_fault_linear_address    (o_fault_linear_address),
        .o_bus_valid               (o_mmu_bus_valid),
        .i_bus_ready               (i_mmu_bus_ready),
        .o_bus_write_enable        (mmu_bus_we),
        .o_bus_address             (o_mmu_bus_addr),
        .i_bus_data_read           (i_mmu_bus_rdata),
        .o_bus_data_write          (mmu_bus_wdata),
        .clk                       (clk),
        .rst_n                     (rst_n)
    );

    assign mmu_valid = active_r;
    assign o_busy    = active_r & ~o_done;
    assign o_done    = active_r & mmu_ready;

    // Functional block: Latch an MMU translation request and its attributes, clearing the active flag on completion.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            active_r          <= 1'b0;
            latched_is_write  <= 1'b0;
            latched_eff_addr  <= 32'h0;
            latched_seg_index <= 3'b0;
        end else begin
            if (i_start && ~active_r) begin
                active_r          <= 1'b1;
                latched_is_write  <= i_is_write;
                latched_eff_addr  <= i_effective_address;
                latched_seg_index <= i_segment_index;
            end else if (o_done) begin
                active_r <= 1'b0;
            end
        end
    end

    wire logic unused_lsu_mmu = mmu_bus_we ^ mmu_bus_wdata[0];

endmodule
