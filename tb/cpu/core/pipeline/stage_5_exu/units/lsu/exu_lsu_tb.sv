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
//  File       : exu_lsu_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_lsu result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_lsu_tb;
    logic         i_store;
    logic [31: 0] i_base;
    logic [31: 0] i_displacement;
    logic [31: 0] i_data;
    logic         i_pending;
    logic         i_complete;
    logic [31: 0] o_address;
    logic         o_valid;
    logic         o_write;
    logic [31: 0] o_data;

    exu_lsu dut (
        .i_store            (i_store),
        .i_base             (i_base),
        .i_displacement     (i_displacement),
        .i_data             (i_data),
        .i_pending          (i_pending),
        .i_complete         (i_complete),
        .o_address          (o_address),
        .o_valid            (o_valid),
        .o_write            (o_write),
        .o_data             (o_data)
    );

    initial begin
        i_store = '0;
        i_base = '0;
        i_displacement = '0;
        i_data = '0;
        i_pending = '0;
        i_complete = '0;
        i_base = 100; i_displacement = 4;
        #1;
        if (!(o_valid && !o_write && o_address == 104)) $fatal(1, "exu_lsu selection mismatch");
        i_pending = 1;
        #1;
        if (!(!o_valid)) $fatal(1, "exu_lsu selection mismatch");
        i_store = 1; i_data = 42;
        #1;
        if (!(o_valid && o_write && o_data == 42)) $fatal(1, "exu_lsu selection mismatch");
        $display("exu_lsu_tb PASS");
        $finish;
    end
endmodule
