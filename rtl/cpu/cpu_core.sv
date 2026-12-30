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
//  Updated at : 2026-12-30 18:01:26 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  x86 execution core integrating architectural registers, MMU and pipeline.
// ----------------------------------------------------------------------------
//  Description:
//  The pipeline consumes architectural register snapshots, issues IFU/LSU
//  address translation requests and commits register updates. The GPR registers
//  own register aliases and write priority; the MMU subsystem owns page
//  walks and TLB invalidation. Special register storage resides in the core,
//  with write controls and read values routed through the pipeline.
//  The external code/data/MMU channels connect
//  to the bus interface in cpu_top.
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
    // =========================
    // clock and reset
    // =========================
    input  logic         clk,
    input  logic         rst_n
);
    logic [63: 0]            sr_msr_tsc;
    logic [1: 0][39: 0]      sr_msr_pmc;
    logic [1: 0][31: 0]      sr_msr_event_select;
    logic [63: 0]            sr_msr_sysenter_cs;
    logic [63: 0]            sr_msr_sysenter_esp;
    logic [63: 0]            sr_msr_sysenter_eip;
    logic [63: 0]            sr_msr_pat;
    logic [63: 0]            sr_msr_mtrrdef;
    logic [7: 0][63: 0]      sr_msr_mtrr_base;
    logic [7: 0][63: 0]      sr_msr_mtrr_mask;
    logic [15: 0]            sr_ldt_selector;
    logic [15: 0]            sr_tr_selector;
    logic [7: 0][31: 0]      sr_dr_data;
    logic [7: 0][31: 0]      sr_testreg_data;
    logic                    sr_msr_write_valid;
    logic [31: 0]            sr_msr_address;
    logic [63: 0]            sr_msr_wdata;
    logic                    sr_pmc_user;
    logic                    sr_ldt_we;
    logic [15: 0]            sr_ldt_wdata;
    logic                    sr_tr_sel_we;
    logic [15: 0]            sr_tr_sel_wdata;
    logic                    sr_dr_we;
    logic [2: 0]             sr_dr_widx;
    logic [31: 0]            sr_dr_wdata;
    logic                    sr_testreg_we;
    logic [2: 0]             sr_testreg_widx;
    logic [31: 0]            sr_testreg_wdata;

    // GPR writeback lanes, indexed by the architectural register number.
    logic [7: 0]            gpr_write_enable_dword;
    logic [7: 0][31: 0]     gpr_write_data_dword;
    logic [7: 0]            gpr_write_enable_word;
    logic [7: 0][15: 0]     gpr_write_data_word;
    logic [3: 0]            gpr_write_enable_low;
    logic [3: 0][7: 0]      gpr_write_data_low;
    logic [3: 0]            gpr_write_enable_high;
    logic [3: 0][7: 0]      gpr_write_data_high;

    // ============================================================
    // segment register write ports (individual write enables)
    // ============================================================
    logic wrb_seg_es_write_enable;
    logic wrb_seg_cs_write_enable;
    logic wrb_seg_ss_write_enable;
    logic wrb_seg_ds_write_enable;
    logic wrb_seg_fs_write_enable;
    logic wrb_seg_gs_write_enable;
    logic [15: 0] wrb_seg_write_selector;
    logic [63: 0] wrb_seg_write_descriptor;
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
    logic wrb_cr0_write_enable;
    logic wrb_cr1_write_enable;
    logic wrb_cr2_write_enable;
    logic wrb_cr3_write_enable;
    logic wrb_cr4_write_enable;
    logic wrb_cr5_write_enable;
    logic wrb_cr6_write_enable;
    logic wrb_cr7_write_enable;
    logic [31: 0] wrb_cr_write_data;

    // ============================================================
    // debug registers write ports (individual write enables)
    // ============================================================

    // ============================================================
    // test registers write ports (individual write enables)
    // ============================================================

    logic [7: 0][31: 0] gpr_read_data;

    // Reserved/unimplemented system-register write channels.
    assign wrb_cr1_write_enable      = 1'b0;
    assign wrb_cr5_write_enable      = 1'b0;
    assign wrb_cr6_write_enable      = 1'b0;
    assign wrb_cr7_write_enable      = 1'b0;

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

    // Internal descriptor layout (segment_descriptor_encode): DPL is [14:13]
    assign cpl = descriptor_cache[`sreg_index_CS][14:13];
    assign FLAGS_write_enable = wrb_FLAGS_write_enable;
    assign FLAGS_write_data   = wrb_FLAGS_write_data;
    assign IP_write_enable    = wrb_IP_write_enable;
    assign IP_write_data      = wrb_IP_write_data;

    // ============================================================
    // debug and test registers
    // ============================================================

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

    rf_x86_gpr_eax u_rf_gpr_eax (
        .i_write_enable_EAX (gpr_write_enable_dword[0]),
        .i_write_enable_AX  (gpr_write_enable_word[0]),
        .i_write_enable_AL  (gpr_write_enable_low[0]),
        .i_write_enable_AH  (gpr_write_enable_high[0]),
        .i_write_data_EAX   (gpr_write_data_dword[0]),
        .i_write_data_AX    (gpr_write_data_word[0]),
        .i_write_data_AL    (gpr_write_data_low[0]),
        .i_write_data_AH    (gpr_write_data_high[0]),
        .o_EAX              (gpr_read_data[0]),
        .o_AX               (),
        .o_AH               (),
        .o_AL               (),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_ecx u_rf_gpr_ecx (
        .i_write_enable_ECX (gpr_write_enable_dword[1]),
        .i_write_enable_CX  (gpr_write_enable_word[1]),
        .i_write_enable_CL  (gpr_write_enable_low[1]),
        .i_write_enable_CH  (gpr_write_enable_high[1]),
        .i_write_data_ECX   (gpr_write_data_dword[1]),
        .i_write_data_CX    (gpr_write_data_word[1]),
        .i_write_data_CL    (gpr_write_data_low[1]),
        .i_write_data_CH    (gpr_write_data_high[1]),
        .o_ECX              (gpr_read_data[1]),
        .o_CX               (),
        .o_CH               (),
        .o_CL               (),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_edx u_rf_gpr_edx (
        .i_write_enable_EDX (gpr_write_enable_dword[2]),
        .i_write_enable_DX  (gpr_write_enable_word[2]),
        .i_write_enable_DL  (gpr_write_enable_low[2]),
        .i_write_enable_DH  (gpr_write_enable_high[2]),
        .i_write_data_EDX   (gpr_write_data_dword[2]),
        .i_write_data_DX    (gpr_write_data_word[2]),
        .i_write_data_DL    (gpr_write_data_low[2]),
        .i_write_data_DH    (gpr_write_data_high[2]),
        .o_EDX              (gpr_read_data[2]),
        .o_DX               (),
        .o_DH               (),
        .o_DL               (),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_ebx u_rf_gpr_ebx (
        .i_write_enable_EBX (gpr_write_enable_dword[3]),
        .i_write_enable_BX  (gpr_write_enable_word[3]),
        .i_write_enable_BL  (gpr_write_enable_low[3]),
        .i_write_enable_BH  (gpr_write_enable_high[3]),
        .i_write_data_EBX   (gpr_write_data_dword[3]),
        .i_write_data_BX    (gpr_write_data_word[3]),
        .i_write_data_BL    (gpr_write_data_low[3]),
        .i_write_data_BH    (gpr_write_data_high[3]),
        .o_EBX              (gpr_read_data[3]),
        .o_BX               (),
        .o_BH               (),
        .o_BL               (),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_esp u_rf_gpr_esp (
        .i_write_enable_ESP (gpr_write_enable_dword[4]),
        .i_write_enable_SP  (gpr_write_enable_word[4]),
        .i_write_data_ESP   (gpr_write_data_dword[4]),
        .i_write_data_SP    (gpr_write_data_word[4]),
        .o_ESP              (gpr_read_data[4]),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_ebp u_rf_gpr_ebp (
        .i_write_enable_EBP (gpr_write_enable_dword[5]),
        .i_write_enable_BP  (gpr_write_enable_word[5]),
        .i_write_data_EBP   (gpr_write_data_dword[5]),
        .i_write_data_BP    (gpr_write_data_word[5]),
        .o_EBP              (gpr_read_data[5]),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_esi u_rf_gpr_esi (
        .i_write_enable_ESI (gpr_write_enable_dword[6]),
        .i_write_enable_SI  (gpr_write_enable_word[6]),
        .i_write_data_ESI   (gpr_write_data_dword[6]),
        .i_write_data_SI    (gpr_write_data_word[6]),
        .o_ESI              (gpr_read_data[6]),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_edi u_rf_gpr_edi (
        .i_write_enable_EDI (gpr_write_enable_dword[7]),
        .i_write_enable_DI  (gpr_write_enable_word[7]),
        .i_write_data_EDI   (gpr_write_data_dword[7]),
        .i_write_data_DI    (gpr_write_data_word[7]),
        .o_EDI              (gpr_read_data[7]),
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
        .i_write_enable (sr_dr_we && sr_dr_widx == 3'd0),
        .i_write_data   (sr_dr_wdata),
        .o_data         (sr_dr_data[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr1 u_rf_dr1 (
        .i_write_enable (sr_dr_we && sr_dr_widx == 3'd1),
        .i_write_data   (sr_dr_wdata),
        .o_data         (sr_dr_data[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr2 u_rf_dr2 (
        .i_write_enable (sr_dr_we && sr_dr_widx == 3'd2),
        .i_write_data   (sr_dr_wdata),
        .o_data         (sr_dr_data[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr3 u_rf_dr3 (
        .i_write_enable (sr_dr_we && sr_dr_widx == 3'd3),
        .i_write_data   (sr_dr_wdata),
        .o_data         (sr_dr_data[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr4 u_rf_dr4 (
        .i_write_enable (sr_dr_we && sr_dr_widx == 3'd4),
        .i_write_data   (sr_dr_wdata),
        .o_data         (sr_dr_data[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr5 u_rf_dr5 (
        .i_write_enable (sr_dr_we && sr_dr_widx == 3'd5),
        .i_write_data   (sr_dr_wdata),
        .o_data         (sr_dr_data[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr6 u_rf_dr6 (
        .i_write_enable (sr_dr_we && sr_dr_widx == 3'd6),
        .i_write_data   (sr_dr_wdata),
        .o_data         (sr_dr_data[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr7 u_rf_dr7 (
        .i_write_enable (sr_dr_we && sr_dr_widx == 3'd7),
        .i_write_data   (sr_dr_wdata),
        .o_data         (sr_dr_data[7]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // ============================================================
    // test registers (individual modules)
    // ============================================================
    rf_x86_tr0 u_rf_tr0 (
        .i_write_enable (sr_testreg_we && sr_testreg_widx == 3'd0),
        .i_write_data   (sr_testreg_wdata),
        .o_data         (sr_testreg_data[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr1 u_rf_tr1 (
        .i_write_enable (sr_testreg_we && sr_testreg_widx == 3'd1),
        .i_write_data   (sr_testreg_wdata),
        .o_data         (sr_testreg_data[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr2 u_rf_tr2 (
        .i_write_enable (sr_testreg_we && sr_testreg_widx == 3'd2),
        .i_write_data   (sr_testreg_wdata),
        .o_data         (sr_testreg_data[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr3 u_rf_tr3 (
        .i_write_enable (sr_testreg_we && sr_testreg_widx == 3'd3),
        .i_write_data   (sr_testreg_wdata),
        .o_data         (sr_testreg_data[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr4 u_rf_tr4 (
        .i_write_enable (sr_testreg_we && sr_testreg_widx == 3'd4),
        .i_write_data   (sr_testreg_wdata),
        .o_data         (sr_testreg_data[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr5 u_rf_tr5 (
        .i_write_enable (sr_testreg_we && sr_testreg_widx == 3'd5),
        .i_write_data   (sr_testreg_wdata),
        .o_data         (sr_testreg_data[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr6 u_rf_tr6 (
        .i_write_enable (sr_testreg_we && sr_testreg_widx == 3'd6),
        .i_write_data   (sr_testreg_wdata),
        .o_data         (sr_testreg_data[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr7 u_rf_tr7 (
        .i_write_enable (sr_testreg_we && sr_testreg_widx == 3'd7),
        .i_write_data   (sr_testreg_wdata),
        .o_data         (sr_testreg_data[7]),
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

    rf_x86_gdtr u_rf_gdtr (
        .i_write_enable     (wrb_gdtr_write_enable),
        .i_write_data_limit (wrb_gdtr_write_data_limit),
        .i_write_data_base  (wrb_gdtr_write_data_base),
        .o_limit            (GDTR_limit),
        .o_base             (GDTR_base),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    // ============================================================
    // IDTR register file
    // ============================================================
    rf_x86_idtr u_rf_idtr (
        .i_write_enable     (wrb_idtr_write_enable),
        .i_write_data_limit (wrb_idtr_write_data_limit),
        .i_write_data_base  (wrb_idtr_write_data_base),
        .o_limit            (IDTR_limit),
        .o_base             (IDTR_base),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    // ============================================================
    // x87 ST0-ST7 + FCW/FSW register file (written by pipeline EXU x87 path)
    // ============================================================
    logic [7: 0][79: 0] fpu_st_data;
    logic [7: 0]        pipe_fpu_st_we;
    logic [7: 0][79: 0] pipe_fpu_st_wdata;
    logic [15: 0]       fpu_fcw;
    logic [15: 0]       fpu_fsw;
    logic         pipe_fpu_fsw_we;
    logic [15: 0] pipe_fpu_fsw_wdata;
    logic         pipe_fpu_fcw_we;
    logic [15: 0] pipe_fpu_fcw_wdata;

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
    logic         tlb_invlpg_cmd;
    logic [31: 0] tlb_invlpg_linear;

    mmu_subsystem u_mmu (
        .i_protected_mode           (PE),
        .i_virtual_8086_mode        (VM),
        .i_segment_selector         (segment_selector),
        .i_segment_descriptor       (descriptor_cache),
        .i_cpl                      (cpl),
        .i_paging_enable            (PG),
        .i_page_directory_base      ({12'h0, page_directory_base}),
        .i_cr0_write_enable         (wrb_cr0_write_enable),
        .i_cr3_write_enable         (wrb_cr3_write_enable),
        .i_tlb_invlpg               (tlb_invlpg_cmd),
        .i_tlb_invlpg_linear        (tlb_invlpg_linear),
        .i_ifu_valid                (ifu_mmu_valid),
        .i_ifu_effective_address    (ifu_mmu_effective_address),
        .o_ifu_ready                (ifu_mmu_ready),
        .o_ifu_physical_address     (ifu_mmu_physical_address),
        .o_ifu_segment_fault        (ifu_mmu_segment_fault),
        .o_ifu_segment_not_present  (ifu_mmu_segment_not_present),
        .o_ifu_stack_segment_fault  (ifu_mmu_stack_segment_fault),
        .o_ifu_page_fault           (ifu_mmu_page_fault),
        .o_ifu_fault_present        (ifu_mmu_fault_present),
        .o_ifu_fault_linear_address (ifu_mmu_fault_linear_address),
        .i_lsu_start                (lsu_mmu_start),
        .i_lsu_is_write             (lsu_mmu_is_write),
        .i_lsu_effective_address    (lsu_mmu_effective_address),
        .i_lsu_segment_index        (lsu_mmu_segment_index),
        .o_lsu_done                 (lsu_mmu_done),
        .o_lsu_busy                 (lsu_mmu_busy),
        .o_lsu_physical_address     (lsu_mmu_physical_address),
        .o_lsu_segment_fault        (lsu_mmu_segment_fault),
        .o_lsu_segment_not_present  (lsu_mmu_segment_not_present),
        .o_lsu_stack_segment_fault  (lsu_mmu_stack_segment_fault),
        .o_lsu_page_fault           (lsu_mmu_page_fault),
        .o_lsu_fault_present        (lsu_mmu_fault_present),
        .o_lsu_fault_linear_address (lsu_mmu_fault_linear_address),
        .o_mmu_valid                (o_mmu_valid),
        .i_mmu_ready                (i_mmu_ready),
        .o_mmu_address              (o_mmu_address),
        .i_mmu_data_read            (i_mmu_data_read),
        .clk                        (clk),
        .rst_n                      (rst_n)
    );

    rf_x86_tsc u_rf_tsc (
        .i_enable     (1'b1),
        .i_write      ((sr_msr_write_valid && (sr_msr_address == 32'h00000010))),
        .i_write_data (sr_msr_wdata),
        .o_tsc        (sr_msr_tsc),
        .clk          (clk),
        .rst_n        (rst_n)
    );

    rf_x86_pmc0 u_rf_pmc0 (
        .i_enable       ((sr_msr_event_select[0][22] && (sr_msr_event_select[0][7: 0] == 8'h79) && (sr_pmc_user ? sr_msr_event_select[0][16] : sr_msr_event_select[0][17]))),
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h000000c1))),
        .i_write_data   (sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_pmc[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_evtsel0 u_rf_evtsel0 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000186))),
        .i_write_data   (sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_event_select[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_pmc1 u_rf_pmc1 (
        .i_enable       ((sr_msr_event_select[1][22] && (sr_msr_event_select[1][7: 0] == 8'h79) && (sr_pmc_user ? sr_msr_event_select[1][16] : sr_msr_event_select[1][17]))),
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h000000c2))),
        .i_write_data   (sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_pmc[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_evtsel1 u_rf_evtsel1 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000187))),
        .i_write_data   (sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_event_select[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_sysenter_cs u_rf_msr_sysenter_cs (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000174))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_sysenter_cs),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_sysenter_esp u_rf_msr_sysenter_esp (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000175))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_sysenter_esp),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_sysenter_eip u_rf_msr_sysenter_eip (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000176))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_sysenter_eip),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_pat u_rf_msr_pat (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000277))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_pat),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrrdef u_rf_msr_mtrrdef (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h000002ff))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrrdef),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base0 u_rf_mtrr_base0 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000200))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask0 u_rf_mtrr_mask0 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000201))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base1 u_rf_mtrr_base1 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000202))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask1 u_rf_mtrr_mask1 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000203))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base2 u_rf_mtrr_base2 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000204))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask2 u_rf_mtrr_mask2 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000205))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base3 u_rf_mtrr_base3 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000206))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask3 u_rf_mtrr_mask3 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000207))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base4 u_rf_mtrr_base4 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000208))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask4 u_rf_mtrr_mask4 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h00000209))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base5 u_rf_mtrr_base5 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h0000020a))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask5 u_rf_mtrr_mask5 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h0000020b))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base6 u_rf_mtrr_base6 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h0000020c))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask6 u_rf_mtrr_mask6 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h0000020d))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base7 u_rf_mtrr_base7 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h0000020e))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[7]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask7 u_rf_mtrr_mask7 (
        .i_write_enable ((sr_msr_write_valid && (sr_msr_address == 32'h0000020f))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[7]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_ldtr u_rf_ldtr (
        .i_write_enable (sr_ldt_we),
        .i_write_data   (sr_ldt_wdata),
        .o_data         (sr_ldt_selector),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_task_selector u_rf_task_selector (
        .i_write_enable (sr_tr_sel_we),
        .i_write_data   (sr_tr_sel_wdata),
        .o_data         (sr_tr_selector),
        .clk            (clk),
        .rst_n          (rst_n)
    );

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
        .i_gpr_data                     (gpr_read_data),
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
        .o_gpr_write_enable_dword       (gpr_write_enable_dword),
        .o_gpr_write_data_dword         (gpr_write_data_dword),
        .o_gpr_write_enable_word        (gpr_write_enable_word),
        .o_gpr_write_data_word          (gpr_write_data_word),
        .o_gpr_write_enable_low         (gpr_write_enable_low),
        .o_gpr_write_data_low           (gpr_write_data_low),
        .o_gpr_write_enable_high        (gpr_write_enable_high),
        .o_gpr_write_data_high          (gpr_write_data_high),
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
        .o_wrb_gdtr_write_enable        (wrb_gdtr_write_enable),
        .o_wrb_gdtr_write_limit         (wrb_gdtr_write_data_limit),
        .o_wrb_gdtr_write_base          (wrb_gdtr_write_data_base),
        .o_wrb_idtr_write_enable        (wrb_idtr_write_enable),
        .o_wrb_idtr_write_limit         (wrb_idtr_write_data_limit),
        .o_wrb_idtr_write_base          (wrb_idtr_write_data_base),
        .i_fpu_st_data                  (fpu_st_data),
        .i_fpu_fcw                      (fpu_fcw),
        .i_fpu_fsw                      (fpu_fsw),
        .o_fpu_st_we                    (pipe_fpu_st_we),
        .o_fpu_st_wdata                 (pipe_fpu_st_wdata),
        .o_fpu_fsw_we                   (pipe_fpu_fsw_we),
        .o_fpu_fsw_wdata                (pipe_fpu_fsw_wdata),
        .o_fpu_fcw_we                   (pipe_fpu_fcw_we),
        .o_fpu_fcw_wdata                (pipe_fpu_fcw_wdata),
        .i_sr_msr_tsc                 (sr_msr_tsc),
        .i_sr_msr_pmc                 (sr_msr_pmc),
        .i_sr_msr_event_select        (sr_msr_event_select),
        .i_sr_msr_sysenter_cs         (sr_msr_sysenter_cs),
        .i_sr_msr_sysenter_esp        (sr_msr_sysenter_esp),
        .i_sr_msr_sysenter_eip        (sr_msr_sysenter_eip),
        .i_sr_msr_pat                 (sr_msr_pat),
        .i_sr_msr_mtrrdef             (sr_msr_mtrrdef),
        .i_sr_msr_mtrr_base           (sr_msr_mtrr_base),
        .i_sr_msr_mtrr_mask           (sr_msr_mtrr_mask),
        .i_sr_ldt_selector            (sr_ldt_selector),
        .i_sr_tr_selector             (sr_tr_selector),
        .i_sr_dr_data                 (sr_dr_data),
        .i_sr_testreg_data            (sr_testreg_data),
        .o_sr_msr_write_valid         (sr_msr_write_valid),
        .o_sr_msr_address             (sr_msr_address),
        .o_sr_msr_wdata               (sr_msr_wdata),
        .o_sr_pmc_user                (sr_pmc_user),
        .o_sr_ldt_we                  (sr_ldt_we),
        .o_sr_ldt_wdata               (sr_ldt_wdata),
        .o_sr_tr_sel_we               (sr_tr_sel_we),
        .o_sr_tr_sel_wdata            (sr_tr_sel_wdata),
        .o_sr_dr_we                   (sr_dr_we),
        .o_sr_dr_widx                 (sr_dr_widx),
        .o_sr_dr_wdata                (sr_dr_wdata),
        .o_sr_testreg_we              (sr_testreg_we),
        .o_sr_testreg_widx            (sr_testreg_widx),
        .o_sr_testreg_wdata           (sr_testreg_wdata),
        .clk                            (clk),
        .rst_n                          (rst_n)
    );

    rf_x87_fpu_st0 u_rf_fpu_st0 (
        .i_write_enable (pipe_fpu_st_we[0]),
        .i_write_data   (pipe_fpu_st_wdata[0]),
        .o_data         (fpu_st_data[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st1 u_rf_fpu_st1 (
        .i_write_enable (pipe_fpu_st_we[1]),
        .i_write_data   (pipe_fpu_st_wdata[1]),
        .o_data         (fpu_st_data[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st2 u_rf_fpu_st2 (
        .i_write_enable (pipe_fpu_st_we[2]),
        .i_write_data   (pipe_fpu_st_wdata[2]),
        .o_data         (fpu_st_data[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st3 u_rf_fpu_st3 (
        .i_write_enable (pipe_fpu_st_we[3]),
        .i_write_data   (pipe_fpu_st_wdata[3]),
        .o_data         (fpu_st_data[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st4 u_rf_fpu_st4 (
        .i_write_enable (pipe_fpu_st_we[4]),
        .i_write_data   (pipe_fpu_st_wdata[4]),
        .o_data         (fpu_st_data[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st5 u_rf_fpu_st5 (
        .i_write_enable (pipe_fpu_st_we[5]),
        .i_write_data   (pipe_fpu_st_wdata[5]),
        .o_data         (fpu_st_data[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st6 u_rf_fpu_st6 (
        .i_write_enable (pipe_fpu_st_we[6]),
        .i_write_data   (pipe_fpu_st_wdata[6]),
        .o_data         (fpu_st_data[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st7 u_rf_fpu_st7 (
        .i_write_enable (pipe_fpu_st_we[7]),
        .i_write_data   (pipe_fpu_st_wdata[7]),
        .o_data         (fpu_st_data[7]),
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
endmodule
