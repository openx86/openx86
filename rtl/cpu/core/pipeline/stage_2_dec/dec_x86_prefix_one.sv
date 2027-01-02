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
//  File       : dec_x86_prefix_one.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Recognizes a single legacy prefix byte and classifies it into its prefix
//  group.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction.
//
//  The output interface includes o_group_1_lock_bus,
//  o_group_1_repeat_not_equal, o_group_1_repeat_equal, o_group_1_bound,
//  o_group_2_segment_override, o_group_2_hint_branch_not_taken,
//  o_group_2_hint_branch_taken, among others.
//
//  Continuous assignments include o_group_1_lock_bus = is_prefix_f0;
//  o_group_1_repeat_not_equal = is_prefix_f2; o_group_1_repeat_equal =
//  is_prefix_f3; o_group_1_bound = is_prefix_f2;
//  o_group_2_hint_branch_not_taken = is_prefix_2e.
// ============================================================================

`include "openx86_defs.h.sv"
// Single-byte prefix decode: classify the byte into one of the four instruction-manual prefix groups and provide the segment-override index
module dec_x86_prefix_one (
    input  logic [7: 0] i_instruction,                    // current byte
    output logic        o_group_1_lock_bus, // Group 1 lock bus
    output logic        o_group_1_repeat_not_equal, // Group 1 repeat not equal
    output logic        o_group_1_repeat_equal, // Group 1 repeat equal
    output logic        o_group_1_bound, // Group 1 bound
    output logic        o_group_2_segment_override, // Group 2 segment override
    output logic        o_group_2_hint_branch_not_taken, // Group 2 hint branch not taken
    output logic        o_group_2_hint_branch_taken, // Group 2 hint branch taken
    output logic        o_group_3_operand_size, // Group 3 operand size
    output logic        o_group_4_address_size, // Group 4 address size
    output logic        o_group_1_is_present, // Group 1 is present
    output logic        o_group_2_is_present, // Group 2 is present
    output logic        o_group_3_is_present, // Group 3 is present
    output logic        o_group_4_is_present, // Group 4 is present
    output logic        o_is_present, // Indicates whether present
    output logic [2: 0] o_segment_override_index // Segment override index
);

    // Shared single-byte prefix predicates.
    wire logic is_prefix_2e = (i_instruction[7: 0] == 8'h2E);
    wire logic is_prefix_36 = (i_instruction[7: 0] == 8'h36);
    wire logic is_prefix_3e = (i_instruction[7: 0] == 8'h3E);
    wire logic is_prefix_26 = (i_instruction[7: 0] == 8'h26);
    wire logic is_prefix_64 = (i_instruction[7: 0] == 8'h64);
    wire logic is_prefix_65 = (i_instruction[7: 0] == 8'h65);
    wire logic is_prefix_f0 = (i_instruction[7: 0] == 8'hF0);
    wire logic is_prefix_f2 = (i_instruction[7: 0] == 8'hF2);
    wire logic is_prefix_f3 = (i_instruction[7: 0] == 8'hF3);
    wire logic is_prefix_66 = (i_instruction[7: 0] == 8'h66);
    wire logic is_prefix_67 = (i_instruction[7: 0] == 8'h67);
    // Intel SDM Vol.2: 2E=CS, 36=SS, 3E=DS, 26=ES, 64=FS, 65=GS
    wire logic segment_override_CS = is_prefix_2e;
    wire logic segment_override_SS = is_prefix_36;
    wire logic segment_override_DS = is_prefix_3e;
    wire logic segment_override_ES = is_prefix_26;
    wire logic segment_override_FS = is_prefix_64;
    wire logic segment_override_GS = is_prefix_65;

    assign o_group_1_lock_bus              = is_prefix_f0;
    assign o_group_1_repeat_not_equal      = is_prefix_f2;
    assign o_group_1_repeat_equal          = is_prefix_f3;
    assign o_group_1_bound                 = is_prefix_f2;
    assign o_group_2_segment_override      = segment_override_CS |
                                          segment_override_DS |
                                          segment_override_ES |
                                          segment_override_FS |
                                          segment_override_GS |
                                          segment_override_SS |
                                          1'b0;
    assign o_group_2_hint_branch_not_taken = is_prefix_2e;
    assign o_group_2_hint_branch_taken     = is_prefix_3e;
    assign o_group_3_operand_size          = is_prefix_66;
    assign o_group_4_address_size          = is_prefix_67;

    wire logic group_1_lock_repeat  = o_group_1_lock_bus | o_group_1_repeat_not_equal;
    wire logic group_1_repeat_bound = o_group_1_repeat_equal | o_group_1_bound;
    assign o_group_1_is_present     = group_1_lock_repeat | group_1_repeat_bound;
    wire logic group_2_segment_hint = o_group_2_segment_override | o_group_2_hint_branch_not_taken;
    assign o_group_2_is_present     = group_2_segment_hint | o_group_2_hint_branch_taken;
    assign o_group_3_is_present     = o_group_3_operand_size;
    assign o_group_4_is_present     = o_group_4_address_size;

    wire logic present_groups_12 = o_group_1_is_present | o_group_2_is_present;
    wire logic present_groups_34 = o_group_3_is_present | o_group_4_is_present;
    assign o_is_present          = present_groups_12 | present_groups_34;

    // When a segment-override prefix matches multiple encodings, map it to a segment register index with fixed unique-case priority
    assign o_segment_override_index =
        segment_override_CS ? `index_reg_seg__CS :
        segment_override_DS ? `index_reg_seg__DS :
        segment_override_ES ? `index_reg_seg__ES :
        segment_override_FS ? `index_reg_seg__FS :
        segment_override_GS ? `index_reg_seg__GS :
        segment_override_SS ? `index_reg_seg__SS :
        3'b0;

endmodule
