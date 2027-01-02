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
//  File       : exu_x87_fchs.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  FCHS sign operation.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_st0.
//
//  The output interface includes o_value.
//
//  Continuous assignments include o_value = {~i_st0[79], i_st0[78: 0]}.
// ============================================================================

module exu_x87_fchs (
    input  logic [79: 0] i_st0, // Value of x87 stack register ST0
    output logic [79: 0] o_value // Value
);

    assign o_value = {~i_st0[79], i_st0[78: 0]};

endmodule
