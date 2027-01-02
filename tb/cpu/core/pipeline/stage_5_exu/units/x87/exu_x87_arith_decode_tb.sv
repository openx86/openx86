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
//  File       : exu_x87_arith_decode_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_x87_arith_decode result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_x87_arith_decode_tb;
    logic [5: 0]        i_subop;
    logic [10: 0]       i_opcode;
    logic [79: 0]       i_st0;
    logic [79: 0]       i_sti;
    logic [79: 0]       i_mem;
    logic               i_mem_access;
    logic [79: 0]       i_st1;
    exu_x87_arith_req_t o_result;

    exu_x87_arith_decode dut (
        .i_subop            (i_subop),
        .i_opcode           (i_opcode),
        .i_st0              (i_st0),
        .i_sti              (i_sti),
        .i_mem              (i_mem),
        .i_mem_access       (i_mem_access),
        .i_st1              (i_st1),
        .o_result           (o_result)
    );

    initial begin
        i_subop = '0;
        i_opcode = '0;
        i_st0 = '0;
        i_sti = '0;
        i_mem = '0;
        i_mem_access = '0;
        i_st1 = '0;
        i_subop = `EXE_X87_FADD; i_st0 = 80'd3; i_sti = 80'd4;
        #1;
        if (!(o_result.add && o_result.lhs == 3 && o_result.rhs == 4)) $fatal(1, "exu_x87_arith_decode selection mismatch");
        i_subop = `EXE_X87_FMUL; i_mem_access = 1; i_mem = 80'd9;
        #1;
        if (!(o_result.mul && o_result.rhs == 9)) $fatal(1, "exu_x87_arith_decode selection mismatch");
        $display("exu_x87_arith_decode_tb PASS");
        $finish;
    end
endmodule
