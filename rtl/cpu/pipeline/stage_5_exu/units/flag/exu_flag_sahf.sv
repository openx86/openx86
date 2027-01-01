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
//  File       : exu_flag_sahf.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Store AH into status flags.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src and i_of.
//
//  The output interface includes o_result.
// ============================================================================

`include "exu_common.h.sv"

module exu_flag_sahf (
    input  logic        [31: 0] i_src, // Source
    input  logic                i_of, // Overflow flag
    output exu_result_t         o_result // Computed result
);

    always_comb begin
        o_result    = '0;
        o_result.cf = i_src[8];
        o_result.pf = i_src[10];
        o_result.af = i_src[12];
        o_result.zf = i_src[14];
        o_result.sf = i_src[15];
        o_result.of = i_of;
    end

endmodule
