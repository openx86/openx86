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
//  File       : exu_x87_ffree_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_x87_ffree test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_x87_ffree test
// ============================================================================

module exu_x87_ffree_tb;

    logic [2: 0] i_top;
    logic [2: 0] i_index;
    logic [7: 0] o_tag_mask;

    exu_x87_ffree u_dut (
        .i_top      (i_top),
        .i_index    (i_index),
        .o_tag_mask (o_tag_mask)
    );

    initial begin
        for (int k = 0; k < 8; k++) begin
            i_top = 3'(k);
            i_index = 3'd3;
            #1;
            if (o_tag_mask != ~(8'd1 << ((k + 3) % 8))) $fatal(1, "Tag mask mismatch");
        end
        $display("PASS exu_x87_ffree_tb");
        $finish;
    end

endmodule
