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
//  File        : pci_config_router.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Overview    : PCI configuration function selection.
//  Description : Matches the bus, device and function fields of a configuration request against the configured function addresses. The selected response is returned combinationally. Unmapped functions return all ones. The caller supplies the configuration request lifetime.
// ============================================================================
module pci_config_router #(
    parameter int P_FUNCTION_COUNT = 2,
    parameter logic [P_FUNCTION_COUNT * 16 - 1: 0] P_BDFS = {16'h0018, 16'h0010}
) (
    input  logic                                i_valid,
    input  logic [23: 0]                         i_addr,
    input  logic [P_FUNCTION_COUNT * 32 - 1: 0]   i_function_rdata,
    output logic [P_FUNCTION_COUNT - 1: 0]        o_select,
    output logic [31: 0]                         o_rdata
);

    for (genvar index = 0; index < P_FUNCTION_COUNT; index++) begin : g_select
        assign o_select[index] = i_valid && (i_addr[23: 8] == P_BDFS[index * 16 +: 16]);
    end

    always_comb begin
        o_rdata = 32'hFFFF_FFFF;
        for (int index = 0; index < P_FUNCTION_COUNT; index++) begin
            if (o_select[index])
                o_rdata = i_function_rdata[index * 32 +: 32];
        end
    end
endmodule
