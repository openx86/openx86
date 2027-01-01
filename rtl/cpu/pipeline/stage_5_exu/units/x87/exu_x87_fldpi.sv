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
//  File       : exu_x87_fldpi.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  FLDPI constant load.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_round.
//
//  The output interface includes o_value.
// ============================================================================

module exu_x87_fldpi (
    input  logic [1: 0]  i_round, // Rounding
    output logic [79: 0] o_value // Value
);

    assign o_value = ((i_round == 2'b01) || (i_round == 2'b11)) ? 80'h4000_c90f_daa2_2168_c234 : 80'h4000_c90f_daa2_2168_c235;

endmodule
