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
//  File       : exu_string_compare_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_string_compare test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_string_compare test
// ============================================================================

`include "exu_common.h.sv"

module exu_string_compare_tb;
    logic [31: 0] lhs, rhs;
    logic [ 1: 0] size;
    exu_result_t result;

    exu_string_compare u_dut (
        .i_lhs    (lhs),
        .i_rhs    (rhs),
        .i_size   (size),
        .o_result (result)
    );

    initial begin
        for (int n = 0; n < 3; n++) begin
            size = n[1: 0];
            lhs = n == 0 ? 32'h0000_0080 : n == 1 ? 32'h0000_8000 : 32'h8000_0000;
            rhs = 32'd0;
            #1;
            if (!result.sf || result.zf || result.cf) $fatal(1, "Sign mismatch");
            rhs = lhs;
            #1;
            if (!result.zf || result.cf || result.of || result.af) $fatal(1, "Equal mismatch");
            lhs = 32'd0;
            rhs = 32'd1;
            #1;
            if (!result.cf || !result.sf || !result.af || result.zf) $fatal(1, "Borrow mismatch");
        end
        $display("PASS exu_string_compare_tb");
        $finish;
    end
endmodule
