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
//  File       : exu_mmx_pmullw_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking PMULLW execution unit test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking PMULLW execution unit test
// ============================================================================

module exu_mmx_pmullw_tb;
    logic [63: 0] src1;
    logic [63: 0] src2;
    logic [63: 0] result;

    exu_mmx_pmullw u_dut (
        .i_src1   (src1),
        .i_src2   (src2),
        .o_result (result)
    );

    initial begin
        src1 = 64'h0000000000000000;
        src2 = 64'h0000000000000000;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'hffffffffffffffff;
        src2 = 64'hffffffffffffffff;
        #1;
        if (result !== 64'h0001000100010001) $fatal(1, "Result mismatch");
        src1 = 64'h7f807f807f807f80;
        src2 = 64'h0101010101010101;
        #1;
        if (result !== 64'hff80ff80ff80ff80) $fatal(1, "Result mismatch");
        src1 = 64'h80007fff0001ffff;
        src2 = 64'hffff000180007fff;
        #1;
        if (result !== 64'h80007fff80008001) $fatal(1, "Result mismatch");
        src1 = 64'h1122334455667788;
        src2 = 64'haabbccddeeff0011;
        #1;
        if (result !== 64'h17d671b4e49af008) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        src2 = 64'h0000000000000000;
        #1;
        if (result !== 64'h0000000000000000) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        src2 = 64'h0000000000000001;
        #1;
        if (result !== 64'h000000000000ffff) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        src2 = 64'h000000000000000f;
        #1;
        if (result !== 64'h000000000000fff1) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        src2 = 64'h0000000000000010;
        #1;
        if (result !== 64'h000000000000fff0) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        src2 = 64'h000000000000001f;
        #1;
        if (result !== 64'h000000000000ffe1) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        src2 = 64'h0000000000000020;
        #1;
        if (result !== 64'h000000000000ffe0) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        src2 = 64'h000000000000003f;
        #1;
        if (result !== 64'h000000000000ffc1) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        src2 = 64'h0000000000000040;
        #1;
        if (result !== 64'h000000000000ffc0) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        src2 = 64'h00000000000000ff;
        #1;
        if (result !== 64'h000000000000ff01) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        src2 = 64'h0000000000000100;
        #1;
        if (result !== 64'h000000000000ff00) $fatal(1, "Result mismatch");
        src1 = 64'h80017fff0001ffff;
        src2 = 64'h0000010000000000;
        #1;
        if (result !== 64'h0000ff0000000000) $fatal(1, "Result mismatch");
        src1 = 64'h463471955bbd3d0d;
        src2 = 64'h521af7a18a08d58b;
        #1;
        if (result !== 64'hc94831b5bfe8f70f) $fatal(1, "Result mismatch");
        src1 = 64'hf4522ffe508c365e;
        src2 = 64'h7934614d89443072;
        #1;
        if (result !== 64'h62a8ad665130d5dc) $fatal(1, "Result mismatch");
        src1 = 64'hce2a0e8f0f41c56b;
        src2 = 64'hf5293abf393c8c72;
        #1;
        if (result !== 64'h36ba42b10c3c6da6) $fatal(1, "Result mismatch");
        src1 = 64'h0af18d9fa283a49b;
        src2 = 64'h150d7f11497200f3;
        #1;
        if (result !== 64'h533d488fb9563f21) $fatal(1, "Result mismatch");
        src1 = 64'h365f7d3a370b9d15;
        src2 = 64'ha42cc2a05b9cbfa8;
        #1;
        if (result !== 64'h3454384073b4c0c8) $fatal(1, "Result mismatch");
        src1 = 64'hb36b84f7024a6b34;
        src2 = 64'h8150c3d78a1f4641;
        #1;
        if (result !== 64'hfc70d0712af67034) $fatal(1, "Result mismatch");
        src1 = 64'hf8acdc72dbb72ff6;
        src2 = 64'h0a897562f2d79f8f;
        #1;
        if (result !== 64'hcc0c7da484b1946a) $fatal(1, "Result mismatch");
        src1 = 64'h99a412e3cef7a047;
        src2 = 64'hd2c28786311757e0;
        #1;
        if (result !== 64'hf64897d2df315f20) $fatal(1, "Result mismatch");
        src1 = 64'h002cb9bb2ec273bd;
        src2 = 64'h564cf4b185cd3056;
        #1;
        if (result !== 64'hd510a64b3b5a517e) $fatal(1, "Result mismatch");
        src1 = 64'he5aed4a3415d2652;
        src2 = 64'h9bacc15cbfbf5043;
        #1;
        if (result !== 64'haae84d942763a776) $fatal(1, "Result mismatch");
        src1 = 64'he0af71e766c7c9d3;
        src2 = 64'h97131522032f1f66;
        #1;
        if (result !== 64'he5fd13ae3389f712) $fatal(1, "Result mismatch");
        src1 = 64'h0652045f5342e46e;
        src2 = 64'ha53682b8c5f007d3;
        #1;
        if (result !== 64'h2f4c6248d7e048aa) $fatal(1, "Result mismatch");
        $display("PASS exu_mmx_pmullw_tb");
        $finish;
    end

endmodule
