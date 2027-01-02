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
//  File       : tlb_simple.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  The fully associative lookup compares the linear page tag against all valid
//  entries. A matching entry supplies the physical page base and cached
//  read/write and user/supervisor permissions. The hit indication is qualified
//  by i_lookup_valid.
// ----------------------------------------------------------------------------
//  Description:
//  On each rising clock edge, the active-low asynchronous reset clears entries
//  and the replacement pointer. Invalidation has priority over fill, with
//  i_invall clearing all valid bits and i_invlpg clearing matching tags. A
//  fill updates an existing matching slot or uses the round-robin victim. The
//  victim pointer advances only for a new tag.
//
//  Clocked updates include tag_r[fill_slot] <= fill_tag; phys_r[fill_slot] <=
//  i_fill_phys_page[31: 12]; rw_r[fill_slot] <= i_fill_rw; us_r[fill_slot] <=
//  i_fill_us.
//
//  Search the TLB for the lookup and fill tags, returning hit data,
//  permissions, and the victim slot.
//
//  Update TLB entries on fill/invalidate and advance the round-robin
//  replacement pointer.
// ============================================================================

`include "openx86_defs.h.sv"

module tlb_simple #(
    parameter int P_ENTRIES = 4 // Number of TLB entries
) (
    input  logic         i_lookup_valid, // Indicates a valid lookup transfer
    input  logic [31: 0] i_lookup_linear, // Lookup linear address
    output logic         o_hit, // Indicates a valid lookup matched a TLB entry
    output logic [31: 0] o_phys_page_base, // Physical page base
    output logic         o_hit_rw, // Read/write permission of the matching entry
    output logic         o_hit_us, // User/supervisor permission of the matching entry
    input  logic         i_fill_valid, // Indicates a valid fill transfer
    input  logic [31: 0] i_fill_linear, // Fill linear address
    input  logic [31: 0] i_fill_phys_page, // Fill physical page
    input  logic         i_fill_rw, // Fill read/write
    input  logic         i_fill_us, // Fill user/supervisor
    input  logic         i_invall, // Invalidates all TLB entries
    input  logic         i_invlpg, // Invalidates the specified linear page
    input  logic [31: 0] i_invlpg_linear, // Linear address of the page to invalidate
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    localparam int LP_VICTIM_W = (P_ENTRIES > 1) ? $clog2(P_ENTRIES) : 1; // Width of the replacement index in bits

    logic         valid_r  [0: P_ENTRIES - 1];
    logic         rw_r     [0: P_ENTRIES - 1];
    logic         us_r     [0: P_ENTRIES - 1];
    logic [19: 0] tag_r    [0: P_ENTRIES - 1];
    logic [19: 0] phys_r   [0: P_ENTRIES - 1];
    logic [LP_VICTIM_W - 1: 0] victim_r;
    wire logic [19: 0] lookup_tag = i_lookup_linear[31: 12];
    wire logic [19: 0] fill_tag = i_fill_linear[31: 12];
    wire logic [19: 0] inv_tag = i_invlpg_linear[31: 12];
    logic         hit_comb;
    logic [31: 0] hit_phys;
    logic         hit_rw_comb;
    logic         hit_us_comb;
    logic         fill_hit;
    logic [LP_VICTIM_W - 1: 0] fill_slot;


    // Functional block: Search the TLB for the lookup and fill tags, returning hit data, permissions, and the victim slot.
    always_comb begin
        hit_comb    = 1'b0;
        hit_phys    = 32'h0;
        hit_rw_comb = 1'b0;
        hit_us_comb = 1'b0;
        fill_hit    = 1'b0;
        fill_slot   = victim_r;
        for (int i = 0; i < P_ENTRIES; i++) begin
            if (valid_r[i] && (tag_r[i] == lookup_tag)) begin
                hit_comb    = 1'b1;
                hit_phys    = {phys_r[i], 12'h0};
                hit_rw_comb = rw_r[i];
                hit_us_comb = us_r[i];
            end
            if (valid_r[i] && (tag_r[i] == fill_tag)) begin
                fill_hit  = 1'b1;
                fill_slot = LP_VICTIM_W'(i);
            end
        end
    end

    assign o_hit            = i_lookup_valid & hit_comb;
    assign o_phys_page_base = hit_phys;
    assign o_hit_rw         = hit_rw_comb;
    assign o_hit_us         = hit_us_comb;

    // Functional block: Update TLB entries on fill/invalidate and advance the round-robin replacement pointer.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            for (int i = 0; i < P_ENTRIES; i++) begin
                valid_r[i] <= 1'b0;
                rw_r[i]    <= 1'b0;
                us_r[i]    <= 1'b0;
                tag_r[i]   <= 20'h0;
                phys_r[i]  <= 20'h0;
            end
            victim_r <= '0;
        end else begin
            if (i_invall) begin
                for (int i = 0; i < P_ENTRIES; i++)
                    valid_r[i] <= 1'b0;
            end else if (i_invlpg) begin
                for (int i = 0; i < P_ENTRIES; i++) begin
                    if (valid_r[i] && (tag_r[i] == inv_tag))
                        valid_r[i] <= 1'b0;
                end
            end else if (i_fill_valid) begin
                valid_r[fill_slot] <= 1'b1;
                tag_r[fill_slot]   <= fill_tag;
                phys_r[fill_slot]  <= i_fill_phys_page[31: 12];
                rw_r[fill_slot]    <= i_fill_rw;
                us_r[fill_slot]    <= i_fill_us;
                if (~fill_hit)
                    victim_r <= (victim_r == LP_VICTIM_W'(P_ENTRIES - 1)) ?
                                '0 : (victim_r + LP_VICTIM_W'(1));
            end
        end
    end

endmodule
