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
//  File       : exu_pipeline_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-30 21:27:07 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify exu_pipeline behavior
// ----------------------------------------------------------------------------
//  Description:
//  Verify exu_pipeline behavior
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module exu_pipeline_tb;

    logic        [15: 0]                i_eiu_cs_selector;
    logic                               i_eiu_cs_valid;
    logic        [31: 0]                i_eiu_new_eip;
    logic        [ 1: 0]                i_cpl;
    logic        [31: 0]                i_cr0_data;
    logic        [31: 0]                i_cr2_data;
    logic        [31: 0]                i_cr3_data;
    logic        [31: 0]                i_cr4_data;
    logic        [31: 0]                i_data_data_read;
    logic                               i_data_ready;
    logic                               i_df;
    logic        [31: 0]                i_eip;
    logic        [15: 0]                i_fpu_fcw;
    logic        [15: 0]                i_fpu_fsw;
    logic        [79: 0]                i_fpu_st0;
    logic        [79: 0]                i_fpu_st1;
    logic        [79: 0]                i_fpu_st2;
    logic        [79: 0]                i_fpu_st3;
    logic        [79: 0]                i_fpu_st4;
    logic        [79: 0]                i_fpu_st5;
    logic        [79: 0]                i_fpu_st6;
    logic        [79: 0]                i_fpu_st7;
    logic        [31: 0]                i_gdtr_base;
    logic        [15: 0]                i_gdtr_limit;
    logic        [31: 0]                i_gpr_eax;
    logic        [31: 0]                i_gpr_ebp;
    logic        [31: 0]                i_gpr_ebx;
    logic        [31: 0]                i_gpr_ecx;
    logic        [31: 0]                i_gpr_edi;
    logic        [31: 0]                i_gpr_edx;
    logic        [31: 0]                i_gpr_esi;
    logic        [31: 0]                i_gpr_esp;
    logic        [31: 0]                i_idtr_base;
    logic        [15: 0]                i_idtr_limit;
    logic                               i_if_flag;
    logic        [ 1: 0]                i_iopl;
    logic                               i_lsu_mmu_busy;
    logic                               i_lsu_mmu_done;
    logic                               i_lsu_mmu_page_fault;
    logic        [31: 0]                i_lsu_mmu_physical_address;
    logic                               i_lsu_mmu_segment_fault;
    logic                               i_protected_mode;
    logic        [ 5: 0][63: 0]         i_segment_descriptor;
    logic        [ 5: 0][15: 0]         i_segment_selector;
    logic                               i_vm;
    logic                               i_pipe_mem_ready;
    logic                               i_reg_af;
    logic                               i_reg_cf;
    logic                               i_reg_of;
    logic                               i_reg_pf;
    logic                               i_reg_sf;
    logic        [31: 0]                i_reg_src1;
    logic        [31: 0]                i_reg_src2;
    logic        [31: 0]                i_reg_src3;
    logic                               i_reg_stage_valid;
    micro_op_t                          i_reg_uop;
    logic                               i_reg_zf;
    logic        [31: 0]                o_exu_cr_data;
    logic        [ 2: 0]                o_exu_cr_index;
    logic                               o_exu_cr_we;
    logic                               o_exu_data_io;
    logic                               o_exu_exc_br_valid;
    logic                               o_exu_exc_de_valid;
    logic                               o_exu_exc_gp_valid;
    logic                               o_exu_exc_ud_valid;
    logic        [31: 0]                o_exu_flags_data;
    logic                               o_exu_flags_enable;
    logic        [31: 0]                o_exu_gdtr_base;
    logic        [15: 0]                o_exu_gdtr_limit;
    logic                               o_exu_gdtr_we;
    logic        [31: 0]                o_exu_gpr_esp_data;
    logic                               o_exu_gpr_esp_we;
    logic        [31: 0]                o_exu_idtr_base;
    logic        [15: 0]                o_exu_idtr_limit;
    logic                               o_exu_idtr_we;
    logic                               o_exu_invlpg_cmd;
    logic        [31: 0]                o_exu_invlpg_linear;
    logic        [31: 0]                o_exu_ip_data;
    logic                               o_exu_ip_enable;
    logic                               o_exu_iret_valid;
    logic        [31: 0]                o_exu_mem_addr;
    logic        [ 1: 0]                o_exu_mem_size;
    logic                               o_exu_mem_valid;
    logic        [31: 0]                o_exu_mem_wdata;
    logic                               o_exu_mem_we;
    logic                               o_exu_seg_cs;
    logic        [63: 0]                o_exu_seg_descriptor;
    logic                               o_exu_seg_ds;
    logic                               o_exu_seg_es;
    logic                               o_exu_seg_fs;
    logic                               o_exu_seg_gs;
    logic        [15: 0]                o_exu_seg_selector;
    logic                               o_exu_seg_ss;
    logic        [31: 0]                o_exu_software_int_eip;
    logic                               o_exu_software_int_valid;
    logic        [ 7: 0]                o_exu_software_int_vector;
    logic                               o_exu_stage_ready;
    logic                               o_exu_valid;
    logic                               o_mem_busy;
    logic                               o_mmx_nm;
    logic                               o_mmx_ud;
    logic                               o_multicycle_stall;
    logic        [15: 0]                o_fast_seg_base;
    logic                               o_fast_seg_exit;
    logic                               o_fast_seg_valid;
    logic        [15: 0]                o_fpu_fcw_wdata;
    logic                               o_fpu_fcw_we;
    logic        [15: 0]                o_fpu_fsw_wdata;
    logic                               o_fpu_fsw_we;
    logic        [79: 0]                o_fpu_st0_wdata;
    logic                               o_fpu_st0_we;
    logic        [79: 0]                o_fpu_st1_wdata;
    logic                               o_fpu_st1_we;
    logic        [79: 0]                o_fpu_st2_wdata;
    logic                               o_fpu_st2_we;
    logic        [79: 0]                o_fpu_st3_wdata;
    logic                               o_fpu_st3_we;
    logic        [79: 0]                o_fpu_st4_wdata;
    logic                               o_fpu_st4_we;
    logic        [79: 0]                o_fpu_st5_wdata;
    logic                               o_fpu_st5_we;
    logic        [79: 0]                o_fpu_st6_wdata;
    logic                               o_fpu_st6_we;
    logic        [79: 0]                o_fpu_st7_wdata;
    logic                               o_fpu_st7_we;
    logic        [31: 0]                o_lsu_mmu_effective_address;
    logic                               o_lsu_mmu_is_write;
    logic        [ 2: 0]                o_lsu_mmu_segment_index;
    logic                               o_lsu_mmu_start;
    logic        [ 7: 0]                o_wrb_gpr_write_data_AH;
    logic        [ 7: 0]                o_wrb_gpr_write_data_AL;
    logic        [15: 0]                o_wrb_gpr_write_data_AX;
    logic        [ 7: 0]                o_wrb_gpr_write_data_BH;
    logic        [ 7: 0]                o_wrb_gpr_write_data_BL;
    logic        [15: 0]                o_wrb_gpr_write_data_BP;
    logic        [15: 0]                o_wrb_gpr_write_data_BX;
    logic        [ 7: 0]                o_wrb_gpr_write_data_CH;
    logic        [ 7: 0]                o_wrb_gpr_write_data_CL;
    logic        [15: 0]                o_wrb_gpr_write_data_CX;
    logic        [ 7: 0]                o_wrb_gpr_write_data_DH;
    logic        [15: 0]                o_wrb_gpr_write_data_DI;
    logic        [ 7: 0]                o_wrb_gpr_write_data_DL;
    logic        [15: 0]                o_wrb_gpr_write_data_DX;
    logic        [31: 0]                o_wrb_gpr_write_data_EAX;
    logic        [31: 0]                o_wrb_gpr_write_data_EBP;
    logic        [31: 0]                o_wrb_gpr_write_data_EBX;
    logic        [31: 0]                o_wrb_gpr_write_data_ECX;
    logic        [31: 0]                o_wrb_gpr_write_data_EDI;
    logic        [31: 0]                o_wrb_gpr_write_data_EDX;
    logic        [31: 0]                o_wrb_gpr_write_data_ESI;
    logic        [15: 0]                o_wrb_gpr_write_data_SI;
    logic        [15: 0]                o_wrb_gpr_write_data_SP;
    logic                               o_wrb_gpr_write_enable_AH;
    logic                               o_wrb_gpr_write_enable_AL;
    logic                               o_wrb_gpr_write_enable_AX;
    logic                               o_wrb_gpr_write_enable_BH;
    logic                               o_wrb_gpr_write_enable_BL;
    logic                               o_wrb_gpr_write_enable_BP;
    logic                               o_wrb_gpr_write_enable_BX;
    logic                               o_wrb_gpr_write_enable_CH;
    logic                               o_wrb_gpr_write_enable_CL;
    logic                               o_wrb_gpr_write_enable_CX;
    logic                               o_wrb_gpr_write_enable_DH;
    logic                               o_wrb_gpr_write_enable_DI;
    logic                               o_wrb_gpr_write_enable_DL;
    logic                               o_wrb_gpr_write_enable_DX;
    logic                               o_wrb_gpr_write_enable_EAX;
    logic                               o_wrb_gpr_write_enable_EBP;
    logic                               o_wrb_gpr_write_enable_EBX;
    logic                               o_wrb_gpr_write_enable_ECX;
    logic                               o_wrb_gpr_write_enable_EDI;
    logic                               o_wrb_gpr_write_enable_EDX;
    logic                               o_wrb_gpr_write_enable_ESI;
    logic                               o_wrb_gpr_write_enable_SI;
    logic                               o_wrb_gpr_write_enable_SP;
    logic                               o_pipe_hlt;
    logic        [31: 0]                o_pipe_mem_addr;
    logic                               o_pipe_mem_valid;
    logic        [31: 0]                o_pipe_mem_wdata;
    logic                               o_pipe_mem_we;
    logic        [31: 0]                o_slu_bus_addr;
    logic                               o_slu_bus_valid;
    logic        [31: 0]                o_slu_bus_wdata;
    logic                               o_slu_bus_we;
    logic                               o_slu_busy;
    logic                               o_slu_far_ret_esp_we;
    logic        [31: 0]                o_slu_far_ret_new_esp_r;
    logic        [31: 0]                o_slu_ip_write_data;
    logic                               o_slu_ip_write_enable;
    logic                               o_slu_seg_gp_fault;
    logic                               o_slu_seg_np_fault;
    logic                               o_slu_seg_ss_fault;
    logic        [63: 0]                o_slu_seg_write_descriptor;
    logic                               o_slu_seg_write_enable;
    logic        [ 2: 0]                o_slu_seg_write_index;
    logic        [15: 0]                o_slu_seg_write_selector;
    logic                               o_v86_trap_gp;
    logic                               o_x87_nm;
    logic                               o_x87_pending;
    logic                               clk;
    logic                               rst_n;

    exu_pipeline dut (
        .i_eiu_cs_selector           (i_eiu_cs_selector),
        .i_eiu_cs_valid              (i_eiu_cs_valid),
        .i_eiu_new_eip               (i_eiu_new_eip),
        .i_cpl                       (i_cpl),
        .i_cr0_data                  (i_cr0_data),
        .i_cr2_data                  (i_cr2_data),
        .i_cr3_data                  (i_cr3_data),
        .i_cr4_data                  (i_cr4_data),
        .i_data_data_read            (i_data_data_read),
        .i_data_ready                (i_data_ready),
        .i_df                        (i_df),
        .i_eip                       (i_eip),
        .i_fpu_fcw                   (i_fpu_fcw),
        .i_fpu_fsw                   (i_fpu_fsw),
        .i_fpu_st0                   (i_fpu_st0),
        .i_fpu_st1                   (i_fpu_st1),
        .i_fpu_st2                   (i_fpu_st2),
        .i_fpu_st3                   (i_fpu_st3),
        .i_fpu_st4                   (i_fpu_st4),
        .i_fpu_st5                   (i_fpu_st5),
        .i_fpu_st6                   (i_fpu_st6),
        .i_fpu_st7                   (i_fpu_st7),
        .i_gdtr_base                 (i_gdtr_base),
        .i_gdtr_limit                (i_gdtr_limit),
        .i_gpr_eax                   (i_gpr_eax),
        .i_gpr_ebp                   (i_gpr_ebp),
        .i_gpr_ebx                   (i_gpr_ebx),
        .i_gpr_ecx                   (i_gpr_ecx),
        .i_gpr_edi                   (i_gpr_edi),
        .i_gpr_edx                   (i_gpr_edx),
        .i_gpr_esi                   (i_gpr_esi),
        .i_gpr_esp                   (i_gpr_esp),
        .i_idtr_base                 (i_idtr_base),
        .i_idtr_limit                (i_idtr_limit),
        .i_if_flag                   (i_if_flag),
        .i_iopl                      (i_iopl),
        .i_lsu_mmu_busy              (i_lsu_mmu_busy),
        .i_lsu_mmu_done              (i_lsu_mmu_done),
        .i_lsu_mmu_page_fault        (i_lsu_mmu_page_fault),
        .i_lsu_mmu_physical_address  (i_lsu_mmu_physical_address),
        .i_lsu_mmu_segment_fault     (i_lsu_mmu_segment_fault),
        .i_protected_mode            (i_protected_mode),
        .i_segment_descriptor        (i_segment_descriptor),
        .i_segment_selector          (i_segment_selector),
        .i_vm                        (i_vm),
        .i_pipe_mem_ready            (i_pipe_mem_ready),
        .i_reg_af                    (i_reg_af),
        .i_reg_cf                    (i_reg_cf),
        .i_reg_of                    (i_reg_of),
        .i_reg_pf                    (i_reg_pf),
        .i_reg_sf                    (i_reg_sf),
        .i_reg_src1                  (i_reg_src1),
        .i_reg_src2                  (i_reg_src2),
        .i_reg_src3                  (i_reg_src3),
        .i_reg_stage_valid           (i_reg_stage_valid),
        .i_reg_uop                   (i_reg_uop),
        .i_reg_zf                    (i_reg_zf),
        .o_exu_cr_data               (o_exu_cr_data),
        .o_exu_cr_index              (o_exu_cr_index),
        .o_exu_cr_we                 (o_exu_cr_we),
        .o_exu_data_io               (o_exu_data_io),
        .o_exu_exc_br_valid          (o_exu_exc_br_valid),
        .o_exu_exc_de_valid          (o_exu_exc_de_valid),
        .o_exu_exc_gp_valid          (o_exu_exc_gp_valid),
        .o_exu_exc_ud_valid          (o_exu_exc_ud_valid),
        .o_exu_flags_data            (o_exu_flags_data),
        .o_exu_flags_enable          (o_exu_flags_enable),
        .o_exu_gdtr_base             (o_exu_gdtr_base),
        .o_exu_gdtr_limit            (o_exu_gdtr_limit),
        .o_exu_gdtr_we               (o_exu_gdtr_we),
        .o_exu_gpr_esp_data          (o_exu_gpr_esp_data),
        .o_exu_gpr_esp_we            (o_exu_gpr_esp_we),
        .o_exu_idtr_base             (o_exu_idtr_base),
        .o_exu_idtr_limit            (o_exu_idtr_limit),
        .o_exu_idtr_we               (o_exu_idtr_we),
        .o_exu_invlpg_cmd            (o_exu_invlpg_cmd),
        .o_exu_invlpg_linear         (o_exu_invlpg_linear),
        .o_exu_ip_data               (o_exu_ip_data),
        .o_exu_ip_enable             (o_exu_ip_enable),
        .o_exu_iret_valid            (o_exu_iret_valid),
        .o_exu_mem_addr              (o_exu_mem_addr),
        .o_exu_mem_size              (o_exu_mem_size),
        .o_exu_mem_valid             (o_exu_mem_valid),
        .o_exu_mem_wdata             (o_exu_mem_wdata),
        .o_exu_mem_we                (o_exu_mem_we),
        .o_exu_seg_cs                (o_exu_seg_cs),
        .o_exu_seg_descriptor        (o_exu_seg_descriptor),
        .o_exu_seg_ds                (o_exu_seg_ds),
        .o_exu_seg_es                (o_exu_seg_es),
        .o_exu_seg_fs                (o_exu_seg_fs),
        .o_exu_seg_gs                (o_exu_seg_gs),
        .o_exu_seg_selector          (o_exu_seg_selector),
        .o_exu_seg_ss                (o_exu_seg_ss),
        .o_exu_software_int_eip      (o_exu_software_int_eip),
        .o_exu_software_int_valid    (o_exu_software_int_valid),
        .o_exu_software_int_vector   (o_exu_software_int_vector),
        .o_exu_stage_ready           (o_exu_stage_ready),
        .o_exu_valid                 (o_exu_valid),
        .o_mem_busy                  (o_mem_busy),
        .o_mmx_nm                    (o_mmx_nm),
        .o_mmx_ud                    (o_mmx_ud),
        .o_multicycle_stall          (o_multicycle_stall),
        .o_fast_seg_base             (o_fast_seg_base),
        .o_fast_seg_exit             (o_fast_seg_exit),
        .o_fast_seg_valid            (o_fast_seg_valid),
        .o_fpu_fcw_wdata             (o_fpu_fcw_wdata),
        .o_fpu_fcw_we                (o_fpu_fcw_we),
        .o_fpu_fsw_wdata             (o_fpu_fsw_wdata),
        .o_fpu_fsw_we                (o_fpu_fsw_we),
        .o_fpu_st0_wdata             (o_fpu_st0_wdata),
        .o_fpu_st0_we                (o_fpu_st0_we),
        .o_fpu_st1_wdata             (o_fpu_st1_wdata),
        .o_fpu_st1_we                (o_fpu_st1_we),
        .o_fpu_st2_wdata             (o_fpu_st2_wdata),
        .o_fpu_st2_we                (o_fpu_st2_we),
        .o_fpu_st3_wdata             (o_fpu_st3_wdata),
        .o_fpu_st3_we                (o_fpu_st3_we),
        .o_fpu_st4_wdata             (o_fpu_st4_wdata),
        .o_fpu_st4_we                (o_fpu_st4_we),
        .o_fpu_st5_wdata             (o_fpu_st5_wdata),
        .o_fpu_st5_we                (o_fpu_st5_we),
        .o_fpu_st6_wdata             (o_fpu_st6_wdata),
        .o_fpu_st6_we                (o_fpu_st6_we),
        .o_fpu_st7_wdata             (o_fpu_st7_wdata),
        .o_fpu_st7_we                (o_fpu_st7_we),
        .o_lsu_mmu_effective_address (o_lsu_mmu_effective_address),
        .o_lsu_mmu_is_write          (o_lsu_mmu_is_write),
        .o_lsu_mmu_segment_index     (o_lsu_mmu_segment_index),
        .o_lsu_mmu_start             (o_lsu_mmu_start),
        .o_wrb_gpr_write_data_AH     (o_wrb_gpr_write_data_AH),
        .o_wrb_gpr_write_data_AL     (o_wrb_gpr_write_data_AL),
        .o_wrb_gpr_write_data_AX     (o_wrb_gpr_write_data_AX),
        .o_wrb_gpr_write_data_BH     (o_wrb_gpr_write_data_BH),
        .o_wrb_gpr_write_data_BL     (o_wrb_gpr_write_data_BL),
        .o_wrb_gpr_write_data_BP     (o_wrb_gpr_write_data_BP),
        .o_wrb_gpr_write_data_BX     (o_wrb_gpr_write_data_BX),
        .o_wrb_gpr_write_data_CH     (o_wrb_gpr_write_data_CH),
        .o_wrb_gpr_write_data_CL     (o_wrb_gpr_write_data_CL),
        .o_wrb_gpr_write_data_CX     (o_wrb_gpr_write_data_CX),
        .o_wrb_gpr_write_data_DH     (o_wrb_gpr_write_data_DH),
        .o_wrb_gpr_write_data_DI     (o_wrb_gpr_write_data_DI),
        .o_wrb_gpr_write_data_DL     (o_wrb_gpr_write_data_DL),
        .o_wrb_gpr_write_data_DX     (o_wrb_gpr_write_data_DX),
        .o_wrb_gpr_write_data_EAX    (o_wrb_gpr_write_data_EAX),
        .o_wrb_gpr_write_data_EBP    (o_wrb_gpr_write_data_EBP),
        .o_wrb_gpr_write_data_EBX    (o_wrb_gpr_write_data_EBX),
        .o_wrb_gpr_write_data_ECX    (o_wrb_gpr_write_data_ECX),
        .o_wrb_gpr_write_data_EDI    (o_wrb_gpr_write_data_EDI),
        .o_wrb_gpr_write_data_EDX    (o_wrb_gpr_write_data_EDX),
        .o_wrb_gpr_write_data_ESI    (o_wrb_gpr_write_data_ESI),
        .o_wrb_gpr_write_data_SI     (o_wrb_gpr_write_data_SI),
        .o_wrb_gpr_write_data_SP     (o_wrb_gpr_write_data_SP),
        .o_wrb_gpr_write_enable_AH   (o_wrb_gpr_write_enable_AH),
        .o_wrb_gpr_write_enable_AL   (o_wrb_gpr_write_enable_AL),
        .o_wrb_gpr_write_enable_AX   (o_wrb_gpr_write_enable_AX),
        .o_wrb_gpr_write_enable_BH   (o_wrb_gpr_write_enable_BH),
        .o_wrb_gpr_write_enable_BL   (o_wrb_gpr_write_enable_BL),
        .o_wrb_gpr_write_enable_BP   (o_wrb_gpr_write_enable_BP),
        .o_wrb_gpr_write_enable_BX   (o_wrb_gpr_write_enable_BX),
        .o_wrb_gpr_write_enable_CH   (o_wrb_gpr_write_enable_CH),
        .o_wrb_gpr_write_enable_CL   (o_wrb_gpr_write_enable_CL),
        .o_wrb_gpr_write_enable_CX   (o_wrb_gpr_write_enable_CX),
        .o_wrb_gpr_write_enable_DH   (o_wrb_gpr_write_enable_DH),
        .o_wrb_gpr_write_enable_DI   (o_wrb_gpr_write_enable_DI),
        .o_wrb_gpr_write_enable_DL   (o_wrb_gpr_write_enable_DL),
        .o_wrb_gpr_write_enable_DX   (o_wrb_gpr_write_enable_DX),
        .o_wrb_gpr_write_enable_EAX  (o_wrb_gpr_write_enable_EAX),
        .o_wrb_gpr_write_enable_EBP  (o_wrb_gpr_write_enable_EBP),
        .o_wrb_gpr_write_enable_EBX  (o_wrb_gpr_write_enable_EBX),
        .o_wrb_gpr_write_enable_ECX  (o_wrb_gpr_write_enable_ECX),
        .o_wrb_gpr_write_enable_EDI  (o_wrb_gpr_write_enable_EDI),
        .o_wrb_gpr_write_enable_EDX  (o_wrb_gpr_write_enable_EDX),
        .o_wrb_gpr_write_enable_ESI  (o_wrb_gpr_write_enable_ESI),
        .o_wrb_gpr_write_enable_SI   (o_wrb_gpr_write_enable_SI),
        .o_wrb_gpr_write_enable_SP   (o_wrb_gpr_write_enable_SP),
        .o_pipe_hlt                  (o_pipe_hlt),
        .o_pipe_mem_addr             (o_pipe_mem_addr),
        .o_pipe_mem_valid            (o_pipe_mem_valid),
        .o_pipe_mem_wdata            (o_pipe_mem_wdata),
        .o_pipe_mem_we               (o_pipe_mem_we),
        .o_slu_bus_addr              (o_slu_bus_addr),
        .o_slu_bus_valid             (o_slu_bus_valid),
        .o_slu_bus_wdata             (o_slu_bus_wdata),
        .o_slu_bus_we                (o_slu_bus_we),
        .o_slu_busy                  (o_slu_busy),
        .o_slu_idu_busy              (),
        .o_slu_far_ret_esp_we        (o_slu_far_ret_esp_we),
        .o_slu_far_ret_new_esp_r     (o_slu_far_ret_new_esp_r),
        .o_slu_ip_write_data         (o_slu_ip_write_data),
        .o_slu_ip_write_enable       (o_slu_ip_write_enable),
        .o_slu_seg_gp_fault          (o_slu_seg_gp_fault),
        .o_slu_seg_np_fault          (o_slu_seg_np_fault),
        .o_slu_seg_ss_fault          (o_slu_seg_ss_fault),
        .o_slu_seg_write_descriptor  (o_slu_seg_write_descriptor),
        .o_slu_seg_write_enable      (o_slu_seg_write_enable),
        .o_slu_seg_write_index       (o_slu_seg_write_index),
        .o_slu_seg_write_selector    (o_slu_seg_write_selector),
        .o_v86_trap_gp               (o_v86_trap_gp),
        .o_x87_nm                    (o_x87_nm),
        .o_x87_pending               (o_x87_pending),
        .i_sr_msr_tsc                 ('0),
        .i_sr_msr_pmc                 ('0),
        .i_sr_msr_event_select        ('0),
        .i_sr_msr_sysenter_cs         ('0),
        .i_sr_msr_sysenter_esp        ('0),
        .i_sr_msr_sysenter_eip        ('0),
        .i_sr_msr_pat                 ('0),
        .i_sr_msr_mtrrdef             ('0),
        .i_sr_msr_mtrr_base           ('0),
        .i_sr_msr_mtrr_mask           ('0),
        .i_sr_ldt_selector            ('0),
        .i_sr_tr_selector             ('0),
        .i_sr_dr_data                 ('0),
        .i_sr_testreg_data            ('0),
        .o_sr_msr_write_valid         (),
        .o_sr_msr_address             (),
        .o_sr_msr_wdata               (),
        .o_sr_pmc_user                (),
        .o_sr_ldt_we                  (),
        .o_sr_ldt_wdata               (),
        .o_sr_tr_sel_we               (),
        .o_sr_tr_sel_wdata            (),
        .o_sr_dr_we                   (),
        .o_sr_dr_widx                 (),
        .o_sr_dr_wdata                (),
        .o_sr_testreg_we              (),
        .o_sr_testreg_widx            (),
        .o_sr_testreg_wdata           (),
        .clk                         (clk),
        .rst_n                       (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        i_eiu_cs_selector = '0;
        i_eiu_cs_valid = '0;
        i_eiu_new_eip = '0;
        i_cpl = '0;
        i_cr0_data = '0;
        i_cr2_data = '0;
        i_cr3_data = '0;
        i_cr4_data = '0;
        i_data_data_read = '0;
        i_data_ready = '0;
        i_df = '0;
        i_eip = '0;
        i_fpu_fcw = '0;
        i_fpu_fsw = '0;
        i_fpu_st0 = '0;
        i_fpu_st1 = '0;
        i_fpu_st2 = '0;
        i_fpu_st3 = '0;
        i_fpu_st4 = '0;
        i_fpu_st5 = '0;
        i_fpu_st6 = '0;
        i_fpu_st7 = '0;
        i_gdtr_base = '0;
        i_gdtr_limit = '0;
        i_gpr_eax = '0;
        i_gpr_ebp = '0;
        i_gpr_ebx = '0;
        i_gpr_ecx = '0;
        i_gpr_edi = '0;
        i_gpr_edx = '0;
        i_gpr_esi = '0;
        i_gpr_esp = '0;
        i_idtr_base = '0;
        i_idtr_limit = '0;
        i_if_flag = '0;
        i_iopl = '0;
        i_lsu_mmu_busy = '0;
        i_lsu_mmu_done = '0;
        i_lsu_mmu_page_fault = '0;
        i_lsu_mmu_physical_address = '0;
        i_lsu_mmu_segment_fault = '0;
        i_protected_mode = '0;
        i_segment_descriptor = '0;
        i_segment_selector = '0;
        i_vm = '0;
        i_pipe_mem_ready = '0;
        i_reg_af = '0;
        i_reg_cf = '0;
        i_reg_of = '0;
        i_reg_pf = '0;
        i_reg_sf = '0;
        i_reg_src1 = '0;
        i_reg_src2 = '0;
        i_reg_src3 = '0;
        i_reg_stage_valid = '0;
        i_reg_uop = '0;
        i_reg_zf = '0;
        rst_n = '0;
        repeat (2) @(negedge clk);
        #1;
        rst_n = 1'b1;
        i_reg_stage_valid = 1'b1;
        i_reg_uop.uop_opcode = `UOP_NOP;
        #1;
        if (!o_exu_valid || o_lsu_mmu_start)
            $fatal(1, "FAIL NOP execution");
        i_reg_uop.uop_opcode = `UOP_X87;
        i_cr0_data[3] = 1'b1;
        #1;
        if (!o_x87_nm || o_exu_valid)
            $fatal(1, "FAIL execution permission routing");
        i_reg_stage_valid = 1'b0;
        #1;
        if (o_exu_valid || o_x87_nm)
            $fatal(1, "FAIL invalid stage");
        $display("PASS exu_pipeline_tb");
        $finish;
    end

endmodule
