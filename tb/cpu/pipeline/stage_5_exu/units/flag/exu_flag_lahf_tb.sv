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
//  File       : exu_flag_lahf_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_flag_lahf test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_flag_lahf test
// ============================================================================

module exu_flag_lahf_tb;

    logic i_cf;
    logic i_pf;
    logic i_af;
    logic i_zf;
    logic i_sf;
    logic [31: 0] o_result;

    exu_flag_lahf u_dut (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .o_result (o_result)
    );

    initial begin
        i_cf = 1'b1;
        i_pf = 1'b0;
        i_af = 1'b1;
        i_zf = 1'b1;
        i_sf = 1'b0;
        #1;
        if (o_result != 32'h0000_5300) $fatal(1, "LAHF mismatch");
        $display("PASS exu_flag_lahf_tb");
        $finish;
    end

endmodule
