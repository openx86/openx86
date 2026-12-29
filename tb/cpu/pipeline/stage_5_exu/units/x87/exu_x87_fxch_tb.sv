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
//  File       : exu_x87_fxch_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_x87_fxch test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_x87_fxch test
// ============================================================================

module exu_x87_fxch_tb;

    logic [79: 0] i_st0;
    logic [79: 0] i_sti;
    logic [79: 0] o_st0;
    logic [79: 0] o_sti;

    exu_x87_fxch u_dut (
        .i_st0 (i_st0),
        .i_sti (i_sti),
        .o_st0 (o_st0),
        .o_sti (o_sti)
    );

    initial begin
        i_st0 = 80'd1;
        i_sti = 80'd2;
        #1;
        if (o_st0 != i_sti || o_sti != i_st0) $fatal(1, "Exchange mismatch");
        $display("PASS exu_x87_fxch_tb");
        $finish;
    end

endmodule
