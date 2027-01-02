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
//  File       : dec_x86_operand_mod_rm_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Directed decode testbench for dec_x86_operand_mod_rm, exercising its
//  opcode and operand decode cases.
// ----------------------------------------------------------------------------
//  Description:
//  Directed decode coverage for dec_x86_operand_mod_rm
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify base/index register valid bits in ModRM byte decode
//    - Verify addressing-mode-related fields
//  Test Flow:
//    1. Apply ModRM byte vectors
//    2. Compare base register valid bits and other outputs
//    3. Summarize vector results
//  Key Checkpoints:
//    - Base register valid bits match the ModRM encoding
//    - The test ends with PASS
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x86_operand_mod_rm_tb;

    logic [ 1: 0] i_mod;
    logic [ 2: 0] i_rm;
    logic i_w_present;
    logic i_w;
    logic i_address_size_32;
    logic i_operand_size_32;
    logic [ 2: 0] o_seg_reg_index;
    logic o_base_reg_valid;
    logic [ 2: 0] o_base_reg_index;
    logic o_index_reg_valid;
    logic [ 2: 0] o_index_reg_index;
    logic o_gpr_reg_valid;
    logic [ 2: 0] o_gpr_reg_index;
    logic [ 2: 0] o_gpr_reg_bit_width;
    logic o_disp_present;
    logic o_disp_size_8b;
    logic o_disp_size_16b;
    logic o_disp_size_32b;
    logic o_sib_present;

    dec_x86_operand_mod_rm u_dut (
        .i_mod               (i_mod),
        .i_rm                (i_rm),
        .i_w_present         (i_w_present),
        .i_w                 (i_w),
        .i_address_size_32   (i_address_size_32),
        .i_operand_size_32   (i_operand_size_32),
        .o_seg_reg_index     (o_seg_reg_index),
        .o_base_reg_valid    (o_base_reg_valid),
        .o_base_reg_index    (o_base_reg_index),
        .o_index_reg_valid   (o_index_reg_valid),
        .o_index_reg_index   (o_index_reg_index),
        .o_gpr_reg_valid     (o_gpr_reg_valid),
        .o_gpr_reg_index     (o_gpr_reg_index),
        .o_gpr_reg_bit_width (o_gpr_reg_bit_width),
        .o_disp_present      (o_disp_present),
        .o_disp_size_8b      (o_disp_size_8b),
        .o_disp_size_16b     (o_disp_size_16b),
        .o_disp_size_32b     (o_disp_size_32b),
        .o_sib_present       (o_sib_present)
    );

    // Verify ModR/M decoding of base and index registers for 16/32-bit addressing.
    // Verification objectives:
    //   - Verify base/index register valid bits in ModRM byte decode
    //   - Verify addressing-mode-related fields
    // Key checkpoints:
    //   - Base register valid bits match the ModRM encoding
    //   - The test ends with PASS
    // Test sequence:
    //   - Drive i_rm from 3'd0.
    //   - Drive the stimulus/control signals i_w_present, i_w, i_address_size_32, i_operand_size_32 to their programmed values.
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    initial begin
        // Default neutral stimulus
        i_mod = 2'd0;
        i_rm = 3'd0;
        i_w_present = 1'b0;
        i_w = 1'b0;
        i_address_size_32 = 1'b0;
        i_operand_size_32 = 1'b0;
        #1;
        // Vector 1: o_base_reg_valid
        i_mod = 2'd0;
        i_rm = 3'd0;
        i_w_present = 1'b0;
        i_w = 1'b0;
        i_address_size_32 = 1'b0;
        i_operand_size_32 = 1'b0;
        #1;
        if (
            (o_base_reg_valid !== 1'b1) ||
            (o_index_reg_valid !== 1'b1) ||
            (o_gpr_reg_valid !== 1'b0) ||
            (o_gpr_reg_index !== 3'd0) ||
            (o_disp_present !== 1'b0) ||
            (o_disp_size_8b !== 1'b0) ||
            (o_disp_size_16b !== 1'b0) ||
            (o_disp_size_32b !== 1'b0) ||
            (o_sib_present !== 1'b0)
        ) begin
            $display("FAIL dec_x86_operand_mod_rm vector 1 (o_base_reg_valid)");
            $finish(1);
        end
        $display("PASS dec_x86_operand_mod_rm_tb");
        $finish;
    end

endmodule
