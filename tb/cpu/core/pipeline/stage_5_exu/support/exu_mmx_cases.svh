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
//  File        : exu_mmx_cases.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : MMX execution unit coverage testbench
// ----------------------------------------------------------------------------
//  Module Overview:
//  Self-checking testbench for exu_mmx covering representative packed
//  arithmetic, saturation, multiply, compare, logical, shift, pack and unpack
//  operations on 64-bit MMX operands.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify MMX execution unit packed arithmetic, saturation, multiply, compare, and logic
//    - Verify shift, pack, and unpack operations on 64-bit operands
//  Test Flow:
//    1. Apply MMX operation vectors one at a time via the check task
//    2. Compare 64-bit results against expected values
//    3. Summarize results for all vectors
//  Key Checkpoints:
//    - Each MMX vector produces the correct result
//    - No failing items
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"
`include "exu_common.h.sv"

module exu_mmx_cases (output logic done);
    initial done = 1'b0;

    logic [ 7: 0] subop;
    logic [63: 0] src1;
    logic [63: 0] src2;
    logic [ 7: 0] imm8;
    logic [63: 0] result;

    exu_mmx_test_adapter u_dut (
        .i_subop  (subop),
        .i_src1   (src1),
        .i_src2   (src2),
        .i_imm8   (imm8),
        .o_result (result)
    );

    // Compare the MMX result against an expected 64-bit pattern and stop on mismatch.
    // Operation:
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    task automatic check(input string name, input logic [63: 0] exp);
        #1;
        if (result !== exp) begin
            $display("FAIL %s: got=%016h exp=%016h", name, result, exp);
            $fatal(1, "Test failed");
        end
    endtask

    // Exercise MMX arithmetic and saturation suboperations with representative operands.
    // Verification objectives:
    //   - Verify MMX execution unit packed arithmetic, saturation, multiply, compare, and logic
    //   - Verify shift, pack, and unpack operations on 64-bit operands
    // Key checkpoints:
    //   - Each MMX vector produces the correct result
    //   - No failing items
    // Test sequence:
    //   - Drive src1 from 64'h0102_0304_0506_0708.
    //   - Drive src2 from 64'h1010_1010_1010_1010.
    //   - Drive imm8 from 8'd0.
    //   - Drive subop from `MMX_OP_PADDB.
    //   - Invoke check to compare the MMX result against an expected 64-bit pattern and stop on mismatch.
    //   - Drive subop from `MMX_OP_PADDW.
    //   - Drive src1 from 64'h0001_0002_0003_0004.
    //   - Drive src2 from 64'h0001_0001_0001_0001.
    //   - Drive subop from `MMX_OP_PSUBD.
    //   - Drive src1 from 64'h0000_000A_0000_0005.
    initial begin
        src1 = 64'h0102_0304_0506_0708;
        src2 = 64'h1010_1010_1010_1010;
        imm8 = 8'd0;

        subop = `MMX_OP_PADDB;
        check("PADDB", 64'h1112_1314_1516_1718);

        subop = `MMX_OP_PADDW;
        src1 = 64'h0001_0002_0003_0004;
        src2 = 64'h0001_0001_0001_0001;
        check("PADDW", 64'h0002_0003_0004_0005);

        subop = `MMX_OP_PSUBD;
        src1 = 64'h0000_000A_0000_0005;
        src2 = 64'h0000_0003_0000_0007;
        check("PSUBD", 64'h0000_0007_FFFF_FFFE);

        subop = `MMX_OP_PADDSB;
        src1 = 64'h7F80_7F80_7F80_7F80;
        src2 = 64'h0101_0101_0101_0101;
        check("PADDSB", 64'h7F81_7F81_7F81_7F81);

        subop = `MMX_OP_PADDUSB;
        src1 = 64'hFF01_FF01_FF01_FF01;
        src2 = 64'h02FE_02FE_02FE_02FE;
        check("PADDUSB", 64'hFFFF_FFFF_FFFF_FFFF);

        subop = `MMX_OP_PMULLW;
        src1 = 64'h0003_0004_0005_0006;
        src2 = 64'h0002_0002_0002_0002;
        check("PMULLW", 64'h0006_0008_000A_000C);

        subop = `MMX_OP_PMADDWD;
        src1 = 64'h0002_0003_0004_0005;
        src2 = 64'h0001_0002_0001_0002;
        check("PMADDWD", 64'h0000_0008_0000_000E);

        subop = `MMX_OP_PCMPEQD;
        src1 = 64'h1234_5678_9ABC_DEF0;
        src2 = 64'h1234_5678_0000_0000;
        check("PCMPEQD", 64'hFFFF_FFFF_0000_0000);

        subop = `MMX_OP_PAND;
        src1 = 64'hF0F0_AAAA_5555_FFFF;
        src2 = 64'h0FF0_FFFF_0F0F_FF00;
        check("PAND", 64'h00F0_AAAA_0505_FF00);

        subop = `MMX_OP_PANDN;
        check("PANDN", 64'h0F00_5555_0A0A_0000);

        subop = `MMX_OP_PXOR;
        check("PXOR", 64'hFF00_5555_5A5A_00FF);

        subop = `MMX_OP_PSLLD_IMM;
        src1 = 64'h0000_0001_8000_0000;
        imm8 = 8'd4;
        check("PSLLD_IMM", 64'h0000_0010_0000_0000);

        subop = `MMX_OP_PSRLW_IMM;
        src1 = 64'h8001_8000_0001_0000;
        imm8 = 8'd1;
        check("PSRLW_IMM", 64'h4000_4000_0000_0000);

        subop = `MMX_OP_PSRAW_IMM;
        src1 = 64'h8000_7FFF_8000_0000;
        imm8 = 8'd1;
        check("PSRAW_IMM", 64'hC000_3FFF_C000_0000);

        subop = `MMX_OP_PSLLW;
        src1 = 64'h0001_0002_0003_0004;
        src2 = 64'h0000_0000_0000_0100;
        check("PSLLW count 256", 64'd0);
        subop = `MMX_OP_PSRLD;
        src2 = 64'h0000_0001_0000_0000;
        check("PSRLD high count", 64'd0);
        subop = `MMX_OP_PSRAW;
        src1 = 64'h8000_7fff_ffff_0001;
        src2 = 64'h8000_0000_0000_0000;
        check("PSRAW high count", 64'hffff_0000_ffff_0000);
        subop = `MMX_OP_PSRAD;
        src1 = 64'h8000_7fff_0001_0001;
        src2 = 64'h0000_0000_0000_0100;
        check("PSRAD count 256", 64'hffff_ffff_0000_0000);

        subop = `MMX_OP_PACKSSWB;
        src1 = 64'h0002_0001_FFFF_FFFE;
        src2 = 64'h0003_0004_0005_0006;
        check("PACKSSWB", 64'h0304_0506_0201_FFFE);

        subop = `MMX_OP_PACKUSWB;
        src1 = 64'h0000_FFFF_0001_0002;
        src2 = 64'h0003_0004_0005_0006;
        check("PACKUSWB", 64'h0304_0506_0000_0102);

        subop = `MMX_OP_PUNPCKLBW;
        src1 = 64'h1122_3344_5566_7788;
        src2 = 64'hAABB_CCDD_EEFF_0011;
        check("PUNPCKLBW", 64'hEE55_FF66_0077_1188);

        subop = `MMX_OP_PUNPCKHDQ;
        src1 = 64'h1122_3344_5566_7788;
        src2 = 64'hAABB_CCDD_EEFF_0011;
        check("PUNPCKHDQ", 64'hAABB_CCDD_1122_3344);

        $display("PASS exu_mmx_tb");
        done = 1'b1;
    end

endmodule
