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
//  File       : exu_sys_wbinvd.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  WBINVD system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The instruction requests writeback and invalidation of cached data. This
//  unit represents the operation through the system effect interface.
//
//  Intel Intrinsics Guide reference: _wbinvd (WBINVD).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_wbinvd (
    input  logic                     i_zf, // Zero flag
    output exu_misc_system_effect_t  o_effect // Architectural effects of the system instruction
);

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        // No on-chip cache: WBINVD is an architectural no-op.
    end

endmodule
