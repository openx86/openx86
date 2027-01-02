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
//  Updated at : 2027-01-01 15:59:14 (UTC+0)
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
//  The BIU connects the core channels to the external 80486 bus.
//  P_EXTERNAL_CHANNELS allows testbenches to drive channel responses directly.
// ============================================================================

// ============================================================================
// cpu_core — x86 core integrating register files, MMU and pipeline
// ============================================================================
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module cpu_core #(
    parameter bit P_EXTERNAL_CHANNELS = 1'b0
) (
    // =========================
    // MMU channel
    // =========================
    output logic         o_mmu_valid, // Indicates a valid MMU transfer
    input  logic         i_mmu_ready, // Indicates readiness for MMU
    output logic [31: 0] o_mmu_address, // MMU address
    input  logic [31: 0] i_mmu_data_read, // MMU read data
    // =========================
    // instruction fetch channel
    // =========================
    output logic         o_code_valid, // Indicates a valid code transfer
    input  logic         i_code_ready, // Indicates readiness for code
    output logic [31: 0] o_code_address, // Code address
    input  logic [31: 0] i_code_data_read, // Code read data
    // =========================
    // data access channel
    // =========================
    output logic         o_data_valid, // Indicates a valid data transfer
    input  logic         i_data_ready, // Indicates readiness for data
    output logic         o_data_write_enable, // Enables data write
    output logic         o_data_io_access, // Data I/O access
    output logic [1: 0]  o_data_size, // Data size
    output logic [31: 0] o_data_address, // Data address
    input  logic [31: 0] i_data_data_read, // Data read data
    output logic [31: 0] o_data_data_write, // Data write data
    // =========================
    // Interrupt inputs
    // =========================
    input  logic         i_intr, // Interrupt
    input  logic         i_nmi, // Nmi
    input  logic [7: 0]  i_inta_vector, // Inta vector
    output logic         o_inta, // Inta
    // =========================
    // External 80486 bus
    output logic         o_ads_n,
    output logic [31: 0] o_address,
    output logic [31: 0] o_data_out,
    output logic         o_data_oe,
    input  logic [31: 0] i_data_in,
    output logic [3: 0]  o_be_n,
    output logic         o_wr_n,
    output logic         o_mio_n,
    output logic         o_blast_n,
    input  logic         i_bready_n,
    // clock and reset
    // =========================
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);
    // Direct channel injection is available for core testbenches.
    logic         biu_mmu_ready;
    logic [31: 0] biu_mmu_data_read;
    logic         biu_code_ready;
    logic [31: 0] biu_code_data;
    logic         biu_data_ready;
    logic [31: 0] biu_data_read;
    wire logic         core_mmu_ready = P_EXTERNAL_CHANNELS ? i_mmu_ready : biu_mmu_ready;
    wire logic [31: 0] core_mmu_data_read = P_EXTERNAL_CHANNELS ? i_mmu_data_read : biu_mmu_data_read;
    wire logic         core_code_ready = P_EXTERNAL_CHANNELS ? i_code_ready : biu_code_ready;
    wire logic [31: 0] core_code_data_read = P_EXTERNAL_CHANNELS ? i_code_data_read : biu_code_data;
    wire logic         core_data_ready = P_EXTERNAL_CHANNELS ? i_data_ready : biu_data_ready;
    wire logic [31: 0] core_data_data_read = P_EXTERNAL_CHANNELS ? i_data_data_read : biu_data_read;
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

    logic [7: 0] exu_gpr_write_enable_dword;
    assign exu_gpr_write_enable_dword[4] = '0;
    logic [7: 0][31: 0] exu_gpr_write_data_dword;
    assign exu_gpr_write_data_dword[4] = '0;
    logic [7: 0] exu_gpr_write_enable_word;
    logic [7: 0][15: 0] exu_gpr_write_data_word;
    logic [3: 0] exu_gpr_write_enable_low;
    logic [3: 0][7: 0] exu_gpr_write_data_low;
    logic [3: 0] exu_gpr_write_enable_high;
    logic [3: 0][7: 0] exu_gpr_write_data_high;
    logic  commit_sr_msr_write_valid;
    logic [31: 0] commit_sr_msr_address;
    logic [63: 0] commit_sr_msr_wdata;
    logic  commit_sr_ldt_we;
    logic [15: 0] commit_sr_ldt_wdata;
    logic  commit_sr_tr_sel_we;
    logic [15: 0] commit_sr_tr_sel_wdata;
    logic  commit_sr_dr_we;
    logic [2: 0] commit_sr_dr_widx;
    logic [31: 0] commit_sr_dr_wdata;
    logic  commit_sr_testreg_we;
    logic [2: 0] commit_sr_testreg_widx;
    logic [31: 0] commit_sr_testreg_wdata;
    logic [7: 0] commit_fpu_st_we;
    logic [7: 0][79: 0] commit_fpu_st_wdata;
    logic  commit_fpu_fcw_we;
    logic [15: 0] commit_fpu_fcw_wdata;
    logic  commit_fpu_fsw_we;
    logic [15: 0] commit_fpu_fsw_wdata;
    logic [15: 0] commit_cs_selector;
    logic [63: 0] commit_cs_descriptor;
    logic [15: 0] commit_ss_selector;
    logic [63: 0] commit_ss_descriptor;
    logic  arb_bus_valid;
    logic  arb_bus_we;
    logic [31: 0] arb_bus_addr;
    logic [31: 0] arb_bus_wdata;
    logic  arb_bus_io;
    logic [1: 0] arb_bus_size;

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
    wire logic [15: 0] fast_seg_cs_selector = fast_seg_exit ? ((fast_seg_base + 16'd16) | 16'h0003) : fast_seg_base;
    wire logic [15: 0] fast_seg_ss_selector = fast_seg_exit ? ((fast_seg_base + 16'd24) | 16'h0003) : (fast_seg_base + 16'd8);
    wire logic [63: 0] fast_seg_cs_descriptor = fast_seg_exit ? 64'h0000_FFFF_00CF_FB00 : 64'h0000_FFFF_00CF_9B00;
    wire logic [63: 0] fast_seg_ss_descriptor = fast_seg_exit ? 64'h0000_FFFF_00CF_F300 : 64'h0000_FFFF_00CF_9300;


    // ============================================================
    // flags register write ports
    // ============================================================
    logic wrb_FLAGS_write_enable;
    logic [31: 0] wrb_FLAGS_write_data;

    // ============================================================
    // EIP write ports
    // ============================================================
    logic wrb_IP_write_enable;
    logic [31: 0] wrb_IP_write_data;

    // ============================================================
    // control registers write ports (individual write enables)
    // ============================================================
    logic wrb_cr0_write_enable;
    wire logic wrb_cr1_write_enable = 1'b0;
    logic wrb_cr2_write_enable;
    logic wrb_cr3_write_enable;
    logic wrb_cr4_write_enable;
    wire logic wrb_cr5_write_enable = 1'b0;
    wire logic wrb_cr6_write_enable = 1'b0;
    wire logic wrb_cr7_write_enable = 1'b0;
    logic [31: 0] wrb_cr_write_data;
    logic [31: 0] wrb_cr2_write_data;

    // ============================================================
    // debug registers write ports (individual write enables)
    // ============================================================

    // ============================================================
    // test registers write ports (individual write enables)
    // ============================================================

    logic [7: 0][31: 0] gpr_read_data;

    // Reserved/unimplemented system-register write channels.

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
    wire logic [ 1: 0] cpl = descriptor_cache[`sreg_index_CS][14:13];

    // Internal descriptor layout (segment_descriptor_encode): DPL is [14:13]
    wire logic FLAGS_write_enable = wrb_FLAGS_write_enable;
    wire logic [31: 0] FLAGS_write_data = wrb_FLAGS_write_data;
    wire logic IP_write_enable = wrb_IP_write_enable;
    wire logic [31: 0] IP_write_data = wrb_IP_write_data;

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
    wire logic [31: 0] tr_base = 32'h0000_0000;

    // The soft TR base is not writable in this core.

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
        .i_write_enable     (wrb_seg_cs_write_enable),
        .i_write_selector   (commit_cs_selector),
        .i_write_descriptor (commit_cs_descriptor),
        .o_selector         (seg_cs_selector),
        .o_descriptor       (seg_cs_descriptor),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_seg_ss u_rf_seg_ss (
        .i_write_enable     (wrb_seg_ss_write_enable),
        .i_write_selector   (commit_ss_selector),
        .i_write_descriptor (commit_ss_descriptor),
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
        .i_write_data   (wrb_cr2_write_data),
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
        .i_write_enable (commit_sr_dr_we && commit_sr_dr_widx == 3'd0),
        .i_write_data   (commit_sr_dr_wdata),
        .o_data         (sr_dr_data[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr1 u_rf_dr1 (
        .i_write_enable (commit_sr_dr_we && commit_sr_dr_widx == 3'd1),
        .i_write_data   (commit_sr_dr_wdata),
        .o_data         (sr_dr_data[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr2 u_rf_dr2 (
        .i_write_enable (commit_sr_dr_we && commit_sr_dr_widx == 3'd2),
        .i_write_data   (commit_sr_dr_wdata),
        .o_data         (sr_dr_data[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr3 u_rf_dr3 (
        .i_write_enable (commit_sr_dr_we && commit_sr_dr_widx == 3'd3),
        .i_write_data   (commit_sr_dr_wdata),
        .o_data         (sr_dr_data[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr4 u_rf_dr4 (
        .i_write_enable (commit_sr_dr_we && commit_sr_dr_widx == 3'd4),
        .i_write_data   (commit_sr_dr_wdata),
        .o_data         (sr_dr_data[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr5 u_rf_dr5 (
        .i_write_enable (commit_sr_dr_we && commit_sr_dr_widx == 3'd5),
        .i_write_data   (commit_sr_dr_wdata),
        .o_data         (sr_dr_data[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr6 u_rf_dr6 (
        .i_write_enable (commit_sr_dr_we && commit_sr_dr_widx == 3'd6),
        .i_write_data   (commit_sr_dr_wdata),
        .o_data         (sr_dr_data[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_dr7 u_rf_dr7 (
        .i_write_enable (commit_sr_dr_we && commit_sr_dr_widx == 3'd7),
        .i_write_data   (commit_sr_dr_wdata),
        .o_data         (sr_dr_data[7]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // ============================================================
    // test registers (individual modules)
    // ============================================================
    rf_x86_tr0 u_rf_tr0 (
        .i_write_enable (commit_sr_testreg_we && commit_sr_testreg_widx == 3'd0),
        .i_write_data   (commit_sr_testreg_wdata),
        .o_data         (sr_testreg_data[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr1 u_rf_tr1 (
        .i_write_enable (commit_sr_testreg_we && commit_sr_testreg_widx == 3'd1),
        .i_write_data   (commit_sr_testreg_wdata),
        .o_data         (sr_testreg_data[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr2 u_rf_tr2 (
        .i_write_enable (commit_sr_testreg_we && commit_sr_testreg_widx == 3'd2),
        .i_write_data   (commit_sr_testreg_wdata),
        .o_data         (sr_testreg_data[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr3 u_rf_tr3 (
        .i_write_enable (commit_sr_testreg_we && commit_sr_testreg_widx == 3'd3),
        .i_write_data   (commit_sr_testreg_wdata),
        .o_data         (sr_testreg_data[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr4 u_rf_tr4 (
        .i_write_enable (commit_sr_testreg_we && commit_sr_testreg_widx == 3'd4),
        .i_write_data   (commit_sr_testreg_wdata),
        .o_data         (sr_testreg_data[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr5 u_rf_tr5 (
        .i_write_enable (commit_sr_testreg_we && commit_sr_testreg_widx == 3'd5),
        .i_write_data   (commit_sr_testreg_wdata),
        .o_data         (sr_testreg_data[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr6 u_rf_tr6 (
        .i_write_enable (commit_sr_testreg_we && commit_sr_testreg_widx == 3'd6),
        .i_write_data   (commit_sr_testreg_wdata),
        .o_data         (sr_testreg_data[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_tr7 u_rf_tr7 (
        .i_write_enable (commit_sr_testreg_we && commit_sr_testreg_widx == 3'd7),
        .i_write_data   (commit_sr_testreg_wdata),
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
        .i_seg_es_selector          (seg_es_selector),
        .i_seg_cs_selector          (seg_cs_selector),
        .i_seg_ss_selector          (seg_ss_selector),
        .i_seg_ds_selector          (seg_ds_selector),
        .i_seg_fs_selector          (seg_fs_selector),
        .i_seg_gs_selector          (seg_gs_selector),
        .i_seg_es_descriptor        (seg_es_descriptor),
        .i_seg_cs_descriptor        (seg_cs_descriptor),
        .i_seg_ss_descriptor        (seg_ss_descriptor),
        .i_seg_ds_descriptor        (seg_ds_descriptor),
        .i_seg_fs_descriptor        (seg_fs_descriptor),
        .i_seg_gs_descriptor        (seg_gs_descriptor),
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
        .i_mmu_ready                (core_mmu_ready),
        .o_mmu_address              (o_mmu_address),
        .i_mmu_data_read            (core_mmu_data_read),
        .clk                        (clk),
        .rst_n                      (rst_n)
    );

    rf_x86_tsc u_rf_tsc (
        .i_enable     (1'b1),
        .i_write      ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000010))),
        .i_write_data (commit_sr_msr_wdata),
        .o_tsc        (sr_msr_tsc),
        .clk          (clk),
        .rst_n        (rst_n)
    );

    rf_x86_pmc0 u_rf_pmc0 (
        .i_enable       ((sr_msr_event_select[0][22] && (sr_msr_event_select[0][7: 0] == 8'h79) && (sr_pmc_user ? sr_msr_event_select[0][16] : sr_msr_event_select[0][17]))),
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h000000c1))),
        .i_write_data   (commit_sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_pmc[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_evtsel0 u_rf_evtsel0 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000186))),
        .i_write_data   (commit_sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_event_select[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_pmc1 u_rf_pmc1 (
        .i_enable       ((sr_msr_event_select[1][22] && (sr_msr_event_select[1][7: 0] == 8'h79) && (sr_pmc_user ? sr_msr_event_select[1][16] : sr_msr_event_select[1][17]))),
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h000000c2))),
        .i_write_data   (commit_sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_pmc[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_evtsel1 u_rf_evtsel1 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000187))),
        .i_write_data   (commit_sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_event_select[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_sysenter_cs u_rf_msr_sysenter_cs (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000174))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_sysenter_cs),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_sysenter_esp u_rf_msr_sysenter_esp (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000175))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_sysenter_esp),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_sysenter_eip u_rf_msr_sysenter_eip (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000176))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_sysenter_eip),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_pat u_rf_msr_pat (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000277))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_pat),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrrdef u_rf_msr_mtrrdef (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h000002ff))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrrdef),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base0 u_rf_mtrr_base0 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000200))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask0 u_rf_mtrr_mask0 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000201))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base1 u_rf_mtrr_base1 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000202))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask1 u_rf_mtrr_mask1 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000203))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base2 u_rf_mtrr_base2 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000204))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask2 u_rf_mtrr_mask2 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000205))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base3 u_rf_mtrr_base3 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000206))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask3 u_rf_mtrr_mask3 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000207))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base4 u_rf_mtrr_base4 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000208))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask4 u_rf_mtrr_mask4 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h00000209))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base5 u_rf_mtrr_base5 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h0000020a))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask5 u_rf_mtrr_mask5 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h0000020b))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base6 u_rf_mtrr_base6 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h0000020c))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask6 u_rf_mtrr_mask6 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h0000020d))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base7 u_rf_mtrr_base7 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h0000020e))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[7]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask7 u_rf_mtrr_mask7 (
        .i_write_enable ((commit_sr_msr_write_valid && (commit_sr_msr_address == 32'h0000020f))),
        .i_write_data   (commit_sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[7]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_ldtr u_rf_ldtr (
        .i_write_enable (commit_sr_ldt_we),
        .i_write_data   (commit_sr_ldt_wdata),
        .o_data         (sr_ldt_selector),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_task_selector u_rf_task_selector (
        .i_write_enable (commit_sr_tr_sel_we),
        .i_write_data   (commit_sr_tr_sel_wdata),
        .o_data         (sr_tr_selector),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    // Pipeline stages and internal connections
    logic [15: 0][ 7: 0] pipe_ifu_instruction;
    logic                pipe_ifu_instruction_valid;
    logic                pipe_ifu_segment_fault;
    logic                pipe_ifu_page_fault;
    logic [31: 0]        pipe_ifu_fault_linear;
    logic [ 5: 0]        pipe_ifu_fifo_count;
    logic [31: 0]        pipe_ifu_eip;
    logic                pipe_ifu_dec_ready;
    logic                pipe_ifu_dec_fire;
    logic [ 3: 0]        pipe_ifu_dec_consume_bytes;
    logic                pipe_ifu_dec_error;

    logic                pipe_uop_valid;
    micro_op_t           pipe_uop;
    logic [31: 0]        pipe_reg_read_src1;
    logic [31: 0]        pipe_reg_read_src2;
    logic [31: 0]        pipe_reg_read_src3;
    logic                pipe_reg_stage_valid;
    logic                pipe_exu_stage_ready;

    micro_op_t           pipe_reg_uop;
    logic [31: 0]        pipe_reg_src1;
    logic [31: 0]        pipe_reg_src2;
    logic [31: 0]        pipe_reg_src3;
    logic                pipe_reg_cf;
    logic                pipe_reg_pf;
    logic                pipe_reg_af;
    logic                pipe_reg_zf;
    logic                pipe_reg_sf;
    logic                pipe_reg_of;

    logic                pipe_exu_valid;
    logic                pipe_mem_busy;
    logic                pipe_multicycle_stall;
    logic                pipe_branch_taken;
    logic                pipe_pipe_flush;
    logic                pipe_pipe_flush_ctrl;
    logic                pipe_pipe_hlt;

    logic                pipe_eiu_flush;
    logic                pipe_eiu_ip_valid;
    logic [31: 0]        pipe_eiu_new_eip;
    logic                pipe_eiu_cs_valid;

    logic [15: 0]        pipe_eiu_cs_selector;
    logic                pipe_eiu_esp_we;
    logic [31: 0]        pipe_eiu_esp_data;
    logic                pipe_eiu_eflags_we;
    logic [31: 0]        pipe_eiu_eflags_data;
    logic                pipe_eiu_clear_if;

    logic                pipe_idu_busy;
    logic                pipe_slu_busy;
    logic                pipe_slu_idu_busy;
    logic                pipe_slu_seg_write_enable;
    logic [ 2: 0]        pipe_slu_seg_write_index;
    logic [15: 0]        pipe_slu_seg_write_selector;
    logic [63: 0]        pipe_slu_seg_write_descriptor;
    logic                pipe_slu_ip_write_enable;
    logic [31: 0]        pipe_slu_ip_write_data;
    logic                pipe_slu_seg_np_fault;
    logic                pipe_slu_seg_ss_fault;
    logic                pipe_slu_seg_gp_fault;
    logic                pipe_slu_bus_valid;
    logic                pipe_slu_bus_we;
    logic [31: 0]        pipe_slu_bus_addr;
    logic [31: 0]        pipe_slu_bus_wdata;

    logic                pipe_exu_exc_ud_valid;
    logic                pipe_exu_exc_de_valid;
    logic                pipe_exu_exc_gp_valid;
    logic                pipe_exu_exc_br_valid;

    logic [31: 0]        pipe_slu_far_ret_new_esp_r;
    logic                pipe_slu_far_ret_esp_we;

    logic                pipe_exu_gpr_esp_we;
    logic [31: 0]        pipe_exu_gpr_esp_data;
    logic                pipe_exu_software_int_valid;
    logic [ 7: 0]        pipe_exu_software_int_vector;
    logic [31: 0]        pipe_exu_software_int_eip;
    logic                pipe_exu_iret_valid;

    logic [31: 0]        pipe_eflags_if_cleared;
    logic                pipe_pipe_mem_valid;
    logic                pipe_pipe_mem_we;
    logic [31: 0]        pipe_pipe_mem_addr;
    logic [31: 0]        pipe_pipe_mem_wdata;
    logic                pipe_pipe_mem_ready;
    logic                pipe_eiu_mem_valid;
    logic                pipe_eiu_mem_we;
    logic [ 1: 0]        pipe_eiu_mem_size;
    logic [31: 0]        pipe_eiu_mem_addr;
    logic [31: 0]        pipe_eiu_mem_wdata;

    logic                pipe_v86_trap_gp;
    logic                pipe_x87_nm;

    logic                pipe_x87_pending;

    logic                pipe_mmx_ud;
    logic                pipe_mmx_nm;

    logic                pipe_exu_flags_enable;
    logic [31: 0]        pipe_exu_flags_data;

    logic                pipe_exu_mem_valid;
    logic                pipe_exu_mem_we;
    logic [ 1: 0]        pipe_exu_mem_size;
    logic [31: 0]        pipe_exu_mem_addr;
    logic [31: 0]        pipe_exu_mem_wdata;

    logic                pipe_exu_data_io;

    logic                pipe_exu_ip_enable;
    logic [31: 0]        pipe_exu_ip_data;

    logic                pipe_wbu_ip_enable;
    logic [31: 0]        pipe_wbu_ip_data;

    logic                pipe_exu_gdtr_we;
    logic [15: 0]        pipe_exu_gdtr_limit;
    logic [31: 0]        pipe_exu_gdtr_base;
    logic                pipe_exu_idtr_we;
    logic [15: 0]        pipe_exu_idtr_limit;
    logic [31: 0]        pipe_exu_idtr_base;
    logic                pipe_exu_cr_we;
    logic [ 2: 0]        pipe_exu_cr_index;
    logic [31: 0]        pipe_exu_cr_data;

    logic                pipe_exu_seg_es;
    logic                pipe_exu_seg_cs;
    logic                pipe_exu_seg_ss;
    logic                pipe_exu_seg_ds;
    logic                pipe_exu_seg_fs;
    logic                pipe_exu_seg_gs;
    logic [15: 0]        pipe_exu_seg_selector;
    logic [63: 0]        pipe_exu_seg_descriptor;

    logic                pipe_page_fault_event;

    logic [31: 0]        pipe_pf_cr2_addr;

    logic                pipe_halted;
    wire logic                pipe_issue_window_valid = pipe_ifu_instruction_valid & ~pipe_idu_busy & ~pipe_slu_idu_busy & ~pipe_halted;
    logic                pipe_stall_ifu;
    logic                pipe_stall_dec;
    logic                pipe_stall_reg;
    logic                pipe_stall_exu;
    logic                pipe_dec_reg_ready;
    assign pipe_pipe_flush = pipe_pipe_flush_ctrl | pipe_eiu_flush;
    wire logic                pipe_mem_stall = pipe_mem_busy | pipe_multicycle_stall | (lsu_mmu_busy & ~pipe_exu_data_io) |
                            pipe_idu_busy;
    // slu_busy is not in mem_stall: EXU seg_load_pending waits for SLU; including
    // slu_busy here deadlocks retirement on the SLU ready cycle.

    wire logic                pipe_reg_stage_ready = pipe_exu_stage_ready & ~pipe_stall_exu;
    assign pipe_dec_reg_ready   = pipe_reg_stage_ready & ~pipe_stall_reg;

    pipeline_controller u_pipe_ctrl (
        .i_branch_taken     (pipe_branch_taken),
        .i_mem_stall        (pipe_mem_stall),
        .i_multicycle_stall (pipe_multicycle_stall),
        .i_exception_valid  (pipe_eiu_flush),
        .i_hlt              (pipe_pipe_hlt),
        .o_stall_ifu        (pipe_stall_ifu),
        .o_stall_dec        (pipe_stall_dec),
        .o_stall_reg        (pipe_stall_reg),
        .o_stall_exu        (pipe_stall_exu),
        .o_flush_ifu        (pipe_pipe_flush_ctrl),
        .o_flush_dec        (),
        .o_flush_reg        (),
        .o_flush_exu        (),
        .o_halted           (pipe_halted),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    ifu u_ifu (
        .o_code_valid               (o_code_valid),
        .i_code_ready               (core_code_ready),
        .o_code_address             (o_code_address),
        .i_code_data_read           (core_code_data_read),
        .o_mmu_req_valid            (ifu_mmu_valid),
        .o_mmu_effective_address    (ifu_mmu_effective_address),
        .i_mmu_req_ready            (ifu_mmu_ready),
        .i_mmu_physical_address     (ifu_mmu_physical_address),
        .i_mmu_segment_fault        (ifu_mmu_segment_fault),
        .i_mmu_page_fault           (ifu_mmu_page_fault),
        .i_mmu_fault_present        (ifu_mmu_fault_present),
        .i_mmu_fault_linear_address (ifu_mmu_fault_linear_address),
        .i_protected_mode           (PE),
        .i_segment_descriptor       (descriptor_cache),
        .i_start                    (1'b1),
        .i_initial_eip              (32'h0000_FFF0),
        .i_reload_eip               (wrb_IP_write_enable),
        .i_reload_eip_value         (wrb_IP_write_data),
        .o_instruction              (pipe_ifu_instruction),
        .o_instruction_valid        (pipe_ifu_instruction_valid),
        .o_segment_fault            (pipe_ifu_segment_fault),
        .o_page_fault               (pipe_ifu_page_fault),
        .o_fault_linear_address     (pipe_ifu_fault_linear),
        .o_fifo_count               (pipe_ifu_fifo_count),
        .o_eip                      (pipe_ifu_eip),
        .i_dec_ready                (pipe_ifu_dec_ready),
        .i_dec_fire                 (pipe_ifu_dec_fire),
        .i_dec_consume_bytes        (pipe_ifu_dec_consume_bytes),
        .i_dec_error                (pipe_ifu_dec_error),
        .i_stall                    (pipe_stall_ifu),
        .clk                        (clk),
        .rst_n                      (rst_n)
    );

    // Decode, micro-op conversion and queue connections
    logic [ 2: 0]      decu_w_dec_base_reg_index;
    logic              decu_w_dec_base_reg_is_present;
    logic [31: 0]      decu_w_dec_displacement;
    logic [31: 0]      decu_w_dec_immediate;
    logic [ 2: 0]      decu_w_dec_index_reg_index;
    logic              decu_w_dec_index_reg_is_present;
    logic [ 1: 0]      decu_w_dec_modrm_mod;
    logic [ 2: 0]      decu_w_dec_segment_reg_index;
    logic [ 2: 0]      decu_w_dec_target_sreg_index;
    logic [ 1: 0]      decu_w_dec_sib_scale_factor;
    logic [ 2: 0]      decu_w_gpr_bit_width;
    logic              decu_w_dec_rep;
    logic              decu_w_dec_repne;
    logic              decu_w_dec_lock;
    logic              decu_w_dec_opsz_32;
    logic              decu_w_dec_addrsz_32;
    logic [ 2: 0]      decu_w_eee;
    logic              decu_w_mopcode_aaa;
    logic              decu_w_mopcode_aad;
    logic              decu_w_mopcode_aam;
    logic              decu_w_mopcode_aas;
    logic              decu_w_mopcode_adc_imm_to_acc;
    logic              decu_w_mopcode_adc_imm_to_reg_mem;
    logic              decu_w_mopcode_adc_reg_mem_to_reg;
    logic              decu_w_mopcode_adc_reg_to_reg_mem;
    logic              decu_w_mopcode_add_imm_to_acc;
    logic              decu_w_mopcode_add_imm_to_reg_mem;
    logic              decu_w_mopcode_add_reg_mem_to_reg;
    logic              decu_w_mopcode_add_reg_to_reg_mem;
    logic              decu_w_mopcode_and_imm_to_acc;
    logic              decu_w_mopcode_and_imm_to_reg_mem;
    logic              decu_w_mopcode_and_reg_mem_to_reg;
    logic              decu_w_mopcode_and_reg_to_reg_mem;
    logic              decu_w_mopcode_arpl;
    logic              decu_w_mopcode_bound;
    logic              decu_w_mopcode_bsf;
    logic              decu_w_mopcode_bsr;
    logic              decu_w_mopcode_bswap;
    logic              decu_w_mopcode_bt_imm;
    logic              decu_w_mopcode_bt_reg;
    logic              decu_w_mopcode_btc_imm;
    logic              decu_w_mopcode_btc_reg;
    logic              decu_w_mopcode_btr_imm;
    logic              decu_w_mopcode_btr_reg;
    logic              decu_w_mopcode_bts_imm;
    logic              decu_w_mopcode_bts_reg;
    logic              decu_w_mopcode_call_far_direct;
    logic              decu_w_mopcode_call_far_indirect;
    logic              decu_w_mopcode_call_near_direct;
    logic              decu_w_mopcode_call_near_indirect;
    logic              decu_w_mopcode_cbw;
    logic              decu_w_mopcode_cdq;
    logic              decu_w_mopcode_clc;
    logic              decu_w_mopcode_cld;
    logic              decu_w_mopcode_cli;
    logic              decu_w_mopcode_clts;
    logic              decu_w_mopcode_cmc;
    logic              decu_w_mopcode_cmp_imm_acc;
    logic              decu_w_mopcode_cmp_imm_reg_mem;
    logic              decu_w_mopcode_cmp_mem_reg;
    logic              decu_w_mopcode_cmp_reg_mem;
    logic              decu_w_mopcode_cmps;
    logic              decu_w_mopcode_cmpxchg;
    logic              decu_w_mopcode_cpuid;
    logic              decu_w_mopcode_cwd;
    logic              decu_w_mopcode_cwde;
    logic              decu_w_mopcode_daa;
    logic              decu_w_mopcode_das;
    logic              decu_w_mopcode_dec_reg;
    logic              decu_w_mopcode_dec_reg_mem;
    logic              decu_w_mopcode_div;
    logic              decu_w_mopcode_hlt;
    logic              decu_w_mopcode_idiv;
    logic              decu_w_mopcode_imul_acc;
    logic              decu_w_mopcode_imul_imm;
    logic              decu_w_mopcode_imul_reg;
    logic              decu_w_mopcode_in_fixed;
    logic              decu_w_mopcode_in_var;
    logic              decu_w_mopcode_inc_reg;
    logic              decu_w_mopcode_inc_reg_mem;
    logic              decu_w_mopcode_ins;
    logic              decu_w_mopcode_str_w;
    logic              decu_w_mopcode_int_3;
    logic              decu_w_mopcode_int_4;
    logic              decu_w_mopcode_int_n;
    logic              decu_w_mopcode_invd;
    logic              decu_w_mopcode_invlpg;
    logic              decu_w_mopcode_invpcid;
    logic              decu_w_mopcode_iret;
    logic              decu_w_mopcode_jcc_near;
    logic              decu_w_mopcode_jcc_short;
    logic              decu_w_mopcode_jcxz;
    logic              decu_w_mopcode_jmp_far_direct;
    logic              decu_w_mopcode_jmp_far_indirect;
    logic              decu_w_mopcode_jmp_near_direct;
    logic              decu_w_mopcode_jmp_near_indirect;
    logic              decu_w_mopcode_jmp_short;
    logic              decu_w_mopcode_lahf;
    logic              decu_w_mopcode_lar;
    logic              decu_w_mopcode_lds;
    logic              decu_w_mopcode_lea;
    logic              decu_w_mopcode_enter;
    logic              decu_w_mopcode_leave;
    logic              decu_w_mopcode_les;
    logic              decu_w_mopcode_lfs;
    logic              decu_w_mopcode_lgdt;
    logic              decu_w_mopcode_lgs;
    logic              decu_w_mopcode_lidt;
    logic              decu_w_mopcode_lldt;
    logic              decu_w_mopcode_lmsw;
    logic              decu_w_mopcode_lods;
    logic              decu_w_mopcode_loop;
    logic              decu_w_mopcode_loopnz;
    logic              decu_w_mopcode_loopz;
    logic              decu_w_mopcode_lsl;
    logic              decu_w_mopcode_lss;
    logic              decu_w_mopcode_ltr;
    logic              decu_w_mopcode_mov_acc_to_mem;
    logic              decu_w_mopcode_mov_cr_from_reg;
    logic              decu_w_mopcode_mov_dr_from_reg;
    logic              decu_w_mopcode_mov_imm_to_reg;
    logic              decu_w_mopcode_mov_imm_to_reg_mem;
    logic              decu_w_mopcode_mov_mem_to_acc;
    logic              decu_w_mopcode_mov_reg_from_cr;
    logic              decu_w_mopcode_mov_reg_from_dr;
    logic              decu_w_mopcode_mov_reg_from_tr;
    logic              decu_w_mopcode_mov_reg_mem_to_reg;
    logic              decu_w_mopcode_mov_reg_mem_to_sreg;
    logic              decu_w_mopcode_mov_reg_to_reg_mem;
    logic              decu_w_mopcode_mov_sreg_to_reg_mem;
    logic              decu_w_mopcode_mov_tr_from_reg;
    logic              decu_w_mopcode_movbe_mem_reg;
    logic              decu_w_mopcode_movbe_reg_mem;
    logic              decu_w_mopcode_movs;
    logic              decu_w_mopcode_movsx;
    logic              decu_w_mopcode_movzx;
    logic              decu_w_mopcode_mul;
    logic              decu_w_mopcode_neg;
    logic              decu_w_mopcode_nop;
    logic              decu_w_mopcode_nop_multibyte;
    logic              decu_w_mopcode_not;
    logic              decu_w_mopcode_or_imm_to_acc;
    logic              decu_w_mopcode_or_imm_to_reg_mem;
    logic              decu_w_mopcode_or_reg_mem_to_reg;
    logic              decu_w_mopcode_or_reg_to_reg_mem;
    logic              decu_w_mopcode_out_fixed;
    logic              decu_w_mopcode_out_var;
    logic              decu_w_mopcode_outs;
    logic              decu_w_mopcode_pop_reg;
    logic              decu_w_mopcode_pop_reg_mem;
    logic              decu_w_mopcode_pop_sreg_2;
    logic              decu_w_mopcode_pop_sreg_3;
    logic              decu_w_mopcode_popa;
    logic              decu_w_mopcode_popf;
    logic              decu_w_mopcode_push_imm;
    logic              decu_w_mopcode_push_reg;
    logic              decu_w_mopcode_push_reg_mem;
    logic              decu_w_mopcode_push_sreg_2;
    logic              decu_w_mopcode_push_sreg_3;
    logic              decu_w_mopcode_pusha;
    logic              decu_w_mopcode_pushf;
    logic              decu_w_mopcode_rcl_1;
    logic              decu_w_mopcode_rcl_cl;
    logic              decu_w_mopcode_rcl_imm;
    logic              decu_w_mopcode_rcr_1;
    logic              decu_w_mopcode_rcr_cl;
    logic              decu_w_mopcode_rcr_imm;
    logic              decu_w_mopcode_rdmsr;
    logic              decu_w_mopcode_rdpmc;
    logic              decu_w_mopcode_rdtsc;
    logic              decu_w_mopcode_rdtscp;
    logic              decu_w_mopcode_ret_far;
    logic              decu_w_mopcode_ret_far_imm;
    logic              decu_w_mopcode_ret_near;
    logic              decu_w_mopcode_ret_near_imm;
    logic              decu_w_mopcode_rol_1;
    logic              decu_w_mopcode_rol_cl;
    logic              decu_w_mopcode_rol_imm;
    logic              decu_w_mopcode_ror_1;
    logic              decu_w_mopcode_ror_cl;
    logic              decu_w_mopcode_ror_imm;
    logic              decu_w_mopcode_rsm;
    logic              decu_w_mopcode_sahf;
    logic              decu_w_mopcode_sar_1;
    logic              decu_w_mopcode_sar_cl;
    logic              decu_w_mopcode_sar_imm;
    logic              decu_w_mopcode_sbb_imm_to_acc;
    logic              decu_w_mopcode_sbb_imm_to_reg_mem;
    logic              decu_w_mopcode_sbb_reg_mem_to_reg;
    logic              decu_w_mopcode_sbb_reg_to_reg_mem;
    logic              decu_w_mopcode_scas;
    logic              decu_w_mopcode_setcc;
    logic              decu_w_mopcode_sgdt;
    logic              decu_w_mopcode_shl_1;
    logic              decu_w_mopcode_shl_cl;
    logic              decu_w_mopcode_shl_imm;
    logic              decu_w_mopcode_shld_cl;
    logic              decu_w_mopcode_shld_imm;
    logic              decu_w_mopcode_shr_1;
    logic              decu_w_mopcode_shr_cl;
    logic              decu_w_mopcode_shr_imm;
    logic              decu_w_mopcode_shrd_cl;
    logic              decu_w_mopcode_shrd_imm;
    logic              decu_w_mopcode_sidt;
    logic              decu_w_mopcode_sldt;
    logic              decu_w_mopcode_smsw;
    logic              decu_w_mopcode_stc;
    logic              decu_w_mopcode_std;
    logic              decu_w_mopcode_sti;
    logic              decu_w_mopcode_stos;
    logic              decu_w_mopcode_str;
    logic              decu_w_mopcode_sub_imm_to_acc;
    logic              decu_w_mopcode_sub_imm_to_reg_mem;
    logic              decu_w_mopcode_sub_reg_mem_to_reg;
    logic              decu_w_mopcode_sub_reg_to_reg_mem;
    logic              decu_w_mopcode_test_imm_acc;
    logic              decu_w_mopcode_test_imm_reg_mem;
    logic              decu_w_mopcode_test_reg_mem;
    logic              decu_w_mopcode_ud0;
    logic              decu_w_mopcode_ud1;
    logic              decu_w_mopcode_ud2;
    logic              decu_w_mopcode_verr;
    logic              decu_w_mopcode_verw;
    logic              decu_w_mopcode_wait;
    logic              decu_w_mopcode_wbinvd;
    logic              decu_w_mopcode_wrmsr;
    logic              decu_w_mopcode_x87_esc;
    logic [ 5: 0]      decu_w_x87_exe_subop;
    logic [ 2: 0]      decu_w_x87_sti;
    logic              decu_w_x87_mem_access;
    logic              decu_w_x87_is_store;
    logic              decu_w_x87_mem64;
    logic [10: 0]      decu_w_x87_opcode;
    logic [ 1: 0]      decu_w_x87_int_mem;
    logic              decu_w_mopcode_mmx_any;
    logic              decu_w_mopcode_mmx_emms;
    logic [ 5: 0]      decu_w_mmx_subop;
    logic              decu_w_mmx_mem_store;
    logic              decu_w_mopcode_x86_CMOVcc;
    logic              decu_w_mopcode_x86_CMPXCHG8B;
    logic              decu_w_mopcode_x86_SYSENTER;
    logic              decu_w_mopcode_x86_SYSEXIT;
    logic              decu_w_mopcode_x86_FXSAVE;
    logic              decu_w_mopcode_x86_FXRSTOR;
    logic              decu_w_mopcode_xadd;
    logic              decu_w_mopcode_xchg_acc;
    logic              decu_w_mopcode_xchg_reg_mem;
    logic              decu_w_mopcode_xlat;
    logic              decu_w_mopcode_xor_imm_to_acc;
    logic              decu_w_mopcode_xor_imm_to_reg_mem;
    logic              decu_w_mopcode_xor_reg_mem_to_reg;
    logic              decu_w_mopcode_xor_reg_to_reg_mem;
    logic [ 3: 0]      decu_w_tttn;

    logic       decu_uop_stage2_valid;
    logic decu_uop_stage2_ready;
    logic decu_ifu_dec_ready_raw;
    logic decu_ifu_dec_fire_raw;

    // Decode fire consumes the current fetch window when execution can advance.
    assign pipe_ifu_dec_ready = decu_ifu_dec_ready_raw;
    assign pipe_ifu_dec_fire  = decu_ifu_dec_fire_raw;

    dec u_dec (
        .i_ifu_instruction            (pipe_ifu_instruction),
        .i_ifu_instruction_valid      (pipe_issue_window_valid),
        .i_ifu_segment_fault          (pipe_ifu_segment_fault),
        .i_ifu_fifo_count             (pipe_ifu_fifo_count),
        .i_ifu_eip                    (pipe_ifu_eip),
        .i_dec_stall                  (pipe_stall_dec),
        .o_ifu_dec_ready              (decu_ifu_dec_ready_raw),
        .o_ifu_dec_fire               (decu_ifu_dec_fire_raw),
        .o_ifu_dec_consume_bytes      (pipe_ifu_dec_consume_bytes),
        .o_ifu_dec_error              (pipe_ifu_dec_error),
        .o_uop_stage2_valid           (decu_uop_stage2_valid),
        .i_uop_stage2_ready           (decu_uop_stage2_ready),
        .i_uop_flush                  (pipe_pipe_flush),
        .i_default_size_32            ((descriptor_cache[`index_reg_seg__CS][22])),
        .o_dec_base_reg_index         (decu_w_dec_base_reg_index),
        .o_dec_base_reg_is_present    (decu_w_dec_base_reg_is_present),
        .o_dec_displacement           (decu_w_dec_displacement),
        .o_dec_immediate              (decu_w_dec_immediate),
        .o_dec_index_reg_index        (decu_w_dec_index_reg_index),
        .o_dec_index_reg_is_present   (decu_w_dec_index_reg_is_present),
        .o_dec_modrm_mod              (decu_w_dec_modrm_mod),
        .o_dec_segment_reg_index      (decu_w_dec_segment_reg_index),
        .o_dec_target_sreg_index      (decu_w_dec_target_sreg_index),
        .o_dec_sib_scale_factor       (decu_w_dec_sib_scale_factor),
        .o_gpr_bit_width              (decu_w_gpr_bit_width),
        .o_dec_rep                    (decu_w_dec_rep),
        .o_dec_repne                  (decu_w_dec_repne),
        .o_dec_lock                   (decu_w_dec_lock),
        .o_dec_opsz_32                (decu_w_dec_opsz_32),
        .o_dec_addrsz_32              (decu_w_dec_addrsz_32),
        .o_eee                        (decu_w_eee),
        .o_mopcode_aaa                 (decu_w_mopcode_aaa),
        .o_mopcode_aad                 (decu_w_mopcode_aad),
        .o_mopcode_aam                 (decu_w_mopcode_aam),
        .o_mopcode_aas                 (decu_w_mopcode_aas),
        .o_mopcode_adc_imm_to_acc      (decu_w_mopcode_adc_imm_to_acc),
        .o_mopcode_adc_imm_to_reg_mem  (decu_w_mopcode_adc_imm_to_reg_mem),
        .o_mopcode_adc_reg_mem_to_reg  (decu_w_mopcode_adc_reg_mem_to_reg),
        .o_mopcode_adc_reg_to_reg_mem  (decu_w_mopcode_adc_reg_to_reg_mem),
        .o_mopcode_add_imm_to_acc      (decu_w_mopcode_add_imm_to_acc),
        .o_mopcode_add_imm_to_reg_mem  (decu_w_mopcode_add_imm_to_reg_mem),
        .o_mopcode_add_reg_mem_to_reg  (decu_w_mopcode_add_reg_mem_to_reg),
        .o_mopcode_add_reg_to_reg_mem  (decu_w_mopcode_add_reg_to_reg_mem),
        .o_mopcode_and_imm_to_acc      (decu_w_mopcode_and_imm_to_acc),
        .o_mopcode_and_imm_to_reg_mem  (decu_w_mopcode_and_imm_to_reg_mem),
        .o_mopcode_and_reg_mem_to_reg  (decu_w_mopcode_and_reg_mem_to_reg),
        .o_mopcode_and_reg_to_reg_mem  (decu_w_mopcode_and_reg_to_reg_mem),
        .o_mopcode_arpl                (decu_w_mopcode_arpl),
        .o_mopcode_bound               (decu_w_mopcode_bound),
        .o_mopcode_bsf                 (decu_w_mopcode_bsf),
        .o_mopcode_bsr                 (decu_w_mopcode_bsr),
        .o_mopcode_bswap               (decu_w_mopcode_bswap),
        .o_mopcode_bt_imm              (decu_w_mopcode_bt_imm),
        .o_mopcode_bt_reg              (decu_w_mopcode_bt_reg),
        .o_mopcode_btc_imm             (decu_w_mopcode_btc_imm),
        .o_mopcode_btc_reg             (decu_w_mopcode_btc_reg),
        .o_mopcode_btr_imm             (decu_w_mopcode_btr_imm),
        .o_mopcode_btr_reg             (decu_w_mopcode_btr_reg),
        .o_mopcode_bts_imm             (decu_w_mopcode_bts_imm),
        .o_mopcode_bts_reg             (decu_w_mopcode_bts_reg),
        .o_mopcode_call_far_direct     (decu_w_mopcode_call_far_direct),
        .o_mopcode_call_far_indirect   (decu_w_mopcode_call_far_indirect),
        .o_mopcode_call_near_direct    (decu_w_mopcode_call_near_direct),
        .o_mopcode_call_near_indirect  (decu_w_mopcode_call_near_indirect),
        .o_mopcode_cbw                 (decu_w_mopcode_cbw),
        .o_mopcode_cdq                 (decu_w_mopcode_cdq),
        .o_mopcode_clc                 (decu_w_mopcode_clc),
        .o_mopcode_cld                 (decu_w_mopcode_cld),
        .o_mopcode_cli                 (decu_w_mopcode_cli),
        .o_mopcode_clts                (decu_w_mopcode_clts),
        .o_mopcode_cmc                 (decu_w_mopcode_cmc),
        .o_mopcode_cmp_imm_acc         (decu_w_mopcode_cmp_imm_acc),
        .o_mopcode_cmp_imm_reg_mem     (decu_w_mopcode_cmp_imm_reg_mem),
        .o_mopcode_cmp_mem_reg         (decu_w_mopcode_cmp_mem_reg),
        .o_mopcode_cmp_reg_mem         (decu_w_mopcode_cmp_reg_mem),
        .o_mopcode_cmps                (decu_w_mopcode_cmps),
        .o_mopcode_cmpxchg             (decu_w_mopcode_cmpxchg),
        .o_mopcode_cpuid               (decu_w_mopcode_cpuid),
        .o_mopcode_cwd                 (decu_w_mopcode_cwd),
        .o_mopcode_cwde                (decu_w_mopcode_cwde),
        .o_mopcode_daa                 (decu_w_mopcode_daa),
        .o_mopcode_das                 (decu_w_mopcode_das),
        .o_mopcode_dec_reg             (decu_w_mopcode_dec_reg),
        .o_mopcode_dec_reg_mem         (decu_w_mopcode_dec_reg_mem),
        .o_mopcode_div                 (decu_w_mopcode_div),
        .o_mopcode_hlt                 (decu_w_mopcode_hlt),
        .o_mopcode_idiv                (decu_w_mopcode_idiv),
        .o_mopcode_imul_acc            (decu_w_mopcode_imul_acc),
        .o_mopcode_imul_imm            (decu_w_mopcode_imul_imm),
        .o_mopcode_imul_reg            (decu_w_mopcode_imul_reg),
        .o_mopcode_in_fixed            (decu_w_mopcode_in_fixed),
        .o_mopcode_in_var              (decu_w_mopcode_in_var),
        .o_mopcode_inc_reg             (decu_w_mopcode_inc_reg),
        .o_mopcode_inc_reg_mem         (decu_w_mopcode_inc_reg_mem),
        .o_mopcode_ins                 (decu_w_mopcode_ins),
.o_mopcode_str_w                       (decu_w_mopcode_str_w),
        .o_mopcode_int_3               (decu_w_mopcode_int_3),
        .o_mopcode_int_4               (decu_w_mopcode_int_4),
        .o_mopcode_int_n               (decu_w_mopcode_int_n),
        .o_mopcode_invd                (decu_w_mopcode_invd),
        .o_mopcode_invlpg              (decu_w_mopcode_invlpg),
        .o_mopcode_invpcid             (decu_w_mopcode_invpcid),
        .o_mopcode_iret                (decu_w_mopcode_iret),
        .o_mopcode_jcc_near            (decu_w_mopcode_jcc_near),
        .o_mopcode_jcc_short           (decu_w_mopcode_jcc_short),
        .o_mopcode_jcxz                (decu_w_mopcode_jcxz),
        .o_mopcode_jmp_far_direct      (decu_w_mopcode_jmp_far_direct),
        .o_mopcode_jmp_far_indirect    (decu_w_mopcode_jmp_far_indirect),
        .o_mopcode_jmp_near_direct     (decu_w_mopcode_jmp_near_direct),
        .o_mopcode_jmp_near_indirect   (decu_w_mopcode_jmp_near_indirect),
        .o_mopcode_jmp_short           (decu_w_mopcode_jmp_short),
        .o_mopcode_lahf                (decu_w_mopcode_lahf),
        .o_mopcode_lar                 (decu_w_mopcode_lar),
        .o_mopcode_lds                 (decu_w_mopcode_lds),
        .o_mopcode_lea                 (decu_w_mopcode_lea),
        .o_mopcode_enter               (decu_w_mopcode_enter),
        .o_mopcode_leave               (decu_w_mopcode_leave),
        .o_mopcode_les                 (decu_w_mopcode_les),
        .o_mopcode_lfs                 (decu_w_mopcode_lfs),
        .o_mopcode_lgdt                (decu_w_mopcode_lgdt),
        .o_mopcode_lgs                 (decu_w_mopcode_lgs),
        .o_mopcode_lidt                (decu_w_mopcode_lidt),
        .o_mopcode_lldt                (decu_w_mopcode_lldt),
        .o_mopcode_lmsw                (decu_w_mopcode_lmsw),
        .o_mopcode_lods                (decu_w_mopcode_lods),
        .o_mopcode_loop                (decu_w_mopcode_loop),
        .o_mopcode_loopnz              (decu_w_mopcode_loopnz),
        .o_mopcode_loopz               (decu_w_mopcode_loopz),
        .o_mopcode_lsl                 (decu_w_mopcode_lsl),
        .o_mopcode_lss                 (decu_w_mopcode_lss),
        .o_mopcode_ltr                 (decu_w_mopcode_ltr),
        .o_mopcode_mov_acc_to_mem      (decu_w_mopcode_mov_acc_to_mem),
        .o_mopcode_mov_cr_from_reg     (decu_w_mopcode_mov_cr_from_reg),
        .o_mopcode_mov_dr_from_reg     (decu_w_mopcode_mov_dr_from_reg),
        .o_mopcode_mov_imm_to_reg      (decu_w_mopcode_mov_imm_to_reg),
        .o_mopcode_mov_imm_to_reg_mem  (decu_w_mopcode_mov_imm_to_reg_mem),
        .o_mopcode_mov_mem_to_acc      (decu_w_mopcode_mov_mem_to_acc),
        .o_mopcode_mov_reg_from_cr     (decu_w_mopcode_mov_reg_from_cr),
        .o_mopcode_mov_reg_from_dr     (decu_w_mopcode_mov_reg_from_dr),
        .o_mopcode_mov_reg_from_tr     (decu_w_mopcode_mov_reg_from_tr),
        .o_mopcode_mov_reg_mem_to_reg  (decu_w_mopcode_mov_reg_mem_to_reg),
        .o_mopcode_mov_reg_mem_to_sreg (decu_w_mopcode_mov_reg_mem_to_sreg),
        .o_mopcode_mov_reg_to_reg_mem  (decu_w_mopcode_mov_reg_to_reg_mem),
        .o_mopcode_mov_sreg_to_reg_mem (decu_w_mopcode_mov_sreg_to_reg_mem),
        .o_mopcode_mov_tr_from_reg     (decu_w_mopcode_mov_tr_from_reg),
        .o_mopcode_movbe_mem_reg       (decu_w_mopcode_movbe_mem_reg),
        .o_mopcode_movbe_reg_mem       (decu_w_mopcode_movbe_reg_mem),
        .o_mopcode_movs                (decu_w_mopcode_movs),
        .o_mopcode_movsx               (decu_w_mopcode_movsx),
        .o_mopcode_movzx               (decu_w_mopcode_movzx),
        .o_mopcode_mul                 (decu_w_mopcode_mul),
        .o_mopcode_neg                 (decu_w_mopcode_neg),
        .o_mopcode_nop                 (decu_w_mopcode_nop),
        .o_mopcode_nop_multibyte       (decu_w_mopcode_nop_multibyte),
        .o_mopcode_not                 (decu_w_mopcode_not),
        .o_mopcode_or_imm_to_acc       (decu_w_mopcode_or_imm_to_acc),
        .o_mopcode_or_imm_to_reg_mem   (decu_w_mopcode_or_imm_to_reg_mem),
        .o_mopcode_or_reg_mem_to_reg   (decu_w_mopcode_or_reg_mem_to_reg),
        .o_mopcode_or_reg_to_reg_mem   (decu_w_mopcode_or_reg_to_reg_mem),
        .o_mopcode_out_fixed           (decu_w_mopcode_out_fixed),
        .o_mopcode_out_var             (decu_w_mopcode_out_var),
        .o_mopcode_outs                (decu_w_mopcode_outs),
        .o_mopcode_pop_reg             (decu_w_mopcode_pop_reg),
        .o_mopcode_pop_reg_mem         (decu_w_mopcode_pop_reg_mem),
        .o_mopcode_pop_sreg_2          (decu_w_mopcode_pop_sreg_2),
        .o_mopcode_pop_sreg_3          (decu_w_mopcode_pop_sreg_3),
        .o_mopcode_popa                (decu_w_mopcode_popa),
        .o_mopcode_popf                (decu_w_mopcode_popf),
        .o_mopcode_push_imm            (decu_w_mopcode_push_imm),
        .o_mopcode_push_reg            (decu_w_mopcode_push_reg),
        .o_mopcode_push_reg_mem        (decu_w_mopcode_push_reg_mem),
        .o_mopcode_push_sreg_2         (decu_w_mopcode_push_sreg_2),
        .o_mopcode_push_sreg_3         (decu_w_mopcode_push_sreg_3),
        .o_mopcode_pusha               (decu_w_mopcode_pusha),
        .o_mopcode_pushf               (decu_w_mopcode_pushf),
        .o_mopcode_rcl_1               (decu_w_mopcode_rcl_1),
        .o_mopcode_rcl_cl              (decu_w_mopcode_rcl_cl),
        .o_mopcode_rcl_imm             (decu_w_mopcode_rcl_imm),
        .o_mopcode_rcr_1               (decu_w_mopcode_rcr_1),
        .o_mopcode_rcr_cl              (decu_w_mopcode_rcr_cl),
        .o_mopcode_rcr_imm             (decu_w_mopcode_rcr_imm),
        .o_mopcode_rdmsr               (decu_w_mopcode_rdmsr),
        .o_mopcode_rdpmc               (decu_w_mopcode_rdpmc),
        .o_mopcode_rdtsc               (decu_w_mopcode_rdtsc),
        .o_mopcode_rdtscp              (decu_w_mopcode_rdtscp),
        .o_mopcode_ret_far             (decu_w_mopcode_ret_far),
        .o_mopcode_ret_far_imm         (decu_w_mopcode_ret_far_imm),
        .o_mopcode_ret_near            (decu_w_mopcode_ret_near),
        .o_mopcode_ret_near_imm        (decu_w_mopcode_ret_near_imm),
        .o_mopcode_rol_1               (decu_w_mopcode_rol_1),
        .o_mopcode_rol_cl              (decu_w_mopcode_rol_cl),
        .o_mopcode_rol_imm             (decu_w_mopcode_rol_imm),
        .o_mopcode_ror_1               (decu_w_mopcode_ror_1),
        .o_mopcode_ror_cl              (decu_w_mopcode_ror_cl),
        .o_mopcode_ror_imm             (decu_w_mopcode_ror_imm),
        .o_mopcode_rsm                 (decu_w_mopcode_rsm),
        .o_mopcode_sahf                (decu_w_mopcode_sahf),
        .o_mopcode_sar_1               (decu_w_mopcode_sar_1),
        .o_mopcode_sar_cl              (decu_w_mopcode_sar_cl),
        .o_mopcode_sar_imm             (decu_w_mopcode_sar_imm),
        .o_mopcode_sbb_imm_to_acc      (decu_w_mopcode_sbb_imm_to_acc),
        .o_mopcode_sbb_imm_to_reg_mem  (decu_w_mopcode_sbb_imm_to_reg_mem),
        .o_mopcode_sbb_reg_mem_to_reg  (decu_w_mopcode_sbb_reg_mem_to_reg),
        .o_mopcode_sbb_reg_to_reg_mem  (decu_w_mopcode_sbb_reg_to_reg_mem),
        .o_mopcode_scas                (decu_w_mopcode_scas),
        .o_mopcode_setcc               (decu_w_mopcode_setcc),
        .o_mopcode_sgdt                (decu_w_mopcode_sgdt),
        .o_mopcode_shl_1               (decu_w_mopcode_shl_1),
        .o_mopcode_shl_cl              (decu_w_mopcode_shl_cl),
        .o_mopcode_shl_imm             (decu_w_mopcode_shl_imm),
        .o_mopcode_shld_cl             (decu_w_mopcode_shld_cl),
        .o_mopcode_shld_imm            (decu_w_mopcode_shld_imm),
        .o_mopcode_shr_1               (decu_w_mopcode_shr_1),
        .o_mopcode_shr_cl              (decu_w_mopcode_shr_cl),
        .o_mopcode_shr_imm             (decu_w_mopcode_shr_imm),
        .o_mopcode_shrd_cl             (decu_w_mopcode_shrd_cl),
        .o_mopcode_shrd_imm            (decu_w_mopcode_shrd_imm),
        .o_mopcode_sidt                (decu_w_mopcode_sidt),
        .o_mopcode_sldt                (decu_w_mopcode_sldt),
        .o_mopcode_smsw                (decu_w_mopcode_smsw),
        .o_mopcode_stc                 (decu_w_mopcode_stc),
        .o_mopcode_std                 (decu_w_mopcode_std),
        .o_mopcode_sti                 (decu_w_mopcode_sti),
        .o_mopcode_stos                (decu_w_mopcode_stos),
        .o_mopcode_str                 (decu_w_mopcode_str),
        .o_mopcode_sub_imm_to_acc      (decu_w_mopcode_sub_imm_to_acc),
        .o_mopcode_sub_imm_to_reg_mem  (decu_w_mopcode_sub_imm_to_reg_mem),
        .o_mopcode_sub_reg_mem_to_reg  (decu_w_mopcode_sub_reg_mem_to_reg),
        .o_mopcode_sub_reg_to_reg_mem  (decu_w_mopcode_sub_reg_to_reg_mem),
        .o_mopcode_test_imm_acc        (decu_w_mopcode_test_imm_acc),
        .o_mopcode_test_imm_reg_mem    (decu_w_mopcode_test_imm_reg_mem),
        .o_mopcode_test_reg_mem        (decu_w_mopcode_test_reg_mem),
        .o_mopcode_ud0                 (decu_w_mopcode_ud0),
        .o_mopcode_ud1                 (decu_w_mopcode_ud1),
        .o_mopcode_ud2                 (decu_w_mopcode_ud2),
        .o_mopcode_verr                (decu_w_mopcode_verr),
        .o_mopcode_verw                (decu_w_mopcode_verw),
        .o_mopcode_wait                (decu_w_mopcode_wait),
        .o_mopcode_wbinvd              (decu_w_mopcode_wbinvd),
        .o_mopcode_wrmsr               (decu_w_mopcode_wrmsr),
        .o_mopcode_x87_esc             (decu_w_mopcode_x87_esc),
        .o_x87_exe_subop              (decu_w_x87_exe_subop),
        .o_x87_sti                    (decu_w_x87_sti),
        .o_x87_mem_access             (decu_w_x87_mem_access),
        .o_x87_is_store               (decu_w_x87_is_store),
        .o_x87_mem64                  (decu_w_x87_mem64),
        .o_x87_opcode                 (decu_w_x87_opcode),
        .o_x87_int_mem                (decu_w_x87_int_mem),
        .o_mopcode_mmx_any             (decu_w_mopcode_mmx_any),
        .o_mopcode_mmx_emms            (decu_w_mopcode_mmx_emms),
        .o_mmx_subop                  (decu_w_mmx_subop),
        .o_mmx_mem_store              (decu_w_mmx_mem_store),
        .o_mopcode_mmx_MOVQ            (),
        .o_mopcode_mmx_MOVD            (),
        .o_mopcode_mmx_PADDB           (),
        .o_mopcode_mmx_PADDW           (),
        .o_mopcode_mmx_PADDD           (),
        .o_mopcode_mmx_PADDQ           (),
        .o_mopcode_mmx_PSUBB           (),
        .o_mopcode_mmx_PSUBW           (),
        .o_mopcode_mmx_PSUBD           (),
        .o_mopcode_mmx_PSUBQ           (),
        .o_mopcode_mmx_PADDSB          (),
        .o_mopcode_mmx_PADDSW          (),
        .o_mopcode_mmx_PADDUSB         (),
        .o_mopcode_mmx_PADDUSW         (),
        .o_mopcode_mmx_PSUBSB          (),
        .o_mopcode_mmx_PSUBSW          (),
        .o_mopcode_mmx_PSUBUSB         (),
        .o_mopcode_mmx_PSUBUSW         (),
        .o_mopcode_mmx_PMULLW          (),
        .o_mopcode_mmx_PMULHW          (),
        .o_mopcode_mmx_PMADDWD         (),
        .o_mopcode_mmx_PCMPEQB         (),
        .o_mopcode_mmx_PCMPEQW         (),
        .o_mopcode_mmx_PCMPEQD         (),
        .o_mopcode_mmx_PCMPGTB         (),
        .o_mopcode_mmx_PCMPGTW         (),
        .o_mopcode_mmx_PCMPGTD         (),
        .o_mopcode_mmx_PAND            (),
        .o_mopcode_mmx_PANDN           (),
        .o_mopcode_mmx_POR             (),
        .o_mopcode_mmx_PXOR            (),
        .o_mopcode_mmx_PSLLW           (),
        .o_mopcode_mmx_PSLLD           (),
        .o_mopcode_mmx_PSLLQ           (),
        .o_mopcode_mmx_PSRLW           (),
        .o_mopcode_mmx_PSRLD           (),
        .o_mopcode_mmx_PSRLQ           (),
        .o_mopcode_mmx_PSRAW           (),
        .o_mopcode_mmx_PSRAD           (),
        .o_mopcode_mmx_PSLLW_imm       (),
        .o_mopcode_mmx_PSLLD_imm       (),
        .o_mopcode_mmx_PSLLQ_imm       (),
        .o_mopcode_mmx_PSRLW_imm       (),
        .o_mopcode_mmx_PSRLD_imm       (),
        .o_mopcode_mmx_PSRLQ_imm       (),
        .o_mopcode_mmx_PSRAW_imm       (),
        .o_mopcode_mmx_PSRAD_imm       (),
        .o_mopcode_mmx_PACKSSWB        (),
        .o_mopcode_mmx_PACKSSDW        (),
        .o_mopcode_mmx_PACKUSWB        (),
        .o_mopcode_mmx_PUNPCKHBW       (),
        .o_mopcode_mmx_PUNPCKHWD       (),
        .o_mopcode_mmx_PUNPCKHDQ       (),
        .o_mopcode_mmx_PUNPCKLBW       (),
        .o_mopcode_mmx_PUNPCKLWD       (),
        .o_mopcode_mmx_PUNPCKLDQ       (),
        .o_mopcode_x86_CMOVcc          (decu_w_mopcode_x86_CMOVcc),
        .o_mopcode_x86_CMPXCHG8B       (decu_w_mopcode_x86_CMPXCHG8B),
        .o_mopcode_x86_SYSENTER        (decu_w_mopcode_x86_SYSENTER),
        .o_mopcode_x86_SYSEXIT         (decu_w_mopcode_x86_SYSEXIT),
        .o_mopcode_x86_FXSAVE          (decu_w_mopcode_x86_FXSAVE),
        .o_mopcode_x86_FXRSTOR         (decu_w_mopcode_x86_FXRSTOR),
        .o_mopcode_xadd                (decu_w_mopcode_xadd),
        .o_mopcode_xchg_acc            (decu_w_mopcode_xchg_acc),
        .o_mopcode_xchg_reg_mem        (decu_w_mopcode_xchg_reg_mem),
        .o_mopcode_xlat                (decu_w_mopcode_xlat),
        .o_mopcode_xor_imm_to_acc      (decu_w_mopcode_xor_imm_to_acc),
        .o_mopcode_xor_imm_to_reg_mem  (decu_w_mopcode_xor_imm_to_reg_mem),
        .o_mopcode_xor_reg_mem_to_reg  (decu_w_mopcode_xor_reg_mem_to_reg),
        .o_mopcode_xor_reg_to_reg_mem  (decu_w_mopcode_xor_reg_to_reg_mem),
        .o_tttn                       (decu_w_tttn),
        .clk                          (clk),
        .rst_n                        (rst_n)
    );

    uop u_uop (
        .i_mopcode_aaa                 (decu_w_mopcode_aaa),
        .i_mopcode_aad                 (decu_w_mopcode_aad),
        .i_mopcode_aam                 (decu_w_mopcode_aam),
        .i_mopcode_aas                 (decu_w_mopcode_aas),
        .i_mopcode_adc_reg_to_reg_mem  (decu_w_mopcode_adc_reg_to_reg_mem),
        .i_mopcode_adc_reg_mem_to_reg  (decu_w_mopcode_adc_reg_mem_to_reg),
        .i_mopcode_adc_imm_to_reg_mem  (decu_w_mopcode_adc_imm_to_reg_mem),
        .i_mopcode_adc_imm_to_acc      (decu_w_mopcode_adc_imm_to_acc),
        .i_mopcode_add_reg_to_reg_mem  (decu_w_mopcode_add_reg_to_reg_mem),
        .i_mopcode_add_reg_mem_to_reg  (decu_w_mopcode_add_reg_mem_to_reg),
        .i_mopcode_add_imm_to_reg_mem  (decu_w_mopcode_add_imm_to_reg_mem),
        .i_mopcode_add_imm_to_acc      (decu_w_mopcode_add_imm_to_acc),
        .i_mopcode_and_reg_to_reg_mem  (decu_w_mopcode_and_reg_to_reg_mem),
        .i_mopcode_and_reg_mem_to_reg  (decu_w_mopcode_and_reg_mem_to_reg),
        .i_mopcode_and_imm_to_reg_mem  (decu_w_mopcode_and_imm_to_reg_mem),
        .i_mopcode_and_imm_to_acc      (decu_w_mopcode_and_imm_to_acc),
        .i_mopcode_arpl                (decu_w_mopcode_arpl),
        .i_mopcode_bound               (decu_w_mopcode_bound),
        .i_mopcode_bsf                 (decu_w_mopcode_bsf),
        .i_mopcode_bsr                 (decu_w_mopcode_bsr),
        .i_mopcode_bswap               (decu_w_mopcode_bswap),
        .i_mopcode_bt_imm              (decu_w_mopcode_bt_imm),
        .i_mopcode_bt_reg              (decu_w_mopcode_bt_reg),
        .i_mopcode_btc_imm             (decu_w_mopcode_btc_imm),
        .i_mopcode_btc_reg             (decu_w_mopcode_btc_reg),
        .i_mopcode_btr_imm             (decu_w_mopcode_btr_imm),
        .i_mopcode_btr_reg             (decu_w_mopcode_btr_reg),
        .i_mopcode_bts_imm             (decu_w_mopcode_bts_imm),
        .i_mopcode_bts_reg             (decu_w_mopcode_bts_reg),
        .i_mopcode_call_near_direct    (decu_w_mopcode_call_near_direct),
        .i_mopcode_call_near_indirect  (decu_w_mopcode_call_near_indirect),
        .i_mopcode_call_far_direct     (decu_w_mopcode_call_far_direct),
        .i_mopcode_call_far_indirect   (decu_w_mopcode_call_far_indirect),
        .i_mopcode_cbw                 (decu_w_mopcode_cbw),
        .i_mopcode_cdq                 (decu_w_mopcode_cdq),
        .i_mopcode_clc                 (decu_w_mopcode_clc),
        .i_mopcode_cld                 (decu_w_mopcode_cld),
        .i_mopcode_cli                 (decu_w_mopcode_cli),
        .i_mopcode_clts                (decu_w_mopcode_clts),
        .i_mopcode_cmc                 (decu_w_mopcode_cmc),
        .i_mopcode_cmp_mem_reg         (decu_w_mopcode_cmp_mem_reg),
        .i_mopcode_cmp_reg_mem         (decu_w_mopcode_cmp_reg_mem),
        .i_mopcode_cmp_imm_reg_mem     (decu_w_mopcode_cmp_imm_reg_mem),
        .i_mopcode_cmp_imm_acc         (decu_w_mopcode_cmp_imm_acc),
        .i_mopcode_cmps                (decu_w_mopcode_cmps),
        .i_mopcode_cmpxchg             (decu_w_mopcode_cmpxchg),
        .i_mopcode_cpuid               (decu_w_mopcode_cpuid),
        .i_mopcode_cwd                 (decu_w_mopcode_cwd),
        .i_mopcode_cwde                (decu_w_mopcode_cwde),
        .i_mopcode_daa                 (decu_w_mopcode_daa),
        .i_mopcode_das                 (decu_w_mopcode_das),
        .i_mopcode_dec_reg_mem         (decu_w_mopcode_dec_reg_mem),
        .i_mopcode_dec_reg             (decu_w_mopcode_dec_reg),
        .i_mopcode_div                 (decu_w_mopcode_div),
        .i_mopcode_hlt                 (decu_w_mopcode_hlt),
        .i_mopcode_idiv                (decu_w_mopcode_idiv),
        .i_mopcode_imul_acc            (decu_w_mopcode_imul_acc),
        .i_mopcode_imul_reg            (decu_w_mopcode_imul_reg),
        .i_mopcode_imul_imm            (decu_w_mopcode_imul_imm),
        .i_mopcode_in_fixed            (decu_w_mopcode_in_fixed),
        .i_mopcode_in_var              (decu_w_mopcode_in_var),
        .i_mopcode_inc_reg_mem         (decu_w_mopcode_inc_reg_mem),
        .i_mopcode_inc_reg             (decu_w_mopcode_inc_reg),
        .i_mopcode_ins                 (decu_w_mopcode_ins),
        .i_mopcode_str_w               (decu_w_mopcode_str_w),
        .i_mopcode_int_n               (decu_w_mopcode_int_n),
        .i_mopcode_int_3               (decu_w_mopcode_int_3),
        .i_mopcode_int_4               (decu_w_mopcode_int_4),
        .i_mopcode_invd                (decu_w_mopcode_invd),
        .i_mopcode_invlpg              (decu_w_mopcode_invlpg),
        .i_mopcode_invpcid             (decu_w_mopcode_invpcid),
        .i_mopcode_iret                (decu_w_mopcode_iret),
        .i_mopcode_jcc_short           (decu_w_mopcode_jcc_short),
        .i_mopcode_jcc_near            (decu_w_mopcode_jcc_near),
        .i_mopcode_jcxz                (decu_w_mopcode_jcxz),
        .i_mopcode_jmp_short           (decu_w_mopcode_jmp_short),
        .i_mopcode_jmp_near_direct     (decu_w_mopcode_jmp_near_direct),
        .i_mopcode_jmp_near_indirect   (decu_w_mopcode_jmp_near_indirect),
        .i_mopcode_jmp_far_direct      (decu_w_mopcode_jmp_far_direct),
        .i_mopcode_jmp_far_indirect    (decu_w_mopcode_jmp_far_indirect),
        .i_mopcode_lahf                (decu_w_mopcode_lahf),
        .i_mopcode_lar                 (decu_w_mopcode_lar),
        .i_mopcode_lds                 (decu_w_mopcode_lds),
        .i_mopcode_lea                 (decu_w_mopcode_lea),
        .i_mopcode_leave               (decu_w_mopcode_leave),
        .i_mopcode_enter               (decu_w_mopcode_enter),
        .i_mopcode_les                 (decu_w_mopcode_les),
        .i_mopcode_lfs                 (decu_w_mopcode_lfs),
        .i_mopcode_lgdt                (decu_w_mopcode_lgdt),
        .i_mopcode_lgs                 (decu_w_mopcode_lgs),
        .i_mopcode_lidt                (decu_w_mopcode_lidt),
        .i_mopcode_lldt                (decu_w_mopcode_lldt),
        .i_mopcode_lmsw                (decu_w_mopcode_lmsw),
        .i_mopcode_lods                (decu_w_mopcode_lods),
        .i_mopcode_loop                (decu_w_mopcode_loop),
        .i_mopcode_loopz               (decu_w_mopcode_loopz),
        .i_mopcode_loopnz              (decu_w_mopcode_loopnz),
        .i_mopcode_lsl                 (decu_w_mopcode_lsl),
        .i_mopcode_lss                 (decu_w_mopcode_lss),
        .i_mopcode_ltr                 (decu_w_mopcode_ltr),
        .i_mopcode_mov_reg_to_reg_mem  (decu_w_mopcode_mov_reg_to_reg_mem),
        .i_mopcode_mov_reg_mem_to_reg  (decu_w_mopcode_mov_reg_mem_to_reg),
        .i_mopcode_mov_imm_to_reg_mem  (decu_w_mopcode_mov_imm_to_reg_mem),
        .i_mopcode_mov_imm_to_reg      (decu_w_mopcode_mov_imm_to_reg),
        .i_mopcode_mov_mem_to_acc      (decu_w_mopcode_mov_mem_to_acc),
        .i_mopcode_mov_acc_to_mem      (decu_w_mopcode_mov_acc_to_mem),
        .i_mopcode_mov_cr_from_reg     (decu_w_mopcode_mov_cr_from_reg),
        .i_mopcode_mov_reg_from_cr     (decu_w_mopcode_mov_reg_from_cr),
        .i_mopcode_mov_dr_from_reg     (decu_w_mopcode_mov_dr_from_reg),
        .i_mopcode_mov_reg_from_dr     (decu_w_mopcode_mov_reg_from_dr),
        .i_mopcode_mov_tr_from_reg     (decu_w_mopcode_mov_tr_from_reg),
        .i_mopcode_mov_reg_from_tr     (decu_w_mopcode_mov_reg_from_tr),
        .i_mopcode_mov_reg_mem_to_sreg (decu_w_mopcode_mov_reg_mem_to_sreg),
        .i_mopcode_mov_sreg_to_reg_mem (decu_w_mopcode_mov_sreg_to_reg_mem),
        .i_mopcode_movbe_mem_reg       (decu_w_mopcode_movbe_mem_reg),
        .i_mopcode_movbe_reg_mem       (decu_w_mopcode_movbe_reg_mem),
        .i_mopcode_movs                (decu_w_mopcode_movs),
        .i_mopcode_movsx               (decu_w_mopcode_movsx),
        .i_mopcode_movzx               (decu_w_mopcode_movzx),
        .i_mopcode_mul                 (decu_w_mopcode_mul),
        .i_mopcode_neg                 (decu_w_mopcode_neg),
        .i_mopcode_nop                 (decu_w_mopcode_nop),
        .i_mopcode_nop_multibyte       (decu_w_mopcode_nop_multibyte),
        .i_mopcode_not                 (decu_w_mopcode_not),
        .i_mopcode_or_reg_to_reg_mem   (decu_w_mopcode_or_reg_to_reg_mem),
        .i_mopcode_or_reg_mem_to_reg   (decu_w_mopcode_or_reg_mem_to_reg),
        .i_mopcode_or_imm_to_reg_mem   (decu_w_mopcode_or_imm_to_reg_mem),
        .i_mopcode_or_imm_to_acc       (decu_w_mopcode_or_imm_to_acc),
        .i_mopcode_out_fixed           (decu_w_mopcode_out_fixed),
        .i_mopcode_out_var             (decu_w_mopcode_out_var),
        .i_mopcode_outs                (decu_w_mopcode_outs),
        .i_mopcode_pop_reg_mem         (decu_w_mopcode_pop_reg_mem),
        .i_mopcode_pop_reg             (decu_w_mopcode_pop_reg),
        .i_mopcode_pop_sreg_2          (decu_w_mopcode_pop_sreg_2),
        .i_mopcode_pop_sreg_3          (decu_w_mopcode_pop_sreg_3),
        .i_mopcode_popa                (decu_w_mopcode_popa),
        .i_mopcode_popf                (decu_w_mopcode_popf),
        .i_mopcode_push_reg_mem        (decu_w_mopcode_push_reg_mem),
        .i_mopcode_push_reg            (decu_w_mopcode_push_reg),
        .i_mopcode_push_sreg_2         (decu_w_mopcode_push_sreg_2),
        .i_mopcode_push_sreg_3         (decu_w_mopcode_push_sreg_3),
        .i_mopcode_push_imm            (decu_w_mopcode_push_imm),
        .i_mopcode_pusha               (decu_w_mopcode_pusha),
        .i_mopcode_pushf               (decu_w_mopcode_pushf),
        .i_mopcode_rcl_1               (decu_w_mopcode_rcl_1),
        .i_mopcode_rcl_cl              (decu_w_mopcode_rcl_cl),
        .i_mopcode_rcl_imm             (decu_w_mopcode_rcl_imm),
        .i_mopcode_rcr_1               (decu_w_mopcode_rcr_1),
        .i_mopcode_rcr_cl              (decu_w_mopcode_rcr_cl),
        .i_mopcode_rcr_imm             (decu_w_mopcode_rcr_imm),
        .i_mopcode_rdmsr               (decu_w_mopcode_rdmsr),
        .i_mopcode_rdpmc               (decu_w_mopcode_rdpmc),
        .i_mopcode_rdtsc               (decu_w_mopcode_rdtsc),
        .i_mopcode_rdtscp              (decu_w_mopcode_rdtscp),
        .i_mopcode_ret_near            (decu_w_mopcode_ret_near),
        .i_mopcode_ret_near_imm        (decu_w_mopcode_ret_near_imm),
        .i_mopcode_ret_far             (decu_w_mopcode_ret_far),
        .i_mopcode_ret_far_imm         (decu_w_mopcode_ret_far_imm),
        .i_mopcode_rol_1               (decu_w_mopcode_rol_1),
        .i_mopcode_rol_cl              (decu_w_mopcode_rol_cl),
        .i_mopcode_rol_imm             (decu_w_mopcode_rol_imm),
        .i_mopcode_ror_1               (decu_w_mopcode_ror_1),
        .i_mopcode_ror_cl              (decu_w_mopcode_ror_cl),
        .i_mopcode_ror_imm             (decu_w_mopcode_ror_imm),
        .i_mopcode_rsm                 (decu_w_mopcode_rsm),
        .i_mopcode_sahf                (decu_w_mopcode_sahf),
        .i_mopcode_sar_1               (decu_w_mopcode_sar_1),
        .i_mopcode_sar_cl              (decu_w_mopcode_sar_cl),
        .i_mopcode_sar_imm             (decu_w_mopcode_sar_imm),
        .i_mopcode_sbb_reg_to_reg_mem  (decu_w_mopcode_sbb_reg_to_reg_mem),
        .i_mopcode_sbb_reg_mem_to_reg  (decu_w_mopcode_sbb_reg_mem_to_reg),
        .i_mopcode_sbb_imm_to_reg_mem  (decu_w_mopcode_sbb_imm_to_reg_mem),
        .i_mopcode_sbb_imm_to_acc      (decu_w_mopcode_sbb_imm_to_acc),
        .i_mopcode_scas                (decu_w_mopcode_scas),
        .i_mopcode_setcc               (decu_w_mopcode_setcc),
        .i_mopcode_sgdt                (decu_w_mopcode_sgdt),
        .i_mopcode_shl_1               (decu_w_mopcode_shl_1),
        .i_mopcode_shl_cl              (decu_w_mopcode_shl_cl),
        .i_mopcode_shl_imm             (decu_w_mopcode_shl_imm),
        .i_mopcode_shld_imm            (decu_w_mopcode_shld_imm),
        .i_mopcode_shld_cl             (decu_w_mopcode_shld_cl),
        .i_mopcode_shr_1               (decu_w_mopcode_shr_1),
        .i_mopcode_shr_cl              (decu_w_mopcode_shr_cl),
        .i_mopcode_shr_imm             (decu_w_mopcode_shr_imm),
        .i_mopcode_shrd_imm            (decu_w_mopcode_shrd_imm),
        .i_mopcode_shrd_cl             (decu_w_mopcode_shrd_cl),
        .i_mopcode_sidt                (decu_w_mopcode_sidt),
        .i_mopcode_sldt                (decu_w_mopcode_sldt),
        .i_mopcode_smsw                (decu_w_mopcode_smsw),
        .i_mopcode_stc                 (decu_w_mopcode_stc),
        .i_mopcode_std                 (decu_w_mopcode_std),
        .i_mopcode_sti                 (decu_w_mopcode_sti),
        .i_mopcode_stos                (decu_w_mopcode_stos),
        .i_mopcode_str                 (decu_w_mopcode_str),
        .i_mopcode_sub_reg_to_reg_mem  (decu_w_mopcode_sub_reg_to_reg_mem),
        .i_mopcode_sub_reg_mem_to_reg  (decu_w_mopcode_sub_reg_mem_to_reg),
        .i_mopcode_sub_imm_to_reg_mem  (decu_w_mopcode_sub_imm_to_reg_mem),
        .i_mopcode_sub_imm_to_acc      (decu_w_mopcode_sub_imm_to_acc),
        .i_mopcode_test_reg_mem        (decu_w_mopcode_test_reg_mem),
        .i_mopcode_test_imm_reg_mem    (decu_w_mopcode_test_imm_reg_mem),
        .i_mopcode_test_imm_acc        (decu_w_mopcode_test_imm_acc),
        .i_mopcode_ud0                 (decu_w_mopcode_ud0),
        .i_mopcode_ud1                 (decu_w_mopcode_ud1),
        .i_mopcode_ud2                 (decu_w_mopcode_ud2),
        .i_mopcode_verr                (decu_w_mopcode_verr),
        .i_mopcode_verw                (decu_w_mopcode_verw),
        .i_mopcode_wait                (decu_w_mopcode_wait),
        .i_mopcode_wbinvd              (decu_w_mopcode_wbinvd),
        .i_mopcode_wrmsr               (decu_w_mopcode_wrmsr),
        .i_mopcode_xadd                (decu_w_mopcode_xadd),
        .i_mopcode_xchg_reg_mem        (decu_w_mopcode_xchg_reg_mem),
        .i_mopcode_xchg_acc            (decu_w_mopcode_xchg_acc),
        .i_mopcode_xlat                (decu_w_mopcode_xlat),
        .i_mopcode_xor_reg_to_reg_mem  (decu_w_mopcode_xor_reg_to_reg_mem),
        .i_mopcode_xor_reg_mem_to_reg  (decu_w_mopcode_xor_reg_mem_to_reg),
        .i_mopcode_xor_imm_to_reg_mem  (decu_w_mopcode_xor_imm_to_reg_mem),
        .i_mopcode_xor_imm_to_acc      (decu_w_mopcode_xor_imm_to_acc),
        .i_mopcode_x87_esc             (decu_w_mopcode_x87_esc),
        .i_x87_exe_subop              (decu_w_x87_exe_subop),
        .i_x87_sti                    (decu_w_x87_sti),
        .i_x87_mem_access             (decu_w_x87_mem_access),
        .i_x87_is_store               (decu_w_x87_is_store),
        .i_x87_mem64                  (decu_w_x87_mem64),
        .i_x87_opcode                 (decu_w_x87_opcode),
        .i_x87_int_mem                (decu_w_x87_int_mem),
        .i_mopcode_mmx_any             (decu_w_mopcode_mmx_any),
        .i_mopcode_mmx_emms            (decu_w_mopcode_mmx_emms),
        .i_mmx_subop                  (decu_w_mmx_subop),
        .i_mmx_mem_store              (decu_w_mmx_mem_store),
        .i_mopcode_x86_CMOVcc          (decu_w_mopcode_x86_CMOVcc),
        .i_mopcode_x86_CMPXCHG8B       (decu_w_mopcode_x86_CMPXCHG8B),
        .i_mopcode_x86_SYSENTER        (decu_w_mopcode_x86_SYSENTER),
        .i_mopcode_x86_SYSEXIT         (decu_w_mopcode_x86_SYSEXIT),
        .i_mopcode_x86_FXSAVE          (decu_w_mopcode_x86_FXSAVE),
        .i_mopcode_x86_FXRSTOR         (decu_w_mopcode_x86_FXRSTOR),
        .i_tttn                       (decu_w_tttn),
        .i_eee                        (decu_w_eee),
        .i_insn_eip                   (pipe_ifu_eip),
        .i_insn_len                   (pipe_ifu_dec_consume_bytes),
        .i_dec_displacement           (decu_w_dec_displacement),
        .i_dec_immediate              (decu_w_dec_immediate),
        .i_dec_base_reg_is_present    (decu_w_dec_base_reg_is_present),
        .i_dec_base_reg_index         (decu_w_dec_base_reg_index),
        .i_dec_index_reg_is_present   (decu_w_dec_index_reg_is_present),
        .i_dec_index_reg_index        (decu_w_dec_index_reg_index),
        .i_dec_segment_reg_index      (decu_w_dec_segment_reg_index),
        .i_dec_target_sreg_index      (decu_w_dec_target_sreg_index),
        .i_dec_sib_scale_factor       (decu_w_dec_sib_scale_factor),
        .i_dec_modrm_mod              (decu_w_dec_modrm_mod),
        .i_gpr_bit_width              (decu_w_gpr_bit_width),
        .i_dec_rep                    (decu_w_dec_rep),
        .i_dec_repne                  (decu_w_dec_repne),
        .i_dec_lock                   (decu_w_dec_lock),
        .i_dec_opsz_32                (decu_w_dec_opsz_32),
        .i_dec_addrsz_32              (decu_w_dec_addrsz_32),
        .i_stage2_valid               (decu_uop_stage2_valid),
        .i_stage2_fire            (decu_ifu_dec_fire_raw),
        .i_flush                  (pipe_pipe_flush),
        .o_stage2_ready           (decu_uop_stage2_ready),
        .o_stage_valid            (pipe_uop_valid),
        .o_uop                    (pipe_uop),
        .i_stage4_ready           (pipe_dec_reg_ready),
        .clk                      (clk),
        .rst_n                    (rst_n)
    );

    reg_read u_reg_read (
        .i_uop       (pipe_uop),
        .i_gpr_eax   (gpr_read_data[0]),
        .i_gpr_ebx   (gpr_read_data[3]),
        .i_gpr_ecx   (gpr_read_data[1]),
        .i_gpr_edx   (gpr_read_data[2]),
        .i_gpr_esp   (gpr_read_data[4]),
        .i_gpr_ebp   (gpr_read_data[5]),
        .i_gpr_esi   (gpr_read_data[6]),
        .i_gpr_edi   (gpr_read_data[7]),
        .o_src1_data (pipe_reg_read_src1),
        .o_src2_data (pipe_reg_read_src2),
        .o_src3_data (pipe_reg_read_src3)
    );

    reg_exu_pipeline_reg u_reg_exu_pipeline_reg (
        .i_uop_valid   (pipe_uop_valid),
        .i_uop         (pipe_uop),
        .i_src1_data   (pipe_reg_read_src1),
        .i_src2_data   (pipe_reg_read_src2),
        .i_src3_data   (pipe_reg_read_src3),
        .i_flag_cf     (CF),
        .i_flag_pf     (PF),
        .i_flag_af     (AF),
        .i_flag_zf     (ZF),
        .i_flag_sf     (SF),
        .i_flag_of     (OF),
        .i_enable      (pipe_reg_stage_ready),
        .i_flush       (pipe_pipe_flush),
        .o_stage_valid (pipe_reg_stage_valid),
        .o_uop         (pipe_reg_uop),
        .o_src1_data   (pipe_reg_src1),
        .o_src2_data   (pipe_reg_src2),
        .o_src3_data   (pipe_reg_src3),
        .o_flag_cf     (pipe_reg_cf),
        .o_flag_pf     (pipe_reg_pf),
        .o_flag_af     (pipe_reg_af),
        .o_flag_zf     (pipe_reg_zf),
        .o_flag_sf     (pipe_reg_sf),
        .o_flag_of     (pipe_reg_of),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    exu_pipeline u_exu_pipeline (
        .i_eiu_cs_selector           (pipe_eiu_cs_selector),
        .i_eiu_cs_valid              (pipe_eiu_cs_valid),
        .i_eiu_new_eip               (pipe_eiu_new_eip),
        .i_cpl                       (cpl),
        .i_cr0_data                  (cr0_data),
        .i_cr2_data                  (cr2_data),
        .i_cr3_data                  (cr3_data),
        .i_cr4_data                  (cr4_data),
        .i_data_data_read            (core_data_data_read),
        .i_data_ready                (core_data_ready),
        .i_df                        (DF),
        .i_eip                       (EIP),
        .i_fpu_fcw                   (fpu_fcw),
        .i_fpu_fsw                   (fpu_fsw),
        .i_fpu_st0                   (fpu_st_data[0]),
        .i_fpu_st1                   (fpu_st_data[1]),
        .i_fpu_st2                   (fpu_st_data[2]),
        .i_fpu_st3                   (fpu_st_data[3]),
        .i_fpu_st4                   (fpu_st_data[4]),
        .i_fpu_st5                   (fpu_st_data[5]),
        .i_fpu_st6                   (fpu_st_data[6]),
        .i_fpu_st7                   (fpu_st_data[7]),
        .i_gdtr_base                 (GDTR_base),
        .i_gdtr_limit                (GDTR_limit),
        .i_gpr_eax                   (gpr_read_data[0]),
        .i_gpr_ebp                   (gpr_read_data[5]),
        .i_gpr_ebx                   (gpr_read_data[3]),
        .i_gpr_ecx                   (gpr_read_data[1]),
        .i_gpr_edi                   (gpr_read_data[7]),
        .i_gpr_edx                   (gpr_read_data[2]),
        .i_gpr_esi                   (gpr_read_data[6]),
        .i_gpr_esp                   (gpr_read_data[4]),
        .i_idtr_base                 (IDTR_base),
        .i_idtr_limit                (IDTR_limit),
        .i_if_flag                   (IF),
        .i_iopl                      (iOPL),
        .i_lsu_mmu_busy              (lsu_mmu_busy),
        .i_lsu_mmu_done              (lsu_mmu_done),
        .i_lsu_mmu_page_fault        (lsu_mmu_page_fault),
        .i_lsu_mmu_physical_address  (lsu_mmu_physical_address),
        .i_lsu_mmu_segment_fault     (lsu_mmu_segment_fault),
        .i_protected_mode            (PE),
        .i_segment_descriptor        (descriptor_cache),
        .i_segment_selector          (segment_selector),
        .i_vm                        (VM),
        .i_pipe_mem_ready            (pipe_pipe_mem_ready),
        .i_reg_af                    (pipe_reg_af),
        .i_reg_cf                    (pipe_reg_cf),
        .i_reg_of                    (pipe_reg_of),
        .i_reg_pf                    (pipe_reg_pf),
        .i_reg_sf                    (pipe_reg_sf),
        .i_reg_src1                  (pipe_reg_src1),
        .i_reg_src2                  (pipe_reg_src2),
        .i_reg_src3                  (pipe_reg_src3),
        .i_reg_stage_valid           (pipe_reg_stage_valid),
        .i_reg_uop                   (pipe_reg_uop),
        .i_reg_zf                    (pipe_reg_zf),
        .o_exu_cr_data               (pipe_exu_cr_data),
        .o_exu_cr_index              (pipe_exu_cr_index),
        .o_exu_cr_we                 (pipe_exu_cr_we),
        .o_exu_data_io               (pipe_exu_data_io),
        .o_exu_exc_br_valid          (pipe_exu_exc_br_valid),
        .o_exu_exc_de_valid          (pipe_exu_exc_de_valid),
        .o_exu_exc_gp_valid          (pipe_exu_exc_gp_valid),
        .o_exu_exc_ud_valid          (pipe_exu_exc_ud_valid),
        .o_exu_flags_data            (pipe_exu_flags_data),
        .o_exu_flags_enable          (pipe_exu_flags_enable),
        .o_exu_gdtr_base             (pipe_exu_gdtr_base),
        .o_exu_gdtr_limit            (pipe_exu_gdtr_limit),
        .o_exu_gdtr_we               (pipe_exu_gdtr_we),
        .o_exu_gpr_esp_data          (pipe_exu_gpr_esp_data),
        .o_exu_gpr_esp_we            (pipe_exu_gpr_esp_we),
        .o_exu_idtr_base             (pipe_exu_idtr_base),
        .o_exu_idtr_limit            (pipe_exu_idtr_limit),
        .o_exu_idtr_we               (pipe_exu_idtr_we),
        .o_exu_invlpg_cmd            (tlb_invlpg_cmd),
        .o_exu_invlpg_linear         (tlb_invlpg_linear),
        .o_exu_ip_data               (pipe_exu_ip_data),
        .o_exu_ip_enable             (pipe_exu_ip_enable),
        .o_exu_iret_valid            (pipe_exu_iret_valid),
        .o_exu_mem_addr              (pipe_exu_mem_addr),
        .o_exu_mem_size              (pipe_exu_mem_size),
        .o_exu_mem_valid             (pipe_exu_mem_valid),
        .o_exu_mem_wdata             (pipe_exu_mem_wdata),
        .o_exu_mem_we                (pipe_exu_mem_we),
        .o_exu_seg_cs                (pipe_exu_seg_cs),
        .o_exu_seg_descriptor        (pipe_exu_seg_descriptor),
        .o_exu_seg_ds                (pipe_exu_seg_ds),
        .o_exu_seg_es                (pipe_exu_seg_es),
        .o_exu_seg_fs                (pipe_exu_seg_fs),
        .o_exu_seg_gs                (pipe_exu_seg_gs),
        .o_exu_seg_selector          (pipe_exu_seg_selector),
        .o_exu_seg_ss                (pipe_exu_seg_ss),
        .o_exu_software_int_eip      (pipe_exu_software_int_eip),
        .o_exu_software_int_valid    (pipe_exu_software_int_valid),
        .o_exu_software_int_vector   (pipe_exu_software_int_vector),
        .o_exu_stage_ready           (pipe_exu_stage_ready),
        .o_exu_valid                 (pipe_exu_valid),
        .o_mem_busy                  (pipe_mem_busy),
        .o_mmx_nm                    (pipe_mmx_nm),
        .o_mmx_ud                    (pipe_mmx_ud),
        .o_multicycle_stall          (pipe_multicycle_stall),
        .o_fast_seg_base             (fast_seg_base),
        .o_fast_seg_exit             (fast_seg_exit),
        .o_fast_seg_valid            (fast_seg_valid),
        .o_fpu_fcw_wdata             (pipe_fpu_fcw_wdata),
        .o_fpu_fcw_we                (pipe_fpu_fcw_we),
        .o_fpu_fsw_wdata             (pipe_fpu_fsw_wdata),
        .o_fpu_fsw_we                (pipe_fpu_fsw_we),
        .o_fpu_st0_wdata             (pipe_fpu_st_wdata[0]),
        .o_fpu_st0_we                (pipe_fpu_st_we[0]),
        .o_fpu_st1_wdata             (pipe_fpu_st_wdata[1]),
        .o_fpu_st1_we                (pipe_fpu_st_we[1]),
        .o_fpu_st2_wdata             (pipe_fpu_st_wdata[2]),
        .o_fpu_st2_we                (pipe_fpu_st_we[2]),
        .o_fpu_st3_wdata             (pipe_fpu_st_wdata[3]),
        .o_fpu_st3_we                (pipe_fpu_st_we[3]),
        .o_fpu_st4_wdata             (pipe_fpu_st_wdata[4]),
        .o_fpu_st4_we                (pipe_fpu_st_we[4]),
        .o_fpu_st5_wdata             (pipe_fpu_st_wdata[5]),
        .o_fpu_st5_we                (pipe_fpu_st_we[5]),
        .o_fpu_st6_wdata             (pipe_fpu_st_wdata[6]),
        .o_fpu_st6_we                (pipe_fpu_st_we[6]),
        .o_fpu_st7_wdata             (pipe_fpu_st_wdata[7]),
        .o_fpu_st7_we                (pipe_fpu_st_we[7]),
        .o_lsu_mmu_effective_address (lsu_mmu_effective_address),
        .o_lsu_mmu_is_write          (lsu_mmu_is_write),
        .o_lsu_mmu_segment_index     (lsu_mmu_segment_index),
        .o_lsu_mmu_start             (lsu_mmu_start),
        .o_wrb_gpr_write_data_AH     (exu_gpr_write_data_high[0]),
        .o_wrb_gpr_write_data_AL     (exu_gpr_write_data_low[0]),
        .o_wrb_gpr_write_data_AX     (exu_gpr_write_data_word[0]),
        .o_wrb_gpr_write_data_BH     (exu_gpr_write_data_high[3]),
        .o_wrb_gpr_write_data_BL     (exu_gpr_write_data_low[3]),
        .o_wrb_gpr_write_data_BP     (exu_gpr_write_data_word[5]),
        .o_wrb_gpr_write_data_BX     (exu_gpr_write_data_word[3]),
        .o_wrb_gpr_write_data_CH     (exu_gpr_write_data_high[1]),
        .o_wrb_gpr_write_data_CL     (exu_gpr_write_data_low[1]),
        .o_wrb_gpr_write_data_CX     (exu_gpr_write_data_word[1]),
        .o_wrb_gpr_write_data_DH     (exu_gpr_write_data_high[2]),
        .o_wrb_gpr_write_data_DI     (exu_gpr_write_data_word[7]),
        .o_wrb_gpr_write_data_DL     (exu_gpr_write_data_low[2]),
        .o_wrb_gpr_write_data_DX     (exu_gpr_write_data_word[2]),
        .o_wrb_gpr_write_data_EAX    (exu_gpr_write_data_dword[0]),
        .o_wrb_gpr_write_data_EBP    (exu_gpr_write_data_dword[5]),
        .o_wrb_gpr_write_data_EBX    (exu_gpr_write_data_dword[3]),
        .o_wrb_gpr_write_data_ECX    (exu_gpr_write_data_dword[1]),
        .o_wrb_gpr_write_data_EDI    (exu_gpr_write_data_dword[7]),
        .o_wrb_gpr_write_data_EDX    (exu_gpr_write_data_dword[2]),
        .o_wrb_gpr_write_data_ESI    (exu_gpr_write_data_dword[6]),
        .o_wrb_gpr_write_data_SI     (exu_gpr_write_data_word[6]),
        .o_wrb_gpr_write_data_SP     (exu_gpr_write_data_word[4]),
        .o_wrb_gpr_write_enable_AH   (exu_gpr_write_enable_high[0]),
        .o_wrb_gpr_write_enable_AL   (exu_gpr_write_enable_low[0]),
        .o_wrb_gpr_write_enable_AX   (exu_gpr_write_enable_word[0]),
        .o_wrb_gpr_write_enable_BH   (exu_gpr_write_enable_high[3]),
        .o_wrb_gpr_write_enable_BL   (exu_gpr_write_enable_low[3]),
        .o_wrb_gpr_write_enable_BP   (exu_gpr_write_enable_word[5]),
        .o_wrb_gpr_write_enable_BX   (exu_gpr_write_enable_word[3]),
        .o_wrb_gpr_write_enable_CH   (exu_gpr_write_enable_high[1]),
        .o_wrb_gpr_write_enable_CL   (exu_gpr_write_enable_low[1]),
        .o_wrb_gpr_write_enable_CX   (exu_gpr_write_enable_word[1]),
        .o_wrb_gpr_write_enable_DH   (exu_gpr_write_enable_high[2]),
        .o_wrb_gpr_write_enable_DI   (exu_gpr_write_enable_word[7]),
        .o_wrb_gpr_write_enable_DL   (exu_gpr_write_enable_low[2]),
        .o_wrb_gpr_write_enable_DX   (exu_gpr_write_enable_word[2]),
        .o_wrb_gpr_write_enable_EAX  (exu_gpr_write_enable_dword[0]),
        .o_wrb_gpr_write_enable_EBP  (exu_gpr_write_enable_dword[5]),
        .o_wrb_gpr_write_enable_EBX  (exu_gpr_write_enable_dword[3]),
        .o_wrb_gpr_write_enable_ECX  (exu_gpr_write_enable_dword[1]),
        .o_wrb_gpr_write_enable_EDI  (exu_gpr_write_enable_dword[7]),
        .o_wrb_gpr_write_enable_EDX  (exu_gpr_write_enable_dword[2]),
        .o_wrb_gpr_write_enable_ESI  (exu_gpr_write_enable_dword[6]),
        .o_wrb_gpr_write_enable_SI   (exu_gpr_write_enable_word[6]),
        .o_wrb_gpr_write_enable_SP   (exu_gpr_write_enable_word[4]),
        .o_pipe_hlt                  (pipe_pipe_hlt),
        .o_pipe_mem_addr             (pipe_pipe_mem_addr),
        .o_pipe_mem_valid            (pipe_pipe_mem_valid),
        .o_pipe_mem_wdata            (pipe_pipe_mem_wdata),
        .o_pipe_mem_we               (pipe_pipe_mem_we),
        .o_slu_bus_addr              (pipe_slu_bus_addr),
        .o_slu_bus_valid             (pipe_slu_bus_valid),
        .o_slu_bus_wdata             (pipe_slu_bus_wdata),
        .o_slu_bus_we                (pipe_slu_bus_we),
        .o_slu_busy                  (pipe_slu_busy),
        .o_slu_idu_busy              (pipe_slu_idu_busy),
        .o_slu_far_ret_esp_we        (pipe_slu_far_ret_esp_we),
        .o_slu_far_ret_new_esp_r     (pipe_slu_far_ret_new_esp_r),
        .o_slu_ip_write_data         (pipe_slu_ip_write_data),
        .o_slu_ip_write_enable       (pipe_slu_ip_write_enable),
        .o_slu_seg_gp_fault          (pipe_slu_seg_gp_fault),
        .o_slu_seg_np_fault          (pipe_slu_seg_np_fault),
        .o_slu_seg_ss_fault          (pipe_slu_seg_ss_fault),
        .o_slu_seg_write_descriptor  (pipe_slu_seg_write_descriptor),
        .o_slu_seg_write_enable      (pipe_slu_seg_write_enable),
        .o_slu_seg_write_index       (pipe_slu_seg_write_index),
        .o_slu_seg_write_selector    (pipe_slu_seg_write_selector),
        .o_v86_trap_gp               (pipe_v86_trap_gp),
        .o_x87_nm                    (pipe_x87_nm),
        .o_x87_pending               (pipe_x87_pending),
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
        .clk                         (clk),
        .rst_n                       (rst_n)
    );

    assign pipe_branch_taken = pipe_wbu_ip_enable & ~pipe_eiu_ip_valid;

    eiu_pipeline u_eiu_pipeline (
        .i_exu_exc_br_valid             (pipe_exu_exc_br_valid),
        .i_exu_exc_de_valid             (pipe_exu_exc_de_valid),
        .i_exu_exc_gp_valid             (pipe_exu_exc_gp_valid),
        .i_exu_exc_ud_valid             (pipe_exu_exc_ud_valid),
        .i_exu_flags_enable             (pipe_exu_flags_enable),
        .i_exu_gpr_esp_we               (pipe_exu_gpr_esp_we),
        .i_exu_ip_data                  (pipe_exu_ip_data),
        .i_exu_iret_valid               (pipe_exu_iret_valid),
        .i_exu_mem_valid                (pipe_exu_mem_valid),
        .i_exu_mem_we                   (pipe_exu_mem_we),
        .i_exu_software_int_eip         (pipe_exu_software_int_eip),
        .i_exu_software_int_valid       (pipe_exu_software_int_valid),
        .i_exu_software_int_vector      (pipe_exu_software_int_vector),
        .i_exu_valid                    (pipe_exu_valid),
        .i_af                           (AF),
        .i_cf                           (CF),
        .i_cpl                          (cpl),
        .i_data_data_read               (core_data_data_read),
        .i_data_ready                   (core_data_ready),
        .i_df                           (DF),
        .i_gpr_esp                      (gpr_read_data[4]),
        .i_idtr_base                    (IDTR_base),
        .i_idtr_limit                   (IDTR_limit),
        .i_if_flag                      (IF),
        .i_ifu_mmu_fault_present        (ifu_mmu_fault_present),
        .i_ifu_mmu_segment_fault        (ifu_mmu_segment_fault),
        .i_ifu_mmu_segment_not_present  (ifu_mmu_segment_not_present),
        .i_ifu_mmu_stack_segment_fault  (ifu_mmu_stack_segment_fault),
        .i_inta_vector                  (i_inta_vector),
        .i_intr                         (i_intr),
        .i_iopl                         (iOPL),
        .i_lsu_mmu_fault_linear_address (lsu_mmu_fault_linear_address),
        .i_lsu_mmu_fault_present        (lsu_mmu_fault_present),
        .i_lsu_mmu_page_fault           (lsu_mmu_page_fault),
        .i_lsu_mmu_segment_fault        (lsu_mmu_segment_fault),
        .i_lsu_mmu_segment_not_present  (lsu_mmu_segment_not_present),
        .i_lsu_mmu_stack_segment_fault  (lsu_mmu_stack_segment_fault),
        .i_nmi                          (i_nmi),
        .i_of                           (OF),
        .i_pf                           (PF),
        .i_protected_mode               (PE),
        .i_segment_descriptor           (descriptor_cache),
        .i_segment_selector             (segment_selector),
        .i_sf                           (SF),
        .i_tss_base                     (tr_base),
        .i_vm                           (VM),
        .i_zf                           (ZF),
        .i_ifu_dec_error                (pipe_ifu_dec_error),
        .i_ifu_fault_linear             (pipe_ifu_fault_linear),
        .i_ifu_page_fault               (pipe_ifu_page_fault),
        .i_mem_busy                     (pipe_mem_busy),
        .i_mmx_nm                       (pipe_mmx_nm),
        .i_mmx_ud                       (pipe_mmx_ud),
        .i_multicycle_stall             (pipe_multicycle_stall),
        .i_reg_uop                      (pipe_reg_uop),
        .i_slu_busy                     (pipe_slu_busy),
        .i_slu_seg_gp_fault             (pipe_slu_seg_gp_fault),
        .i_slu_seg_np_fault             (pipe_slu_seg_np_fault),
        .i_slu_seg_ss_fault             (pipe_slu_seg_ss_fault),
        .i_stall_exu                    (pipe_stall_exu),
        .i_v86_trap_gp                  (pipe_v86_trap_gp),
        .i_wbu_ip_data                  (pipe_wbu_ip_data),
        .i_wbu_ip_enable                (pipe_wbu_ip_enable),
        .i_x87_nm                       (pipe_x87_nm),
        .i_x87_pending                  (pipe_x87_pending),
        .o_eflags_if_cleared            (pipe_eflags_if_cleared),
        .o_eiu_clear_if                 (pipe_eiu_clear_if),
        .o_eiu_cs_selector              (pipe_eiu_cs_selector),
        .o_eiu_cs_valid                 (pipe_eiu_cs_valid),
        .o_eiu_eflags_data              (pipe_eiu_eflags_data),
        .o_eiu_eflags_we                (pipe_eiu_eflags_we),
        .o_eiu_esp_data                 (pipe_eiu_esp_data),
        .o_eiu_esp_we                   (pipe_eiu_esp_we),
        .o_eiu_flush                    (pipe_eiu_flush),
        .o_eiu_ip_valid                 (pipe_eiu_ip_valid),
        .o_eiu_mem_addr                 (pipe_eiu_mem_addr),
        .o_eiu_mem_size                 (pipe_eiu_mem_size),
        .o_eiu_mem_valid                (pipe_eiu_mem_valid),
        .o_eiu_mem_wdata                (pipe_eiu_mem_wdata),
        .o_eiu_mem_we                   (pipe_eiu_mem_we),
        .o_eiu_new_eip                  (pipe_eiu_new_eip),
        .o_idu_busy                     (pipe_idu_busy),
        .o_inta                         (o_inta),
        .o_page_fault_event             (pipe_page_fault_event),
        .o_pf_cr2_addr                  (pipe_pf_cr2_addr),
        .clk                            (clk),
        .rst_n                          (rst_n)
    );

    pipeline_bus_arbiter u_pipeline_bus_arbiter (
        .i_eiu_mem_addr      (pipe_eiu_mem_addr),
        .i_eiu_mem_size      (pipe_eiu_mem_size),
        .i_eiu_mem_valid     (pipe_eiu_mem_valid),
        .i_eiu_mem_wdata     (pipe_eiu_mem_wdata),
        .i_eiu_mem_we        (pipe_eiu_mem_we),
        .i_exu_data_io       (pipe_exu_data_io),
        .i_exu_mem_size      (pipe_exu_mem_size),
        .i_data_ready        (core_data_ready),
        .i_idu_busy          (pipe_idu_busy),
        .i_pipe_mem_addr     (pipe_pipe_mem_addr),
        .i_pipe_mem_valid    (pipe_pipe_mem_valid),
        .i_pipe_mem_wdata    (pipe_pipe_mem_wdata),
        .i_pipe_mem_we       (pipe_pipe_mem_we),
        .i_slu_bus_addr      (pipe_slu_bus_addr),
        .i_slu_bus_valid     (pipe_slu_bus_valid),
        .i_slu_bus_wdata     (pipe_slu_bus_wdata),
        .i_slu_bus_we        (pipe_slu_bus_we),
        .i_slu_busy          (pipe_slu_busy),
        .o_data_address      (arb_bus_addr),
        .o_data_data_write   (arb_bus_wdata),
        .o_data_io_access    (arb_bus_io),
        .o_data_size         (arb_bus_size),
        .o_data_valid        (arb_bus_valid),
        .o_data_write_enable (arb_bus_we),
        .o_pipe_mem_ready    (pipe_pipe_mem_ready)
    );

    // Interrupt delivery and segment walks may write while handling a fault.
    wire logic exu_write_kill = pipe_page_fault_event | pipe_ifu_dec_error | pipe_v86_trap_gp |
                            pipe_x87_nm | pipe_x87_pending | pipe_mmx_ud | pipe_mmx_nm | pipe_exu_exc_ud_valid |
                            pipe_exu_exc_de_valid | pipe_exu_exc_gp_valid |
                            pipe_exu_exc_br_valid | pipe_slu_seg_gp_fault |
                            pipe_slu_seg_np_fault | pipe_slu_seg_ss_fault;

    wbu_pipeline u_wbu_pipeline (
        .i_gpr_write_enable_dword             (exu_gpr_write_enable_dword),
        .o_gpr_write_enable_dword             (gpr_write_enable_dword),
        .i_gpr_write_data_dword               (exu_gpr_write_data_dword),
        .o_gpr_write_data_dword               (gpr_write_data_dword),
        .i_gpr_write_enable_word              (exu_gpr_write_enable_word),
        .o_gpr_write_enable_word              (gpr_write_enable_word),
        .i_gpr_write_data_word                (exu_gpr_write_data_word),
        .o_gpr_write_data_word                (gpr_write_data_word),
        .i_gpr_write_enable_low               (exu_gpr_write_enable_low),
        .o_gpr_write_enable_low               (gpr_write_enable_low),
        .i_gpr_write_data_low                 (exu_gpr_write_data_low),
        .o_gpr_write_data_low                 (gpr_write_data_low),
        .i_gpr_write_enable_high              (exu_gpr_write_enable_high),
        .o_gpr_write_enable_high              (gpr_write_enable_high),
        .i_gpr_write_data_high                (exu_gpr_write_data_high),
        .o_gpr_write_data_high                (gpr_write_data_high),
        .i_sr_msr_write_valid                 (sr_msr_write_valid),
        .o_sr_msr_write_valid                 (commit_sr_msr_write_valid),
        .i_sr_msr_address                     (sr_msr_address),
        .o_sr_msr_address                     (commit_sr_msr_address),
        .i_sr_msr_wdata                       (sr_msr_wdata),
        .o_sr_msr_wdata                       (commit_sr_msr_wdata),
        .i_sr_ldt_we                          (sr_ldt_we),
        .o_sr_ldt_we                          (commit_sr_ldt_we),
        .i_sr_ldt_wdata                       (sr_ldt_wdata),
        .o_sr_ldt_wdata                       (commit_sr_ldt_wdata),
        .i_sr_tr_sel_we                       (sr_tr_sel_we),
        .o_sr_tr_sel_we                       (commit_sr_tr_sel_we),
        .i_sr_tr_sel_wdata                    (sr_tr_sel_wdata),
        .o_sr_tr_sel_wdata                    (commit_sr_tr_sel_wdata),
        .i_sr_dr_we                           (sr_dr_we),
        .o_sr_dr_we                           (commit_sr_dr_we),
        .i_sr_dr_widx                         (sr_dr_widx),
        .o_sr_dr_widx                         (commit_sr_dr_widx),
        .i_sr_dr_wdata                        (sr_dr_wdata),
        .o_sr_dr_wdata                        (commit_sr_dr_wdata),
        .i_sr_testreg_we                      (sr_testreg_we),
        .o_sr_testreg_we                      (commit_sr_testreg_we),
        .i_sr_testreg_widx                    (sr_testreg_widx),
        .o_sr_testreg_widx                    (commit_sr_testreg_widx),
        .i_sr_testreg_wdata                   (sr_testreg_wdata),
        .o_sr_testreg_wdata                   (commit_sr_testreg_wdata),
        .i_fpu_st_we                          (pipe_fpu_st_we),
        .o_fpu_st_we                          (commit_fpu_st_we),
        .i_fpu_st_wdata                       (pipe_fpu_st_wdata),
        .o_fpu_st_wdata                       (commit_fpu_st_wdata),
        .i_fpu_fcw_we                         (pipe_fpu_fcw_we),
        .o_fpu_fcw_we                         (commit_fpu_fcw_we),
        .i_fpu_fcw_wdata                      (pipe_fpu_fcw_wdata),
        .o_fpu_fcw_wdata                      (commit_fpu_fcw_wdata),
        .i_fpu_fsw_we                         (pipe_fpu_fsw_we),
        .o_fpu_fsw_we                         (commit_fpu_fsw_we),
        .i_fpu_fsw_wdata                      (pipe_fpu_fsw_wdata),
        .o_fpu_fsw_wdata                      (commit_fpu_fsw_wdata),
        .i_fast_seg_valid                     (fast_seg_valid),
        .i_fast_seg_cs_selector               (fast_seg_cs_selector),
        .i_fast_seg_ss_selector               (fast_seg_ss_selector),
        .i_fast_seg_cs_descriptor             (fast_seg_cs_descriptor),
        .i_fast_seg_ss_descriptor             (fast_seg_ss_descriptor),
        .o_cs_selector                        (commit_cs_selector),
        .o_cs_descriptor                      (commit_cs_descriptor),
        .o_ss_selector                        (commit_ss_selector),
        .o_ss_descriptor                      (commit_ss_descriptor),
        .i_exu_write_kill                     (exu_write_kill),
        .i_bus_exception_delivery             (pipe_slu_busy | pipe_idu_busy),
        .i_bus_valid                          (arb_bus_valid),
        .o_bus_valid                          (o_data_valid),
        .i_bus_we                             (arb_bus_we),
        .o_bus_we                             (o_data_write_enable),
        .i_bus_addr                           (arb_bus_addr),
        .o_bus_addr                           (o_data_address),
        .i_bus_wdata                          (arb_bus_wdata),
        .o_bus_wdata                          (o_data_data_write),
        .i_bus_io                             (arb_bus_io),
        .o_bus_io                             (o_data_io_access),
        .i_bus_size                           (arb_bus_size),
        .o_bus_size                           (o_data_size),
        .i_eflags_if_cleared                  (pipe_eflags_if_cleared),
        .i_eiu_clear_if                       (pipe_eiu_clear_if),
        .i_eiu_cs_selector                    (pipe_eiu_cs_selector),
        .i_eiu_cs_valid                       (pipe_eiu_cs_valid),
        .i_eiu_eflags_data                    (pipe_eiu_eflags_data),
        .i_eiu_eflags_we                      (pipe_eiu_eflags_we),
        .i_eiu_esp_data                       (pipe_eiu_esp_data),
        .i_eiu_esp_we                         (pipe_eiu_esp_we),
        .i_eiu_ip_valid                       (pipe_eiu_ip_valid),
        .i_eiu_new_eip                        (pipe_eiu_new_eip),
        .i_exu_cr_data                        (pipe_exu_cr_data),
        .i_exu_cr_index                       (pipe_exu_cr_index),
        .i_exu_cr_we                          (pipe_exu_cr_we),
        .i_exu_flags_data                     (pipe_exu_flags_data),
        .i_exu_flags_enable                   (pipe_exu_flags_enable),
        .i_exu_gdtr_base                      (pipe_exu_gdtr_base),
        .i_exu_gdtr_limit                     (pipe_exu_gdtr_limit),
        .i_exu_gdtr_we                        (pipe_exu_gdtr_we),
        .i_exu_gpr_esp_data                   (pipe_exu_gpr_esp_data),
        .i_exu_gpr_esp_we                     (pipe_exu_gpr_esp_we),
        .i_exu_idtr_base                      (pipe_exu_idtr_base),
        .i_exu_idtr_limit                     (pipe_exu_idtr_limit),
        .i_exu_idtr_we                        (pipe_exu_idtr_we),
        .i_exu_ip_data                        (pipe_exu_ip_data),
        .i_exu_ip_enable                      (pipe_exu_ip_enable),
        .i_exu_mem_addr                       (pipe_exu_mem_addr),
        .i_exu_mem_valid                      (pipe_exu_mem_valid),
        .i_exu_mem_wdata                      (pipe_exu_mem_wdata),
        .i_exu_mem_we                         (pipe_exu_mem_we),
        .i_exu_seg_cs                         (pipe_exu_seg_cs),
        .i_exu_seg_descriptor                 (pipe_exu_seg_descriptor),
        .i_exu_seg_ds                         (pipe_exu_seg_ds),
        .i_exu_seg_es                         (pipe_exu_seg_es),
        .i_exu_seg_fs                         (pipe_exu_seg_fs),
        .i_exu_seg_gs                         (pipe_exu_seg_gs),
        .i_exu_seg_selector                   (pipe_exu_seg_selector),
        .i_exu_seg_ss                         (pipe_exu_seg_ss),
        .i_exu_valid                          (pipe_exu_valid),
        .i_protected_mode                     (PE),
        .i_page_fault_event                   (pipe_page_fault_event),
        .i_pf_cr2_addr                        (pipe_pf_cr2_addr),
        .i_slu_far_ret_esp_we                 (pipe_slu_far_ret_esp_we),
        .i_slu_far_ret_new_esp_r              (pipe_slu_far_ret_new_esp_r),
        .i_slu_ip_write_data                  (pipe_slu_ip_write_data),
        .i_slu_ip_write_enable                (pipe_slu_ip_write_enable),
        .i_slu_seg_write_descriptor           (pipe_slu_seg_write_descriptor),
        .i_slu_seg_write_enable               (pipe_slu_seg_write_enable),
        .i_slu_seg_write_index                (pipe_slu_seg_write_index),
        .i_slu_seg_write_selector             (pipe_slu_seg_write_selector),
        .o_wrb_FLAGS_write_data               (wrb_FLAGS_write_data),
        .o_wrb_FLAGS_write_enable             (wrb_FLAGS_write_enable),
        .o_wrb_IP_write_data                  (wrb_IP_write_data),
        .o_wrb_IP_write_enable                (wrb_IP_write_enable),
        .o_wrb_cr0_write_enable               (wrb_cr0_write_enable),
        .o_wrb_cr2_write_enable               (wrb_cr2_write_enable),
        .o_wrb_cr3_write_enable               (wrb_cr3_write_enable),
        .o_wrb_cr4_write_enable               (wrb_cr4_write_enable),
        .o_wrb_cr_write_data                  (wrb_cr_write_data),
        .o_wrb_cr2_write_data                 (wrb_cr2_write_data),
        .o_wrb_gdtr_write_base                (wrb_gdtr_write_data_base),
        .o_wrb_gdtr_write_enable              (wrb_gdtr_write_enable),
        .o_wrb_gdtr_write_limit               (wrb_gdtr_write_data_limit),
        .o_wrb_gpr_write_data_ESP             (),
        .o_wrb_gpr_write_enable_ESP           (),
        .o_wrb_idtr_write_base                (wrb_idtr_write_data_base),
        .o_wrb_idtr_write_enable              (wrb_idtr_write_enable),
        .o_wrb_idtr_write_limit               (wrb_idtr_write_data_limit),
        .o_wrb_seg_cs_write_enable            (wrb_seg_cs_write_enable),
        .o_wrb_seg_ds_write_enable            (wrb_seg_ds_write_enable),
        .o_wrb_seg_es_write_enable            (wrb_seg_es_write_enable),
        .o_wrb_seg_fs_write_enable            (wrb_seg_fs_write_enable),
        .o_wrb_seg_gs_write_enable            (wrb_seg_gs_write_enable),
        .o_wrb_seg_ss_write_enable            (wrb_seg_ss_write_enable),
        .o_wrb_seg_write_descriptor           (wrb_seg_write_descriptor),
        .o_wrb_seg_write_selector             (wrb_seg_write_selector),
        .o_wbu_ip_data                        (pipe_wbu_ip_data),
        .o_wbu_ip_enable                      (pipe_wbu_ip_enable),
        .clk                                  (clk),
        .rst_n                                (rst_n)
    );

    rf_x87_fpu_st0 u_rf_fpu_st0 (
        .i_write_enable (commit_fpu_st_we[0]),
        .i_write_data   (commit_fpu_st_wdata[0]),
        .o_data         (fpu_st_data[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st1 u_rf_fpu_st1 (
        .i_write_enable (commit_fpu_st_we[1]),
        .i_write_data   (commit_fpu_st_wdata[1]),
        .o_data         (fpu_st_data[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st2 u_rf_fpu_st2 (
        .i_write_enable (commit_fpu_st_we[2]),
        .i_write_data   (commit_fpu_st_wdata[2]),
        .o_data         (fpu_st_data[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st3 u_rf_fpu_st3 (
        .i_write_enable (commit_fpu_st_we[3]),
        .i_write_data   (commit_fpu_st_wdata[3]),
        .o_data         (fpu_st_data[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st4 u_rf_fpu_st4 (
        .i_write_enable (commit_fpu_st_we[4]),
        .i_write_data   (commit_fpu_st_wdata[4]),
        .o_data         (fpu_st_data[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st5 u_rf_fpu_st5 (
        .i_write_enable (commit_fpu_st_we[5]),
        .i_write_data   (commit_fpu_st_wdata[5]),
        .o_data         (fpu_st_data[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st6 u_rf_fpu_st6 (
        .i_write_enable (commit_fpu_st_we[6]),
        .i_write_data   (commit_fpu_st_wdata[6]),
        .o_data         (fpu_st_data[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st7 u_rf_fpu_st7 (
        .i_write_enable (commit_fpu_st_we[7]),
        .i_write_data   (commit_fpu_st_wdata[7]),
        .o_data         (fpu_st_data[7]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_fcw u_rf_fpu_fcw (
        .i_write_enable (commit_fpu_fcw_we),
        .i_write_data   (commit_fpu_fcw_wdata),
        .o_data         (fpu_fcw),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_fsw u_rf_fpu_fsw (
        .i_write_enable (commit_fpu_fsw_we),
        .i_write_data   (commit_fpu_fsw_wdata),
        .o_data         (fpu_fsw),
        .clk            (clk),
        .rst_n          (rst_n)
    );
    // Uncached direct CPU request adapter replacing the former cache unit.
    biu_uncached_adapter u_adapter (
        .i_code_valid        (~P_EXTERNAL_CHANNELS && o_code_valid),
        .o_code_ready        (biu_code_ready),
        .i_code_address      (o_code_address),
        .o_code_data         (biu_code_data),
        .i_data_valid        (~P_EXTERNAL_CHANNELS && o_data_valid),
        .o_data_ready        (biu_data_ready),
        .i_data_write_enable (o_data_write_enable),
        .i_data_io_access    (o_data_io_access),
        .i_data_size         (o_data_size),
        .i_data_address      (o_data_address),
        .i_data_wdata        (o_data_data_write),
        .o_data_rdata        (biu_data_read),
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
        .i_mmu_valid        (~P_EXTERNAL_CHANNELS && o_mmu_valid),
        .o_mmu_ready        (biu_mmu_ready),
        .i_mmu_address      (o_mmu_address),
        .o_mmu_data_read    (biu_mmu_data_read),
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
