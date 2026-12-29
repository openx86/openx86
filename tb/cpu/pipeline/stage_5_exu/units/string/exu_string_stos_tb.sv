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
//  File       : exu_string_stos_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking STOS string request test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking STOS string request test
// ============================================================================

`include "exu_string_req.h.sv"

module exu_string_stos_tb;

    logic i_hold;
    logic i_suppress;
    logic i_done;
    logic [31: 0] i_src_addr;
    logic [31: 0] i_di;
    logic [31: 0] i_data;
    logic [31: 0] i_src2;
    logic [ 1: 0] i_size;
    exu_string_req_t req;

    exu_string_stos u_dut (
        .i_hold     (i_hold),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_src_addr (i_src_addr),
        .i_di       (i_di),
        .i_data     (i_data),
        .i_src2     (i_src2),
        .i_size     (i_size),
        .o_req      (req)
    );

    initial begin
        i_hold = '0;
        i_suppress = '0;
        i_done = '0;
        i_src_addr = '0;
        i_di = '0;
        i_data = '0;
        i_src2 = '0;
        i_size = '0;
        i_src_addr = 32'd10;
        i_di = 32'd30;
        i_data = 32'd50;
        i_src2 = 32'h1234_5678;
        i_size = 2'b01;
        #1;
        if (!req.valid) $fatal(1, "Issue mismatch");
        if (req.address != 32'd10) $fatal(1, "Issue address mismatch");
        i_suppress = 1'b1;
        #1;
        if (req.valid) $fatal(1, "Suppression mismatch");
        i_hold = 1'b1;
        #1;
        if (!req.valid) $fatal(1, "Hold mismatch");
        i_done = 1'b1;
        #1;
        if (req.valid) $fatal(1, "Completion mismatch");
        $display("PASS exu_string_stos_tb");
        $finish;
    end

endmodule
