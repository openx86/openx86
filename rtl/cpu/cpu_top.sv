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

    logic         mmu_valid;
    logic         mmu_ready;
    logic [31: 0] mmu_address;
    logic [31: 0] mmu_data_read;

    logic         core_code_valid;
    logic         core_code_ready;
    logic [31: 0] core_code_address;
    logic [31: 0] core_code_data;

    logic         core_data_valid;
    logic         core_data_ready;
    logic         core_data_write_enable;
    logic         core_data_io_access;
    logic [ 1: 0] core_data_mem_size;
    logic [31: 0] core_data_address;
    logic [31: 0] core_data_read;
    logic [31: 0] core_data_write;

    logic         adapter_mem_valid;
    logic         adapter_mem_ready;
    logic         adapter_mem_write;
    logic         adapter_mem_io;
    logic [ 1: 0] adapter_mem_size;
    logic [31: 0] adapter_mem_address;
    logic [31: 0] adapter_mem_wdata;
    logic [31: 0] adapter_mem_rdata;

    logic         biu_bus_valid;
    logic         biu_bus_write_enable;
    logic         biu_bus_io_access;
    logic [ 1: 0] biu_bus_size;
    logic [31: 0] biu_bus_address;
    logic [31: 0] biu_bus_read_data;
    logic [31: 0] biu_bus_write_data;

    logic         biu_bus_ready;

    cpu_core cpu_core_0 (
        .o_mmu_valid         (mmu_valid),
        .i_mmu_ready         (mmu_ready),
        .o_mmu_address       (mmu_address),
        .i_mmu_data_read     (mmu_data_read),
        .o_code_valid        (core_code_valid),
        .i_code_ready        (core_code_ready),
        .o_code_address      (core_code_address),
        .i_code_data_read    (core_code_data),
        .o_data_valid        (core_data_valid),
        .i_data_ready        (core_data_ready),
        .o_data_write_enable (core_data_write_enable),
        .o_data_io_access    (core_data_io_access),
        .o_data_size         (core_data_mem_size),
        .o_data_address      (core_data_address),
        .i_data_data_read    (core_data_read),
        .o_data_data_write   (core_data_write),
        .i_intr              (i_intr),
        .i_nmi               (i_nmi),
        .i_inta_vector       (i_inta_vector),
        .o_inta              (o_inta),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    // Uncached direct CPU request adapter replacing the former cache unit.
    biu_uncached_adapter u_adapter (
        .i_code_valid        (core_code_valid),
        .o_code_ready        (core_code_ready),
        .i_code_address      (core_code_address),
        .o_code_data         (core_code_data),
        .i_data_valid        (core_data_valid),
        .o_data_ready        (core_data_ready),
        .i_data_write_enable (core_data_write_enable),
        .i_data_io_access    (core_data_io_access),
        .i_data_size         (core_data_mem_size),
        .i_data_address      (core_data_address),
        .i_data_wdata        (core_data_write),
        .o_data_rdata        (core_data_read),
        .o_mem_valid         (adapter_mem_valid),
        .i_mem_ready         (adapter_mem_ready),
        .o_mem_write         (adapter_mem_write),
        .o_mem_io            (adapter_mem_io),
        .o_mem_size          (adapter_mem_size),
        .o_mem_address       (adapter_mem_address),
        .o_mem_wdata         (adapter_mem_wdata),
        .i_mem_rdata         (adapter_mem_rdata),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    biu_bus_interface_unit biu_0 (
        .i_mmu_valid        (mmu_valid),
        .o_mmu_ready        (mmu_ready),
        .i_mmu_address      (mmu_address),
        .o_mmu_data_read    (mmu_data_read),
        .i_access_valid     (adapter_mem_valid),
        .o_access_ready     (adapter_mem_ready),
        .i_access_write     (adapter_mem_write),
        .i_access_io        (adapter_mem_io),
        .i_access_size      (adapter_mem_size),
        .i_access_address   (adapter_mem_address),
        .i_access_wdata     (adapter_mem_wdata),
        .o_access_rdata     (adapter_mem_rdata),
        .o_bus_valid        (biu_bus_valid),
        .i_bus_ready        (biu_bus_ready),
        .o_bus_write_enable (biu_bus_write_enable),
        .o_bus_io_access    (biu_bus_io_access),
        .o_bus_size         (biu_bus_size),
        .o_bus_address      (biu_bus_address),
        .i_bus_data_read    (biu_bus_read_data),
        .o_bus_data_write   (biu_bus_write_data),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    biu_burst_controller u_burst (
        .i_req_valid     (biu_bus_valid),
        .o_req_ready     (biu_bus_ready),
        .i_req_write     (biu_bus_write_enable),
        .i_req_io        (biu_bus_io_access),
        .i_req_size      (biu_bus_size),
        .i_req_address   (biu_bus_address),
        .i_req_wdata     (biu_bus_write_data),
        .o_req_rdata     (biu_bus_read_data),
        .o_req_beat_addr (),
        .o_ads_n         (o_ads_n),
        .o_address       (o_address),
        .o_data_out      (o_data_out),
        .o_data_oe       (o_data_oe),
        .i_data_in       (i_data_in),
        .o_be_n          (o_be_n),
        .o_wr_n          (o_wr_n),
        .o_mio_n         (o_mio_n),
        .o_blast_n       (o_blast_n),
        .i_bready_n      (i_bready_n),
        .clk             (clk),
        .rst_n           (rst_n)
    );

endmodule
