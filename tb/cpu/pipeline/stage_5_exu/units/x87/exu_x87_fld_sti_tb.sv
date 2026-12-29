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
//  File       : exu_x87_fld_sti_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:37:12 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking FLD_STI request test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking FLD_STI request test
// ============================================================================

`include "exu_common.h.sv"

module exu_x87_fld_sti_tb;

    logic [79: 0] sti;
    exu_x87_mem_req_t req;

    exu_x87_fld_sti u_dut (
        .i_sti (sti),
        .o_req (req)
    );

    initial begin
        sti = 80'd7;
        #1;
        if (req.load !== 1'b0) $fatal(1, "Request mismatch");
        if (req.store !== 1'b0) $fatal(1, "Request mismatch");
        if (req.pop !== 1'b0) $fatal(1, "Request mismatch");
        if (req.real80 !== 1'b0) $fatal(1, "Request mismatch");
        if (req.int16 !== 1'b0) $fatal(1, "Request mismatch");
        if (req.int_mode !== 1'b0) $fatal(1, "Request mismatch");
        if (req.bcd !== 1'b0) $fatal(1, "Request mismatch");
        if (req.fldcw !== 1'b0) $fatal(1, "Request mismatch");
        if (req.fstcw !== 1'b0) $fatal(1, "Request mismatch");
        if (req.fstsw !== 1'b0) $fatal(1, "Request mismatch");
        if (req.finit !== 1'b0) $fatal(1, "Request mismatch");
        if (req.fclex !== 1'b0) $fatal(1, "Request mismatch");
        if (req.inc_top !== 1'b0) $fatal(1, "Request mismatch");
        if (req.dec_top !== 1'b0) $fatal(1, "Request mismatch");
        if (req.fld_sti !== 1'b1) $fatal(1, "Request mismatch");
        if (req.stack_value !== sti) $fatal(1, "Stack value mismatch");
        $display("PASS exu_x87_fld_sti_tb");
        $finish;
    end

endmodule
