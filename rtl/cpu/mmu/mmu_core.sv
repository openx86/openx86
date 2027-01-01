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
//  File       : mmu_core.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Segmentation and paging MMU combining descriptor checks with two-level page
//  translation and segment/page fault reporting.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_valid, i_protected_mode,
//  i_virtual_8086_mode, i_segment_selector, i_segment_descriptor,
//  i_current_privilege_level, i_segment_index, among others.
//
//  The output interface includes o_ready, o_physical_address, o_segment_fault,
//  o_segment_not_present, o_stack_segment_fault, o_page_fault,
//  o_fault_present, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates mmu_state, o_ready, paging_valid, o_physical_address,
//  page_fault_r, seg_gp_fault_r, seg_np_fault_r, seg_ss_fault_r,
//  fault_present_r and fault_linear_r.
//
//  Selection logic uses case decoding on mmu_state.
//
//  Continuous assignments include o_segment_fault = seg_gp_fault_r;
//  o_segment_not_present = seg_np_fault_r; o_stack_segment_fault =
//  seg_ss_fault_r; o_page_fault = page_fault_r; o_fault_present =
//  fault_present_r.
//
//  MMU FSM: sequence segmentation and paging translation, latch fault details,
//  and present the physical address.
//
//  The mmu_state encoding declares STATE_IDLE, STATE_WAIT_PAGING and STATE_DONE.
//
//  Explicit mmu_state assignments include mmu_state = STATE_IDLE; mmu_state = STATE_DONE;
//  mmu_state = STATE_WAIT_PAGING.
//
//  Clocked updates include mmu_state <= STATE_IDLE; fault_linear_r <=
//  linear_address; mmu_state <= STATE_DONE; seg_np_fault_r <= seg_np_fault;
//  seg_ss_fault_r <= ~seg_np_fault & seg_ss_fault; seg_gp_fault_r <=
//  ~seg_np_fault & ~seg_ss_fault & seg_gp_fault.
//
//  The module instantiates segmentation_unit (segmentation_unit) and
//  paging_unit (paging_unit).
//
//  MMU FSM: sequence segmentation and paging translation, latch fault details,
//  and present the physical address.
//
//  State transitions include STATE_IDLE to STATE_DONE, STATE_WAIT_PAGING;
//  STATE_WAIT_PAGING to STATE_DONE; STATE_DONE to STATE_IDLE.
// ============================================================================

