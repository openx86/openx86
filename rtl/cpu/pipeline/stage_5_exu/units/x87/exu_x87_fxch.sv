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
//  File       : exu_x87_fxch.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Exchange x87 stack operands.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_st0 and i_sti.
//
//  The output interface includes o_st0 and o_sti.
//
//  Continuous assignments include o_st0 = i_sti; o_sti = i_st0.
// ============================================================================

module exu_x87_fxch (
    input  logic [79: 0] i_st0,
    input  logic [79: 0] i_sti,
    output logic [79: 0] o_st0,
    output logic [79: 0] o_sti
);

    assign o_st0 = i_sti;
    assign o_sti = i_st0;

endmodule
