// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : exu_msr.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : MSR file for RDMSR/WRMSR and SYSENTER/SYSEXIT state
// ----------------------------------------------------------------------------
//  Module Overview:
//  Minimal model-specific register (MSR) file for RDMSR/WRMSR and the
//  SYSENTER/SYSEXIT fast system call path. Stores the time-stamp counter,
//  SYSENTER CS/ESP/EIP, PAT, MTRR capability/def-type and the variable MTRR
//  base/mask pairs, returning the selected 64-bit value on EDX:EAX.
// ============================================================================

module exu_msr (
    input  logic         i_valid,
    input  logic         i_write,
    input  logic [31: 0] i_address,
    input  logic [31: 0] i_eax,
    input  logic [31: 0] i_edx,
    input  logic [63: 0] i_tsc,
    input  logic         i_pmc_user,
    output logic         o_pmc_valid,
    output logic [63: 0] o_pmc_data,
    output logic         o_address_valid,
    output logic [31: 0] o_eax,
    output logic [31: 0] o_edx,
    output logic [31: 0] o_sysenter_cs,
    output logic [31: 0] o_sysenter_esp,
    output logic [31: 0] o_sysenter_eip,
    input  logic         clk,
    input  logic         rst_n
);

    logic [ 39: 0] pmc_r [0: 1];
    logic [ 31: 0] event_select_r [0: 1];
    logic [ 63: 0] msr_sysenter_cs_r;
    logic [ 63: 0] msr_sysenter_esp_r;
    logic [ 63: 0] msr_sysenter_eip_r;
    logic [ 63: 0] msr_mtrrcap_r;
    logic [ 63: 0] msr_mtrrdef_r;
    logic [ 63: 0] msr_pat_r;
    logic [ 63: 0] msr_mtrr_base [0: 7];
    logic [ 63: 0] msr_mtrr_mask [0: 7];
    logic [ 63: 0] write_data;
    logic [ 63: 0] read_data;
    logic [  2: 0] mtrr_idx;

    assign write_data = {i_edx, i_eax};
    assign mtrr_idx   = i_address[3: 1];

    // The custom P6-class model supports the unhalted clock event (79H).
    always_ff @(posedge clk or negedge rst_n) begin : ff_pmc
        if (!rst_n) begin
            for (int i = 0; i < 2; i++) begin
                pmc_r[i]          <= 40'd0;
                event_select_r[i] <= 32'd0;
            end
        end else begin
            for (int i = 0; i < 2; i++) begin
                if (i_valid && i_write && i_address == (32'h0000_00C1 + 32'(i)))
                    pmc_r[i] <= {{8{i_eax[31]}}, i_eax};
                else if (event_select_r[i][22] && event_select_r[i][7: 0] == 8'h79 &&
                         (i_pmc_user ? event_select_r[i][16] : event_select_r[i][17]))
                    pmc_r[i] <= pmc_r[i] + 40'd1;
                if (i_valid && i_write && i_address == (32'h0000_0186 + 32'(i)))
                    event_select_r[i] <= i_eax;
            end
        end
    end

    // Functional block: Handle MSR writes to the TSC, SYSENTER, PAT, and MTRR register set.
    always_ff @(posedge clk or negedge rst_n) begin : ff_msr
        if (~rst_n) begin
            msr_sysenter_cs_r  <= 64'd0;
            msr_sysenter_esp_r <= 64'd0;
            msr_sysenter_eip_r <= 64'd0;
            msr_mtrrcap_r      <= 64'h0000_0000_0000_0508;
            msr_mtrrdef_r      <= 64'h0000_0000_0000_0006;
            msr_pat_r          <= 64'h0007_0406_0007_0406;
            for (int i = 0; i < 8; i++) begin
                msr_mtrr_base[i] <= 64'd0;
                msr_mtrr_mask[i] <= 64'd0;
            end
        end else if (i_valid && i_write) begin
            unique case (i_address)
                32'h0000_0174: msr_sysenter_cs_r  <= write_data;
                32'h0000_0175: msr_sysenter_esp_r <= write_data;
                32'h0000_0176: msr_sysenter_eip_r <= write_data;
                32'h0000_0277: msr_pat_r          <= write_data;
                32'h0000_02FF: msr_mtrrdef_r      <= write_data;
                default: begin
                    if ((i_address >= 32'h0000_0200) && (i_address <= 32'h0000_020F)) begin
                        if (i_address[0])
                            msr_mtrr_mask[mtrr_idx] <= write_data;
                        else
                            msr_mtrr_base[mtrr_idx] <= write_data;
                    end
                end
            endcase
        end
    end

    // Functional block: Return the value of the addressed MSR, including indexed MTRR base and mask registers.
    always_comb begin
        read_data = 64'd0;
        unique case (i_address)
            32'h0000_0010: read_data = i_tsc;
            32'h0000_00C1: read_data = {24'd0, pmc_r[0]};
            32'h0000_00C2: read_data = {24'd0, pmc_r[1]};
            32'h0000_0186: read_data = {32'd0, event_select_r[0]};
            32'h0000_0187: read_data = {32'd0, event_select_r[1]};
            32'h0000_0174: read_data = msr_sysenter_cs_r;
            32'h0000_0175: read_data = msr_sysenter_esp_r;
            32'h0000_0176: read_data = msr_sysenter_eip_r;
            32'h0000_0277: read_data = msr_pat_r;
            32'h0000_02FF: read_data = msr_mtrrdef_r;
            32'h0000_00FE: read_data = msr_mtrrcap_r;
            default: begin
                if ((i_address >= 32'h0000_0200) && (i_address <= 32'h0000_020F)) begin
                    if (i_address[0])
                        read_data = msr_mtrr_mask[mtrr_idx];
                    else
                        read_data = msr_mtrr_base[mtrr_idx];
                end
            end
        endcase
    end

    assign o_pmc_valid = (i_address == 32'd0) || (i_address == 32'd1);
    assign o_pmc_data  = (i_address == 32'd0) ? {24'd0, pmc_r[0]} :
                         (i_address == 32'd1) ? {24'd0, pmc_r[1]} : 64'd0;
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
    assign o_sysenter_cs  = msr_sysenter_cs_r[31: 0];
    assign o_sysenter_esp = msr_sysenter_esp_r[31: 0];
    assign o_sysenter_eip = msr_sysenter_eip_r[31: 0];

endmodule
