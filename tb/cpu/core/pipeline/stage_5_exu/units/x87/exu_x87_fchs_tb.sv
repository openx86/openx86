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
//  File       : exu_x87_fchs_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_x87_fchs test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_x87_fchs test
// ============================================================================

module exu_x87_fchs_tb;

    logic [79: 0] i_st0;
    logic [79: 0] o_value;

    exu_x87_fchs u_dut (
        .i_st0   (i_st0),
        .o_value (o_value)
    );

    initial begin
        i_st0 = 80'hbfff_8000_0000_0000_0000;
        #1;
        if (o_value !== 80'h3fff_8000_0000_0000_0000) $fatal(1, "Sign mismatch");
        i_st0[79] = 1'b0;
        #1;
        if (o_value[79] !== 1'b1) $fatal(1, "Sign mismatch");
        $display("PASS exu_x87_fchs_tb");
        $finish;
    end

endmodule
