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
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Non-preemptive arbiter for IFU and LSU page-walk bus requests.
// ----------------------------------------------------------------------------
//  Description:
//  An idle arbiter presents an IFU request ahead of an LSU request without
//  adding a cycle of latency. If the bus does not complete immediately, it
//  latches the selected owner and physical address until i_mmu_ready.
//  Completion is routed exclusively to that owner, even if the other
//  requester asserts valid while the bus is busy. Reset releases ownership.
// ============================================================================

module mmu_bus_arbiter (
    input  logic         i_ifu_valid, // Indicates a valid instruction fetch unit transfer
    output logic         o_ifu_ready, // Indicates readiness for instruction fetch unit
    input  logic [31: 0] i_ifu_address, // Instruction fetch unit address
    input  logic         i_lsu_valid, // Indicates a valid load/store unit transfer
    output logic         o_lsu_ready, // Indicates readiness for load/store unit
    input  logic [31: 0] i_lsu_address, // Load/store unit address
    output logic         o_mmu_valid, // Indicates a valid MMU transfer
    input  logic         i_mmu_ready, // Indicates readiness for MMU
    output logic [31: 0] o_mmu_address, // MMU address
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    typedef enum logic [1: 0] {
        MMU_IDLE,
        MMU_IFU,
        MMU_LSU
    } mmu_state_t;

    mmu_state_t mmu_state;
    wire logic        select_ifu = (mmu_state == MMU_IFU) ||
                           (mmu_state == MMU_IDLE && i_ifu_valid);
    wire logic        select_lsu = (mmu_state == MMU_LSU) ||
                           (mmu_state == MMU_IDLE && !i_ifu_valid && i_lsu_valid);
    logic [31: 0] address_r;

    assign o_mmu_valid   = rst_n && (select_ifu || select_lsu);
    assign o_mmu_address = (mmu_state != MMU_IDLE) ? address_r :
                           select_ifu ? i_ifu_address : i_lsu_address;
    assign o_ifu_ready   = o_mmu_valid && select_ifu && i_mmu_ready;
    assign o_lsu_ready   = o_mmu_valid && select_lsu && i_mmu_ready;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mmu_state <= MMU_IDLE;
            address_r <= 32'h0;
        end else begin
            case (mmu_state)
                MMU_IDLE: begin
                    if (o_mmu_valid && !i_mmu_ready) begin
                        mmu_state <= select_ifu ? MMU_IFU : MMU_LSU;
                        address_r <= o_mmu_address;
                    end
                end
                MMU_IFU, MMU_LSU: begin
                    if (i_mmu_ready)
                        mmu_state <= MMU_IDLE;
                end
                default: mmu_state <= MMU_IDLE;
            endcase
        end
    end

`ifndef SYNTHESIS
    assert property (@(posedge clk) disable iff (!rst_n)
        !(o_ifu_ready && o_lsu_ready));
    assert property (@(posedge clk) disable iff (!rst_n)
        o_mmu_valid && !i_mmu_ready |=> o_mmu_valid && $stable(o_mmu_address));
`endif

endmodule
