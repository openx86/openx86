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
//  File       : pci_config_router.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI configuration function selection.
// ----------------------------------------------------------------------------
//  Description:
//  Matches the bus, device and function fields of a configuration request
//  against the configured function addresses. The selected response is
//  returned combinationally. Unmapped functions return all ones. The caller
//  supplies the configuration request lifetime.
// ============================================================================
module pci_config_router #(
    parameter int P_FUNCTION_COUNT = 2, // Number of function entries
    parameter logic [P_FUNCTION_COUNT * 16 - 1: 0] P_BDFS = {16'h0018, 16'h0010} // Bdfs
) (
    input  logic                                i_valid, // Indicates a valid transfer
    input  logic [23: 0]                         i_addr, // Address
    input  logic [P_FUNCTION_COUNT * 32 - 1: 0]   i_function_rdata, // Function read data
    output logic [P_FUNCTION_COUNT - 1: 0]        o_select, // Select
    output logic [31: 0]                         o_rdata // Read data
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
