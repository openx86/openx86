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
//  File       : exu_x87_fld1_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_x87_fld1 test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_x87_fld1 test
// ============================================================================

module exu_x87_fld1_tb;

    logic [79: 0] o_value;

    exu_x87_fld1 u_dut (
        .o_value (o_value)
    );

    initial begin
        for (int k = 0; k < 4; k++) begin
            #1;
            if (o_value !== (80'h3fff_8000_0000_0000_0000)) $fatal(1, "Constant mismatch");
        end
        $display("PASS exu_x87_fld1_tb");
        $finish;
    end

endmodule
