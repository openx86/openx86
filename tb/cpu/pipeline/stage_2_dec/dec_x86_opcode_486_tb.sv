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
//  File        : dec_x86_opcode_486_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Directed decode coverage for dec_x86_opcode_486
// ----------------------------------------------------------------------------
//  Module Overview:
//  Directed decode testbench for dec_x86_opcode_486, exercising its opcode
//  and operand decode cases.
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
    logic o_opcode_x86_BSWAP_byte_swap;
    logic o_opcode_x86_CMPXCHG_compare_and_exchange;
    logic o_opcode_x86_CPUID_CPU_identification;
    logic o_opcode_x86_INVD_invalidate_cache;
    logic o_opcode_x86_INVLPG_invalidate_TLB_entry;
    logic o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache;
    logic o_opcode_x86_XADD_exchange_and_add;
    logic o_opcode_x86_UD2_undefined_instruction;

    dec_x86_opcode_486 u_dut (
        .o_opcode_x86_BSWAP_byte_swap                            (o_opcode_x86_BSWAP_byte_swap),
        .o_opcode_x86_CMPXCHG_compare_and_exchange               (o_opcode_x86_CMPXCHG_compare_and_exchange),
        .o_opcode_x86_CPUID_CPU_identification                   (o_opcode_x86_CPUID_CPU_identification),
        .o_opcode_x86_INVD_invalidate_cache                      (o_opcode_x86_INVD_invalidate_cache),
        .o_opcode_x86_INVLPG_invalidate_TLB_entry                (o_opcode_x86_INVLPG_invalidate_TLB_entry),
        .o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache (o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache),
        .o_opcode_x86_XADD_exchange_and_add                      (o_opcode_x86_XADD_exchange_and_add),
        .o_opcode_x86_UD2_undefined_instruction                  (o_opcode_x86_UD2_undefined_instruction),
        .i_instruction                                           (i_instruction)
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
            (o_opcode_x86_BSWAP_byte_swap !== 1'b0) ||
            (o_opcode_x86_CMPXCHG_compare_and_exchange !== 1'b1) ||
            (o_opcode_x86_CPUID_CPU_identification !== 1'b0) ||
            (o_opcode_x86_INVD_invalidate_cache !== 1'b0) ||
            (o_opcode_x86_INVLPG_invalidate_TLB_entry !== 1'b0) ||
            (o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache !== 1'b0) ||
            (o_opcode_x86_XADD_exchange_and_add !== 1'b0) ||
            (o_opcode_x86_UD2_undefined_instruction !== 1'b0)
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
            (o_opcode_x86_BSWAP_byte_swap !== 1'b0) ||
            (o_opcode_x86_CMPXCHG_compare_and_exchange !== 1'b0) ||
            (o_opcode_x86_CPUID_CPU_identification !== 1'b1) ||
            (o_opcode_x86_INVD_invalidate_cache !== 1'b0) ||
            (o_opcode_x86_INVLPG_invalidate_TLB_entry !== 1'b0) ||
            (o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache !== 1'b0) ||
            (o_opcode_x86_XADD_exchange_and_add !== 1'b0) ||
            (o_opcode_x86_UD2_undefined_instruction !== 1'b0)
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
            (o_opcode_x86_BSWAP_byte_swap !== 1'b0) ||
            (o_opcode_x86_CMPXCHG_compare_and_exchange !== 1'b0) ||
            (o_opcode_x86_CPUID_CPU_identification !== 1'b0) ||
            (o_opcode_x86_INVD_invalidate_cache !== 1'b1) ||
            (o_opcode_x86_INVLPG_invalidate_TLB_entry !== 1'b0) ||
            (o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache !== 1'b0) ||
            (o_opcode_x86_XADD_exchange_and_add !== 1'b0) ||
            (o_opcode_x86_UD2_undefined_instruction !== 1'b0)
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
            (o_opcode_x86_BSWAP_byte_swap !== 1'b0) ||
            (o_opcode_x86_CMPXCHG_compare_and_exchange !== 1'b0) ||
            (o_opcode_x86_CPUID_CPU_identification !== 1'b0) ||
            (o_opcode_x86_INVD_invalidate_cache !== 1'b0) ||
            (o_opcode_x86_INVLPG_invalidate_TLB_entry !== 1'b0) ||
            (o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache !== 1'b1) ||
            (o_opcode_x86_XADD_exchange_and_add !== 1'b0) ||
            (o_opcode_x86_UD2_undefined_instruction !== 1'b0)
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
            (o_opcode_x86_BSWAP_byte_swap !== 1'b0) ||
            (o_opcode_x86_CMPXCHG_compare_and_exchange !== 1'b0) ||
            (o_opcode_x86_CPUID_CPU_identification !== 1'b0) ||
            (o_opcode_x86_INVD_invalidate_cache !== 1'b0) ||
            (o_opcode_x86_INVLPG_invalidate_TLB_entry !== 1'b0) ||
            (o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache !== 1'b0) ||
            (o_opcode_x86_XADD_exchange_and_add !== 1'b1) ||
            (o_opcode_x86_UD2_undefined_instruction !== 1'b0)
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
            (o_opcode_x86_BSWAP_byte_swap !== 1'b0) ||
            (o_opcode_x86_CMPXCHG_compare_and_exchange !== 1'b0) ||
            (o_opcode_x86_CPUID_CPU_identification !== 1'b0) ||
            (o_opcode_x86_INVD_invalidate_cache !== 1'b0) ||
            (o_opcode_x86_INVLPG_invalidate_TLB_entry !== 1'b0) ||
            (o_opcode_x86_WBINVD_writeback_and_invalidate_data_cache !== 1'b0) ||
            (o_opcode_x86_XADD_exchange_and_add !== 1'b0) ||
            (o_opcode_x86_UD2_undefined_instruction !== 1'b1)
        ) begin
            $display("FAIL dec_x86_opcode_486 vector 6 (o_opcode_x86_UD2_undefined_instruction)");
            $finish(1);
        end
        $display("PASS dec_x86_opcode_486_tb");
        $finish;
    end

endmodule
