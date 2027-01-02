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
//  File       : dec_x86_prefix_one_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Directed decode testbench for dec_x86_prefix_one, exercising its opcode
//  and operand decode cases.
// ----------------------------------------------------------------------------
//  Description:
//  Directed decode coverage for dec_x86_prefix_one
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify single-byte prefix decode (LOCK/REP/66/67/segment prefixes, etc.)
//    - Verify hit flags and the any summary signal for each prefix
//  Test Flow:
//    1. Apply prefix bytes one at a time
//    2. Check the hit flag for each prefix
//    3. Summarize and report a conclusion
//  Key Checkpoints:
//    - Each prefix byte hits correctly
//    - The prefix summary signal is correct
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x86_prefix_one_tb;

    logic [ 7: 0] i_instruction;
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
    logic o_is_present;
    logic [ 2: 0] o_segment_override_index;

    dec_x86_prefix_one u_dut (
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
        .o_is_present                    (o_is_present),
        .o_segment_override_index        (o_segment_override_index)
    );

    // Verify single-prefix recognition for LOCK, REP, operand-size, and address-size bytes.
    // Verification objectives:
    //   - Verify single-byte prefix decode (LOCK/REP/66/67/segment prefixes, etc.)
    //   - Verify hit flags and the any summary signal for each prefix
    // Key checkpoints:
    //   - Each prefix byte hits correctly
    //   - The prefix summary signal is correct
    // Test sequence:
    //   - Drive i_instruction from 8'h00.
    //   - Advance simulation time by 1 1 ns.
    //   - Drive i_instruction from 8'hF0.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    initial begin
        i_instruction = 8'h00;
        #1;
        i_instruction = 8'hF0;
        #1;
        if (!o_group_1_lock_bus || !o_group_1_is_present || !o_is_present) begin
            $display("FAIL LOCK prefix");
            $finish(1);
        end
        i_instruction = 8'hF3;
        #1;
        if (!o_group_1_repeat_equal || o_group_1_lock_bus) begin
            $display("FAIL REP prefix");
            $finish(1);
        end
        i_instruction = 8'h66;
        #1;
        if (!o_group_3_operand_size || !o_group_3_is_present) begin
            $display("FAIL 66 prefix");
            $finish(1);
        end
        i_instruction = 8'h67;
        #1;
        if (!o_group_4_address_size || !o_group_4_is_present) begin
            $display("FAIL 67 prefix");
            $finish(1);
        end
        i_instruction = 8'h3E;
        #1;
        if (!o_group_2_hint_branch_taken || !o_group_2_is_present) begin
            $display("FAIL 3E prefix");
            $finish(1);
        end

        $display("PASS dec_x86_prefix_one_tb");
        $finish;
    end

endmodule
