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
//  File       : exu_flag_sahf_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_flag_sahf test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_flag_sahf test
// ============================================================================

`include "exu_common.h.sv"

module exu_flag_sahf_tb;

    logic [31: 0] i_src;
    logic i_of;
    exu_result_t o_result;

    exu_flag_sahf u_dut (
        .i_src    (i_src),
        .i_of     (i_of),
        .o_result (o_result)
    );

    initial begin
        i_src = 32'h0000_5500;
        i_of = 1'b1;
        #1;
        if (!o_result.cf || !o_result.pf || !o_result.af || !o_result.zf || o_result.sf || !o_result.of) $fatal(1, "SAHF mismatch");
        $display("PASS exu_flag_sahf_tb");
        $finish;
    end

endmodule
