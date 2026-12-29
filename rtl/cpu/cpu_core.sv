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
//  File       : cpu_core.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  CPU core integrating the pipeline, MMU, cache and bus interface unit behind
//  a unified MMU/code/data request interface.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_mmu_ready, i_mmu_data_read, i_code_ready,
//  i_code_data_read, i_data_ready, i_data_data_read, i_intr, among others.
//
//  The output interface includes o_mmu_valid, o_mmu_address, o_code_valid,
//  o_code_address, o_data_valid, o_data_write_enable, o_data_io_access, among
//  others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates cr3_flush_pulse.
//
//  Continuous assignments include fast_seg_cs_selector = fast_seg_exit ?
//  ((fast_seg_base + 16'd16) | 16'h0003) : fast_seg_base; fast_seg_ss_selector
//  = fast_seg_exit ? ((fast_seg_base + 16'd24) | 16'h0003) : (fast_seg_base +
//  16'd8); fast_seg_cs_descriptor = fast_seg_exit ? 64'h0000_FFFF_00CF_FB00 :
//  64'h0000_FFFF_00CF_9B00; fast_seg_ss_descriptor = fast_seg_exit ?
//  64'h0000_FFFF_00CF_F300 : 64'h0000_FFFF_00CF_9300; cpl =
//  descriptor_cache[`sreg_index_CS][14:13].
//
//  Clocked updates include cr3_flush_pulse <= wrb_cr3_write_enable.
//
//  The module instantiates rf_x86_gpr_eax (u_rf_gpr_eax), rf_x86_gpr_ecx
//  (u_rf_gpr_ecx), rf_x86_gpr_edx (u_rf_gpr_edx), rf_x86_gpr_ebx
//  (u_rf_gpr_ebx), rf_x86_gpr_esp (u_rf_gpr_esp), rf_x86_gpr_ebp
//  (u_rf_gpr_ebp), rf_x86_gpr_esi (u_rf_gpr_esi), rf_x86_gpr_edi
//  (u_rf_gpr_edi), rf_x86_seg_es (u_rf_seg_es), rf_x86_seg_cs (u_rf_seg_cs),
//  rf_x86_seg_ss (u_rf_seg_ss) and rf_x86_seg_ds (u_rf_seg_ds).
// ============================================================================

