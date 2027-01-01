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
//  File       : exu_x87_fsubr.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  FSUBR operand selection and arithmetic request.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_st0, i_sti, i_mem and i_mem_access.
//
//  The output interface includes o_req.
//
//  Continuous assignments include o_req.lhs = (i_mem_access ? i_mem : i_sti);
//  o_req.rhs = i_st0; o_req.add = 1'b0; o_req.sub = 1'b1; o_req.mul = 1'b0.
// ============================================================================

`include "exu_common.h.sv"

module exu_x87_fsubr (
    input  logic               [79: 0] i_st0, // Value of x87 stack register ST0
    input  logic               [79: 0] i_sti, // Value of the selected x87 stack register
    input  logic               [79: 0] i_mem, // Memory
    input  logic                       i_mem_access, // Memory access
    output exu_x87_arith_req_t         o_req //  request
);

    assign o_req.lhs         = (i_mem_access ? i_mem : i_sti);
    assign o_req.rhs         = i_st0;
    assign o_req.add         = 1'b0;
    assign o_req.sub         = 1'b1;
    assign o_req.mul         = 1'b0;
    assign o_req.div         = 1'b0;
    assign o_req.sqrt        = 1'b0;
    assign o_req.round       = 1'b0;
    assign o_req.rem         = 1'b0;
    assign o_req.rem_nearest = 1'b0;
    assign o_req.scale       = 1'b0;
    assign o_req.dst_sti     = 1'b0;
    assign o_req.pop         = 1'b0;

endmodule
