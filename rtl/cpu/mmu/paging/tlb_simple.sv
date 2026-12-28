// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File   : tlb_simple.sv
//  Author : Chang Wei <changwei1006@gmail.com>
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
    parameter int P_ENTRIES = 4
) (
    input  logic         i_lookup_valid,
    input  logic [31: 0] i_lookup_linear,
    output logic         o_hit,
    output logic [31: 0] o_phys_page_base,
    output logic         o_hit_rw,
    output logic         o_hit_us,
    input  logic         i_fill_valid,
    input  logic [31: 0] i_fill_linear,
    input  logic [31: 0] i_fill_phys_page,
    input  logic         i_fill_rw,
    input  logic         i_fill_us,
    input  logic         i_invall,
    input  logic         i_invlpg,
    input  logic [31: 0] i_invlpg_linear,
    input  logic         clk,
    input  logic         rst_n
);

    localparam int LP_VICTIM_W = (P_ENTRIES > 1) ? $clog2(P_ENTRIES) : 1;

    logic         valid_r  [0: P_ENTRIES - 1];
    logic         rw_r     [0: P_ENTRIES - 1];
    logic         us_r     [0: P_ENTRIES - 1];
    logic [19: 0] tag_r    [0: P_ENTRIES - 1];
    logic [19: 0] phys_r   [0: P_ENTRIES - 1];
    logic [LP_VICTIM_W - 1: 0] victim_r;
    logic [19: 0] lookup_tag;
    logic [19: 0] fill_tag;
    logic [19: 0] inv_tag;
    logic         hit_comb;
    logic [31: 0] hit_phys;
    logic         hit_rw_comb;
    logic         hit_us_comb;
    logic         fill_hit;
    logic [LP_VICTIM_W - 1: 0] fill_slot;

    assign lookup_tag = i_lookup_linear[31: 12];
    assign fill_tag   = i_fill_linear[31: 12];
    assign inv_tag    = i_invlpg_linear[31: 12];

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
