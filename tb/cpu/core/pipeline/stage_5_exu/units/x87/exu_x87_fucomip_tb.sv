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
//  File       : exu_x87_fucomip_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:37:12 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_x87_fucomip test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_x87_fucomip test
// ============================================================================

`include "exu_common.h.sv"

module exu_x87_fucomip_tb;

    logic [79: 0] i_sti;
    logic [79: 0] i_mem;
    logic i_mem_access;
    exu_x87_compare_req_t o_req;

    exu_x87_fucomip u_dut (
        .i_sti        (i_sti),
        .i_mem        (i_mem),
        .i_mem_access (i_mem_access),
        .o_req        (o_req)
    );

    initial begin
        i_sti = 80'd1;
        i_mem = 80'd2;
        i_mem_access = 1'b0;
        #1;
        if (!o_req.active || o_req.quiet != 1'b1 || o_req.eflags != 1'b1) $fatal(1, "Control mismatch");
        if (o_req.operand != i_sti) $fatal(1, "Operand mismatch");
        i_mem_access = 1'b1;
        #1;
        if (o_req.operand != i_mem) $fatal(1, "Memory mismatch");
        $display("PASS exu_x87_fucomip_tb");
        $finish;
    end

endmodule
