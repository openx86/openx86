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
//  File       : sdram_request_arbiter.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:08 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Non-preemptive SDRAM ownership selection.
// ----------------------------------------------------------------------------
//  Description:
//  Selects ISA DMA, PCI DMA or VGA in that order when the SDRAM is idle.
//  Otherwise the CPU remains the default requester. An accepted DMA or
//  VGA grant stays selected until SDRAM ready; invalid PCI requests
//  complete locally without acquiring SDRAM. No response cycle is stolen.
// ============================================================================

module sdram_request_arbiter (
    input  logic i_isa_valid, // Indicates a valid isa transfer
    input  logic i_pci_valid, // Indicates a valid PCI transfer
    input  logic i_pci_addr_valid, // Indicates a valid PCI address transfer
    input  logic i_vga_valid, // Indicates a valid VGA transfer
    input  logic i_sdram_busy, // Indicates SDRAM is busy
    input  logic i_sdram_ready, // Indicates readiness for SDRAM
    output logic o_isa_selected, // Isa selected
    output logic o_pci_selected, // PCI selected
    output logic o_vga_selected, // VGA selected
    input  logic clk, // Module clock
    input  logic rst_n // Active-low reset
);

    typedef enum logic [1: 0] {
        OWNER_CPU,
        OWNER_ISA,
        OWNER_PCI,
        OWNER_VGA
    } owner_state_t;
    owner_state_t owner_state;
    wire logic          can_grant = owner_state == OWNER_CPU && !i_sdram_busy && !i_sdram_ready;

    assign o_isa_selected = (owner_state == OWNER_ISA) || (can_grant && i_isa_valid);
    assign o_pci_selected = (owner_state == OWNER_PCI) || (can_grant && !i_isa_valid && i_pci_valid);
    assign o_vga_selected = (owner_state == OWNER_VGA) ||
                            (can_grant && !i_isa_valid && !i_pci_valid && i_vga_valid);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            owner_state <= OWNER_CPU;
        end else begin
            case (owner_state)
                OWNER_CPU: begin
                    if (o_isa_selected)
                        owner_state <= OWNER_ISA;
                    else if (o_pci_selected && i_pci_addr_valid)
                        owner_state <= OWNER_PCI;
                    else if (o_vga_selected)
                        owner_state <= OWNER_VGA;
                end
                OWNER_ISA, OWNER_PCI, OWNER_VGA: begin
                    if (i_sdram_ready)
                        owner_state <= OWNER_CPU;
                end
                default: owner_state <= OWNER_CPU;
            endcase
        end
    end

`ifndef SYNTHESIS
    assert property (@(posedge clk) disable iff (!rst_n)
        $onehot0({o_isa_selected, o_pci_selected, o_vga_selected}));
    assert property (@(posedge clk) disable iff (!rst_n)
        owner_state != OWNER_CPU && !i_sdram_ready |=> $stable(owner_state));
`endif
endmodule
