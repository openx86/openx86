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
//  File       : paging_unit.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Two-level 32-bit paging unit with combined PDE/PTE R/W and U/S checks, TLB
//  fill with cached access rights and page-fault generation.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_valid, i_linear_address,
//  i_page_directory_base, i_cpl, i_is_write, i_tlb_invall, i_tlb_invlpg, among
//  others.
//
//  The output interface includes o_ready, o_physical_address, o_page_fault,
//  o_fault_present, o_fault_linear_address, o_bus_valid, o_bus_write_enable,
//  among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates i_valid_r.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates paging_state, o_ready, pte_entry_r, pte_read_addr_r,
//  pte_addr_armed_r, pde_rw_r, pde_us_r, latched_linear_address, latched_cpl,
//  latched_is_write, among others.
//
//  Selection logic uses case decoding on paging_state.
//
//  Continuous assignments include page_directory_index =
//  latched_linear_address[31: 22]; page_table_index =
//  latched_linear_address[21: 12]; page_frame_offset =
//  latched_linear_address[11: 0]; page_directory_offset =
//  i_page_directory_base + (32'(page_directory_index) << 2); i_valid_rise =
//  i_valid & ~i_valid_r.
//
//  Helper functions used by the module include frame_base.
//
//  Drive page-table walk bus requests and the translated physical address for
//  the current walk paging_state.
//
//  Page-table walk FSM: read PDE/PTE entries, check protection, and fill the
//  TLB with the resolved mapping.
//
//  The paging_state encoding declares STATE_IDLE, STATE_READ_PDE and STATE_READ_PTE.
//
//  Explicit paging_state assignments include paging_state = STATE_IDLE; paging_state =
//  STATE_READ_PDE; paging_state = STATE_READ_PTE.
//
//  Clocked updates include i_valid_r <= i_valid; paging_state <= STATE_IDLE;
//  latched_linear_address <= i_linear_address; latched_cpl <= i_cpl;
//  latched_is_write <= i_is_write; tlb_phys_latched_r <= tlb_phys_page.
//
//  The module instantiates tlb_simple (u_tlb).
//
//  Drive page-table walk bus requests and the translated physical address for
//  the current walk paging_state.
//
//  Page-table walk FSM: read PDE/PTE entries, check protection, and fill the
//  TLB with the resolved mapping.
//
//  State transitions include STATE_IDLE to STATE_IDLE, STATE_READ_PDE;
//  STATE_READ_PDE to STATE_IDLE, STATE_READ_PTE; STATE_READ_PTE to STATE_IDLE.
// ============================================================================

