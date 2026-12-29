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
//  File       : exu_x87_fyl2x_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:37:12 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking FYL2X special-case test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking FYL2X special-case test
// ============================================================================

`include "exu_common.h.sv"

module exu_x87_fyl2x_tb;

    logic [79: 0] a;
    logic [79: 0] b;
    logic signed [31: 0] exponent;
    logic [63: 0] sig;
    logic [ 1: 0] rounding;
    exu_x87_trans_special_t result;

    exu_x87_fyl2x u_dut (
        .i_a       (a),
        .i_b       (b),
        .i_exp     (exponent),
        .i_sig     (sig),
        .i_round   (rounding),
        .o_special (result)
    );

    initial begin
        a = 80'd0;
        b = 80'h3fff_8000_0000_0000_0000;
        exponent = 32'sd0;
        sig = 64'd0;
        rounding = 2'b00;
        #1;
        if (!result.special) $fatal(1, "Expected special result");
        if (!result.flags[2] || result.result != 80'hffff_8000_0000_0000_0000) $fatal(1, "Special result mismatch");
        $display("PASS exu_x87_fyl2x_tb");
        $finish;
    end

endmodule
