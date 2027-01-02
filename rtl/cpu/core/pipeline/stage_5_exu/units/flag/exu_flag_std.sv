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
//  File       : exu_flag_std.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  STD flag execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cf, i_pf, i_af, i_zf, i_sf and i_of.
//
//  The output interface includes o_result.
// ============================================================================

`include "exu_common.h.sv"

module exu_flag_std (
    input  logic         i_cf, // Carry flag
    input  logic         i_pf, // Parity flag
    input  logic         i_af, // Auxiliary carry flag
    input  logic         i_zf, // Zero flag
    input  logic         i_sf, // Sign flag
    input  logic         i_of, // Overflow flag
    output exu_result_t  o_result // Computed result
);

    always_comb begin
        o_result            = '0;
        o_result.cf         = i_cf;
        o_result.pf         = i_pf;
        o_result.af         = i_af;
        o_result.zf         = i_zf;
        o_result.sf         = i_sf;
        o_result.of         = i_of;
        o_result.result[10] = 1'b1;
    end

endmodule
