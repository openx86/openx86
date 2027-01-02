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
//  File       : exu_x87_constants_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_x87_constants result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_x87_constants_tb;
    logic [5: 0]  i_subop;
    logic [1: 0]  i_round;
    logic [79: 0] o_result;

    exu_x87_constants dut (
        .i_subop            (i_subop),
        .i_round            (i_round),
        .o_result           (o_result)
    );

    initial begin
        i_subop = '0;
        i_round = '0;
        i_subop = `EXE_X87_FLD1;
        #1;
        if (!(o_result == 80'h3fff_8000_0000_0000_0000)) $fatal(1, "exu_x87_constants selection mismatch");
        i_subop = `EXE_X87_FLDZ;
        #1;
        if (!(o_result == 0)) $fatal(1, "exu_x87_constants selection mismatch");
        $display("exu_x87_constants_tb PASS");
        $finish;
    end
endmodule
