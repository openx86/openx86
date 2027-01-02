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
//  File       : exu_x87_fxtract_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_x87_fxtract test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_x87_fxtract test
// ============================================================================

module exu_x87_fxtract_tb;

    logic [79: 0] i_st0;
    logic [79: 0] o_significand;
    logic [79: 0] o_exponent;
    logic [ 5: 0] o_exceptions;

    exu_x87_fxtract u_dut (
        .i_st0         (i_st0),
        .o_significand (o_significand),
        .o_exponent    (o_exponent),
        .o_exceptions  (o_exceptions)
    );

    initial begin
        i_st0 = 80'h4000_8000_0000_0000_0000;
        #1;
        if (o_significand !== 80'h3fff_8000_0000_0000_0000 || o_exponent !== 80'h3fff_8000_0000_0000_0000 || o_exceptions != 0) $fatal(1, "Extract mismatch");
        i_st0 = 80'd0;
        #1;
        if (!o_exceptions[2]) $fatal(1, "Zero exception mismatch");
        $display("PASS exu_x87_fxtract_tb");
        $finish;
    end

endmodule
