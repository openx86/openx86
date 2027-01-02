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
//  File       : dec_x86_opcode_486_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 00:54:07 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Directed decode testbench for dec_x86_opcode_486, exercising its opcode
//  and operand decode cases.
// ----------------------------------------------------------------------------
//  Description:
//  Directed decode coverage for dec_x86_opcode_486
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Directed verification of 486-generation x86 opcode decode
//    - Verify hit flags for CMPXCHG/CPUID/INVD/WBINVD/XADD/UD2
//  Test Flow:
//    1. Apply 486 instruction vectors one at a time
//    2. Compare hit flags for each instruction
//    3. Summarize vector results
//  Key Checkpoints:
//    - Each vector hits the expected opcode
//    - The test ends with PASS
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_x86_opcode_486_tb;

    logic [ 3: 0][ 7: 0] i_instruction;
    logic o_opcode_x86_BSWAP; // byte_swap
    logic o_opcode_x86_CMPXCHG; // compare_and_exchange
    logic o_opcode_x86_CPUID; // CPU_identification
    logic o_opcode_x86_INVD; // invalidate_cache
    logic o_opcode_x86_INVLPG; // invalidate_TLB_entry
    logic o_opcode_x86_WBINVD; // writeback_and_invalidate_data_cache
    logic o_opcode_x86_XADD; // exchange_and_add
    logic o_opcode_x86_UD2; // undefined_instruction

    dec_x86_opcode_486 u_dut (
        .o_opcode_x86_BSWAP   (o_opcode_x86_BSWAP),
        .o_opcode_x86_CMPXCHG (o_opcode_x86_CMPXCHG),
        .o_opcode_x86_CPUID   (o_opcode_x86_CPUID),
        .o_opcode_x86_INVD    (o_opcode_x86_INVD),
        .o_opcode_x86_INVLPG  (o_opcode_x86_INVLPG),
        .o_opcode_x86_WBINVD  (o_opcode_x86_WBINVD),
        .o_opcode_x86_XADD    (o_opcode_x86_XADD),
        .o_opcode_x86_UD2     (o_opcode_x86_UD2),
        .i_instruction        (i_instruction)
    );

    // Exhaustively apply 486-era x86 opcodes and assert exactly one opcodehit per encoding.
    // Verification objectives:
    //   - Directed verification of 486-generation x86 opcode decode
    //   - Verify hit flags for CMPXCHG/CPUID/INVD/WBINVD/XADD/UD2
    // Key checkpoints:
    //   - Each vector hits the expected opcode
    //   - The test ends with PASS
    // Test sequence:
    //   - Drive i_instruction[1] from 8'h00.
    //   - Drive i_instruction[2] from 8'h00.
    //   - Drive i_instruction[3] from 8'h00.
    //   - Advance simulation time by 1 1 ns.
    //   - Drive i_instruction[1] from 8'hB0.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Drive i_instruction[1] from 8'hA2.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Drive i_instruction[1] from 8'h08.
    initial begin
        // Default neutral stimulus
        i_instruction[0] = 8'h00;
        i_instruction[1] = 8'h00;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        // Vector 1: o_opcode_x86_CMPXCHG_compare_and_exchange
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hB0;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSWAP !== 1'b0) ||
            (o_opcode_x86_CMPXCHG !== 1'b1) ||
            (o_opcode_x86_CPUID !== 1'b0) ||
            (o_opcode_x86_INVD !== 1'b0) ||
            (o_opcode_x86_INVLPG !== 1'b0) ||
            (o_opcode_x86_WBINVD !== 1'b0) ||
            (o_opcode_x86_XADD !== 1'b0) ||
            (o_opcode_x86_UD2 !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_486 vector 1 (o_opcode_x86_CMPXCHG_compare_and_exchange)");
            $finish(1);
        end
        // Vector 2: o_opcode_x86_CPUID_CPU_identification
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hA2;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSWAP !== 1'b0) ||
            (o_opcode_x86_CMPXCHG !== 1'b0) ||
            (o_opcode_x86_CPUID !== 1'b1) ||
            (o_opcode_x86_INVD !== 1'b0) ||
            (o_opcode_x86_INVLPG !== 1'b0) ||
            (o_opcode_x86_WBINVD !== 1'b0) ||
            (o_opcode_x86_XADD !== 1'b0) ||
            (o_opcode_x86_UD2 !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_486 vector 2 (o_opcode_x86_CPUID_CPU_identification)");
            $finish(1);
        end
        // Vector 3: o_opcode_x86_INVD_invalidate_cache
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h08;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSWAP !== 1'b0) ||
            (o_opcode_x86_CMPXCHG !== 1'b0) ||
            (o_opcode_x86_CPUID !== 1'b0) ||
            (o_opcode_x86_INVD !== 1'b1) ||
            (o_opcode_x86_INVLPG !== 1'b0) ||
            (o_opcode_x86_WBINVD !== 1'b0) ||
            (o_opcode_x86_XADD !== 1'b0) ||
            (o_opcode_x86_UD2 !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_486 vector 3 (o_opcode_x86_INVD_invalidate_cache)");
            $finish(1);
        end
        // Vector 4: o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h09;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSWAP !== 1'b0) ||
            (o_opcode_x86_CMPXCHG !== 1'b0) ||
            (o_opcode_x86_CPUID !== 1'b0) ||
            (o_opcode_x86_INVD !== 1'b0) ||
            (o_opcode_x86_INVLPG !== 1'b0) ||
            (o_opcode_x86_WBINVD !== 1'b1) ||
            (o_opcode_x86_XADD !== 1'b0) ||
            (o_opcode_x86_UD2 !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_486 vector 4 (o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache)");
            $finish(1);
        end
        // Vector 5: o_opcode_x86_XADD_exchange_and_add
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'hC0;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSWAP !== 1'b0) ||
            (o_opcode_x86_CMPXCHG !== 1'b0) ||
            (o_opcode_x86_CPUID !== 1'b0) ||
            (o_opcode_x86_INVD !== 1'b0) ||
            (o_opcode_x86_INVLPG !== 1'b0) ||
            (o_opcode_x86_WBINVD !== 1'b0) ||
            (o_opcode_x86_XADD !== 1'b1) ||
            (o_opcode_x86_UD2 !== 1'b0)
        ) begin
            $display("FAIL dec_x86_opcode_486 vector 5 (o_opcode_x86_XADD_exchange_and_add)");
            $finish(1);
        end
        // Vector 6: o_opcode_x86_UD2_undefined_instruction
        i_instruction[0] = 8'h0F;
        i_instruction[1] = 8'h0B;
        i_instruction[2] = 8'h00;
        i_instruction[3] = 8'h00;
        #1;
        if (
            (o_opcode_x86_BSWAP !== 1'b0) ||
            (o_opcode_x86_CMPXCHG !== 1'b0) ||
            (o_opcode_x86_CPUID !== 1'b0) ||
            (o_opcode_x86_INVD !== 1'b0) ||
            (o_opcode_x86_INVLPG !== 1'b0) ||
            (o_opcode_x86_WBINVD !== 1'b0) ||
            (o_opcode_x86_XADD !== 1'b0) ||
            (o_opcode_x86_UD2 !== 1'b1)
        ) begin
            $display("FAIL dec_x86_opcode_486 vector 6 (o_opcode_x86_UD2_undefined_instruction)");
            $finish(1);
        end
        $display("PASS dec_x86_opcode_486_tb");
        $finish;
    end

endmodule
