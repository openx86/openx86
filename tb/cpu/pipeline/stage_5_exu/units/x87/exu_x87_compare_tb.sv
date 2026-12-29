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
//  File       : exu_x87_compare_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_x87_compare test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_x87_compare test
// ============================================================================

module exu_x87_compare_tb;

    logic [79: 0] i_st0;
    logic [79: 0] i_operand;
    logic i_active;
    logic i_quiet;
    logic o_unordered;
    logic o_equal;
    logic o_less;
    logic [ 5: 0] o_exceptions;

    exu_x87_compare u_dut (
        .i_st0        (i_st0),
        .i_operand    (i_operand),
        .i_active     (i_active),
        .i_quiet      (i_quiet),
        .o_unordered  (o_unordered),
        .o_equal      (o_equal),
        .o_less       (o_less),
        .o_exceptions (o_exceptions)
    );

    initial begin
        i_st0 = 80'h3fff_8000_0000_0000_0000;
        i_operand = 80'h4000_8000_0000_0000_0000;
        i_active = 1'b1;
        i_quiet = 1'b0;
        #1;
        if (!o_less || o_equal || o_unordered || o_exceptions != 0) $fatal(1, "Compare mismatch");
        i_operand = i_st0;
        #1;
        if (!o_equal || o_less) $fatal(1, "Equal mismatch");
        $display("PASS exu_x87_compare_tb");
        $finish;
    end

endmodule
