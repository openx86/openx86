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
//  File        : exu_mmx_psrlw_imm_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking PSRLW_IMM execution unit test
// ============================================================================

module exu_mmx_psrlw_imm_tb;
    logic [63: 0] src1;
    logic [ 7: 0] imm8;
    logic [63: 0] result;

    exu_mmx_psrlw_imm u_dut (
        .i_src1   (src1),
        .i_imm8   (imm8),
        .o_result (result)
    );

    initial begin
        src1 = 64'h0000000000000000;
        imm8 = 8'h00;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'hffffffffffffffff;
        imm8 = 8'hff;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h7f807f807f807f80;
        imm8 = 8'h01;
        #1;
        if (result !== 64'h3fc03fc03fc03fc0) $fatal(1, "Result mismatch");
        src1 = 64'h80007fff0001ffff;
        imm8 = 8'h0f;
        #1;
        if (result !== 64'h0001000000000001) $fatal(1, "Result mismatch");
        src1 = 64'h1122334455667788;
        imm8 = 8'h10;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h00;
        #1;
        if (result !== 64'h80017fff0001ffff) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h01;
        #1;
        if (result !== 64'h40003fff00007fff) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h0f;
        #1;
        if (result !== 64'h0001000000000001) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h10;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h1f;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h20;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h3f;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h40;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'hff;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h00;
        #1;
        if (result !== 64'h80017fff0001ffff) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h00;
        #1;
        if (result !== 64'h80017fff0001ffff) $fatal(1, "Result mismatch");
        src1 = 64'h463471955bbd3d0d;
        imm8 = 8'had;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'hf4522ffe508c365e;
        imm8 = 8'h72;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'hce2a0e8f0f41c56b;
        imm8 = 8'h29;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h0af18d9fa283a49b;
        imm8 = 8'h65;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h365f7d3a370b9d15;
        imm8 = 8'hdb;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'hb36b84f7024a6b34;
        imm8 = 8'h4c;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'hf8acdc72dbb72ff6;
        imm8 = 8'h7c;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h99a412e3cef7a047;
        imm8 = 8'hf9;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h002cb9bb2ec273bd;
        imm8 = 8'hfd;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'he5aed4a3415d2652;
        imm8 = 8'h3c;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'he0af71e766c7c9d3;
        imm8 = 8'hbe;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h0652045f5342e46e;
        imm8 = 8'h8f;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        $display("PASS exu_mmx_psrlw_imm_tb");
        $finish;
    end

endmodule
