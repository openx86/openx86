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
//  File       : exu_misc_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_misc result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_misc_tb;
    logic [7: 0]  i_subcode;
    logic [31: 0] i_src1_data;
    logic [31: 0] i_cpuid_eax;
    logic [1: 0]  i_mem_size;
    logic         i_af;
    logic         i_cf;
    exu_result_t  o_result;

    exu_misc dut (
        .i_subcode          (i_subcode),
        .i_src1_data        (i_src1_data),
        .i_cpuid_eax        (i_cpuid_eax),
        .i_mem_size         (i_mem_size),
        .i_af               (i_af),
        .i_cf               (i_cf),
        .o_result           (o_result)
    );

    initial begin
        i_subcode = '0;
        i_src1_data = '0;
        i_cpuid_eax = '0;
        i_mem_size = '0;
        i_af = '0;
        i_cf = '0;
        i_subcode = `MISC_SUB_BSWAP; i_src1_data = 32'h12345678;
        #1;
        if (!(o_result.result == 32'h78563412)) $fatal(1, "exu_misc selection mismatch");
        i_subcode = 8'hff;
        #1;
        if (!(o_result == '0)) $fatal(1, "exu_misc selection mismatch");
        $display("exu_misc_tb PASS");
        $finish;
    end
endmodule
