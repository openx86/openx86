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
//  File       : exu_branch_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_branch result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_branch_tb;
    logic [2: 0]  i_kind;
    logic         i_count_zero;
    logic         i_dec_zero;
    logic         i_zf;
    logic [31: 0] i_dec;
    logic         o_valid;
    logic         o_taken;
    logic         o_count_we;
    logic [31: 0] o_count;

    exu_branch dut (
        .i_kind             (i_kind),
        .i_count_zero       (i_count_zero),
        .i_dec_zero         (i_dec_zero),
        .i_zf               (i_zf),
        .i_dec              (i_dec),
        .o_valid            (o_valid),
        .o_taken            (o_taken),
        .o_count_we         (o_count_we),
        .o_count            (o_count)
    );

    initial begin
        i_kind = '0;
        i_count_zero = '0;
        i_dec_zero = '0;
        i_zf = '0;
        i_dec = '0;
        i_kind = `UOP_BRANCH_CXZ; i_count_zero = 1;
        #1;
        if (!(o_valid && o_taken && !o_count_we)) $fatal(1, "exu_branch selection mismatch");
        i_kind = `UOP_BRANCH_LOOPE; i_dec = 3; i_zf = 1;
        #1;
        if (!(o_valid && o_taken && o_count_we && o_count == 3)) $fatal(1, "exu_branch selection mismatch");
        $display("exu_branch_tb PASS");
        $finish;
    end
endmodule
