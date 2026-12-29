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
//  File       : dec_x86_prefix_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Directed decode testbench for dec_x86_prefix, exercising its opcode and
//  operand decode cases.
// ----------------------------------------------------------------------------
//  Description:
//  Directed decode coverage for dec_x86_prefix
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify prefix sequence handling: single, double, and repeated prefixes of the same group
//    - Verify prefix-group coverage and duplicate suppression
//  Test Flow:
//    1. Apply single-prefix and multi-prefix byte sequences
//    2. Check prefix consumption and retention behavior
//    3. Verify handling of duplicate prefixes from the same group
//  Key Checkpoints:
//    - Multi-prefix combinations are recognized correctly
//    - Duplicate prefixes do not cause misdecoding
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x86_prefix_tb;

    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_group_1_lock_bus;
    logic o_group_1_repeat_not_equal;
    logic o_group_1_repeat_equal;
    logic o_group_1_bound;
    logic o_group_2_segment_override;
    logic o_group_2_hint_branch_not_taken;
    logic o_group_2_hint_branch_taken;
    logic o_group_3_operand_size;
    logic o_group_4_address_size;
    logic o_group_1_is_present;
    logic o_group_2_is_present;
    logic o_group_3_is_present;
    logic o_group_4_is_present;
    logic [ 2: 0] o_segment_override_index;
    logic o_consume_bytes_prefix_1;
    logic o_consume_bytes_prefix_2;
    logic o_consume_bytes_prefix_3;
    logic o_consume_bytes_prefix_4;
    logic o_error;

    dec_x86_prefix u_dut (
        .i_instruction                   (i_instruction),
        .o_group_1_lock_bus              (o_group_1_lock_bus),
        .o_group_1_repeat_not_equal      (o_group_1_repeat_not_equal),
        .o_group_1_repeat_equal          (o_group_1_repeat_equal),
        .o_group_1_bound                 (o_group_1_bound),
        .o_group_2_segment_override      (o_group_2_segment_override),
        .o_group_2_hint_branch_not_taken (o_group_2_hint_branch_not_taken),
        .o_group_2_hint_branch_taken     (o_group_2_hint_branch_taken),
        .o_group_3_operand_size          (o_group_3_operand_size),
        .o_group_4_address_size          (o_group_4_address_size),
        .o_group_1_is_present            (o_group_1_is_present),
        .o_group_2_is_present            (o_group_2_is_present),
        .o_group_3_is_present            (o_group_3_is_present),
        .o_group_4_is_present            (o_group_4_is_present),
        .o_segment_override_index        (o_segment_override_index),
        .o_consume_bytes_prefix_1        (o_consume_bytes_prefix_1),
        .o_consume_bytes_prefix_2        (o_consume_bytes_prefix_2),
        .o_consume_bytes_prefix_3        (o_consume_bytes_prefix_3),
        .o_consume_bytes_prefix_4        (o_consume_bytes_prefix_4),
        .o_error                         (o_error)
    );

    // Verify multi-prefix sequences and consumed-byte counts.
    // Verification objectives:
    //   - Verify prefix sequence handling: single, double, and repeated prefixes of the same group
    //   - Verify prefix-group coverage and duplicate suppression
    // Key checkpoints:
    //   - Multi-prefix combinations are recognized correctly
    //   - Duplicate prefixes do not cause misdecoding
    // Test sequence:
    //   - Iterate over int i = 0; i < 4; i++ to apply/check each directed vector or index.
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Drive i_instruction[1] from 8'h66.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Drive i_instruction[1] from 8'hF0.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    initial begin

        // For block: Iterate over int i = 0; i < 4; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 4; i++) begin
            i_instruction[i] = 8'h00;
        end
        i_instruction[0] = 8'hF0;
        #1;
        if (!o_group_1_lock_bus || !o_consume_bytes_prefix_1) begin
            $display("FAIL single prefix");
            $finish(1);
        end
        i_instruction[0] = 8'hF3;
        i_instruction[1] = 8'h66;
        #1;
        if (!o_group_1_repeat_equal || !o_group_3_operand_size || !o_consume_bytes_prefix_2) begin
            $display("FAIL two prefixes");
            $finish(1);
        end
        i_instruction[0] = 8'hF2;
        i_instruction[1] = 8'hF0;
        #1;
        if (!o_error) begin
            $display("FAIL duplicate group-1 prefix");
            $finish(1);
        end

        $display("PASS dec_x86_prefix_tb");
        $finish;
    end

endmodule
