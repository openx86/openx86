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
//  File       : cpu_top.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 13:02:32 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  80486 pin-level CPU top connecting the core to a two-master BIU.
// ----------------------------------------------------------------------------
//  Description:
//  The core exports independent page-table, instruction, and data channels.
//  The uncached adapter sequences fetch and data beats; the BIU arbitrates
//  the resulting access stream against the MMU and the burst controller
//  drives the 80486 external bus pins.
// ============================================================================

module cpu_top (
    // =========================
    // 80486 external bus
    // =========================
    output logic         o_ads_n, // Ads (active-low)
    output logic [31: 0] o_address, // Output address
    output logic [31: 0] o_data_out, // Data out
    output logic         o_data_oe, // Data output enable
    input  logic [31: 0] i_data_in, // Data in
    output logic [3: 0]  o_be_n, // Byte enable (active-low)
    output logic         o_wr_n, // Write (active-low)
    output logic         o_mio_n, // Mio (active-low)
    output logic         o_blast_n, // Active-low burst last indication
    input  logic         i_bready_n, // Bready (active-low)
    input  logic         i_intr, // Interrupt
    input  logic         i_nmi, // Nmi
    input  logic [7: 0]  i_inta_vector, // Inta vector
    output logic         o_inta, // Inta
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    cpu_core cpu_core_0 (
        .o_ads_n              (o_ads_n),
        .o_address            (o_address),
        .o_data_out           (o_data_out),
        .o_data_oe            (o_data_oe),
        .i_data_in            (i_data_in),
        .o_be_n               (o_be_n),
        .o_wr_n               (o_wr_n),
        .o_mio_n              (o_mio_n),
        .o_blast_n            (o_blast_n),
        .i_bready_n           (i_bready_n),
        .i_intr               (i_intr),
        .i_nmi                (i_nmi),
        .i_inta_vector        (i_inta_vector),
        .o_inta               (o_inta),
        .o_mmu_valid          (),
        .o_mmu_address        (),
        .o_code_valid         (),
        .o_code_address       (),
        .o_data_valid         (),
        .o_data_write_enable  (),
        .o_data_io_access     (),
        .o_data_size          (),
        .o_data_address       (),
        .o_data_data_write    (),
        .i_mmu_ready          ('0),
        .i_mmu_data_read      ('0),
        .i_code_ready         ('0),
        .i_code_data_read     ('0),
        .i_data_ready         ('0),
        .i_data_data_read     ('0),
        .clk                  (clk),
        .rst_n                (rst_n)
    );
endmodule
