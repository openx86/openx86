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
//  File       : exu_x87_fdivr_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:37:12 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking FDIVR request test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking FDIVR request test
// ============================================================================

`include "exu_common.h.sv"

module exu_x87_fdivr_tb;
    logic [79: 0] st0;
    logic [79: 0] sti;
    logic [79: 0] mem;
    logic         mem_access;
    exu_x87_arith_req_t req;

    exu_x87_fdivr u_dut (
        .i_st0        (st0),
        .i_sti        (sti),
        .i_mem        (mem),
        .i_mem_access (mem_access),
        .o_req        (req)
    );

    initial begin
        for (int k = 0; k < 8; k++) begin
            st0 = 80'(k + 1);
            sti = 80'(k + 2);
            mem = 80'(k + 3);
            mem_access = 1'(k);
            #1;
            if (req.lhs !== (mem_access ? mem : sti) || req.rhs !== st0) $fatal(1, "Operand mismatch");
            if (req.div !== 1'b1 || req.dst_sti !== 1'b0 || req.pop !== 1'b0) $fatal(1, "Control mismatch");
            if (req.add !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.sub !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.mul !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.sqrt !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.round !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.rem !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.rem_nearest !== 1'b0) $fatal(1, "Unexpected operation");
            if (req.scale !== 1'b0) $fatal(1, "Unexpected operation");
        end
        $display("PASS exu_x87_fdivr_tb");
        $finish;
    end

endmodule
