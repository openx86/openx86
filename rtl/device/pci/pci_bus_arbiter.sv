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
//  File       : pci_bus_arbiter.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Round robin transaction arbitration.
// ----------------------------------------------------------------------------
//  Description:
//  Selects one requesting master and retains ownership until the target
//  completes. Masters must hold valid and payload stable until ready.
//  Response and error are returned to the selected master. Reset releases
//  ownership and starts priority at master zero.
// ============================================================================
module pci_bus_arbiter #(
    parameter int P_MASTER_COUNT = 3, // Number of master entries
    parameter int P_INDEX_WIDTH = P_MASTER_COUNT > 1 ? $clog2(P_MASTER_COUNT) : 1 // Width of index in bits
) (
    input  logic [P_MASTER_COUNT - 1: 0]        i_master_valid, // Indicates a valid master transfer
    input  logic [P_MASTER_COUNT - 1: 0]        i_master_write, // Master write
    input  logic [P_MASTER_COUNT * 32 - 1: 0]     i_master_addr, // Master address
    input  logic [P_MASTER_COUNT * 32 - 1: 0]     i_master_wdata, // Master write data
    input  logic [P_MASTER_COUNT * 4 - 1: 0]      i_master_be, // Master byte enable
    output logic [P_MASTER_COUNT - 1: 0]        o_master_ready, // Indicates readiness for master
    output logic [P_MASTER_COUNT - 1: 0]        o_master_error, // Master error
    output logic [P_MASTER_COUNT * 32 - 1: 0]     o_master_rdata, // Master read data
    output logic                                o_target_valid, // Indicates a valid target transfer
    output logic                                o_target_write, // Target write
    output logic [31: 0]                         o_target_addr, // Target address
    output logic [31: 0]                         o_target_wdata, // Target write data
    output logic [3: 0]                          o_target_be, // Target byte enable
    input  logic                                i_target_ready, // Indicates readiness for target
    input  logic                                i_target_error, // Target error
    input  logic [31: 0]                         i_target_rdata, // Target read data
    input  logic                                clk, // Module clock
    input  logic                                rst_n // Active-low reset
);

    logic [P_INDEX_WIDTH - 1: 0] next_owner;
    logic [P_INDEX_WIDTH - 1: 0] owner;
    logic [P_INDEX_WIDTH - 1: 0] grant;
    logic                       locked;
    logic                       grant_valid;

    logic [P_INDEX_WIDTH - 1: 0] candidate [0:P_MASTER_COUNT - 1];

    for (genvar step = 0; step < P_MASTER_COUNT; step++) begin : g_candidate
        assign candidate[step] = (int'(next_owner) + step >= P_MASTER_COUNT) ?
                                  P_INDEX_WIDTH'(int'(next_owner) + step - P_MASTER_COUNT) :
                                  P_INDEX_WIDTH'(int'(next_owner) + step);
    end

    always_comb begin
        grant = owner;
        grant_valid = 1'b0;
        if (locked) begin
            grant_valid = i_master_valid[owner];
        end else begin
            for (int step = 0; step < P_MASTER_COUNT; step++) begin
                if (!grant_valid && i_master_valid[candidate[step]]) begin
                    grant = candidate[step];
                    grant_valid = 1'b1;
                end
            end
        end
    end

    always_comb begin
        o_target_valid = grant_valid;
        o_target_write = 1'b0;
        o_target_addr = 32'h0000_0000;
        o_target_wdata = 32'h0000_0000;
        o_target_be = 4'h0;
        o_master_ready = '0;
        o_master_error = '0;
        o_master_rdata = '0;
        if (grant_valid) begin
            o_target_write = i_master_write[grant];
            o_target_addr = i_master_addr[int'(grant) * 32 +: 32];
            o_target_wdata = i_master_wdata[int'(grant) * 32 +: 32];
            o_target_be = i_master_be[int'(grant) * 4 +: 4];
            o_master_ready[grant] = i_target_ready;
            o_master_error[grant] = i_target_ready && i_target_error;
            o_master_rdata[int'(grant) * 32 +: 32] = i_target_rdata;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            next_owner <= '0;
            owner <= '0;
            locked <= 1'b0;
        end else if (grant_valid) begin
            if (i_target_ready) begin
                next_owner <= (int'(grant) == P_MASTER_COUNT - 1) ? '0 : grant + 1'b1;
                locked <= 1'b0;
            end else begin
                owner <= grant;
                locked <= 1'b1;
            end
        end
    end

`ifndef SYNTHESIS
    assert property (@(posedge clk) disable iff (!rst_n) $onehot0(o_master_ready));
    assert property (@(posedge clk) disable iff (!rst_n)
                     locked |-> i_master_valid[owner]);
`endif
endmodule
