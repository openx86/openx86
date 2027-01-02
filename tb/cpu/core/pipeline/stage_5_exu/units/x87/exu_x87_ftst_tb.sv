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
//  File       : exu_x87_ftst_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:37:12 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_x87_ftst test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_x87_ftst test
// ============================================================================

`include "exu_common.h.sv"

module exu_x87_ftst_tb;

    exu_x87_compare_req_t o_req;

    exu_x87_ftst u_dut (
        .o_req (o_req)
    );

    initial begin
        #1;
        if (!o_req.active || o_req.quiet != 1'b0 || o_req.eflags != 1'b0) $fatal(1, "Control mismatch");
        if (o_req.operand != 0) $fatal(1, "Zero mismatch");
        $display("PASS exu_x87_ftst_tb");
        $finish;
    end

endmodule
