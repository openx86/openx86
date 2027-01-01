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
//  File       : exu_msr.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Combinational MSR address validation and read selection.
// ----------------------------------------------------------------------------
//  Description:
//  Selects the addressed register value supplied by the core. The TSC and
//  performance counter aliases share the same stored values as direct reads.
// ============================================================================
module exu_msr (
    input  logic                    i_write, // Write
    input  logic [31: 0]            i_address, // Input address
    input  logic [63: 0]            i_tsc, // Tsc
    input  logic [1: 0][39: 0]      i_pmc, // Pmc
    input  logic [1: 0][31: 0]      i_event_select, // Event select
    input  logic [63: 0]            i_sysenter_cs, // Sysenter chip select
    input  logic [63: 0]            i_sysenter_esp, // Sysenter esp
    input  logic [63: 0]            i_sysenter_eip, // Sysenter instruction pointer
    input  logic [63: 0]            i_pat, // Pat
    input  logic [63: 0]            i_mtrrdef, // Mtrrdef
    input  logic [7: 0][63: 0]      i_mtrr_base, // Mtrr base
    input  logic [7: 0][63: 0]      i_mtrr_mask, // Mtrr mask
    output logic                    o_pmc_valid, // Indicates a valid pmc transfer
    output logic [63: 0]            o_pmc_data, // Pmc data
    output logic                    o_address_valid, // Indicates a valid address transfer
    output logic [31: 0]            o_eax, // Eax
    output logic [31: 0]            o_edx, // Edx
    output logic [31: 0]            o_sysenter_cs, // Sysenter chip select
    output logic [31: 0]            o_sysenter_esp, // Sysenter esp
    output logic [31: 0]            o_sysenter_eip // Sysenter instruction pointer
);
    logic [63: 0] read_data;
    wire logic [2: 0] mtrr_idx = i_address[3: 1];
    // Functional block: Return the value of the addressed MSR, including indexed MTRR base and mask registers.
    always_comb begin
        read_data = 64'd0;
        unique case (i_address)
            32'h0000_0010: read_data = i_tsc;
            32'h0000_00C1: read_data = {24'd0, i_pmc[0]};
            32'h0000_00C2: read_data = {24'd0, i_pmc[1]};
            32'h0000_0186: read_data = {32'd0, i_event_select[0]};
            32'h0000_0187: read_data = {32'd0, i_event_select[1]};
            32'h0000_0174: read_data = i_sysenter_cs;
            32'h0000_0175: read_data = i_sysenter_esp;
            32'h0000_0176: read_data = i_sysenter_eip;
            32'h0000_0277: read_data = i_pat;
            32'h0000_02FF: read_data = i_mtrrdef;
            32'h0000_00FE: read_data = 64'h0000_0000_0000_0508;
            default: begin
                if ((i_address >= 32'h0000_0200) && (i_address <= 32'h0000_020F)) begin
                    if (i_address[0])
                        read_data = i_mtrr_mask[mtrr_idx];
                    else
                        read_data = i_mtrr_base[mtrr_idx];
                end
            end
        endcase
    end

    assign o_pmc_valid = (i_address == 32'd0) || (i_address == 32'd1);
    assign o_pmc_data  = (i_address == 32'd0) ? {24'd0, i_pmc[0]} :
                         (i_address == 32'd1) ? {24'd0, i_pmc[1]} : 64'd0;
    assign o_address_valid = (i_address == 32'h0000_0010) ||
                             ((i_address >= 32'h0000_00C1) && (i_address <= 32'h0000_00C2)) ||
                             ((i_address >= 32'h0000_0186) && (i_address <= 32'h0000_0187)) ||
                             (i_address == 32'h0000_0174) ||
                             (i_address == 32'h0000_0175) ||
                             (i_address == 32'h0000_0176) ||
                             (i_address == 32'h0000_0277) ||
                             (i_address == 32'h0000_02FF) ||
                             ((i_address == 32'h0000_00FE) && !i_write) ||
                             ((i_address >= 32'h0000_0200) && (i_address <= 32'h0000_020F));
    assign o_eax          = read_data[31: 0];
    assign o_edx          = read_data[63: 32];
    assign o_sysenter_cs  = i_sysenter_cs[31: 0];
    assign o_sysenter_esp = i_sysenter_esp[31: 0];
    assign o_sysenter_eip = i_sysenter_eip[31: 0];

endmodule
