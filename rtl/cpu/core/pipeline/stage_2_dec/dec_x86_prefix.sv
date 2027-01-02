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
//  File       : dec_x86_prefix.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Decodes legacy instruction prefixes across all prefix groups and reports
//  presence and override bits.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction.
//
//  The output interface includes o_group_1_lock_bus,
//  o_group_1_repeat_not_equal, o_group_1_repeat_equal, o_group_1_bound,
//  o_group_2_segment_override, o_group_2_hint_branch_not_taken,
//  o_group_2_hint_branch_taken, among others.
//
//  Continuous assignments include o_consume_bytes_prefix_1 = prefix_present_1
//  & ~is_present[1]; o_consume_bytes_prefix_2 = prefix_present_2 &
//  ~is_present[2]; o_consume_bytes_prefix_3 = prefix_present_3 &
//  ~is_present[3]; o_consume_bytes_prefix_4 = prefix_present_4; o_error =
//  error_repeat.
//
//  The module instantiates dec_x86_prefix_one (u_dec_prefix_0),
//  dec_x86_prefix_one (u_dec_prefix_1), dec_x86_prefix_one (u_dec_prefix_2)
//  and dec_x86_prefix_one (u_dec_prefix_3).
// ============================================================================

`include "openx86_defs.h.sv"
// Consecutive prefix scan: up to 4 bytes, detecting illegal duplicates within each prefix group and collapsing the outputs
module dec_x86_prefix (
    input  logic [3: 0][7: 0] i_instruction, // Instruction
    output logic              o_group_1_lock_bus, // Group 1 lock bus
    output logic              o_group_1_repeat_not_equal, // Group 1 repeat not equal
    output logic              o_group_1_repeat_equal, // Group 1 repeat equal
    output logic              o_group_1_bound, // Group 1 bound
    output logic              o_group_2_segment_override, // Group 2 segment override
    output logic              o_group_2_hint_branch_not_taken, // Group 2 hint branch not taken
    output logic              o_group_2_hint_branch_taken, // Group 2 hint branch taken
    output logic              o_group_3_operand_size, // Group 3 operand size
    output logic              o_group_4_address_size, // Group 4 address size
    output logic              o_group_1_is_present, // Group 1 is present
    output logic              o_group_2_is_present, // Group 2 is present
    output logic              o_group_3_is_present, // Group 3 is present
    output logic              o_group_4_is_present, // Group 4 is present
    output logic [2: 0]       o_segment_override_index, // Segment override index
    output logic              o_consume_bytes_prefix_1, // Consume bytes prefix 1
    output logic              o_consume_bytes_prefix_2, // Consume bytes prefix 2
    output logic              o_consume_bytes_prefix_3, // Consume bytes prefix 3
    output logic              o_consume_bytes_prefix_4, // Consume bytes prefix 4
    output logic              o_error // Error
);

    logic         group_1_lock_bus [ 0:  3];
    logic         group_1_repeat_not_equal [ 0:  3];
    logic         group_1_repeat_equal [ 0:  3];
    logic         group_1_bound [ 0:  3];
    logic         group_2_segment_override [ 0:  3];
    logic         group_2_hint_branch_not_taken [ 0:  3];
    logic         group_2_hint_branch_taken [ 0:  3];
    logic         group_3_operand_size [ 0:  3];
    logic         group_4_address_size [ 0:  3];
    logic         group_1_is_present [ 0:  3];
    logic         group_2_is_present [ 0:  3];
    logic         group_3_is_present [ 0:  3];
    logic         group_4_is_present [ 0:  3];
    logic         is_present [ 0:  3];
    logic [ 2: 0] segment_override_index [ 0:  3];

    // Count only leading consecutive prefix bytes — ModRM/opcode bytes that
    // alias prefix encodings (e.g. 3Eh in 2E 66 83 3E ...) must not count.
    wire logic         prefix_present_1 = is_present[0];
    wire logic         prefix_present_2 = prefix_present_1 & is_present[1];
    wire logic         prefix_present_3 = prefix_present_2 & is_present[2];
    wire logic         prefix_present_4 = prefix_present_3 & is_present[3];
    wire logic [ 2: 0] sum_group_1      =
        ({2'b0, group_1_is_present[0] & prefix_present_1} +
         {2'b0, group_1_is_present[1] & prefix_present_2} +
         {2'b0, group_1_is_present[2] & prefix_present_3} +
         {2'b0, group_1_is_present[3] & prefix_present_4});
    wire logic [ 2: 0] sum_group_2      =
        ({2'b0, group_2_is_present[0] & prefix_present_1} +
         {2'b0, group_2_is_present[1] & prefix_present_2} +
         {2'b0, group_2_is_present[2] & prefix_present_3} +
         {2'b0, group_2_is_present[3] & prefix_present_4});
    wire logic [ 2: 0] sum_group_3      =
        ({2'b0, group_3_is_present[0] & prefix_present_1} +
         {2'b0, group_3_is_present[1] & prefix_present_2} +
         {2'b0, group_3_is_present[2] & prefix_present_3} +
         {2'b0, group_3_is_present[3] & prefix_present_4});
    wire logic [ 2: 0] sum_group_4      =
        ({2'b0, group_4_is_present[0] & prefix_present_1} +
         {2'b0, group_4_is_present[1] & prefix_present_2} +
         {2'b0, group_4_is_present[2] & prefix_present_3} +
         {2'b0, group_4_is_present[3] & prefix_present_4});
    wire logic error_repeat_group_1     = (sum_group_1 > 3'd1);
    wire logic error_repeat_group_2     = (sum_group_2 > 3'd1);
    wire logic error_repeat_group_3     = (sum_group_3 > 3'd1);
    wire logic error_repeat_group_4     = (sum_group_4 > 3'd1);
    wire logic error_repeat_low         = error_repeat_group_1 | error_repeat_group_2;
    wire logic error_repeat_high        = error_repeat_group_3 | error_repeat_group_4;
    wire logic error_repeat             = error_repeat_low | error_repeat_high;

    assign o_consume_bytes_prefix_1 = prefix_present_1 & ~is_present[1];
    assign o_consume_bytes_prefix_2 = prefix_present_2 & ~is_present[2];
    assign o_consume_bytes_prefix_3 = prefix_present_3 & ~is_present[3];
    assign o_consume_bytes_prefix_4 = prefix_present_4;
    assign o_error                  = error_repeat;

    // Collapse 1 to 4 levels of prefix attributes by the number of consumed prefixes (OR-aggregate flags; simplify segment index with bitwise OR)
    assign o_group_1_lock_bus              =
        o_consume_bytes_prefix_1 ? group_1_lock_bus[0] :
        o_consume_bytes_prefix_2 ? group_1_lock_bus[0] | group_1_lock_bus[1] :
        o_consume_bytes_prefix_3 ? group_1_lock_bus[0] | group_1_lock_bus[1] | group_1_lock_bus[2] :
        o_consume_bytes_prefix_4 ? group_1_lock_bus[0] | group_1_lock_bus[1] | group_1_lock_bus[2] | group_1_lock_bus[3] :
        1'b0;
    assign o_group_1_repeat_not_equal      =
        o_consume_bytes_prefix_1 ? group_1_repeat_not_equal[0] :
        o_consume_bytes_prefix_2 ? group_1_repeat_not_equal[0] | group_1_repeat_not_equal[1] :
        o_consume_bytes_prefix_3 ? group_1_repeat_not_equal[0] | group_1_repeat_not_equal[1] | group_1_repeat_not_equal[2] :
        o_consume_bytes_prefix_4 ? group_1_repeat_not_equal[0] | group_1_repeat_not_equal[1] | group_1_repeat_not_equal[2] | group_1_repeat_not_equal[3] :
        1'b0;
    assign o_group_1_repeat_equal          =
        o_consume_bytes_prefix_1 ? group_1_repeat_equal[0] :
        o_consume_bytes_prefix_2 ? group_1_repeat_equal[0] | group_1_repeat_equal[1] :
        o_consume_bytes_prefix_3 ? group_1_repeat_equal[0] | group_1_repeat_equal[1] | group_1_repeat_equal[2] :
        o_consume_bytes_prefix_4 ? group_1_repeat_equal[0] | group_1_repeat_equal[1] | group_1_repeat_equal[2] | group_1_repeat_equal[3] :
        1'b0;
    assign o_group_1_bound                 =
        o_consume_bytes_prefix_1 ? group_1_bound[0] :
        o_consume_bytes_prefix_2 ? group_1_bound[0] | group_1_bound[1] :
        o_consume_bytes_prefix_3 ? group_1_bound[0] | group_1_bound[1] | group_1_bound[2] :
        o_consume_bytes_prefix_4 ? group_1_bound[0] | group_1_bound[1] | group_1_bound[2] | group_1_bound[3] :
        1'b0;
    assign o_group_2_segment_override      =
        o_consume_bytes_prefix_1 ? group_2_segment_override[0] :
        o_consume_bytes_prefix_2 ? group_2_segment_override[0] | group_2_segment_override[1] :
        o_consume_bytes_prefix_3 ? group_2_segment_override[0] | group_2_segment_override[1] | group_2_segment_override[2] :
        o_consume_bytes_prefix_4 ? group_2_segment_override[0] | group_2_segment_override[1] | group_2_segment_override[2] | group_2_segment_override[3] :
        1'b0;
    assign o_group_2_hint_branch_not_taken =
        o_consume_bytes_prefix_1 ? group_2_hint_branch_not_taken[0] :
        o_consume_bytes_prefix_2 ? group_2_hint_branch_not_taken[0] | group_2_hint_branch_not_taken[1] :
        o_consume_bytes_prefix_3 ? group_2_hint_branch_not_taken[0] | group_2_hint_branch_not_taken[1] | group_2_hint_branch_not_taken[2] :
        o_consume_bytes_prefix_4 ? group_2_hint_branch_not_taken[0] | group_2_hint_branch_not_taken[1] | group_2_hint_branch_not_taken[2] | group_2_hint_branch_not_taken[3] :
        1'b0;
    assign o_group_2_hint_branch_taken     =
        o_consume_bytes_prefix_1 ? group_2_hint_branch_taken[0] :
        o_consume_bytes_prefix_2 ? group_2_hint_branch_taken[0] | group_2_hint_branch_taken[1] :
        o_consume_bytes_prefix_3 ? group_2_hint_branch_taken[0] | group_2_hint_branch_taken[1] | group_2_hint_branch_taken[2] :
        o_consume_bytes_prefix_4 ? group_2_hint_branch_taken[0] | group_2_hint_branch_taken[1] | group_2_hint_branch_taken[2] | group_2_hint_branch_taken[3] :
        1'b0;
    assign o_group_3_operand_size          =
        o_consume_bytes_prefix_1 ? group_3_operand_size[0] :
        o_consume_bytes_prefix_2 ? group_3_operand_size[0] | group_3_operand_size[1] :
        o_consume_bytes_prefix_3 ? group_3_operand_size[0] | group_3_operand_size[1] | group_3_operand_size[2] :
        o_consume_bytes_prefix_4 ? group_3_operand_size[0] | group_3_operand_size[1] | group_3_operand_size[2] | group_3_operand_size[3] :
        1'b0;
    assign o_group_4_address_size          =
        o_consume_bytes_prefix_1 ? group_4_address_size[0] :
        o_consume_bytes_prefix_2 ? group_4_address_size[0] | group_4_address_size[1] :
        o_consume_bytes_prefix_3 ? group_4_address_size[0] | group_4_address_size[1] | group_4_address_size[2] :
        o_consume_bytes_prefix_4 ? group_4_address_size[0] | group_4_address_size[1] | group_4_address_size[2] | group_4_address_size[3] :
        1'b0;
    assign o_group_1_is_present            =
        o_consume_bytes_prefix_1 ? group_1_is_present[0] :
        o_consume_bytes_prefix_2 ? group_1_is_present[0] | group_1_is_present[1] :
        o_consume_bytes_prefix_3 ? group_1_is_present[0] | group_1_is_present[1] | group_1_is_present[2] :
        o_consume_bytes_prefix_4 ? group_1_is_present[0] | group_1_is_present[1] | group_1_is_present[2] | group_1_is_present[3] :
        1'b0;
    assign o_group_2_is_present            =
        o_consume_bytes_prefix_1 ? group_2_is_present[0] :
        o_consume_bytes_prefix_2 ? group_2_is_present[0] | group_2_is_present[1] :
        o_consume_bytes_prefix_3 ? group_2_is_present[0] | group_2_is_present[1] | group_2_is_present[2] :
        o_consume_bytes_prefix_4 ? group_2_is_present[0] | group_2_is_present[1] | group_2_is_present[2] | group_2_is_present[3] :
        1'b0;
    assign o_group_3_is_present            =
        o_consume_bytes_prefix_1 ? group_3_is_present[0] :
        o_consume_bytes_prefix_2 ? group_3_is_present[0] | group_3_is_present[1] :
        o_consume_bytes_prefix_3 ? group_3_is_present[0] | group_3_is_present[1] | group_3_is_present[2] :
        o_consume_bytes_prefix_4 ? group_3_is_present[0] | group_3_is_present[1] | group_3_is_present[2] | group_3_is_present[3] :
        1'b0;
    assign o_group_4_is_present            =
        o_consume_bytes_prefix_1 ? group_4_is_present[0] :
        o_consume_bytes_prefix_2 ? group_4_is_present[0] | group_4_is_present[1] :
        o_consume_bytes_prefix_3 ? group_4_is_present[0] | group_4_is_present[1] | group_4_is_present[2] :
        o_consume_bytes_prefix_4 ? group_4_is_present[0] | group_4_is_present[1] | group_4_is_present[2] | group_4_is_present[3] :
        1'b0;
    assign o_segment_override_index        =
        o_consume_bytes_prefix_1 ? segment_override_index[0] :
        o_consume_bytes_prefix_2 ? segment_override_index[0] | segment_override_index[1] :
        o_consume_bytes_prefix_3 ? segment_override_index[0] | segment_override_index[1] | segment_override_index[2] :
        o_consume_bytes_prefix_4 ? segment_override_index[0] | segment_override_index[1] | segment_override_index[2] | segment_override_index[3] :
        3'b000;

    dec_x86_prefix_one u_dec_prefix_0 (
        .i_instruction                   (i_instruction[0]),
        .o_group_1_lock_bus              (group_1_lock_bus[0]),
        .o_group_1_repeat_not_equal      (group_1_repeat_not_equal[0]),
        .o_group_1_repeat_equal          (group_1_repeat_equal[0]),
        .o_group_1_bound                 (group_1_bound[0]),
        .o_group_2_segment_override      (group_2_segment_override[0]),
        .o_group_2_hint_branch_not_taken (group_2_hint_branch_not_taken[0]),
        .o_group_2_hint_branch_taken     (group_2_hint_branch_taken[0]),
        .o_group_3_operand_size          (group_3_operand_size[0]),
        .o_group_4_address_size          (group_4_address_size[0]),
        .o_group_1_is_present            (group_1_is_present[0]),
        .o_group_2_is_present            (group_2_is_present[0]),
        .o_group_3_is_present            (group_3_is_present[0]),
        .o_group_4_is_present            (group_4_is_present[0]),
        .o_is_present                    (is_present[0]),
        .o_segment_override_index        (segment_override_index[0])
    );

    dec_x86_prefix_one u_dec_prefix_1 (
        .i_instruction                   (i_instruction[1]),
        .o_group_1_lock_bus              (group_1_lock_bus[1]),
        .o_group_1_repeat_not_equal      (group_1_repeat_not_equal[1]),
        .o_group_1_repeat_equal          (group_1_repeat_equal[1]),
        .o_group_1_bound                 (group_1_bound[1]),
        .o_group_2_segment_override      (group_2_segment_override[1]),
        .o_group_2_hint_branch_not_taken (group_2_hint_branch_not_taken[1]),
        .o_group_2_hint_branch_taken     (group_2_hint_branch_taken[1]),
        .o_group_3_operand_size          (group_3_operand_size[1]),
        .o_group_4_address_size          (group_4_address_size[1]),
        .o_group_1_is_present            (group_1_is_present[1]),
        .o_group_2_is_present            (group_2_is_present[1]),
        .o_group_3_is_present            (group_3_is_present[1]),
        .o_group_4_is_present            (group_4_is_present[1]),
        .o_is_present                    (is_present[1]),
        .o_segment_override_index        (segment_override_index[1])
    );

    dec_x86_prefix_one u_dec_prefix_2 (
        .i_instruction                   (i_instruction[2]),
        .o_group_1_lock_bus              (group_1_lock_bus[2]),
        .o_group_1_repeat_not_equal      (group_1_repeat_not_equal[2]),
        .o_group_1_repeat_equal          (group_1_repeat_equal[2]),
        .o_group_1_bound                 (group_1_bound[2]),
        .o_group_2_segment_override      (group_2_segment_override[2]),
        .o_group_2_hint_branch_not_taken (group_2_hint_branch_not_taken[2]),
        .o_group_2_hint_branch_taken     (group_2_hint_branch_taken[2]),
        .o_group_3_operand_size          (group_3_operand_size[2]),
        .o_group_4_address_size          (group_4_address_size[2]),
        .o_group_1_is_present            (group_1_is_present[2]),
        .o_group_2_is_present            (group_2_is_present[2]),
        .o_group_3_is_present            (group_3_is_present[2]),
        .o_group_4_is_present            (group_4_is_present[2]),
        .o_is_present                    (is_present[2]),
        .o_segment_override_index        (segment_override_index[2])
    );

    dec_x86_prefix_one u_dec_prefix_3 (
        .i_instruction                   (i_instruction[3]),
        .o_group_1_lock_bus              (group_1_lock_bus[3]),
        .o_group_1_repeat_not_equal      (group_1_repeat_not_equal[3]),
        .o_group_1_repeat_equal          (group_1_repeat_equal[3]),
        .o_group_1_bound                 (group_1_bound[3]),
        .o_group_2_segment_override      (group_2_segment_override[3]),
        .o_group_2_hint_branch_not_taken (group_2_hint_branch_not_taken[3]),
        .o_group_2_hint_branch_taken     (group_2_hint_branch_taken[3]),
        .o_group_3_operand_size          (group_3_operand_size[3]),
        .o_group_4_address_size          (group_4_address_size[3]),
        .o_group_1_is_present            (group_1_is_present[3]),
        .o_group_2_is_present            (group_2_is_present[3]),
        .o_group_3_is_present            (group_3_is_present[3]),
        .o_group_4_is_present            (group_4_is_present[3]),
        .o_is_present                    (is_present[3]),
        .o_segment_override_index        (segment_override_index[3])
    );

endmodule
