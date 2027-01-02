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
//  File       : mmu_subsystem.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 19:08:29 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Independent IFU and LSU address translation with a shared page-walk bus.
// ----------------------------------------------------------------------------
//  Description:
//  The IFU and LSU use the same architectural context but retain individual
//  translation state and TLBs. Page walks are arbitrated without preemption.
//  CR0/CR3 writes invalidate both TLBs; an extra CR3 cycle covers the
//  registered page-directory update. INVLPG invalidates one linear page.
// ============================================================================

`include "openx86_defs.h.sv"

module mmu_subsystem (
    input  logic               i_protected_mode, // Protected mode
    input  logic               i_virtual_8086_mode, // Virtual 8086 mode
    input  logic [15: 0]       i_seg_es_selector, // Segment es selector
    input  logic [15: 0]       i_seg_cs_selector, // Segment chip select selector
    input  logic [15: 0]       i_seg_ss_selector, // Segment ss selector
    input  logic [15: 0]       i_seg_ds_selector, // Segment ds selector
    input  logic [15: 0]       i_seg_fs_selector, // Segment fs selector
    input  logic [15: 0]       i_seg_gs_selector, // Segment gs selector
    input  logic [63: 0]       i_seg_es_descriptor, // Segment es descriptor
    input  logic [63: 0]       i_seg_cs_descriptor, // Segment chip select descriptor
    input  logic [63: 0]       i_seg_ss_descriptor, // Segment ss descriptor
    input  logic [63: 0]       i_seg_ds_descriptor, // Segment ds descriptor
    input  logic [63: 0]       i_seg_fs_descriptor, // Segment fs descriptor
    input  logic [63: 0]       i_seg_gs_descriptor, // Segment gs descriptor
    input  logic [1: 0]        i_cpl, // Current privilege level
    input  logic               i_paging_enable, // Enables paging
    input  logic [31: 0]       i_page_directory_base, // Page directory base
    input  logic               i_cr0_write_enable, // Enables CR0 write
    input  logic               i_cr3_write_enable, // Enables CR3 write
    input  logic               i_tlb_invlpg, // TLB invalidate page
    input  logic [31: 0]       i_tlb_invlpg_linear, // TLB invalidate page linear address
    input  logic               i_ifu_valid, // Indicates a valid instruction fetch unit transfer
    input  logic [31: 0]       i_ifu_effective_address, // Instruction fetch unit effective address
    output logic               o_ifu_ready, // Indicates readiness for instruction fetch unit
    output logic [31: 0]       o_ifu_physical_address, // Instruction fetch unit physical address
    output logic               o_ifu_segment_fault, // Instruction fetch unit segment fault
    output logic               o_ifu_segment_not_present, // Instruction fetch unit segment not present
    output logic               o_ifu_stack_segment_fault, // Instruction fetch unit stack segment fault
    output logic               o_ifu_page_fault, // Instruction fetch unit page fault
    output logic               o_ifu_fault_present, // Instruction fetch unit fault present
    output logic [31: 0]       o_ifu_fault_linear_address, // Instruction fetch unit fault linear address
    input  logic               i_lsu_start, // Load/store unit start
    input  logic               i_lsu_is_write, // Load/store unit is write
    input  logic [31: 0]       i_lsu_effective_address, // Load/store unit effective address
    input  logic [2: 0]        i_lsu_segment_index, // Load/store unit segment index
    output logic               o_lsu_done, // Load/store unit done
    output logic               o_lsu_busy, // Indicates load/store unit is busy
    output logic [31: 0]       o_lsu_physical_address, // Load/store unit physical address
    output logic               o_lsu_segment_fault, // Load/store unit segment fault
    output logic               o_lsu_segment_not_present, // Load/store unit segment not present
    output logic               o_lsu_stack_segment_fault, // Load/store unit stack segment fault
    output logic               o_lsu_page_fault, // Load/store unit page fault
    output logic               o_lsu_fault_present, // Load/store unit fault present
    output logic [31: 0]       o_lsu_fault_linear_address, // Load/store unit fault linear address
    output logic               o_mmu_valid, // Indicates a valid MMU transfer
    input  logic               i_mmu_ready, // Indicates readiness for MMU
    output logic [31: 0]       o_mmu_address, // MMU address
    input  logic [31: 0]       i_mmu_data_read, // MMU read data
    input  logic               clk, // Module clock
    input  logic               rst_n // Active-low reset
);

    logic [5: 0][15: 0] segment_selector;
    logic [5: 0][63: 0] segment_descriptor;

    assign segment_selector[`sreg_index_ES] = i_seg_es_selector;
    assign segment_selector[`sreg_index_CS] = i_seg_cs_selector;
    assign segment_selector[`sreg_index_SS] = i_seg_ss_selector;
    assign segment_selector[`sreg_index_DS] = i_seg_ds_selector;
    assign segment_selector[`sreg_index_FS] = i_seg_fs_selector;
    assign segment_selector[`sreg_index_GS] = i_seg_gs_selector;

    assign segment_descriptor[`sreg_index_ES] = i_seg_es_descriptor;
    assign segment_descriptor[`sreg_index_CS] = i_seg_cs_descriptor;
    assign segment_descriptor[`sreg_index_SS] = i_seg_ss_descriptor;
    assign segment_descriptor[`sreg_index_DS] = i_seg_ds_descriptor;
    assign segment_descriptor[`sreg_index_FS] = i_seg_fs_descriptor;
    assign segment_descriptor[`sreg_index_GS] = i_seg_gs_descriptor;

    logic         ifu_mmu_bus_valid;
    logic         ifu_mmu_bus_ready;
    logic [31: 0] ifu_mmu_bus_addr;
    logic         lsu_mmu_bus_valid;
    logic         lsu_mmu_bus_ready;
    logic [31: 0] lsu_mmu_bus_addr;
    logic         cr3_flush_pulse;
    wire logic         tlb_flush_all = i_cr3_write_enable | cr3_flush_pulse |
                           i_cr0_write_enable;

    mmu_core #(
        .P_READ_FROM_FETCH (1'b1)
    ) u_ifu_mmu (
        .i_valid                   (i_ifu_valid),
        .o_ready                   (o_ifu_ready),
        .i_protected_mode          (i_protected_mode),
        .i_virtual_8086_mode       (i_virtual_8086_mode),
        .i_segment_selector        (segment_selector),
        .i_segment_descriptor      (segment_descriptor),
        .i_current_privilege_level (i_cpl),
        .i_segment_index           (`sreg_index_CS),
        .i_effective_address       (i_ifu_effective_address),
        .i_write_enable            (1'b0),
        .i_paging_enable           (i_paging_enable),
        .i_page_directory_base     (i_page_directory_base),
        .i_tlb_invall              (tlb_flush_all),
        .i_tlb_invlpg              (i_tlb_invlpg),
        .i_tlb_invlpg_linear       (i_tlb_invlpg_linear),
        .o_physical_address        (o_ifu_physical_address),
        .o_segment_fault           (o_ifu_segment_fault),
        .o_segment_not_present     (o_ifu_segment_not_present),
        .o_stack_segment_fault     (o_ifu_stack_segment_fault),
        .o_page_fault              (o_ifu_page_fault),
        .o_fault_present           (o_ifu_fault_present),
        .o_fault_linear_address    (o_ifu_fault_linear_address),
        .o_bus_valid               (ifu_mmu_bus_valid),
        .i_bus_ready               (ifu_mmu_bus_ready),
        .o_bus_write_enable        (),
        .o_bus_address             (ifu_mmu_bus_addr),
        .i_bus_data_read           (i_mmu_data_read),
        .o_bus_data_write          (),
        .clk                       (clk),
        .rst_n                     (rst_n)
    );

    lsu_mmu_translate u_lsu_mmu (
        .i_start                (i_lsu_start),
        .i_is_write             (i_lsu_is_write),
        .i_effective_address    (i_lsu_effective_address),
        .i_segment_index        (i_lsu_segment_index),
        .i_protected_mode       (i_protected_mode),
        .i_virtual_8086_mode    (i_virtual_8086_mode),
        .i_segment_selector     (segment_selector),
        .i_segment_descriptor   (segment_descriptor),
        .i_cpl                  (i_cpl),
        .i_paging_enable        (i_paging_enable),
        .i_page_directory_base  (i_page_directory_base),
        .i_tlb_invall           (tlb_flush_all),
        .i_tlb_invlpg           (i_tlb_invlpg),
        .i_tlb_invlpg_linear    (i_tlb_invlpg_linear),
        .o_done                 (o_lsu_done),
        .o_busy                 (o_lsu_busy),
        .o_physical_address     (o_lsu_physical_address),
        .o_segment_fault        (o_lsu_segment_fault),
        .o_segment_not_present  (o_lsu_segment_not_present),
        .o_stack_segment_fault  (o_lsu_stack_segment_fault),
        .o_page_fault           (o_lsu_page_fault),
        .o_fault_present        (o_lsu_fault_present),
        .o_fault_linear_address (o_lsu_fault_linear_address),
        .o_mmu_bus_valid        (lsu_mmu_bus_valid),
        .i_mmu_bus_ready        (lsu_mmu_bus_ready),
        .o_mmu_bus_addr         (lsu_mmu_bus_addr),
        .i_mmu_bus_rdata        (i_mmu_data_read),
        .clk                    (clk),
        .rst_n                  (rst_n)
    );

    mmu_bus_arbiter u_mmu_arb (
        .i_ifu_valid   (ifu_mmu_bus_valid),
        .o_ifu_ready   (ifu_mmu_bus_ready),
        .i_ifu_address (ifu_mmu_bus_addr),
        .i_lsu_valid   (lsu_mmu_bus_valid),
        .o_lsu_ready   (lsu_mmu_bus_ready),
        .i_lsu_address (lsu_mmu_bus_addr),
        .o_mmu_valid   (o_mmu_valid),
        .i_mmu_ready   (i_mmu_ready),
        .o_mmu_address (o_mmu_address),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    always_ff @(posedge clk or negedge rst_n) begin : ff_cr3_flush
        if (~rst_n) begin
            cr3_flush_pulse <= 1'b0;
        end else begin
            cr3_flush_pulse <= i_cr3_write_enable;
        end
    end

    // MOV CR3 reload or any CR0 write invalidates all TLB entries.
endmodule
