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
//  File       : exu_string_stos.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  STOS string memory request.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_hold, i_suppress, i_done, i_src_addr, i_di,
//  i_data, i_src2, among others.
//
//  The output interface includes o_req.
//
//  Selection logic uses case decoding on i_size.
// ============================================================================

`include "exu_string_req.h.sv"

module exu_string_stos (
    input  logic                    i_hold, // Hold
    input  logic                    i_suppress, // Suppress
    input  logic                    i_done, // Done
    input  logic            [31: 0] i_src_addr, // Source address
    input  logic            [31: 0] i_di, // Di
    input  logic            [31: 0] i_data, // Input data
    input  logic            [31: 0] i_src2, // Source 2
    input  logic            [1: 0]  i_size, // Size
    output exu_string_req_t         o_req //  request
);

    always_comb begin
        o_req = '0;
        if (i_hold) begin
            o_req.valid        = !i_done;
            o_req.address      = i_di;
            o_req.write_enable = 1'b1;
            o_req.data         = i_data;
        end else if (!i_suppress) begin
            o_req.valid        = 1'b1;
            o_req.address      = i_src_addr;
            o_req.write_enable = 1'b1;
            case (i_size)
                2'b00  : o_req.data = {24'd0, i_src2[7: 0]};
                2'b01  : o_req.data = {16'd0, i_src2[15: 0]};
                default: o_req.data = i_src2;
            endcase
        end
    end

endmodule
