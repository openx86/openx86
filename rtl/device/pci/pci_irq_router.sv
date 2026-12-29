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
//  File       : pci_irq_router.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI INTx routing and edge/level control.
// ----------------------------------------------------------------------------
//  Description:
//  Routes four active-high internal INTx signals to fixed board IRQ lines.
//  The ELCR at ports 4D0h and 4D1h selects level sensing per permitted PIC
//  input. Routing is fixed by parameters and is independent of the PCI
//  Interrupt Line register.
// ============================================================================

module pci_irq_router #(
    parameter int P_IRQ_A = 11,
    parameter int P_IRQ_B = 10,
    parameter int P_IRQ_C = 9,
    parameter int P_IRQ_D = 5,
    parameter logic [15: 0] P_ELCR_RESET = 16'h0800
) (
    input  logic          i_valid,
    input  logic          i_write,
    input  logic          i_addr,
    input  logic [7: 0]   i_wdata,
    output logic [7: 0]   o_rdata,
    input  logic [3: 0]   i_intx,
    output logic [15: 0]  o_irq,
    output logic [15: 0]  o_elcr,
    input  logic          clk,
    input  logic          rst_n
);
    localparam logic [15: 0] LP_ELCR_MASK = 16'hDEF8;
    logic [15: 0] elcr;

    assign o_elcr = elcr;
    assign o_rdata = i_addr ? elcr[15: 8] : elcr[7: 0];
    assign o_irq = (i_intx[0] ? (16'h0001 << P_IRQ_A) : 16'h0000) |
                   (i_intx[1] ? (16'h0001 << P_IRQ_B) : 16'h0000) |
                   (i_intx[2] ? (16'h0001 << P_IRQ_C) : 16'h0000) |
                   (i_intx[3] ? (16'h0001 << P_IRQ_D) : 16'h0000);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            elcr <= P_ELCR_RESET & LP_ELCR_MASK;
        else if (i_valid && i_write) begin
            if (i_addr)
                elcr[15: 8] <= i_wdata & LP_ELCR_MASK[15: 8];
            else
                elcr[7: 0] <= i_wdata & LP_ELCR_MASK[7: 0];
        end
    end
endmodule
