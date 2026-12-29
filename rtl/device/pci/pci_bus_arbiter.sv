// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : pci_bus_arbiter.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Overview    : Round robin transaction arbitration.
//  Description : Selects one requesting master and retains ownership until the target completes. Masters must hold valid and payload stable until ready. Response and error are returned to the selected master. Reset releases ownership and starts priority at master zero.
// ============================================================================
module pci_bus_arbiter #(
    parameter int P_MASTER_COUNT = 3,
    parameter int P_INDEX_WIDTH = P_MASTER_COUNT > 1 ? $clog2(P_MASTER_COUNT) : 1
) (
    input  logic [P_MASTER_COUNT - 1: 0]        i_master_valid,
    input  logic [P_MASTER_COUNT - 1: 0]        i_master_write,
    input  logic [P_MASTER_COUNT * 32 - 1: 0]     i_master_addr,
    input  logic [P_MASTER_COUNT * 32 - 1: 0]     i_master_wdata,
    input  logic [P_MASTER_COUNT * 4 - 1: 0]      i_master_be,
    output logic [P_MASTER_COUNT - 1: 0]        o_master_ready,
    output logic [P_MASTER_COUNT - 1: 0]        o_master_error,
    output logic [P_MASTER_COUNT * 32 - 1: 0]     o_master_rdata,
    output logic                                o_target_valid,
    output logic                                o_target_write,
    output logic [31: 0]                         o_target_addr,
    output logic [31: 0]                         o_target_wdata,
    output logic [3: 0]                          o_target_be,
    input  logic                                i_target_ready,
    input  logic                                i_target_error,
    input  logic [31: 0]                         i_target_rdata,
    input  logic                                clk,
    input  logic                                rst_n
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
