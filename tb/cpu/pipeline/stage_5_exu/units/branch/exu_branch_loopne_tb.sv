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
//  File       : exu_branch_loopne_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_branch_loopne test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_branch_loopne test
// ============================================================================

module exu_branch_loopne_tb;

    logic i_count_zero;
    logic i_dec_zero;
    logic i_zf;
    logic [31: 0] i_dec;
    logic o_taken;
    logic o_count_we;
    logic [31: 0] o_count;

    exu_branch_loopne u_dut (
        .i_count_zero (i_count_zero),
        .i_dec_zero   (i_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (i_dec),
        .o_taken      (o_taken),
        .o_count_we   (o_count_we),
        .o_count      (o_count)
    );

    initial begin
        for (int k = 0; k < 8; k++) begin
            {i_count_zero, i_dec_zero, i_zf} = 3'(k);
            i_dec = 32'h1234_5678;
            #1;
            if (o_taken !== (!i_dec_zero && !i_zf) || o_count_we != 1'b1 || o_count != i_dec) $fatal(1, "Branch mismatch");
        end
        $display("PASS exu_branch_loopne_tb");
        $finish;
    end

endmodule
