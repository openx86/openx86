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
//  File       : exu_flag_lahf.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Load status flags into AH.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cf, i_pf, i_af, i_zf and i_sf.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result = {16'd0, i_sf, i_zf, 1'b0, i_af,
//  1'b0, i_pf, 1'b1, i_cf, 8'd0}.
// ============================================================================

module exu_flag_lahf (
    input  logic         i_cf, // Carry flag
    input  logic         i_pf, // Parity flag
    input  logic         i_af, // Auxiliary carry flag
    input  logic         i_zf, // Zero flag
    input  logic         i_sf, // Sign flag
    output logic [31: 0] o_result // Computed result
);

    assign o_result = {16'd0, i_sf, i_zf, 1'b0, i_af, 1'b0, i_pf, 1'b1, i_cf, 8'd0};

endmodule