// ============================================================================
// cpu_core — x86 core integrating register files, MMU and pipeline
// ============================================================================
`include "openx86_defs.h.sv"

module cpu_core (
    // =========================
    // MMU channel
    // =========================
    output logic         o_mmu_valid,
    input  logic         i_mmu_ready,
    output logic [31: 0] o_mmu_address,
    input  logic [31: 0] i_mmu_data_read,

    // =========================
    // instruction fetch channel
    // =========================
    output logic         o_code_valid,
    input  logic         i_code_ready,
    output logic [31: 0] o_code_address,
    input  logic [31: 0] i_code_data_read,

    // =========================
    // data access channel
    // =========================
    output logic         o_data_valid,
    input  logic         i_data_ready,
    output logic         o_data_write_enable,
    output logic         o_data_io_access,
    output logic [1: 0]  o_data_size,
    output logic [31: 0] o_data_address,
    input  logic [31: 0] i_data_data_read,
    output logic [31: 0] o_data_data_write,

    // =========================
    // Interrupt inputs
    // =========================
    input  logic         i_intr,
    input  logic         i_nmi,
    input  logic [7: 0]  i_inta_vector,
    output logic         o_inta,
    output logic         o_ferr_n,

    // =========================
    // clock and reset
    // =========================
    input  logic         clk,
    input  logic         rst_n
);
    // ============================================================
    // GPR write ports (individual write enables using register names)
    // ============================================================
    // EAX/EBX/ECX/EDX (with byte/word aliases)
    logic wrb_gpr_write_enable_EAX = 1'b0;
    logic wrb_gpr_write_enable_AX  = 1'b0;
    logic wrb_gpr_write_enable_AL  = 1'b0;
    logic wrb_gpr_write_enable_AH  = 1'b0;
    logic wrb_gpr_write_enable_EBX = 1'b0;
    logic wrb_gpr_write_enable_BX  = 1'b0;
    logic wrb_gpr_write_enable_BL  = 1'b0;
    logic wrb_gpr_write_enable_BH  = 1'b0;
    logic wrb_gpr_write_enable_ECX = 1'b0;
    logic wrb_gpr_write_enable_CX  = 1'b0;
    logic wrb_gpr_write_enable_CL  = 1'b0;
    logic wrb_gpr_write_enable_CH  = 1'b0;
    logic wrb_gpr_write_enable_EDX = 1'b0;
    logic wrb_gpr_write_enable_DX  = 1'b0;
    logic wrb_gpr_write_enable_DL  = 1'b0;
    logic wrb_gpr_write_enable_DH  = 1'b0;
    // ESP/EBP/ESI/EDI (pointer/index registers, 16-bit aliases)
    logic wrb_gpr_write_enable_ESP = 1'b0;
    logic wrb_gpr_write_enable_SP  = 1'b0;
    logic wrb_gpr_write_enable_EBP = 1'b0;
    logic wrb_gpr_write_enable_BP  = 1'b0;
    logic wrb_gpr_write_enable_ESI = 1'b0;
    logic wrb_gpr_write_enable_SI  = 1'b0;
    logic wrb_gpr_write_enable_EDI = 1'b0;
    logic wrb_gpr_write_enable_DI  = 1'b0;
    // Write data for different registers
    logic [31: 0] wrb_gpr_write_data_EAX = 32'b0;
    logic [15: 0] wrb_gpr_write_data_AX  = 16'b0;
    logic [ 7: 0] wrb_gpr_write_data_AL  =  8'b0;
    logic [ 7: 0] wrb_gpr_write_data_AH  =  8'b0;
    logic [31: 0] wrb_gpr_write_data_EBX = 32'b0;
    logic [15: 0] wrb_gpr_write_data_BX  = 16'b0;
    logic [ 7: 0] wrb_gpr_write_data_BL  =  8'b0;
    logic [ 7: 0] wrb_gpr_write_data_BH  =  8'b0;
    logic [31: 0] wrb_gpr_write_data_ECX = 32'b0;
    logic [15: 0] wrb_gpr_write_data_CX  = 16'b0;
    logic [ 7: 0] wrb_gpr_write_data_CL  =  8'b0;
    logic [ 7: 0] wrb_gpr_write_data_CH  =  8'b0;
    logic [31: 0] wrb_gpr_write_data_EDX = 32'b0;
    logic [15: 0] wrb_gpr_write_data_DX  = 16'b0;
    logic [ 7: 0] wrb_gpr_write_data_DL  =  8'b0;
    logic [ 7: 0] wrb_gpr_write_data_DH  =  8'b0;
    logic [31: 0] wrb_gpr_write_data_ESP = 32'b0;
    logic [15: 0] wrb_gpr_write_data_SP  = 16'b0;
    logic [31: 0] wrb_gpr_write_data_EBP = 32'b0;
    logic [15: 0] wrb_gpr_write_data_BP  = 16'b0;
    logic [31: 0] wrb_gpr_write_data_ESI = 32'b0;
    logic [15: 0] wrb_gpr_write_data_SI  = 16'b0;
    logic [31: 0] wrb_gpr_write_data_EDI = 32'b0;
    logic [15: 0] wrb_gpr_write_data_DI  = 16'b0;

    // ============================================================
    // segment register write ports (individual write enables)
    // ============================================================
    logic wrb_seg_es_write_enable = 1'b0;
    logic wrb_seg_cs_write_enable = 1'b0;
    logic wrb_seg_ss_write_enable = 1'b0;
    logic wrb_seg_ds_write_enable = 1'b0;
    logic wrb_seg_fs_write_enable = 1'b0;
    logic wrb_seg_gs_write_enable = 1'b0;
    logic [15: 0] wrb_seg_write_selector = 16'b0;
    logic [63: 0] wrb_seg_write_descriptor = 64'b0;
    logic         fast_seg_valid;
    logic         fast_seg_exit;
    logic [15: 0] fast_seg_base;
    logic [15: 0] fast_seg_cs_selector;
    logic [15: 0] fast_seg_ss_selector;
    logic [63: 0] fast_seg_cs_descriptor;
    logic [63: 0] fast_seg_ss_descriptor;

    assign fast_seg_cs_selector   = fast_seg_exit ? ((fast_seg_base + 16'd16) | 16'h0003) : fast_seg_base;
    assign fast_seg_ss_selector   = fast_seg_exit ? ((fast_seg_base + 16'd24) | 16'h0003) : (fast_seg_base + 16'd8);
    assign fast_seg_cs_descriptor = fast_seg_exit ? 64'h0000_FFFF_00CF_FB00 : 64'h0000_FFFF_00CF_9B00;
    assign fast_seg_ss_descriptor = fast_seg_exit ? 64'h0000_FFFF_00CF_F300 : 64'h0000_FFFF_00CF_9300;

    // ============================================================
    // flags register write ports
    // ============================================================
    logic FLAGS_write_enable;
    logic [31: 0] FLAGS_write_data;
    logic wrb_FLAGS_write_enable;
    logic [31: 0] wrb_FLAGS_write_data;

    // ============================================================
    // EIP write ports
    // ============================================================
    logic IP_write_enable;
    logic [31: 0] IP_write_data;
    logic wrb_IP_write_enable;
    logic [31: 0] wrb_IP_write_data;

    // ============================================================
    // control registers write ports (individual write enables)
    // ============================================================
    logic wrb_cr0_write_enable = 1'b0;
    logic wrb_cr1_write_enable = 1'b0;
    logic wrb_cr2_write_enable = 1'b0;
    logic wrb_cr3_write_enable = 1'b0;
    logic wrb_cr4_write_enable = 1'b0;
    logic wrb_cr5_write_enable = 1'b0;
    logic wrb_cr6_write_enable = 1'b0;
    logic wrb_cr7_write_enable = 1'b0;
    logic [31: 0] wrb_cr_write_data = 32'b0;

    // ============================================================
    // debug registers write ports (individual write enables)
    // ============================================================
    logic wrb_dr0_write_enable = 1'b0;
    logic wrb_dr1_write_enable = 1'b0;
    logic wrb_dr2_write_enable = 1'b0;
    logic wrb_dr3_write_enable = 1'b0;
    logic wrb_dr4_write_enable = 1'b0;
    logic wrb_dr5_write_enable = 1'b0;
    logic wrb_dr6_write_enable = 1'b0;
    logic wrb_dr7_write_enable = 1'b0;
    logic [31: 0] wrb_dr_write_data = 32'b0;

    // ============================================================
    // test registers write ports (individual write enables)
    // ============================================================
    logic wrb_tr0_write_enable = 1'b0;
    logic wrb_tr1_write_enable = 1'b0;
    logic wrb_tr2_write_enable = 1'b0;
    logic wrb_tr3_write_enable = 1'b0;
    logic wrb_tr4_write_enable = 1'b0;
    logic wrb_tr5_write_enable = 1'b0;
    logic wrb_tr6_write_enable = 1'b0;
    logic wrb_tr7_write_enable = 1'b0;
    logic [31: 0] wrb_tr_write_data = 32'b0;

    // ============================================================
    // GPR read ports (individual named signals with natural widths)
    // ============================================================
    // EAX/EBX/ECX/EDX (with byte/word aliases)
    logic [31: 0] o_EAX;
    logic [15: 0] o_AX;
    logic [ 7: 0] o_AH;
    logic [ 7: 0] o_AL;
    logic [31: 0] o_EBX;
    logic [15: 0] o_BX;
    logic [ 7: 0] o_BH;
    logic [ 7: 0] o_BL;
    logic [31: 0] o_ECX;
    logic [15: 0] o_CX;
    logic [ 7: 0] o_CH;
    logic [ 7: 0] o_CL;
    logic [31: 0] o_EDX;
    logic [15: 0] o_DX;
    logic [ 7: 0] o_DH;
    logic [ 7: 0] o_DL;
    // ESP/EBP/ESI/EDI (pointer/index registers, 32-bit only)
    logic [31: 0] o_ESP;
    logic [31: 0] o_EBP;
    logic [31: 0] o_ESI;
    logic [31: 0] o_EDI;

    // ============================================================
    // segment registers (selector + descriptor cache)
    // ============================================================
    logic [ 5: 0][15: 0] segment_selector;
    logic [ 5: 0][63: 0] descriptor_cache;
    logic [15: 0] seg_es_selector;
    logic [15: 0] seg_cs_selector;
    logic [15: 0] seg_ss_selector;
    logic [15: 0] seg_ds_selector;
    logic [15: 0] seg_fs_selector;
    logic [15: 0] seg_gs_selector;
    logic [63: 0] seg_es_descriptor;
    logic [63: 0] seg_cs_descriptor;
    logic [63: 0] seg_ss_descriptor;
    logic [63: 0] seg_ds_descriptor;
    logic [63: 0] seg_fs_descriptor;
    logic [63: 0] seg_gs_descriptor;

    // ============================================================
    // flags register
    // ============================================================
    logic         CF, PF, AF, ZF, SF, TF, IF, DF, OF;
    logic [ 1: 0] iOPL;
    logic         NT, RF, VM;
    logic [31: 0]  EFLAGS;
    logic [15: 0]  FLAGS;

    // ============================================================
    // instruction pointer
    // ============================================================
    logic [15: 0] IP;
    logic [31: 0] EIP;

    // ============================================================
    // control registers
    // ============================================================
    logic [31: 0] cr0_data;
    logic [31: 0] cr1_data;
    logic [31: 0] cr2_data;
    logic [31: 0] cr3_data;
    logic [31: 0] cr4_data;
    logic [31: 0] cr5_data;
    logic [31: 0] cr6_data;
    logic [31: 0] cr7_data;
    logic PE, MP, EM, TS, R, PG;
    logic [19: 0] page_directory_base;
    logic [ 1: 0] cpl;
    logic         cr3_flush_pulse;

    // Internal descriptor layout (segment_descriptor_encode): DPL is [14:13]
    assign cpl = descriptor_cache[`sreg_index_CS][14:13];
    assign FLAGS_write_enable = wrb_FLAGS_write_enable;
    assign FLAGS_write_data   = wrb_FLAGS_write_data;
    assign IP_write_enable    = wrb_IP_write_enable;
    assign IP_write_data      = wrb_IP_write_data;

    // ============================================================
    // debug and test registers
    // ============================================================
    logic [31: 0] dr0_data;
    logic [31: 0] dr1_data;
    logic [31: 0] dr2_data;
    logic [31: 0] dr3_data;
    logic [31: 0] dr4_data;
    logic [31: 0] dr5_data;
    logic [31: 0] dr6_data;
    logic [31: 0] dr7_data;
    logic [31: 0] tr0_data;
    logic [31: 0] tr1_data;
    logic [31: 0] tr2_data;
    logic [31: 0] tr3_data;
    logic [31: 0] tr4_data;
    logic [31: 0] tr5_data;
    logic [31: 0] tr6_data;
    logic [31: 0] tr7_data;

    // ============================================================
    // GDTR/IDTR / soft TR base
    // ============================================================
    logic [15: 0] GDTR_limit;
    logic [31: 0] GDTR_base;
    logic [15: 0] IDTR_limit;
    logic [31: 0] IDTR_base;
    logic [31: 0] tr_base;

    // The soft TR base is not writable in this core.
    assign tr_base = 32'h0000_0000;

    // ============================================================
    // general purpose registers (individual modules)
    // ============================================================
    rf_x86_gpr_eax u_rf_gpr_eax (
        .i_write_enable_EAX (wrb_gpr_write_enable_EAX),
        .i_write_enable_AX  (wrb_gpr_write_enable_AX),
        .i_write_enable_AL  (wrb_gpr_write_enable_AL),
        .i_write_enable_AH  (wrb_gpr_write_enable_AH),
        .i_write_data_EAX   (wrb_gpr_write_data_EAX),
        .i_write_data_AX    (wrb_gpr_write_data_AX),
        .i_write_data_AL    (wrb_gpr_write_data_AL),
        .i_write_data_AH    (wrb_gpr_write_data_AH),
        .o_EAX              (o_EAX),
        .o_AX               (o_AX),
        .o_AH               (o_AH),
        .o_AL               (o_AL),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_ecx u_rf_gpr_ecx (
        .i_write_enable_ECX (wrb_gpr_write_enable_ECX),
        .i_write_enable_CX  (wrb_gpr_write_enable_CX),
        .i_write_enable_CL  (wrb_gpr_write_enable_CL),
        .i_write_enable_CH  (wrb_gpr_write_enable_CH),
        .i_write_data_ECX   (wrb_gpr_write_data_ECX),
        .i_write_data_CX    (wrb_gpr_write_data_CX),
        .i_write_data_CL    (wrb_gpr_write_data_CL),
        .i_write_data_CH    (wrb_gpr_write_data_CH),
        .o_ECX              (o_ECX),
        .o_CX               (o_CX),
        .o_CH               (o_CH),
        .o_CL               (o_CL),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_edx u_rf_gpr_edx (
        .i_write_enable_EDX (wrb_gpr_write_enable_EDX),
        .i_write_enable_DX  (wrb_gpr_write_enable_DX),
        .i_write_enable_DL  (wrb_gpr_write_enable_DL),
        .i_write_enable_DH  (wrb_gpr_write_enable_DH),
        .i_write_data_EDX   (wrb_gpr_write_data_EDX),
        .i_write_data_DX    (wrb_gpr_write_data_DX),
        .i_write_data_DL    (wrb_gpr_write_data_DL),
        .i_write_data_DH    (wrb_gpr_write_data_DH),
        .o_EDX              (o_EDX),
        .o_DX               (o_DX),
        .o_DH               (o_DH),
        .o_DL               (o_DL),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_ebx u_rf_gpr_ebx (
        .i_write_enable_EBX (wrb_gpr_write_enable_EBX),
        .i_write_enable_BX  (wrb_gpr_write_enable_BX),
        .i_write_enable_BL  (wrb_gpr_write_enable_BL),
        .i_write_enable_BH  (wrb_gpr_write_enable_BH),
        .i_write_data_EBX   (wrb_gpr_write_data_EBX),
        .i_write_data_BX    (wrb_gpr_write_data_BX),
        .i_write_data_BL    (wrb_gpr_write_data_BL),
        .i_write_data_BH    (wrb_gpr_write_data_BH),
        .o_EBX              (o_EBX),
        .o_BX               (o_BX),
        .o_BH               (o_BH),
        .o_BL               (o_BL),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_esp u_rf_gpr_esp (
        .i_write_enable_ESP (wrb_gpr_write_enable_ESP),
        .i_write_enable_SP  (wrb_gpr_write_enable_SP),
        .i_write_data_ESP   (wrb_gpr_write_data_ESP),
        .i_write_data_SP    (wrb_gpr_write_data_SP),
        .o_ESP              (o_ESP),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_ebp u_rf_gpr_ebp (
        .i_write_enable_EBP (wrb_gpr_write_enable_EBP),
        .i_write_enable_BP  (wrb_gpr_write_enable_BP),
        .i_write_data_EBP   (wrb_gpr_write_data_EBP),
        .i_write_data_BP    (wrb_gpr_write_data_BP),
        .o_EBP              (o_EBP),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_esi u_rf_gpr_esi (
        .i_write_enable_ESI (wrb_gpr_write_enable_ESI),
        .i_write_enable_SI  (wrb_gpr_write_enable_SI),
        .i_write_data_ESI   (wrb_gpr_write_data_ESI),
        .i_write_data_SI    (wrb_gpr_write_data_SI),
        .o_ESI              (o_ESI),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_edi u_rf_gpr_edi (
        .i_write_enable_EDI (wrb_gpr_write_enable_EDI),
        .i_write_enable_DI  (wrb_gpr_write_enable_DI),
        .i_write_data_EDI   (wrb_gpr_write_data_EDI),
        .i_write_data_DI    (wrb_gpr_write_data_DI),
        .o_EDI              (o_EDI),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    // ============================================================
    // segment registers (individual modules)
    // ============================================================
    rf_x86_seg_es u_rf_seg_es (
        .i_write_enable     (wrb_seg_es_write_enable),
        .i_write_selector   (wrb_seg_write_selector),
        .i_write_descriptor (wrb_seg_write_descriptor),
        .o_selector         (seg_es_selector),
        .o_descriptor       (seg_es_descriptor),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_seg_cs u_rf_seg_cs (
        .i_write_enable     (wrb_seg_cs_write_enable | fast_seg_valid),
        .i_write_selector   (fast_seg_valid ? fast_seg_cs_selector : wrb_seg_write_selector),
        .i_write_descriptor (fast_seg_valid ? fast_seg_cs_descriptor : wrb_seg_write_descriptor),
        .o_selector         (seg_cs_selector),
        .o_descriptor       (seg_cs_descriptor),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_seg_ss u_rf_seg_ss (
        .i_write_enable     (wrb_seg_ss_write_enable | fast_seg_valid),
        .i_write_selector   (fast_seg_valid ? fast_seg_ss_selector : wrb_seg_write_selector),
        .i_write_descriptor (fast_seg_valid ? fast_seg_ss_descriptor : wrb_seg_write_descriptor),
        .o_selector         (seg_ss_selector),
        .o_descriptor       (seg_ss_descriptor),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_seg_ds u_rf_seg_ds (
        .i_write_enable     (wrb_seg_ds_write_enable),
        .i_write_selector   (wrb_seg_write_selector),
        .i_write_descriptor (wrb_seg_write_descriptor),
        .o_selector         (seg_ds_selector),
        .o_descriptor       (seg_ds_descriptor),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_seg_fs u_rf_seg_fs (
        .i_write_enable     (wrb_seg_fs_write_enable),
        .i_write_selector   (wrb_seg_write_selector),
        .i_write_descriptor (wrb_seg_write_descriptor),
        .o_selector         (seg_fs_selector),
        .o_descriptor       (seg_fs_descriptor),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_seg_gs u_rf_seg_gs (
        .i_write_enable     (wrb_seg_gs_write_enable),
        .i_write_selector   (wrb_seg_write_selector),
        .i_write_descriptor (wrb_seg_write_descriptor),
        .o_selector         (seg_gs_selector),
        .o_descriptor       (seg_gs_descriptor),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    assign segment_selector[0] = seg_es_selector;
    assign segment_selector[1] = seg_cs_selector;
    assign segment_selector[2] = seg_ss_selector;
    assign segment_selector[3] = seg_ds_selector;
    assign segment_selector[4] = seg_fs_selector;
    assign segment_selector[5] = seg_gs_selector;
    assign descriptor_cache[0] = seg_es_descriptor;
    assign descriptor_cache[1] = seg_cs_descriptor;
    assign descriptor_cache[2] = seg_ss_descriptor;
    assign descriptor_cache[3] = seg_ds_descriptor;
    assign descriptor_cache[4] = seg_fs_descriptor;
    assign descriptor_cache[5] = seg_gs_descriptor;

    // ============================================================
    // flags register file
    // ============================================================
    rf_x86_eflags u_rf_eflags (
        .i_write_enable (wrb_FLAGS_write_enable),
        .i_write_data   (wrb_FLAGS_write_data),
        .o_CF           (CF),
        .o_PF           (PF),
        .o_AF           (AF),
        .o_ZF           (ZF),
        .o_SF           (SF),
        .o_TF           (TF),
        .o_IF           (IF),
        .o_DF           (DF),
        .o_OF           (OF),
        .o_IOPL         (iOPL),
        .o_NT           (NT),
        .o_RF           (RF),
        .o_VM           (VM),
        .o_EFLAGS       (EFLAGS),
        .o_FLAGS        (FLAGS),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // ============================================================
    // instruction pointer register file
    // ============================================================
    rf_x86_eip u_rf_eip (
        .i_write_enable (wrb_IP_write_enable),
        .i_write_data   (wrb_IP_write_data),
        .o_IP           (IP),
        .o_EIP          (EIP),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // ============================================================
    // control registers (individual modules)
    // ============================================================
    rf_x86_cr0 u_rf_cr0 (
        .i_write_enable (wrb_cr0_write_enable),
        .i_write_data   (wrb_cr_write_data),
        .o_data         (cr0_data),
        .o_PE           (PE),
        .o_MP           (MP),
        .o_EM           (EM),
        .o_TS           (TS),
        .o_R            (R),
        .o_PG           (PG),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_cr1 u_rf_cr1 (
        .i_write_enable (wrb_cr1_write_enable),
        .i_write_data   (wrb_cr_write_data),
        .o_data         (cr1_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_cr2 u_rf_cr2 (
        .i_write_enable (wrb_cr2_write_enable),
        .i_write_data   (wrb_cr_write_data),
        .o_data         (cr2_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_cr3 u_rf_cr3 (
        .i_write_enable        (wrb_cr3_write_enable),
        .i_write_data          (wrb_cr_write_data),
        .o_data                (cr3_data),
        .o_page_directory_base (page_directory_base),
        .clk                   (clk),
        .rst_n                 (rst_n)
    );

    rf_x86_cr4 u_rf_cr4 (
        .i_write_enable (wrb_cr4_write_enable),
        .i_write_data   (wrb_cr_write_data),
        .o_data         (cr4_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_cr5 u_rf_cr5 (
        .i_write_enable (wrb_cr5_write_enable),
        .i_write_data   (wrb_cr_write_data),
        .o_data         (cr5_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_cr6 u_rf_cr6 (
        .i_write_enable (wrb_cr6_write_enable),
        .i_write_data   (wrb_cr_write_data),
        .o_data         (cr6_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_cr7 u_rf_cr7 (
        .i_write_enable (wrb_cr7_write_enable),
        .i_write_data   (wrb_cr_write_data),
        .o_data         (cr7_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // ============================================================
    // debug registers (individual modules)
    // ============================================================
    rf_x86_dr0 u_rf_dr0 (
        .i_write_enable (wrb_dr0_write_enable),
        .i_write_data   (wrb_dr_write_data),
        .o_data         (dr0_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr1 u_rf_dr1 (
        .i_write_enable (wrb_dr1_write_enable),
        .i_write_data   (wrb_dr_write_data),
        .o_data         (dr1_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr2 u_rf_dr2 (
        .i_write_enable (wrb_dr2_write_enable),
        .i_write_data   (wrb_dr_write_data),
        .o_data         (dr2_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr3 u_rf_dr3 (
        .i_write_enable (wrb_dr3_write_enable),
        .i_write_data   (wrb_dr_write_data),
        .o_data         (dr3_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr4 u_rf_dr4 (
        .i_write_enable (wrb_dr4_write_enable),
        .i_write_data   (wrb_dr_write_data),
        .o_data         (dr4_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr5 u_rf_dr5 (
        .i_write_enable (wrb_dr5_write_enable),
        .i_write_data   (wrb_dr_write_data),
        .o_data         (dr5_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr6 u_rf_dr6 (
        .i_write_enable (wrb_dr6_write_enable),
        .i_write_data   (wrb_dr_write_data),
        .o_data         (dr6_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr7 u_rf_dr7 (
        .i_write_enable (wrb_dr7_write_enable),
        .i_write_data   (wrb_dr_write_data),
        .o_data         (dr7_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // ============================================================
    // test registers (individual modules)
    // ============================================================
    rf_x86_tr0 u_rf_tr0 (
        .i_write_enable (wrb_tr0_write_enable),
        .i_write_data   (wrb_tr_write_data),
        .o_data         (tr0_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr1 u_rf_tr1 (
        .i_write_enable (wrb_tr1_write_enable),
        .i_write_data   (wrb_tr_write_data),
        .o_data         (tr1_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr2 u_rf_tr2 (
        .i_write_enable (wrb_tr2_write_enable),
        .i_write_data   (wrb_tr_write_data),
        .o_data         (tr2_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr3 u_rf_tr3 (
        .i_write_enable (wrb_tr3_write_enable),
        .i_write_data   (wrb_tr_write_data),
        .o_data         (tr3_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr4 u_rf_tr4 (
        .i_write_enable (wrb_tr4_write_enable),
        .i_write_data   (wrb_tr_write_data),
        .o_data         (tr4_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr5 u_rf_tr5 (
        .i_write_enable (wrb_tr5_write_enable),
        .i_write_data   (wrb_tr_write_data),
        .o_data         (tr5_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr6 u_rf_tr6 (
        .i_write_enable (wrb_tr6_write_enable),
        .i_write_data   (wrb_tr_write_data),
        .o_data         (tr6_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr7 u_rf_tr7 (
        .i_write_enable (wrb_tr7_write_enable),
        .i_write_data   (wrb_tr_write_data),
        .o_data         (tr7_data),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // ============================================================
    // GDTR register file
    // ============================================================
    logic wrb_gdtr_write_enable;
    logic [15: 0] wrb_gdtr_write_data_limit;
    logic [31: 0] wrb_gdtr_write_data_base;
    logic wrb_idtr_write_enable;
    logic [15: 0] wrb_idtr_write_data_limit;
    logic [31: 0] wrb_idtr_write_data_base;
    logic         pipe_gdtr_write_enable;
    logic [15: 0] pipe_gdtr_write_limit;
    logic [31: 0] pipe_gdtr_write_base;
    logic         pipe_idtr_write_enable;
    logic [15: 0] pipe_idtr_write_limit;
    logic [31: 0] pipe_idtr_write_base;

    assign wrb_gdtr_write_enable     = pipe_gdtr_write_enable;
    assign wrb_gdtr_write_data_limit = pipe_gdtr_write_limit;
    assign wrb_gdtr_write_data_base  = pipe_gdtr_write_base;
    assign wrb_idtr_write_enable     = pipe_idtr_write_enable;
    assign wrb_idtr_write_data_limit = pipe_idtr_write_limit;
    assign wrb_idtr_write_data_base  = pipe_idtr_write_base;

    rf_x86_gdtr u_rf_gdtr (
        .gdtr_write_enable     (wrb_gdtr_write_enable),
        .gdtr_write_data_limit (wrb_gdtr_write_data_limit),
        .gdtr_write_data_base  (wrb_gdtr_write_data_base),
        .gdtr_limit            (GDTR_limit),
        .gdtr_base             (GDTR_base),
        .clk                   (clk),
        .rst_n                 (rst_n)
    );

    // ============================================================
    // IDTR register file
    // ============================================================
    rf_x86_idtr u_rf_idtr (
        .idtr_write_enable     (wrb_idtr_write_enable),
        .idtr_write_data_limit (wrb_idtr_write_data_limit),
        .idtr_write_data_base  (wrb_idtr_write_data_base),
        .idtr_limit            (IDTR_limit),
        .idtr_base             (IDTR_base),
        .clk                   (clk),
        .rst_n                 (rst_n)
    );

    // ============================================================
    // x87 ST0-ST7 + FCW/FSW register file (written by pipeline EXU x87 path)
    // ============================================================
    logic [79: 0] fpu_st0;
    logic [79: 0] fpu_st1;
    logic [79: 0] fpu_st2;
    logic [79: 0] fpu_st3;
    logic [79: 0] fpu_st4;
    logic [79: 0] fpu_st5;
    logic [79: 0] fpu_st6;
    logic [79: 0] fpu_st7;
    logic [15: 0] fpu_fcw;
    logic [15: 0] fpu_fsw;
    logic         pipe_fpu_st0_we;
    logic [79: 0] pipe_fpu_st0_wdata;
    logic         pipe_fpu_st1_we;
    logic [79: 0] pipe_fpu_st1_wdata;
    logic         pipe_fpu_st2_we;
    logic [79: 0] pipe_fpu_st2_wdata;
    logic         pipe_fpu_st3_we;
    logic [79: 0] pipe_fpu_st3_wdata;
    logic         pipe_fpu_st4_we;
    logic [79: 0] pipe_fpu_st4_wdata;
    logic         pipe_fpu_st5_we;
    logic [79: 0] pipe_fpu_st5_wdata;
    logic         pipe_fpu_st6_we;
    logic [79: 0] pipe_fpu_st6_wdata;
    logic         pipe_fpu_st7_we;
    logic [79: 0] pipe_fpu_st7_wdata;
    logic         pipe_fpu_fsw_we;
    logic [15: 0] pipe_fpu_fsw_wdata;
    logic         pipe_fpu_fcw_we;
    logic [15: 0] pipe_fpu_fcw_wdata;
    logic         pipe_fpu_exception;

    // ============================================================
    // MMU subsystem signals (shared by IFU and LSU paths)
    // ============================================================
    logic         ifu_mmu_valid;
    logic [31: 0] ifu_mmu_effective_address;
    logic         ifu_mmu_ready;
    logic [31: 0] ifu_mmu_physical_address;
    logic         ifu_mmu_segment_fault;
    logic         ifu_mmu_segment_not_present;
    logic         ifu_mmu_stack_segment_fault;
    logic         ifu_mmu_page_fault;
    logic         ifu_mmu_fault_present;
    logic [31: 0] ifu_mmu_fault_linear_address;
    logic         ifu_mmu_bus_valid;
    logic         ifu_mmu_bus_ready;
    logic [31: 0] ifu_mmu_bus_addr;
    logic         lsu_mmu_start;
    logic         lsu_mmu_is_write;
    logic [31: 0] lsu_mmu_effective_address;
    logic [ 2: 0] lsu_mmu_segment_index;
    logic         lsu_mmu_done;
    logic         lsu_mmu_busy;
    logic [31: 0] lsu_mmu_physical_address;
    logic         lsu_mmu_segment_fault;
    logic         lsu_mmu_segment_not_present;
    logic         lsu_mmu_stack_segment_fault;
    logic         lsu_mmu_page_fault;
    logic         lsu_mmu_fault_present;
    logic [31: 0] lsu_mmu_fault_linear_address;
    logic         lsu_mmu_bus_valid;
    logic         lsu_mmu_bus_ready;
    logic [31: 0] lsu_mmu_bus_addr;
    logic         tlb_invlpg_cmd;
    logic [31: 0] tlb_invlpg_linear;
    logic         tlb_flush_all;

    // ============================================================
    // x86 core MMU: IFU/LSU translation plus page-walk arbiter
    // ============================================================
    mmu_core #(
        .read_from_fetch (1'b1)
    ) u_ifu_mmu (
        .i_valid                   (ifu_mmu_valid),
        .o_ready                   (ifu_mmu_ready),
        .i_protected_mode          (PE),
        .i_virtual_8086_mode       (VM),
        .i_segment_selector        (segment_selector),
        .i_segment_descriptor      (descriptor_cache),
        .i_current_privilege_level (cpl),
        .i_segment_index           (`sreg_index_CS),
        .i_effective_address       (ifu_mmu_effective_address),
        .i_write_enable            (1'b0),
        .i_paging_enable           (PG),
        .i_page_directory_base     ({12'h0, page_directory_base}),
        .i_tlb_invall              (tlb_flush_all),
        .i_tlb_invlpg              (tlb_invlpg_cmd),
        .i_tlb_invlpg_linear       (tlb_invlpg_linear),
        .o_physical_address        (ifu_mmu_physical_address),
        .o_segment_fault           (ifu_mmu_segment_fault),
        .o_segment_not_present     (ifu_mmu_segment_not_present),
        .o_stack_segment_fault     (ifu_mmu_stack_segment_fault),
        .o_page_fault              (ifu_mmu_page_fault),
        .o_fault_present           (ifu_mmu_fault_present),
        .o_fault_linear_address    (ifu_mmu_fault_linear_address),
        .o_bus_valid               (ifu_mmu_bus_valid),
        .i_bus_ready               (ifu_mmu_bus_ready),
        .o_bus_write_enable        (),
        .o_bus_address             (ifu_mmu_bus_addr),
        .i_bus_data_read           (i_mmu_data_read),
        .o_bus_data_write          (),
        .clk                       (clk),
        .rst_n                     (rst_n)
    );

    lsu_mmu_translate u_lsu_mmu (
        .i_start                (lsu_mmu_start),
        .i_is_write             (lsu_mmu_is_write),
        .i_effective_address    (lsu_mmu_effective_address),
        .i_segment_index        (lsu_mmu_segment_index),
        .i_protected_mode       (PE),
        .i_virtual_8086_mode    (VM),
        .i_segment_selector     (segment_selector),
        .i_segment_descriptor   (descriptor_cache),
        .i_cpl                  (cpl),
        .i_paging_enable        (PG),
        .i_page_directory_base  ({12'h0, page_directory_base}),
        .i_tlb_invall           (tlb_flush_all),
        .i_tlb_invlpg           (tlb_invlpg_cmd),
        .i_tlb_invlpg_linear    (tlb_invlpg_linear),
        .o_done                 (lsu_mmu_done),
        .o_busy                 (lsu_mmu_busy),
        .o_physical_address     (lsu_mmu_physical_address),
        .o_segment_fault        (lsu_mmu_segment_fault),
        .o_segment_not_present  (lsu_mmu_segment_not_present),
        .o_stack_segment_fault  (lsu_mmu_stack_segment_fault),
        .o_page_fault           (lsu_mmu_page_fault),
        .o_fault_present        (lsu_mmu_fault_present),
        .o_fault_linear_address (lsu_mmu_fault_linear_address),
        .o_mmu_bus_valid        (lsu_mmu_bus_valid),
        .i_mmu_bus_ready        (lsu_mmu_bus_ready),
        .o_mmu_bus_addr         (lsu_mmu_bus_addr),
        .i_mmu_bus_rdata        (i_mmu_data_read),
        .clk                    (clk),
        .rst_n                  (rst_n)
    );

    mmu_bus_arbiter u_mmu_arb (
        .i_ifu_valid   (ifu_mmu_bus_valid),
        .o_ifu_ready   (ifu_mmu_bus_ready),
        .i_ifu_address (ifu_mmu_bus_addr),
        .i_lsu_valid   (lsu_mmu_bus_valid),
        .o_lsu_ready   (lsu_mmu_bus_ready),
        .i_lsu_address (lsu_mmu_bus_addr),
        .o_mmu_valid   (o_mmu_valid),
        .i_mmu_ready   (i_mmu_ready),
        .o_mmu_address (o_mmu_address),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    always_ff @(posedge clk or negedge rst_n) begin : ff_cr3_flush
        if (~rst_n) begin
            cr3_flush_pulse <= 1'b0;
        end else begin
            cr3_flush_pulse <= wrb_cr3_write_enable;
        end
    end

    // MOV CR3 reload or any CR0 write invalidates all TLB entries.
    assign tlb_flush_all = wrb_cr3_write_enable | cr3_flush_pulse |
                           wrb_cr0_write_enable | wrb_cr2_write_enable & 1'b0;

    cpu_pipeline u_pipeline (
        .o_ifu_mmu_valid                (ifu_mmu_valid),
        .o_ifu_mmu_effective_address    (ifu_mmu_effective_address),
        .i_ifu_mmu_ready                (ifu_mmu_ready),
        .i_ifu_mmu_physical_address     (ifu_mmu_physical_address),
        .i_ifu_mmu_segment_fault        (ifu_mmu_segment_fault),
        .i_ifu_mmu_segment_not_present  (ifu_mmu_segment_not_present),
        .i_ifu_mmu_stack_segment_fault  (ifu_mmu_stack_segment_fault),
        .i_ifu_mmu_page_fault           (ifu_mmu_page_fault),
        .i_ifu_mmu_fault_present        (ifu_mmu_fault_present),
        .i_ifu_mmu_fault_linear_address (ifu_mmu_fault_linear_address),
        .o_lsu_mmu_start                (lsu_mmu_start),
        .o_lsu_mmu_is_write             (lsu_mmu_is_write),
        .o_lsu_mmu_effective_address    (lsu_mmu_effective_address),
        .o_lsu_mmu_segment_index        (lsu_mmu_segment_index),
        .i_lsu_mmu_done                 (lsu_mmu_done),
        .i_lsu_mmu_busy                 (lsu_mmu_busy),
        .i_lsu_mmu_physical_address     (lsu_mmu_physical_address),
        .i_lsu_mmu_segment_fault        (lsu_mmu_segment_fault),
        .i_lsu_mmu_segment_not_present  (lsu_mmu_segment_not_present),
        .i_lsu_mmu_stack_segment_fault  (lsu_mmu_stack_segment_fault),
        .i_lsu_mmu_page_fault           (lsu_mmu_page_fault),
        .i_lsu_mmu_fault_present        (lsu_mmu_fault_present),
        .i_lsu_mmu_fault_linear_address (lsu_mmu_fault_linear_address),
        .o_tlb_invlpg_cmd               (tlb_invlpg_cmd),
        .o_tlb_invlpg_linear            (tlb_invlpg_linear),
        .o_code_valid                   (o_code_valid),
        .i_code_ready                   (i_code_ready),
        .o_code_address                 (o_code_address),
        .i_code_data_read               (i_code_data_read),
        .o_data_valid                   (o_data_valid),
        .i_data_ready                   (i_data_ready),
        .o_data_write_enable            (o_data_write_enable),
        .o_data_io_access               (o_data_io_access),
        .o_data_size                    (o_data_size),
        .o_data_address                 (o_data_address),
        .i_data_data_read               (i_data_data_read),
        .o_data_data_write              (o_data_data_write),
        .i_gpr_eax                      (o_EAX),
        .i_gpr_ebx                      (o_EBX),
        .i_gpr_ecx                      (o_ECX),
        .i_gpr_edx                      (o_EDX),
        .i_gpr_esp                      (o_ESP),
        .i_gpr_ebp                      (o_EBP),
        .i_gpr_esi                      (o_ESI),
        .i_gpr_edi                      (o_EDI),
        .i_cf                           (CF),
        .i_pf                           (PF),
        .i_af                           (AF),
        .i_zf                           (ZF),
        .i_sf                           (SF),
        .i_of                           (OF),
        .i_if_flag                      (IF),
        .i_df                           (DF),
        .i_protected_mode               (PE),
        .i_segment_selector             (segment_selector),
        .i_segment_descriptor           (descriptor_cache),
        .i_cpl                          (cpl),
        .i_idtr_base                    (IDTR_base),
        .i_idtr_limit                   (IDTR_limit),
        .i_gdtr_base                    (GDTR_base),
        .i_gdtr_limit                   (GDTR_limit),
        .i_eip                          (EIP),
        .i_cr0_data                     (cr0_data),
        .i_cr2_data                     (cr2_data),
        .i_cr3_data                     (cr3_data),
        .i_cr4_data                     (cr4_data),
        .i_vm                           (VM),
        .i_iopl                         (iOPL),
        .i_tss_base                     (tr_base),
        .o_wrb_gpr_write_enable_EAX     (wrb_gpr_write_enable_EAX),
        .o_wrb_gpr_write_enable_AX      (wrb_gpr_write_enable_AX),
        .o_wrb_gpr_write_enable_AL      (wrb_gpr_write_enable_AL),
        .o_wrb_gpr_write_enable_AH      (wrb_gpr_write_enable_AH),
        .o_wrb_gpr_write_enable_EBX     (wrb_gpr_write_enable_EBX),
        .o_wrb_gpr_write_enable_BX      (wrb_gpr_write_enable_BX),
        .o_wrb_gpr_write_enable_BL      (wrb_gpr_write_enable_BL),
        .o_wrb_gpr_write_enable_BH      (wrb_gpr_write_enable_BH),
        .o_wrb_gpr_write_enable_ECX     (wrb_gpr_write_enable_ECX),
        .o_wrb_gpr_write_enable_CX      (wrb_gpr_write_enable_CX),
        .o_wrb_gpr_write_enable_CL      (wrb_gpr_write_enable_CL),
        .o_wrb_gpr_write_enable_CH      (wrb_gpr_write_enable_CH),
        .o_wrb_gpr_write_enable_EDX     (wrb_gpr_write_enable_EDX),
        .o_wrb_gpr_write_enable_DX      (wrb_gpr_write_enable_DX),
        .o_wrb_gpr_write_enable_DL      (wrb_gpr_write_enable_DL),
        .o_wrb_gpr_write_enable_DH      (wrb_gpr_write_enable_DH),
        .o_wrb_gpr_write_enable_ESP     (wrb_gpr_write_enable_ESP),
        .o_wrb_gpr_write_enable_SP      (wrb_gpr_write_enable_SP),
        .o_wrb_gpr_write_enable_EBP     (wrb_gpr_write_enable_EBP),
        .o_wrb_gpr_write_enable_BP      (wrb_gpr_write_enable_BP),
        .o_wrb_gpr_write_enable_ESI     (wrb_gpr_write_enable_ESI),
        .o_wrb_gpr_write_enable_SI      (wrb_gpr_write_enable_SI),
        .o_wrb_gpr_write_enable_EDI     (wrb_gpr_write_enable_EDI),
        .o_wrb_gpr_write_enable_DI      (wrb_gpr_write_enable_DI),
        .o_wrb_gpr_write_data_EAX       (wrb_gpr_write_data_EAX),
        .o_wrb_gpr_write_data_AX        (wrb_gpr_write_data_AX),
        .o_wrb_gpr_write_data_AL        (wrb_gpr_write_data_AL),
        .o_wrb_gpr_write_data_AH        (wrb_gpr_write_data_AH),
        .o_wrb_gpr_write_data_EBX       (wrb_gpr_write_data_EBX),
        .o_wrb_gpr_write_data_BX        (wrb_gpr_write_data_BX),
        .o_wrb_gpr_write_data_BL        (wrb_gpr_write_data_BL),
        .o_wrb_gpr_write_data_BH        (wrb_gpr_write_data_BH),
        .o_wrb_gpr_write_data_ECX       (wrb_gpr_write_data_ECX),
        .o_wrb_gpr_write_data_CX        (wrb_gpr_write_data_CX),
        .o_wrb_gpr_write_data_CL        (wrb_gpr_write_data_CL),
        .o_wrb_gpr_write_data_CH        (wrb_gpr_write_data_CH),
        .o_wrb_gpr_write_data_EDX       (wrb_gpr_write_data_EDX),
        .o_wrb_gpr_write_data_DX        (wrb_gpr_write_data_DX),
        .o_wrb_gpr_write_data_DL        (wrb_gpr_write_data_DL),
        .o_wrb_gpr_write_data_DH        (wrb_gpr_write_data_DH),
        .o_wrb_gpr_write_data_ESP       (wrb_gpr_write_data_ESP),
        .o_wrb_gpr_write_data_SP        (wrb_gpr_write_data_SP),
        .o_wrb_gpr_write_data_EBP       (wrb_gpr_write_data_EBP),
        .o_wrb_gpr_write_data_BP        (wrb_gpr_write_data_BP),
        .o_wrb_gpr_write_data_ESI       (wrb_gpr_write_data_ESI),
        .o_wrb_gpr_write_data_SI        (wrb_gpr_write_data_SI),
        .o_wrb_gpr_write_data_EDI       (wrb_gpr_write_data_EDI),
        .o_wrb_gpr_write_data_DI        (wrb_gpr_write_data_DI),
        .o_wrb_FLAGS_write_enable       (wrb_FLAGS_write_enable),
        .o_wrb_FLAGS_write_data         (wrb_FLAGS_write_data),
        .o_wrb_IP_write_enable          (wrb_IP_write_enable),
        .o_wrb_IP_write_data            (wrb_IP_write_data),
        .o_wrb_cr0_write_enable         (wrb_cr0_write_enable),
        .o_wrb_cr2_write_enable         (wrb_cr2_write_enable),
        .o_wrb_cr3_write_enable         (wrb_cr3_write_enable),
        .o_wrb_cr4_write_enable         (wrb_cr4_write_enable),
        .o_wrb_cr_write_data            (wrb_cr_write_data),
        .o_wrb_seg_es_write_enable      (wrb_seg_es_write_enable),
        .o_wrb_seg_cs_write_enable      (wrb_seg_cs_write_enable),
        .o_wrb_seg_ss_write_enable      (wrb_seg_ss_write_enable),
        .o_wrb_seg_ds_write_enable      (wrb_seg_ds_write_enable),
        .o_wrb_seg_fs_write_enable      (wrb_seg_fs_write_enable),
        .o_wrb_seg_gs_write_enable      (wrb_seg_gs_write_enable),
        .o_wrb_seg_write_selector       (wrb_seg_write_selector),
        .o_wrb_seg_write_descriptor     (wrb_seg_write_descriptor),
        .o_fast_seg_valid               (fast_seg_valid),
        .o_fast_seg_exit                (fast_seg_exit),
        .o_fast_seg_base                (fast_seg_base),
        .i_intr                         (i_intr),
        .i_nmi                          (i_nmi),
        .i_inta_vector                  (i_inta_vector),
        .o_inta                         (o_inta),
        .o_ferr_n                       (o_ferr_n),
        .o_wrb_gdtr_write_enable        (pipe_gdtr_write_enable),
        .o_wrb_gdtr_write_limit         (pipe_gdtr_write_limit),
        .o_wrb_gdtr_write_base          (pipe_gdtr_write_base),
        .o_wrb_idtr_write_enable        (pipe_idtr_write_enable),
        .o_wrb_idtr_write_limit         (pipe_idtr_write_limit),
        .o_wrb_idtr_write_base          (pipe_idtr_write_base),
        .i_fpu_st0                      (fpu_st0),
        .i_fpu_st1                      (fpu_st1),
        .i_fpu_st2                      (fpu_st2),
        .i_fpu_st3                      (fpu_st3),
        .i_fpu_st4                      (fpu_st4),
        .i_fpu_st5                      (fpu_st5),
        .i_fpu_st6                      (fpu_st6),
        .i_fpu_st7                      (fpu_st7),
        .i_fpu_fcw                      (fpu_fcw),
        .i_fpu_fsw                      (fpu_fsw),
        .o_fpu_st0_we                   (pipe_fpu_st0_we),
        .o_fpu_st0_wdata                (pipe_fpu_st0_wdata),
        .o_fpu_st1_we                   (pipe_fpu_st1_we),
        .o_fpu_st1_wdata                (pipe_fpu_st1_wdata),
        .o_fpu_st2_we                   (pipe_fpu_st2_we),
        .o_fpu_st2_wdata                (pipe_fpu_st2_wdata),
        .o_fpu_st3_we                   (pipe_fpu_st3_we),
        .o_fpu_st3_wdata                (pipe_fpu_st3_wdata),
        .o_fpu_st4_we                   (pipe_fpu_st4_we),
        .o_fpu_st4_wdata                (pipe_fpu_st4_wdata),
        .o_fpu_st5_we                   (pipe_fpu_st5_we),
        .o_fpu_st5_wdata                (pipe_fpu_st5_wdata),
        .o_fpu_st6_we                   (pipe_fpu_st6_we),
        .o_fpu_st6_wdata                (pipe_fpu_st6_wdata),
        .o_fpu_st7_we                   (pipe_fpu_st7_we),
        .o_fpu_st7_wdata                (pipe_fpu_st7_wdata),
        .o_fpu_fsw_we                   (pipe_fpu_fsw_we),
        .o_fpu_fsw_wdata                (pipe_fpu_fsw_wdata),
        .o_fpu_fcw_we                   (pipe_fpu_fcw_we),
        .o_fpu_fcw_wdata                (pipe_fpu_fcw_wdata),
        .o_fpu_exception                (pipe_fpu_exception),
        .clk                            (clk),
        .rst_n                          (rst_n)
    );

    rf_x87_fpu_st0 u_rf_fpu_st0 (
        .i_write_enable (pipe_fpu_st0_we),
        .i_write_data   (pipe_fpu_st0_wdata),
        .o_data         (fpu_st0),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st1 u_rf_fpu_st1 (
        .i_write_enable (pipe_fpu_st1_we),
        .i_write_data   (pipe_fpu_st1_wdata),
        .o_data         (fpu_st1),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st2 u_rf_fpu_st2 (
        .i_write_enable (pipe_fpu_st2_we),
        .i_write_data   (pipe_fpu_st2_wdata),
        .o_data         (fpu_st2),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st3 u_rf_fpu_st3 (
        .i_write_enable (pipe_fpu_st3_we),
        .i_write_data   (pipe_fpu_st3_wdata),
        .o_data         (fpu_st3),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st4 u_rf_fpu_st4 (
        .i_write_enable (pipe_fpu_st4_we),
        .i_write_data   (pipe_fpu_st4_wdata),
        .o_data         (fpu_st4),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st5 u_rf_fpu_st5 (
        .i_write_enable (pipe_fpu_st5_we),
        .i_write_data   (pipe_fpu_st5_wdata),
        .o_data         (fpu_st5),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st6 u_rf_fpu_st6 (
        .i_write_enable (pipe_fpu_st6_we),
        .i_write_data   (pipe_fpu_st6_wdata),
        .o_data         (fpu_st6),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st7 u_rf_fpu_st7 (
        .i_write_enable (pipe_fpu_st7_we),
        .i_write_data   (pipe_fpu_st7_wdata),
        .o_data         (fpu_st7),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_fcw u_rf_fpu_fcw (
        .i_write_enable (pipe_fpu_fcw_we),
        .i_write_data   (pipe_fpu_fcw_wdata),
        .o_data         (fpu_fcw),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_fsw u_rf_fpu_fsw (
        .i_write_enable (pipe_fpu_fsw_we),
        .i_write_data   (pipe_fpu_fsw_wdata),
        .o_data         (fpu_fsw),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    logic unused_fpu_exception;
    assign unused_fpu_exception = pipe_fpu_exception;

endmodule
