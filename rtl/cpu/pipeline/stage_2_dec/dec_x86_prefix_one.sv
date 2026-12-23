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
//  File        : dec_x86_prefix_one.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : dec_x86_prefix_one module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Recognizes a single legacy prefix byte and classifies it into its prefix
//  group.
// ============================================================================

/*
project: w80386dx
author: Chang Wei<changwei1006@gmail.com>
repo: https://github.com/openx86/w80386dx
module: dec_x86_prefix_one
create at: 2022-02-20 09:24:27
description: decode single prefix from instruction
*/

`include "openx86_defs.h.sv"
// Single-byte prefix decode: classify the byte into one of the four instruction-manual prefix groups and provide the segment-override index
module dec_x86_prefix_one (
    input  logic [ 7: 0] i_instruction,                 // current byte
    output logic         o_group_1_lock_bus,
    output logic         o_group_1_repeat_not_equal,
    output logic         o_group_1_repeat_equal,
    output logic         o_group_1_bound,
    output logic         o_group_2_segment_override,
    output logic         o_group_2_hint_branch_not_taken,
    output logic         o_group_2_hint_branch_taken,
    output logic         o_group_3_operand_size,
    output logic         o_group_4_address_size,
    output logic         o_group_1_is_present,
    output logic         o_group_2_is_present,
    output logic         o_group_3_is_present,
    output logic         o_group_4_is_present,
    output logic         o_is_present,
    output logic [ 2: 0] o_segment_override_index
);

logic segment_override_CS;
logic segment_override_DS;
logic segment_override_ES;
logic segment_override_FS;
logic segment_override_GS;
logic segment_override_SS;
logic group_1_lock_repeat;
logic group_1_repeat_bound;
logic group_2_segment_hint;
logic present_groups_12;
logic present_groups_34;
logic is_prefix_2e;
logic is_prefix_36;
logic is_prefix_3e;
logic is_prefix_26;
logic is_prefix_64;
logic is_prefix_65;
logic is_prefix_f0;
logic is_prefix_f2;
logic is_prefix_f3;
logic is_prefix_66;
logic is_prefix_67;

// Shared single-byte prefix predicates.
assign is_prefix_2e = (i_instruction[7: 0] == 8'h2E);
assign is_prefix_36 = (i_instruction[7: 0] == 8'h36);
assign is_prefix_3e = (i_instruction[7: 0] == 8'h3E);
assign is_prefix_26 = (i_instruction[7: 0] == 8'h26);
assign is_prefix_64 = (i_instruction[7: 0] == 8'h64);
assign is_prefix_65 = (i_instruction[7: 0] == 8'h65);
assign is_prefix_f0 = (i_instruction[7: 0] == 8'hF0);
assign is_prefix_f2 = (i_instruction[7: 0] == 8'hF2);
assign is_prefix_f3 = (i_instruction[7: 0] == 8'hF3);
assign is_prefix_66 = (i_instruction[7: 0] == 8'h66);
assign is_prefix_67 = (i_instruction[7: 0] == 8'h67);
// Intel SDM Vol.2: 2E=CS, 36=SS, 3E=DS, 26=ES, 64=FS, 65=GS
assign segment_override_CS = is_prefix_2e;
assign segment_override_SS = is_prefix_36;
assign segment_override_DS = is_prefix_3e;
assign segment_override_ES = is_prefix_26;
assign segment_override_FS = is_prefix_64;
assign segment_override_GS = is_prefix_65;

assign o_group_1_lock_bus            = is_prefix_f0;
assign o_group_1_repeat_not_equal    = is_prefix_f2;
assign o_group_1_repeat_equal        = is_prefix_f3;
assign o_group_1_bound               = is_prefix_f2;
assign o_group_2_segment_override   = segment_override_CS |
                                      segment_override_DS |
                                      segment_override_ES |
                                      segment_override_FS |
                                      segment_override_GS |
                                      segment_override_SS |
                                      1'b0;
assign o_group_2_hint_branch_not_taken = is_prefix_2e;
assign o_group_2_hint_branch_taken    = is_prefix_3e;
assign o_group_3_operand_size         = is_prefix_66;
assign o_group_4_address_size         = is_prefix_67;

assign group_1_lock_repeat   = o_group_1_lock_bus | o_group_1_repeat_not_equal;
assign group_1_repeat_bound  = o_group_1_repeat_equal | o_group_1_bound;
assign o_group_1_is_present  = group_1_lock_repeat | group_1_repeat_bound;
assign group_2_segment_hint  = o_group_2_segment_override | o_group_2_hint_branch_not_taken;
assign o_group_2_is_present  = group_2_segment_hint | o_group_2_hint_branch_taken;
assign o_group_3_is_present = o_group_3_operand_size;
assign o_group_4_is_present = o_group_4_address_size;

assign present_groups_12 = o_group_1_is_present | o_group_2_is_present;
assign present_groups_34 = o_group_3_is_present | o_group_4_is_present;
assign o_is_present      = present_groups_12 | present_groups_34;

// When a segment-override prefix matches multiple encodings, map it to a segment register index with fixed unique-case priority
always_comb begin
    unique case (1'b1)
        segment_override_CS: o_segment_override_index = `index_reg_seg__CS;
        segment_override_DS: o_segment_override_index = `index_reg_seg__DS;
        segment_override_ES: o_segment_override_index = `index_reg_seg__ES;
        segment_override_FS: o_segment_override_index = `index_reg_seg__FS;
        segment_override_GS: o_segment_override_index = `index_reg_seg__GS;
        segment_override_SS: o_segment_override_index = `index_reg_seg__SS;
        default            : o_segment_override_index = 3'b0;
    endcase
end

endmodule
