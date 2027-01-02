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
//  File       : exu_mmx_emms_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_mmx_emms test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_mmx_emms test
// ============================================================================

module exu_mmx_emms_tb;

    logic [7: 0] o_tag_mask;

    exu_mmx_emms u_dut (
        .o_tag_mask (o_tag_mask)
    );

    initial begin
        #1;
        if (o_tag_mask != 8'd0) $fatal(1, "EMMS mask mismatch");
        $display("PASS exu_mmx_emms_tb");
        $finish;
    end

endmodule
