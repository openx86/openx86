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
//  File       : exu_flag_std_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_flag_std execution unit test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_flag_std execution unit test
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_flag_ctrl_reference.svh"

module exu_flag_std_tb;
    logic cf;
    logic pf;
    logic af;
    logic zf;
    logic sf;
    logic of;
    exu_result_t result;
    exu_result_t expected;

    exu_flag_std u_dut (
        .i_cf     (cf),
        .i_pf     (pf),
        .i_af     (af),
        .i_zf     (zf),
        .i_sf     (sf),
        .i_of     (of),
        .o_result (result)
    );
    exu_flag_ctrl_reference u_reference (
        .i_cf        (cf),
        .i_pf        (pf),
        .i_af        (af),
        .i_zf        (zf),
        .i_sf        (sf),
        .i_of        (of),
        .i_immediate (32'h0000_0005),
        .o_result    (expected)
    );

    initial begin
        for (int k = 0; k < 32; k++) begin
            cf = 1'(k >> 0);
            pf = 1'(k >> 1);
            af = 1'(k >> 2);
            zf = 1'(k >> 3);
            sf = 1'(k >> 4);
            of = 1'(k >> 5);
            #1;
            if (result !== expected) $fatal(1, "Result mismatch");
        end
        $display("PASS exu_flag_std_tb");
        $finish;
    end

endmodule
