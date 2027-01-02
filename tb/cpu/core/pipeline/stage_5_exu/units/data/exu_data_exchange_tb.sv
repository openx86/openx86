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
//  File       : exu_data_exchange_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_data_exchange result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_data_exchange_tb;
    logic         i_compare;
    logic [31: 0] i_a;
    logic [31: 0] i_b;
    logic         i_byte;
    logic         i_word;
    logic [4: 0]  i_sign_index;
    exu_result_t  o_result;
    logic         o_equal;

    exu_data_exchange dut (
        .i_compare          (i_compare),
        .i_a                (i_a),
        .i_b                (i_b),
        .i_byte             (i_byte),
        .i_word             (i_word),
        .i_sign_index       (i_sign_index),
        .o_result           (o_result),
        .o_equal            (o_equal)
    );

    initial begin
        i_compare = '0;
        i_a = '0;
        i_b = '0;
        i_byte = '0;
        i_word = '0;
        i_sign_index = '0;
        i_a = 127; i_b = 1; i_byte = 1; i_sign_index = 7;
        #1;
        if (!(o_result.result == 128 && o_result.of)) $fatal(1, "exu_data_exchange selection mismatch");
        i_compare = 1; i_a = 3; i_b = 3;
        #1;
        if (!(o_equal && o_result.zf)) $fatal(1, "exu_data_exchange selection mismatch");
        $display("exu_data_exchange_tb PASS");
        $finish;
    end
endmodule