`include "openx86_defs.h.sv"

module paging_unit (
    input  logic         i_valid, // Indicates a valid transfer
    output logic         o_ready, // Indicates readiness for a transfer
    input  logic [31: 0] i_linear_address, // Linear address
    input  logic [31: 0] i_page_directory_base, // Page directory base
    input  logic [1: 0]  i_cpl, // Current privilege level
    input  logic         i_is_write, // Indicates whether write
    input  logic         i_tlb_invall, // TLB invalidate all
    input  logic         i_tlb_invlpg, // TLB invalidate page
    input  logic [31: 0] i_tlb_invlpg_linear, // TLB invalidate page linear address
    output logic [31: 0] o_physical_address, // Physical address
    output logic         o_page_fault, // Page fault
    output logic         o_fault_present, // Fault present
    output logic [31: 0] o_fault_linear_address, // Fault linear address
    output logic         o_bus_valid, // Indicates a valid bus transfer
    input  logic         i_bus_ready, // Indicates readiness for bus
    output logic         o_bus_write_enable, // Enables bus write
    output logic [31: 0] o_bus_address, // Bus address
    input  logic [31: 0] i_bus_data_read, // Bus read data
    output logic [31: 0] o_bus_data_write, // Bus write data
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    logic  [ 9: 0] page_directory_index;
    wire logic  [31: 0] page_directory_offset = i_page_directory_base +
                                   (32'(page_directory_index) << 2);
    logic  [31: 0] latched_linear_address;

    assign page_directory_index  = latched_linear_address[31: 22];
    wire logic  [ 9: 0] page_table_index = latched_linear_address[21: 12];
    wire logic  [11: 0] page_frame_offset = latched_linear_address[11: 0];

    function automatic logic [31: 0] frame_base(input logic [31: 0] entry);
        return {entry[31: 12], 12'h0};
    endfunction

    typedef enum logic [ 1: 0] {
        STATE_IDLE,
        STATE_READ_PDE,
        STATE_READ_PTE
    } paging_state_t;

    paging_state_t paging_state;
    logic [31: 0] pte_entry_r;
    logic [31: 0] pte_read_addr_r;
    logic         pte_addr_armed_r;
    logic         pde_rw_r;
    logic         pde_us_r;
    logic         fault_r;
    logic         fault_present_r;
    logic         i_valid_r;
    wire logic         i_valid_rise = i_valid & ~i_valid_r;
    logic [ 1: 0] latched_cpl;
    logic         latched_is_write;
    wire logic         tlb_lookup_valid = i_valid_rise;
    logic         tlb_hit;
    logic [31: 0] tlb_phys_page;
    logic         tlb_hit_rw;
    logic         tlb_hit_us;
    logic         tlb_fill_valid;
    logic [31: 0] tlb_fill_linear;
    logic [31: 0] tlb_fill_phys;
    logic         tlb_fill_rw;
    logic         tlb_fill_us;
    logic         tlb_hit_done_r;
    logic [31: 0] tlb_phys_latched_r;
    wire logic         pte_rw_effective = pde_rw_r & i_bus_data_read[`PTE_BIT_RW];
    wire logic         pte_us_effective = pde_us_r & i_bus_data_read[`PTE_BIT_US];


    tlb_simple u_tlb (
        .i_lookup_valid   (tlb_lookup_valid),
        .i_lookup_linear  (i_linear_address),
        .o_hit            (tlb_hit),
        .o_phys_page_base (tlb_phys_page),
        .o_hit_rw         (tlb_hit_rw),
        .o_hit_us         (tlb_hit_us),
        .i_fill_valid     (tlb_fill_valid),
        .i_fill_linear    (tlb_fill_linear),
        .i_fill_phys_page (tlb_fill_phys),
        .i_fill_rw        (tlb_fill_rw),
        .i_fill_us        (tlb_fill_us),
        .i_invall         (i_tlb_invall),
        .i_invlpg         (i_tlb_invlpg),
        .i_invlpg_linear  (i_tlb_invlpg_linear),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            i_valid_r <= 1'b0;
        end else begin
            i_valid_r <= i_valid;
        end
    end

    // Functional block: Drive page-table walk bus requests and the translated physical address for the current walk paging_state.
    always_comb begin
        o_physical_address     = tlb_hit_done_r ?
                                 (tlb_phys_latched_r + 32'(page_frame_offset)) :
                                 (frame_base(pte_entry_r) + 32'(page_frame_offset));
        o_fault_linear_address = latched_linear_address;
        o_page_fault           = fault_r;
        o_fault_present        = fault_present_r;
        o_bus_write_enable     = 1'b0;
        o_bus_data_write       = 32'h0;
        unique case (paging_state)
            STATE_READ_PDE: begin
                o_bus_valid   = 1'b1;
                o_bus_address = page_directory_offset;
            end
            STATE_READ_PTE: begin
                o_bus_valid   = pte_addr_armed_r;
                o_bus_address = pte_read_addr_r;
            end
            default: begin
                o_bus_valid   = 1'b0;
                o_bus_address = 32'h0;
            end
        endcase
    end

    // Functional block: Page-table walk FSM: read PDE/PTE entries, check protection, and fill the TLB with the resolved mapping.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            paging_state                  <= STATE_IDLE;
            o_ready                <= 1'b0;
            pte_entry_r            <= 32'h0;
            pte_read_addr_r        <= 32'h0;
            pte_addr_armed_r       <= 1'b0;
            pde_rw_r               <= 1'b0;
            pde_us_r               <= 1'b0;
            latched_linear_address <= 32'h0;
            latched_cpl            <= 2'b00;
            latched_is_write       <= 1'b0;
            fault_r                <= 1'b0;
            fault_present_r        <= 1'b0;
            tlb_fill_valid         <= 1'b0;
            tlb_fill_linear        <= 32'h0;
            tlb_fill_phys          <= 32'h0;
            tlb_fill_rw            <= 1'b0;
            tlb_fill_us            <= 1'b0;
            tlb_hit_done_r         <= 1'b0;
            tlb_phys_latched_r     <= 32'h0;
        end else begin
            o_ready        <= 1'b0;
            tlb_fill_valid <= 1'b0;
            tlb_hit_done_r <= 1'b0;
            unique case (paging_state)
                STATE_IDLE: begin
                    if (i_valid_rise) begin
                        fault_r                <= 1'b0;
                        fault_present_r        <= 1'b0;
                        latched_linear_address <= i_linear_address;
                        latched_cpl            <= i_cpl;
                        latched_is_write       <= i_is_write;
                        pte_addr_armed_r       <= 1'b0;
                        if (tlb_hit) begin
                            if ((i_is_write & ~tlb_hit_rw) |
                                ((i_cpl == 2'b11) & ~tlb_hit_us)) begin
                                fault_r         <= 1'b1;
                                fault_present_r <= 1'b1;
                            end else begin
                                tlb_hit_done_r     <= 1'b1;
                                tlb_phys_latched_r <= tlb_phys_page;
                            end
                            o_ready <= 1'b1;
                            paging_state   <= STATE_IDLE;
                        end else begin
                            paging_state <= STATE_READ_PDE;
                        end
                    end
                end
                STATE_READ_PDE: begin
                    if (i_bus_ready) begin
                        if (~i_bus_data_read[`PTE_BIT_P]) begin
                            paging_state           <= STATE_IDLE;
                            o_ready         <= 1'b1;
                            fault_r         <= 1'b1;
                            fault_present_r <= 1'b0;
                        end else begin
                            pde_rw_r         <= i_bus_data_read[`PTE_BIT_RW];
                            pde_us_r         <= i_bus_data_read[`PTE_BIT_US];
                            pte_read_addr_r  <= frame_base(i_bus_data_read) +
                                (32'(latched_linear_address[21: 12]) << 2);
                            pte_addr_armed_r <= 1'b0;
                            paging_state            <= STATE_READ_PTE;
                        end
                    end
                end
                STATE_READ_PTE: begin
                    if (~pte_addr_armed_r) begin
                        pte_addr_armed_r <= 1'b1;
                    end else if (i_bus_ready) begin
                        paging_state       <= STATE_IDLE;
                        o_ready     <= 1'b1;
                        pte_entry_r <= i_bus_data_read;
                        if (~i_bus_data_read[`PTE_BIT_P]) begin
                            fault_r         <= 1'b1;
                            fault_present_r <= 1'b0;
                        end else if ((latched_is_write & ~pte_rw_effective) |
                                     ((latched_cpl == 2'b11) & ~pte_us_effective)) begin
                            fault_r         <= 1'b1;
                            fault_present_r <= 1'b1;
                        end else begin
                            fault_r         <= 1'b0;
                            fault_present_r <= 1'b0;
                            tlb_fill_valid  <= 1'b1;
                            tlb_fill_linear <= latched_linear_address;
                            tlb_fill_phys   <= frame_base(i_bus_data_read);
                            tlb_fill_rw     <= pte_rw_effective;
                            tlb_fill_us     <= pte_us_effective;
                        end
                    end
                end
                default: paging_state <= STATE_IDLE;
            endcase
        end
    end

endmodule
