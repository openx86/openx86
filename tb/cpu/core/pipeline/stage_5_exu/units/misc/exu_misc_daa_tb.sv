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
//  File       : exu_misc_daa_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_misc_daa execution unit test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_misc_daa execution unit test
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_misc_reference.svh"

module exu_misc_daa_tb;
    logic [31: 0] src1_data;
    logic af;
    logic cf;
    logic [ 1: 0] mem_size;
    logic [31: 0] cpuid_eax;
    exu_result_t result;
    exu_result_t expected;

    exu_misc_daa u_dut (
        .i_src1_data (src1_data),
        .i_af        (af),
        .i_cf        (cf),
        .o_result    (result)
    );
    exu_misc_reference u_reference (
        .i_src1_data (src1_data),
        .i_src2_data (32'd0),
        .i_immediate (32'(`MISC_SUB_DAA)),
        .i_has_imm   (1'b0),
        .i_af        (af),
        .i_cf        (cf),
        .i_mem_size  (mem_size),
        .i_cpuid_eax (cpuid_eax),
        .o_result    (expected)
    );

    initial begin
        for (int k = 0; k < 32; k++) begin
            src1_data = (k == 0) ? 32'd0 : 32'h9e37_79b9 * k;
            af = 1'(k);
            cf = 1'(k >> 1);
            mem_size = 2'(k >> 2);
            cpuid_eax = 32'h1234_5678 ^ k;
            #1;
            if (result !== expected) $fatal(1, "Result mismatch");
        end
        $display("PASS exu_misc_daa_tb");
        $finish;
    end

endmodule
