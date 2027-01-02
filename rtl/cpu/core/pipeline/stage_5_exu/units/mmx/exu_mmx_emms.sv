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
//  File       : exu_mmx_emms.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Clear the shared x87 tag mask.
// ----------------------------------------------------------------------------
//  Description:
//  The operation ends use of the MMX register state by marking the shared x87
//  register tags empty. This unit supplies the tag mask used by the
//  surrounding execution logic.
//
//  Intel Intrinsics Guide reference: _mm_empty (EMMS).
// ============================================================================

module exu_mmx_emms (
    output logic [7: 0] o_tag_mask // Tag mask
);

    assign o_tag_mask = 8'd0;

endmodule
