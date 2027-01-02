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
//  File       : exu_branch.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Select the counter-based branch result.
// ----------------------------------------------------------------------------
//  Description:
//  The branch kind selects the taken condition and counter writeback.
//  Unknown kinds deassert valid and the write enables. The logic is combinational.
// ============================================================================

`include "openx86_defs.h.sv"

module exu_branch (
    input  logic [2: 0]  i_kind,
    input  logic         i_count_zero,
    input  logic         i_dec_zero,
    input  logic         i_zf,
    input  logic [31: 0] i_dec,
    output logic         o_valid,
    output logic         o_taken,
    output logic         o_count_we,
    output logic [31: 0] o_count
);
    logic [3: 0]  taken;
    logic [3: 0]  count_we;
    logic [31: 0] count [4];
    exu_branch_cxz u_cxz (
        .i_count_zero (i_count_zero),
        .i_dec_zero   (i_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (i_dec),
        .o_taken      (taken[0]),
        .o_count_we   (count_we[0]),
        .o_count      (count[0])
    );
    exu_branch_loop u_loop (
        .i_count_zero (i_count_zero),
        .i_dec_zero   (i_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (i_dec),
        .o_taken      (taken[1]),
        .o_count_we   (count_we[1]),
        .o_count      (count[1])
    );
    exu_branch_loope u_loope (
        .i_count_zero (i_count_zero),
        .i_dec_zero   (i_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (i_dec),
        .o_taken      (taken[2]),
        .o_count_we   (count_we[2]),
        .o_count      (count[2])
    );
    exu_branch_loopne u_loopne (
        .i_count_zero (i_count_zero),
        .i_dec_zero   (i_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (i_dec),
        .o_taken      (taken[3]),
        .o_count_we   (count_we[3]),
        .o_count      (count[3])
    );
    always_comb begin
        o_valid    = 1'b1;
        o_taken    = 1'b0;
        o_count_we = 1'b0;
        o_count    = 32'd0;
        case (i_kind)
            `UOP_BRANCH_CXZ: begin
                o_taken    = taken[0];
                o_count_we = count_we[0];
                o_count    = count[0];
            end
            `UOP_BRANCH_LOOP: begin
                o_taken    = taken[1];
                o_count_we = count_we[1];
                o_count    = count[1];
            end
            `UOP_BRANCH_LOOPE: begin
                o_taken    = taken[2];
                o_count_we = count_we[2];
                o_count    = count[2];
            end
            `UOP_BRANCH_LOOPNE: begin
                o_taken    = taken[3];
                o_count_we = count_we[3];
                o_count    = count[3];
            end
            default: o_valid = 1'b0;
        endcase
    end
endmodule
