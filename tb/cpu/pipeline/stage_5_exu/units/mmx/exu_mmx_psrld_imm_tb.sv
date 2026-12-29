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
//  File       : exu_mmx_psrld_imm_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking PSRLD_IMM execution unit test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking PSRLD_IMM execution unit test
// ============================================================================

module exu_mmx_psrld_imm_tb;
    logic [63: 0] src1;
    logic [ 7: 0] imm8;
    logic [63: 0] result;

    exu_mmx_psrld_imm u_dut (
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
        if (result !== 64'h0001000000000003) $fatal(1, "Result mismatch");
        src1 = 64'h1122334455667788;
        imm8 = 8'h10;
        #1;
        if (result !== 64'h0000112200005566) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h00;
        #1;
        if (result !== 64'h80017fff0001ffff) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h01;
        #1;
        if (result !== 64'h4000bfff0000ffff) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h0f;
        #1;
        if (result !== 64'h0001000200000003) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h10;
        #1;
        if (result !== 64'h0000800100000001) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        imm8 = 8'h1f;
        #1;
        if (result !== 64'h0000000100000000) $fatal(1, "Result mismatch");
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
        $display("PASS exu_mmx_psrld_imm_tb");
        $finish;
    end

endmodule
