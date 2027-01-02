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
//  File       : exu_data_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_data result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_data_tb;
    logic [5: 0]  i_opcode;
    logic [31: 0] i_src1_data;
    logic [31: 0] i_src2_data;
    logic [31: 0] i_immediate;
    logic         i_has_imm;
    logic [31: 0] i_displacement;
    logic         i_agu_base;
    logic         i_agu_index;
    logic [1: 0]  i_sib_scale;
    logic [3: 0]  i_tttn;
    logic         i_cf;
    logic         i_pf;
    logic         i_zf;
    logic         i_sf;
    logic         i_of;
    logic [1: 0]  i_mem_size;
    exu_result_t  o_result;

    exu_data dut (
        .i_opcode           (i_opcode),
        .i_src1_data        (i_src1_data),
        .i_src2_data        (i_src2_data),
        .i_immediate        (i_immediate),
        .i_has_imm          (i_has_imm),
        .i_displacement     (i_displacement),
        .i_agu_base         (i_agu_base),
        .i_agu_index        (i_agu_index),
        .i_sib_scale        (i_sib_scale),
        .i_tttn             (i_tttn),
        .i_cf               (i_cf),
        .i_pf               (i_pf),
        .i_zf               (i_zf),
        .i_sf               (i_sf),
        .i_of               (i_of),
        .i_mem_size         (i_mem_size),
        .o_result           (o_result)
    );

    initial begin
        i_opcode = '0;
        i_src1_data = '0;
        i_src2_data = '0;
        i_immediate = '0;
        i_has_imm = '0;
        i_displacement = '0;
        i_agu_base = '0;
        i_agu_index = '0;
        i_sib_scale = '0;
        i_tttn = '0;
        i_cf = '0;
        i_pf = '0;
        i_zf = '0;
        i_sf = '0;
        i_of = '0;
        i_mem_size = '0;
        i_opcode = `UOP_MOV; i_src2_data = 42;
        #1;
        if (!(o_result.result == 42)) $fatal(1, "exu_data selection mismatch");
        i_opcode = `UOP_SETCC; i_tttn = 4; i_zf = 1;
        #1;
        if (!(o_result.result == 1)) $fatal(1, "exu_data selection mismatch");
        $display("exu_data_tb PASS");
        $finish;
    end
endmodule
