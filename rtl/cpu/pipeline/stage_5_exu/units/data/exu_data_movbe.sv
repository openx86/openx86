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
//  File       : exu_data_movbe.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Combinational MOVBE execution unit. Byte-swaps 16-bit or 32-bit data for
//  MOVBE loads and stores without modifying EFLAGS.
// ----------------------------------------------------------------------------
//  Description:
//  The result reverses the byte order of the selected 16-bit or 32-bit value.
//  This datapath operates on the supplied value; memory transfer control is
//  handled outside the unit.
//
//  Intel Intrinsics Guide reference: _loadbe_i32 (MOVBE).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_data_movbe (
    input  logic        [31: 0] i_src1_data, // Source 1 data
    input  logic        [1: 0]  i_mem_size, // Memory size
    output exu_result_t         o_result // Computed result
);

    logic [31: 0] result;

    always_comb begin
        unique case (i_mem_size)
            2'b01:   result = {16'h0, i_src1_data[ 7: 0], i_src1_data[15: 8]};
            default: result = {i_src1_data[ 7: 0], i_src1_data[15: 8],
                               i_src1_data[23: 16], i_src1_data[31: 24]};
        endcase
    end

    assign o_result.result           = result;
    assign o_result.cf               = 1'b0;
    assign o_result.pf               = 1'b0;
    assign o_result.af               = 1'b0;
    assign o_result.zf               = 1'b0;
    assign o_result.sf               = 1'b0;
    assign o_result.of               = 1'b0;
    assign o_result.mem_valid        = 1'b0;
    assign o_result.mem_write_enable = 1'b0;
    assign o_result.mem_address      = 32'd0;
    assign o_result.mem_write_data   = 32'd0;

endmodule
