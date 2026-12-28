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
//  File   : cpu_top.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  80486 pin-level CPU top integrating the core, uncached request adapter, BIU
//  arbitration and burst bus protocol wrapper.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_data_in, i_bready_n, i_hold, i_intr, i_nmi
//  and i_inta_vector.
//
//  The output interface includes o_ads_n, o_address, o_data_out, o_data_oe,
//  o_be_n, o_wr_n, o_dc_n, among others.
//
//  Continuous assignments include biu_code_valid = adapter_mem_valid &
//  adapter_mem_code; biu_code_address = adapter_mem_address; biu_data_valid =
//  adapter_mem_valid & ~adapter_mem_code; biu_data_write_enable =
//  adapter_mem_write; biu_data_io_access = adapter_mem_io.
//
//  The module instantiates cpu_core (cpu_core_0), biu_uncached_adapter
//  (u_adapter), biu_bus_interface_unit (biu_0) and biu_burst_controller
//  (u_burst).
// ============================================================================

module cpu_top (
    // =========================
    // 80486 external bus
    // =========================
    output logic         o_ads_n,
    output logic [31: 0] o_address,
    output logic [31: 0] o_data_out,
    output logic         o_data_oe,
    input  logic [31: 0] i_data_in,
    output logic [3: 0]  o_be_n,
    output logic         o_wr_n,
    output logic         o_dc_n,
    output logic         o_mio_n,
    output logic         o_blast_n,
    input  logic         i_bready_n,
    input  logic         i_hold,
    output logic         o_hlda,
    input  logic         i_intr,
    input  logic         i_nmi,
    input  logic [7: 0]  i_inta_vector,
    output logic         o_inta,
    output logic         o_ferr_n,

    input  logic         clk,
    input  logic         rst_n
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
    logic         adapter_mem_code;
    logic [ 1: 0] adapter_mem_size;
    logic [31: 0] adapter_mem_address;
    logic [31: 0] adapter_mem_wdata;
    logic [31: 0] adapter_mem_rdata;

    logic         biu_code_valid;
    logic         biu_code_ready;
    logic [31: 0] biu_code_address;
    logic [31: 0] biu_code_data_read;

    logic         biu_data_valid;
    logic         biu_data_ready;
    logic         biu_data_write_enable;
    logic         biu_data_io_access;
    logic [ 1: 0] biu_data_size;
    logic [31: 0] biu_data_address;
    logic [31: 0] biu_data_data_read;
    logic [31: 0] biu_data_data_write;

    logic         biu_bus_valid;
    logic         biu_bus_write_enable;
    logic         biu_bus_io_access;
    logic [ 1: 0] biu_bus_size;
    logic [31: 0] biu_bus_address;
    logic [31: 0] biu_bus_read_data;
    logic [31: 0] biu_bus_write_data;

    logic         burst_req_valid;
    logic         burst_req_ready;
    logic         burst_req_write;
    logic         burst_req_io;
    logic         burst_req_code;
    logic [ 1: 0] burst_req_size;
    logic [31: 0] burst_req_address;
    logic [31: 0] burst_req_wdata;
    logic [31: 0] burst_req_rdata;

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
        .o_ferr_n            (o_ferr_n),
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
        .o_mem_code          (adapter_mem_code),
        .o_mem_size          (adapter_mem_size),
        .o_mem_address       (adapter_mem_address),
        .o_mem_wdata         (adapter_mem_wdata),
        .i_mem_rdata         (adapter_mem_rdata),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    assign biu_code_valid        = adapter_mem_valid & adapter_mem_code;
    assign biu_code_address      = adapter_mem_address;
    assign biu_data_valid        = adapter_mem_valid & ~adapter_mem_code;
    assign biu_data_write_enable = adapter_mem_write;
    assign biu_data_io_access    = adapter_mem_io;
    assign biu_data_size         = adapter_mem_size;
    assign biu_data_address      = adapter_mem_address;
    assign biu_data_data_write   = adapter_mem_wdata;
    assign adapter_mem_ready     = adapter_mem_code ? biu_code_ready : biu_data_ready;
    assign adapter_mem_rdata     = adapter_mem_code ? biu_code_data_read : biu_data_data_read;

    biu_bus_interface_unit biu_0 (
        .i_mmu_valid         (mmu_valid),
        .o_mmu_ready         (mmu_ready),
        .i_mmu_address       (mmu_address),
        .o_mmu_data_read     (mmu_data_read),
        .i_code_valid        (biu_code_valid),
        .o_code_ready        (biu_code_ready),
        .i_code_address      (biu_code_address),
        .o_code_data_read    (biu_code_data_read),
        .i_data_valid        (biu_data_valid),
        .o_data_ready        (biu_data_ready),
        .i_data_write_enable (biu_data_write_enable),
        .i_data_io_access    (biu_data_io_access),
        .i_data_size         (biu_data_size),
        .i_data_address      (biu_data_address),
        .o_data_data_read    (biu_data_data_read),
        .i_data_data_write   (biu_data_data_write),
        .o_bus_valid         (biu_bus_valid),
        .i_bus_ready         (burst_req_ready),
        .i_bus_busy          (1'b0),
        .o_bus_write_enable  (biu_bus_write_enable),
        .o_bus_io_access     (biu_bus_io_access),
        .o_bus_size          (biu_bus_size),
        .o_bus_address       (biu_bus_address),
        .i_bus_data_read     (biu_bus_read_data),
        .o_bus_data_write    (biu_bus_write_data),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    assign burst_req_valid   = biu_bus_valid;
    assign biu_bus_read_data = burst_req_rdata;
    assign burst_req_write   = biu_bus_write_enable;
    assign burst_req_io      = biu_bus_io_access;
    assign burst_req_size    = biu_bus_size;
    assign burst_req_address = biu_bus_address;
    assign burst_req_wdata   = biu_bus_write_data;
    assign burst_req_code    = biu_code_valid;

    biu_burst_controller u_burst (
        .i_req_valid     (burst_req_valid),
        .o_req_ready     (burst_req_ready),
        .i_req_write     (burst_req_write),
        .i_req_io        (burst_req_io),
        .i_req_code      (burst_req_code),
        .i_req_size      (burst_req_size),
        .i_req_address   (burst_req_address),
        .i_req_wdata     (burst_req_wdata),
        .o_req_rdata     (burst_req_rdata),
        .o_req_beat_addr (),
        .o_ads_n         (o_ads_n),
        .o_address       (o_address),
        .o_data_out      (o_data_out),
        .o_data_oe       (o_data_oe),
        .i_data_in       (i_data_in),
        .o_be_n          (o_be_n),
        .o_wr_n          (o_wr_n),
        .o_dc_n          (o_dc_n),
        .o_mio_n         (o_mio_n),
        .o_blast_n       (o_blast_n),
        .i_bready_n      (i_bready_n),
        .i_hold          (i_hold),
        .o_hlda          (o_hlda),
        .clk             (clk),
        .rst_n           (rst_n)
    );

endmodule
