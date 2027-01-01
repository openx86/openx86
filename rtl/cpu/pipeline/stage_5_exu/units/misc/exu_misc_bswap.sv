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
//  File       : exu_misc_bswap.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  BSWAP miscellaneous execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The four bytes of the 32-bit operand appear in reverse order in the result.
//
//  Intel Intrinsics Guide reference: _bswap (BSWAP).
// ============================================================================

`include "exu_common.h.sv"

module exu_misc_bswap (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    output exu_result_t         o_result // Computed result
);

    always_comb begin
        o_result        = '0;
        o_result.result = {i_src1_data[ 7: 0], i_src1_data[15: 8],
                           i_src1_data[23: 16], i_src1_data[31: 24]};
    end

endmodule
