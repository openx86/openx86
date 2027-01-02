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
//  File       : exu_mmx_movq.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 12:12:33 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MOVQ MMX move.
// ----------------------------------------------------------------------------
//  Description:
//  The operation transfers a full 64-bit value between the selected MMX and
//  register or memory paths. The store control determines the direction.
//
//  Intel Intrinsics Guide reference: _mm_cvtsi64_m64 (MOVQ).
// ============================================================================

module exu_mmx_movq (
    input  logic         i_store, // Store
    input  logic         i_mem_access, // Memory access
    input  logic [63: 0] i_mem_data, // Memory data
    input  logic [63: 0] i_reg_data, // Register data
    input  logic [31: 0] i_gpr_data, // General-purpose register data
    input  logic [63: 0] i_store_data, // Store data
    output logic         o_rf_we, // Rf write enable
    output logic [63: 0] o_rf_data, // Rf data
    output logic [31: 0] o_gpr_data // General-purpose register data
);

    always_comb begin
        o_rf_we    = !i_store || (!i_mem_access);
        o_rf_data  = 64'd0;
        o_gpr_data = i_store_data[31: 0];
        if (!i_store) begin
            if (i_mem_access)
                o_rf_data = i_mem_data;
            else
                o_rf_data = i_reg_data;
        end else if (!i_mem_access) begin
            o_rf_data = i_store_data;
        end
    end

endmodule