module mmu_core #(
    parameter bit P_READ_FROM_FETCH = 1'b0 // Read from fetch
) (
    // =========================
    // handshake with upstream address request
    // =========================
    input  logic               i_valid, // Indicates a valid transfer
    output logic               o_ready, // Indicates readiness for a transfer
    // =========================
    // address translation context (segment + paging inputs)
    // =========================
    input  logic               i_protected_mode, // Protected mode
    input  logic               i_virtual_8086_mode, // Virtual 8086 mode
    input  logic [5: 0][15: 0] i_segment_selector, // Segment selector
    input  logic [5: 0][63: 0] i_segment_descriptor, // Segment descriptor
    input  logic [1: 0]        i_current_privilege_level, // Current privilege level
    input  logic [2: 0]        i_segment_index, // Segment index
    input  logic [31: 0]       i_effective_address, // Effective address
    input  logic               i_write_enable, // Enables write
    input  logic               i_paging_enable, // Enables paging
    input  logic [31: 0]       i_page_directory_base, // Page directory base
    input  logic               i_tlb_invall, // TLB invalidate all
    input  logic               i_tlb_invlpg, // TLB invalidate page
    input  logic [31: 0]       i_tlb_invlpg_linear, // TLB invalidate page linear address
    output logic [31: 0]       o_physical_address, // Physical address
    output logic               o_segment_fault, // Segment fault
    output logic               o_segment_not_present, // Segment not present
    output logic               o_stack_segment_fault, // Stack segment fault
    output logic               o_page_fault, // Page fault
    output logic               o_fault_present, // Fault present
    output logic [31: 0]       o_fault_linear_address, // Fault linear address
    // =========================
    // bus for paging walks (two-level page table reads)
    // =========================
    output logic               o_bus_valid, // Indicates a valid bus transfer
    input  logic               i_bus_ready, // Indicates readiness for bus
    output logic               o_bus_write_enable, // Enables bus write
    output logic [31: 0]       o_bus_address, // Bus address
    input  logic [31: 0]       i_bus_data_read, // Bus read data
    output logic [31: 0]       o_bus_data_write, // Bus write data
    // =========================
    // clock and reset
    // =========================
    input  logic               clk, // Module clock
    input  logic               rst_n // Active-low reset
);

    logic [31: 0] linear_address;
    logic [31: 0] physical_address;

    logic         paging_valid;
    logic         paging_ready;
    logic         seg_np_fault;
    logic         seg_ss_fault;
    logic         seg_gp_fault;
    wire logic         seg_any_fault = seg_np_fault | seg_ss_fault | seg_gp_fault;
    logic         pg_fault;
    logic         pg_fault_present;
    logic [31: 0] pg_fault_linear;

    segmentation_unit #(
        .P_READ_FROM_FETCH (P_READ_FROM_FETCH)
    ) segmentation_unit (
        .i_protected_mode          (i_protected_mode),
        .i_virtual_8086_mode       (i_virtual_8086_mode),
        .i_segment_selector        (i_segment_selector),
        .i_segment_descriptor      (i_segment_descriptor),
        .i_current_privilege_level (i_current_privilege_level),
        .i_segment_index           (i_segment_index),
        .i_effective_address       (i_effective_address),
        .i_write_enable            (i_write_enable),
        .o_linear_address          (linear_address),
        .o_segment_not_present     (seg_np_fault),
        .o_stack_segment_fault     (seg_ss_fault),
        .o_segment_fault           (seg_gp_fault),
        .clk                       (clk),
        .rst_n                     (rst_n)
    );


    paging_unit paging_unit (
        .i_valid                (paging_valid),
        .o_ready                (paging_ready),
        .i_linear_address       (linear_address),
        .i_page_directory_base  (i_page_directory_base),
        .i_cpl                  (i_current_privilege_level),
        .i_is_write             (i_write_enable),
        .i_tlb_invall           (i_tlb_invall),
        .i_tlb_invlpg           (i_tlb_invlpg),
        .i_tlb_invlpg_linear    (i_tlb_invlpg_linear),
        .o_physical_address     (physical_address),
        .o_page_fault           (pg_fault),
        .o_fault_present        (pg_fault_present),
        .o_fault_linear_address (pg_fault_linear),
        .o_bus_valid            (o_bus_valid),
        .i_bus_ready            (i_bus_ready),
        .o_bus_write_enable     (o_bus_write_enable),
        .o_bus_address          (o_bus_address),
        .i_bus_data_read        (i_bus_data_read),
        .o_bus_data_write       (o_bus_data_write),
        .clk                    (clk),
        .rst_n                  (rst_n)
    );

    typedef enum logic [ 1: 0] {
        STATE_IDLE,
        STATE_WAIT_PAGING,
        STATE_DONE
    } mmu_state_t;

    mmu_state_t mmu_state;

    logic         page_fault_r;
    logic         seg_gp_fault_r;
    logic         seg_np_fault_r;
    logic         seg_ss_fault_r;
    logic         fault_present_r;
    logic [31: 0] fault_linear_r;

    assign o_segment_fault        = seg_gp_fault_r;
    assign o_segment_not_present  = seg_np_fault_r;
    assign o_stack_segment_fault  = seg_ss_fault_r;
    assign o_page_fault           = page_fault_r;
    assign o_fault_present        = fault_present_r;
    assign o_fault_linear_address = fault_linear_r;

    // Functional block: MMU FSM: sequence segmentation and paging translation, latch fault details, and present the physical address.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            mmu_state              <= STATE_IDLE;
            o_ready            <= 1'b0;
            paging_valid       <= 1'b0;
            o_physical_address <= 32'h0;
            page_fault_r       <= 1'b0;
            seg_gp_fault_r     <= 1'b0;
            seg_np_fault_r     <= 1'b0;
            seg_ss_fault_r     <= 1'b0;
            fault_present_r    <= 1'b0;
            fault_linear_r     <= 32'h0;
        end else begin
            o_ready      <= 1'b0;
            paging_valid <= 1'b0;

            unique case (mmu_state)
                STATE_IDLE: begin
                    if (i_valid) begin
                        page_fault_r    <= 1'b0;
                        seg_gp_fault_r  <= 1'b0;
                        seg_np_fault_r  <= 1'b0;
                        seg_ss_fault_r  <= 1'b0;
                        fault_linear_r  <= linear_address;
                        if (seg_any_fault) begin
                            mmu_state           <= STATE_DONE;
                            o_ready         <= 1'b1;
                            seg_np_fault_r  <= seg_np_fault;
                            seg_ss_fault_r  <= ~seg_np_fault & seg_ss_fault;
                            seg_gp_fault_r  <= ~seg_np_fault & ~seg_ss_fault &
                                               seg_gp_fault;
                            fault_linear_r  <= i_effective_address;
                        end else if (i_paging_enable) begin
                            mmu_state        <= STATE_WAIT_PAGING;
                            paging_valid <= 1'b1;
                        end else begin
                            mmu_state              <= STATE_DONE;
                            o_ready            <= 1'b1;
                            o_physical_address <= linear_address;
                        end
                    end
                end
                STATE_WAIT_PAGING: begin
                    paging_valid <= 1'b1;
                    if (paging_ready) begin
                        mmu_state   <= STATE_DONE;
                        o_ready <= 1'b1;
                        if (pg_fault) begin
                            page_fault_r    <= 1'b1;
                            fault_present_r <= pg_fault_present;
                            fault_linear_r  <= pg_fault_linear;
                        end else begin
                            o_physical_address <= physical_address;
                        end
                    end
                end
                STATE_DONE: begin
                    mmu_state <= STATE_IDLE;
                end
                default: mmu_state <= STATE_IDLE;
            endcase
        end
    end

endmodule
