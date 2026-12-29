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
//  File       : mmu_bus_arbiter.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Arbiter for IFU and LSU page-walk bus requests granting priority to
//  instruction fetches.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_ifu_valid, i_ifu_address, i_lsu_valid,
//  i_lsu_address and i_mmu_ready.
//
//  The output interface includes o_ifu_ready, o_lsu_ready, o_mmu_valid and
//  o_mmu_address.
//
//  Continuous assignments include o_mmu_valid = i_ifu_valid | i_lsu_valid;
//  o_mmu_address = i_ifu_valid ? i_ifu_address : i_lsu_address; o_ifu_ready =
//  i_ifu_valid & i_mmu_ready; o_lsu_ready = i_lsu_valid & ~i_ifu_valid &
//  i_mmu_ready.
// ============================================================================

module mmu_bus_arbiter (
    input  logic         i_ifu_valid,
    output logic         o_ifu_ready,
    input  logic [31: 0] i_ifu_address,

    input  logic         i_lsu_valid,
    output logic         o_lsu_ready,
    input  logic [31: 0] i_lsu_address,

    output logic         o_mmu_valid,
    input  logic         i_mmu_ready,
    output logic [31: 0] o_mmu_address,

    input  logic         clk,
    input  logic         rst_n
);

    assign o_mmu_valid   = i_ifu_valid | i_lsu_valid;
    assign o_mmu_address = i_ifu_valid ? i_ifu_address : i_lsu_address;
    assign o_ifu_ready   = i_ifu_valid & i_mmu_ready;
    assign o_lsu_ready   = i_lsu_valid & ~i_ifu_valid & i_mmu_ready;

endmodule
