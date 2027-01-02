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
//  File       : exu_x87_trans_special_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_x87_trans_special result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_x87_trans_special_tb;
    logic [3: 0]            i_op;
    logic [79: 0]           i_a;
    logic [79: 0]           i_b;
    logic signed [31: 0]    i_exp;
    logic [63: 0]           i_sig;
    logic [1: 0]            i_round;
    exu_x87_trans_special_t o_result;

    exu_x87_trans_special dut (
        .i_op               (i_op),
        .i_a                (i_a),
        .i_b                (i_b),
        .i_exp              (i_exp),
        .i_sig              (i_sig),
        .i_round            (i_round),
        .o_result           (o_result)
    );

    initial begin
        i_op = '0;
        i_a = '0;
        i_b = '0;
        i_exp = '0;
        i_sig = '0;
        i_round = '0;
        i_op = 0; i_a = 0;
        #1;
        if (!(o_result.special && o_result.result == 0)) $fatal(1, "exu_x87_trans_special selection mismatch");
        i_op = 4'h4;
        #1;
        if (!(o_result.special && o_result.flags[0])) $fatal(1, "exu_x87_trans_special selection mismatch");
        $display("exu_x87_trans_special_tb PASS");
        $finish;
    end
endmodule
