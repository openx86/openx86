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
//  File       : exu_string_ins.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  INS string memory request.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_hold, i_phase, i_suppress, i_done, i_di,
//  i_port, i_data, among others.
//
//  The output interface includes o_req.
// ============================================================================

`include "exu_string_req.h.sv"

module exu_string_ins (
    input  logic                    i_hold, // Hold
    input  logic                    i_phase, // Phase
    input  logic                    i_suppress, // Suppress
    input  logic                    i_done, // Done
    input  logic            [31: 0] i_di, // Di
    input  logic            [15: 0] i_port, // Port
    input  logic            [31: 0] i_data, // Input data
    input  logic            [31: 0] i_src1, // Source 1
    output exu_string_req_t         o_req //  request
);

    always_comb begin
        o_req = '0;
        if (i_hold) begin
            o_req.valid        = !i_done;
            o_req.address      = i_phase ? i_di : {16'd0, i_port};
            o_req.write_enable = i_phase;
            o_req.data         = i_data;
        end else if (!i_suppress) begin
            o_req.valid     = 1'b1;
            o_req.address   = {16'd0, i_src1[15: 0]};
            o_req.io_access = 1'b1;
        end
    end

endmodule
