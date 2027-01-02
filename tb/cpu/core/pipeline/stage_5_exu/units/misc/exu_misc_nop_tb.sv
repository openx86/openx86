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
//  File       : exu_misc_nop_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_misc_nop test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_misc_nop test
// ============================================================================

module exu_misc_nop_tb;
    logic [31: 0] result;

    exu_misc_nop u_dut (
        .o_result (result)
    );

    initial begin
        #1;
        if (result !== 32'd0) $fatal(1, "NOP mismatch");
        $display("PASS exu_misc_nop_tb");
        $finish;
    end
endmodule
