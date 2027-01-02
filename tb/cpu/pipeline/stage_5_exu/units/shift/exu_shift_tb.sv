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
//  File       : exu_shift_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_shift result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_shift_tb;
    logic [5: 0]  i_opcode;
    logic [31: 0] i_src1_data;
    logic [31: 0] i_src2_data;
    logic [31: 0] i_immediate;
    logic         i_has_imm;
    logic [1: 0]  i_mem_size;
    logic         i_cf;
    logic [31: 0] i_ecx;
    exu_result_t  o_result;

    exu_shift dut (
        .i_opcode           (i_opcode),
        .i_src1_data        (i_src1_data),
        .i_src2_data        (i_src2_data),
        .i_immediate        (i_immediate),
        .i_has_imm          (i_has_imm),
        .i_mem_size         (i_mem_size),
        .i_cf               (i_cf),
        .i_ecx              (i_ecx),
        .o_result           (o_result)
    );

    initial begin
        i_opcode = '0;
        i_src1_data = '0;
        i_src2_data = '0;
        i_immediate = '0;
        i_has_imm = '0;
        i_mem_size = '0;
        i_cf = '0;
        i_ecx = '0;
        i_opcode = `UOP_SHL; i_src1_data = 1; i_src2_data = 2; i_mem_size = 2;
        #1;
        if (!(o_result.result == 4)) $fatal(1, "exu_shift selection mismatch");
        i_opcode = `UOP_SHR; i_src1_data = 8;
        #1;
        if (!(o_result.result == 2)) $fatal(1, "exu_shift selection mismatch");
        $display("exu_shift_tb PASS");
        $finish;
    end
endmodule
