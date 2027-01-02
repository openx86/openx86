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
//  File       : exu_string_requests_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_string_requests result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_string_requests_tb;
    logic [2: 0]     i_kind;
    logic            i_hold;
    logic            i_phase;
    logic            i_suppress;
    logic            i_done;
    logic [31: 0]    i_src_addr;
    logic [31: 0]    i_si;
    logic [31: 0]    i_di;
    logic [31: 0]    i_data;
    logic [31: 0]    i_src2;
    logic [1: 0]     i_size;
    logic [15: 0]    i_port;
    logic [31: 0]    i_src1;
    exu_string_req_t o_result;

    exu_string_requests dut (
        .i_kind             (i_kind),
        .i_hold             (i_hold),
        .i_phase            (i_phase),
        .i_suppress         (i_suppress),
        .i_done             (i_done),
        .i_src_addr         (i_src_addr),
        .i_si               (i_si),
        .i_di               (i_di),
        .i_data             (i_data),
        .i_src2             (i_src2),
        .i_size             (i_size),
        .i_port             (i_port),
        .i_src1             (i_src1),
        .o_result           (o_result)
    );

    initial begin
        i_kind = '0;
        i_hold = '0;
        i_phase = '0;
        i_suppress = '0;
        i_done = '0;
        i_src_addr = '0;
        i_si = '0;
        i_di = '0;
        i_data = '0;
        i_src2 = '0;
        i_size = '0;
        i_port = '0;
        i_src1 = '0;
        i_kind = `STRING_KIND_MOVS; i_src_addr = 42;
        #1;
        if (!(o_result.valid && !o_result.write_enable && o_result.address == 42)) $fatal(1, "exu_string_requests selection mismatch");
        i_hold = 1; i_phase = 1; i_di = 80; i_data = 7;
        #1;
        if (!(o_result.valid && o_result.write_enable && o_result.address == 80 && o_result.data == 7)) $fatal(1, "exu_string_requests selection mismatch");
        $display("exu_string_requests_tb PASS");
        $finish;
    end
endmodule
