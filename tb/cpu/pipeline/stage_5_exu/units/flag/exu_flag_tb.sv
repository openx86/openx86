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
//  File       : exu_flag_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_flag result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_flag_tb;
    logic [7: 0]  i_subcode;
    logic         i_cf;
    logic         i_pf;
    logic         i_af;
    logic         i_zf;
    logic         i_sf;
    logic         i_of;
    logic [31: 0] i_src1_data;
    exu_result_t  o_result;
    logic [31: 0] o_lahf;
    exu_result_t  o_sahf;

    exu_flag dut (
        .i_subcode          (i_subcode),
        .i_cf               (i_cf),
        .i_pf               (i_pf),
        .i_af               (i_af),
        .i_zf               (i_zf),
        .i_sf               (i_sf),
        .i_of               (i_of),
        .i_src1_data        (i_src1_data),
        .o_result           (o_result),
        .o_lahf             (o_lahf),
        .o_sahf             (o_sahf)
    );

    initial begin
        i_subcode = '0;
        i_cf = '0;
        i_pf = '0;
        i_af = '0;
        i_zf = '0;
        i_sf = '0;
        i_of = '0;
        i_src1_data = '0;
        i_subcode = 1; i_cf = 1;
        #1;
        if (!(!o_result.cf)) $fatal(1, "exu_flag selection mismatch");
        i_subcode = 2; i_cf = 0;
        #1;
        if (!(o_result.cf)) $fatal(1, "exu_flag selection mismatch");
        $display("exu_flag_tb PASS");
        $finish;
    end
endmodule
