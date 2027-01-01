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
//  File       : exu_x87_ffree.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Clear the selected x87 register tag.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_top and i_index.
//
//  The output interface includes o_tag_mask.
//
//  Continuous assignments include o_tag_mask = ~(8'b0000_0001 <<
//  physical_index); physical_index = i_top + i_index.
// ============================================================================

module exu_x87_ffree (
    input  logic [2: 0] i_top, // Top
    input  logic [2: 0] i_index, // Index
    output logic [7: 0] o_tag_mask // Tag mask
);

    wire logic [2: 0] physical_index = i_top + i_index;
    assign o_tag_mask     = ~(8'b0000_0001 << physical_index);

endmodule
