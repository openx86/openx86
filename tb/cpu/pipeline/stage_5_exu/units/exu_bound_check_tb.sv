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
//  File       : exu_bound_check_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:35:19 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_bound_check test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_bound_check test
// ============================================================================

module exu_bound_check_tb;
    logic word_mode, outside;
    logic [31: 0] value, lower, upper;

    exu_bound_check u_dut (
        .i_word    (word_mode),
        .i_value   (value),
        .i_lower   (lower),
        .i_upper   (upper),
        .o_outside (outside)
    );

    initial begin
        for (int width = 0; width < 2; width++) begin
            word_mode = width == 0;
            lower = 32'hffff_fffe;
            upper = 32'h0000_0002;
            value = 32'hffff_fffe;
            #1;
            if (outside) $fatal(1, "Lower bound mismatch");
            value = 32'd2;
            #1;
            if (outside) $fatal(1, "Upper bound mismatch");
            value = 32'd3;
            #1;
            if (!outside) $fatal(1, "Outside range mismatch");
            value = 32'hffff_fffd;
            #1;
            if (!outside) $fatal(1, "Below range mismatch");
        end
        $display("PASS exu_bound_check_tb");
        $finish;
    end
endmodule
