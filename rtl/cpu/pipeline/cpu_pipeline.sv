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
//  File       : cpu_pipeline.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Integrated six-stage IFU/DEC/UOP/REG/EXU/WBU pipeline with exception and
//  interrupt unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_ifu_mmu_ready, i_ifu_mmu_physical_address,
//  i_ifu_mmu_segment_fault, i_ifu_mmu_segment_not_present,
//  i_ifu_mmu_stack_segment_fault, i_ifu_mmu_page_fault,
//  i_ifu_mmu_fault_present, among others.
//
//  The output interface includes o_ifu_mmu_valid, o_ifu_mmu_effective_address,
//  o_lsu_mmu_start, o_lsu_mmu_is_write, o_lsu_mmu_effective_address,
//  o_lsu_mmu_segment_index, o_tlb_invlpg_cmd, among others.
//
//  Continuous assignments include pipe_flush = pipe_flush_ctrl | eiu_flush;
//  mem_stall = mem_busy | multicycle_stall | (i_lsu_mmu_busy & ~exu_data_io) |
//  idu_busy; reg_stage_ready = exu_stage_ready & ~stall_exu; dec_reg_ready =
//  reg_stage_ready & ~stall_reg; branch_taken = wbu_ip_enable & ~eiu_ip_valid.
//
//  The module instantiates pipeline_controller (u_pipe_ctrl), ifu (u_ifu),
//  dec_uop (u_dec_uop), uop_to_exu (u_uop_to_exu), reg_read (u_reg_read),
//  reg_exu_pipeline_reg (u_reg_exu_pipeline_reg), exu_pipeline
//  (u_exu_pipeline), eiu_pipeline (u_eiu_pipeline), pipeline_bus_arbiter
//  (u_pipeline_bus_arbiter) and wbu_pipeline (u_wbu_pipeline).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module cpu_pipeline (
    // =========================
    // Core-owned MMU translation interfaces
    // =========================
    output logic               o_ifu_mmu_valid,
    output logic [31: 0]       o_ifu_mmu_effective_address,
    input  logic               i_ifu_mmu_ready,
    input  logic [31: 0]       i_ifu_mmu_physical_address,
    input  logic               i_ifu_mmu_segment_fault,
    input  logic               i_ifu_mmu_segment_not_present,
    input  logic               i_ifu_mmu_stack_segment_fault,
    input  logic               i_ifu_mmu_page_fault,
    input  logic               i_ifu_mmu_fault_present,
    input  logic [31: 0]       i_ifu_mmu_fault_linear_address,

    output logic               o_lsu_mmu_start,
    output logic               o_lsu_mmu_is_write,
    output logic [31: 0]       o_lsu_mmu_effective_address,
    output logic [2: 0]        o_lsu_mmu_segment_index,
    input  logic               i_lsu_mmu_done,
    input  logic               i_lsu_mmu_busy,
    input  logic [31: 0]       i_lsu_mmu_physical_address,
    input  logic               i_lsu_mmu_segment_fault,
    input  logic               i_lsu_mmu_segment_not_present,
    input  logic               i_lsu_mmu_stack_segment_fault,
    input  logic               i_lsu_mmu_page_fault,
    input  logic               i_lsu_mmu_fault_present,
    input  logic [31: 0]       i_lsu_mmu_fault_linear_address,

    output logic               o_tlb_invlpg_cmd,
    output logic [31: 0]       o_tlb_invlpg_linear,

    // =========================
    // CODE / DATA bus
    // =========================
    output logic               o_code_valid,
    input  logic               i_code_ready,
    output logic [31: 0]       o_code_address,
    input  logic [31: 0]       i_code_data_read,

    output logic               o_data_valid,
    input  logic               i_data_ready,
    output logic               o_data_write_enable,
    output logic               o_data_io_access,
    output logic [1: 0]        o_data_size,
    output logic [31: 0]       o_data_address,
    input  logic [31: 0]       i_data_data_read,
    output logic [31: 0]       o_data_data_write,

    // =========================
    // GPR read (from register file)
    // =========================
    input  logic [31: 0]       i_gpr_eax,
    input  logic [31: 0]       i_gpr_ebx,
    input  logic [31: 0]       i_gpr_ecx,
    input  logic [31: 0]       i_gpr_edx,
    input  logic [31: 0]       i_gpr_esp,
    input  logic [31: 0]       i_gpr_ebp,
    input  logic [31: 0]       i_gpr_esi,
    input  logic [31: 0]       i_gpr_edi,

    // =========================
    // Flags read
    // =========================
    input  logic               i_cf,
    input  logic               i_pf,
    input  logic               i_af,
    input  logic               i_zf,
    input  logic               i_sf,
    input  logic               i_of,
    input  logic               i_if_flag,
    input  logic               i_df,

    // =========================
    // Segment / MMU context
    // =========================
    input  logic               i_protected_mode,
    input  logic [5: 0][15: 0] i_segment_selector,
    input  logic [5: 0][63: 0] i_segment_descriptor,
    input  logic [1: 0]        i_cpl,
    input  logic [31: 0]       i_idtr_base,
    input  logic [15: 0]       i_idtr_limit,
    input  logic [31: 0]       i_gdtr_base,
    input  logic [15: 0]       i_gdtr_limit,
    input  logic [31: 0]       i_eip,
    input  logic [31: 0]       i_cr0_data,
    input  logic [31: 0]       i_cr2_data,
    input  logic [31: 0]       i_cr3_data,
    input  logic [31: 0]       i_cr4_data,
    input  logic               i_vm,
    input  logic [1: 0]        i_iopl,
    input  logic [31: 0]       i_tss_base,

    // =========================
    // Write-back to register file
    // =========================
    output logic               o_wrb_gpr_write_enable_EAX,
    output logic               o_wrb_gpr_write_enable_AX,
    output logic               o_wrb_gpr_write_enable_AL,
    output logic               o_wrb_gpr_write_enable_AH,
    output logic               o_wrb_gpr_write_enable_EBX,
    output logic               o_wrb_gpr_write_enable_BX,
    output logic               o_wrb_gpr_write_enable_BL,
    output logic               o_wrb_gpr_write_enable_BH,
    output logic               o_wrb_gpr_write_enable_ECX,
    output logic               o_wrb_gpr_write_enable_CX,
    output logic               o_wrb_gpr_write_enable_CL,
    output logic               o_wrb_gpr_write_enable_CH,
    output logic               o_wrb_gpr_write_enable_EDX,
    output logic               o_wrb_gpr_write_enable_DX,
    output logic               o_wrb_gpr_write_enable_DL,
    output logic               o_wrb_gpr_write_enable_DH,
    output logic               o_wrb_gpr_write_enable_ESP,
    output logic               o_wrb_gpr_write_enable_SP,
    output logic               o_wrb_gpr_write_enable_EBP,
    output logic               o_wrb_gpr_write_enable_BP,
    output logic               o_wrb_gpr_write_enable_ESI,
    output logic               o_wrb_gpr_write_enable_SI,
    output logic               o_wrb_gpr_write_enable_EDI,
    output logic               o_wrb_gpr_write_enable_DI,
    output logic [31: 0]       o_wrb_gpr_write_data_EAX,
    output logic [15: 0]       o_wrb_gpr_write_data_AX,
    output logic [7: 0]        o_wrb_gpr_write_data_AL,
    output logic [7: 0]        o_wrb_gpr_write_data_AH,
    output logic [31: 0]       o_wrb_gpr_write_data_EBX,
    output logic [15: 0]       o_wrb_gpr_write_data_BX,
    output logic [7: 0]        o_wrb_gpr_write_data_BL,
    output logic [7: 0]        o_wrb_gpr_write_data_BH,
    output logic [31: 0]       o_wrb_gpr_write_data_ECX,
    output logic [15: 0]       o_wrb_gpr_write_data_CX,
    output logic [7: 0]        o_wrb_gpr_write_data_CL,
    output logic [7: 0]        o_wrb_gpr_write_data_CH,
    output logic [31: 0]       o_wrb_gpr_write_data_EDX,
    output logic [15: 0]       o_wrb_gpr_write_data_DX,
    output logic [7: 0]        o_wrb_gpr_write_data_DL,
    output logic [7: 0]        o_wrb_gpr_write_data_DH,
    output logic [31: 0]       o_wrb_gpr_write_data_ESP,
    output logic [15: 0]       o_wrb_gpr_write_data_SP,
    output logic [31: 0]       o_wrb_gpr_write_data_EBP,
    output logic [15: 0]       o_wrb_gpr_write_data_BP,
    output logic [31: 0]       o_wrb_gpr_write_data_ESI,
    output logic [15: 0]       o_wrb_gpr_write_data_SI,
    output logic [31: 0]       o_wrb_gpr_write_data_EDI,
    output logic [15: 0]       o_wrb_gpr_write_data_DI,
    output logic               o_wrb_FLAGS_write_enable,
    output logic [31: 0]       o_wrb_FLAGS_write_data,
    output logic               o_wrb_IP_write_enable,
    output logic [31: 0]       o_wrb_IP_write_data,

    output logic               o_wrb_cr0_write_enable,
    output logic               o_wrb_cr2_write_enable,
    output logic               o_wrb_cr3_write_enable,
    output logic               o_wrb_cr4_write_enable,
    output logic [31: 0]       o_wrb_cr_write_data,

    output logic               o_wrb_seg_es_write_enable,
    output logic               o_wrb_seg_cs_write_enable,
    output logic               o_wrb_seg_ss_write_enable,
    output logic               o_wrb_seg_ds_write_enable,
    output logic               o_wrb_seg_fs_write_enable,
    output logic               o_wrb_seg_gs_write_enable,
    output logic [15: 0]       o_wrb_seg_write_selector,
    output logic [63: 0]       o_wrb_seg_write_descriptor,
    output logic               o_fast_seg_valid,
    output logic               o_fast_seg_exit,
    output logic [15: 0]       o_fast_seg_base,

    // =========================
    // Interrupts
    // =========================
    input  logic               i_intr,
    input  logic               i_nmi,
    input  logic [7: 0]        i_inta_vector,
    output logic               o_inta,
    output logic               o_ferr_n,
    output logic               o_wrb_gdtr_write_enable,
    output logic [15: 0]       o_wrb_gdtr_write_limit,
    output logic [31: 0]       o_wrb_gdtr_write_base,
    output logic               o_wrb_idtr_write_enable,
    output logic [15: 0]       o_wrb_idtr_write_limit,
    output logic [31: 0]       o_wrb_idtr_write_base,

    input  logic [79: 0]       i_fpu_st0,
    input  logic [79: 0]       i_fpu_st1,
    input  logic [79: 0]       i_fpu_st2,
    input  logic [79: 0]       i_fpu_st3,
    input  logic [79: 0]       i_fpu_st4,
    input  logic [79: 0]       i_fpu_st5,
    input  logic [79: 0]       i_fpu_st6,
    input  logic [79: 0]       i_fpu_st7,
    input  logic [15: 0]       i_fpu_fcw,
    input  logic [15: 0]       i_fpu_fsw,
    output logic               o_fpu_st0_we,
    output logic [79: 0]       o_fpu_st0_wdata,
    output logic               o_fpu_st1_we,
    output logic [79: 0]       o_fpu_st1_wdata,
    output logic               o_fpu_st2_we,
    output logic [79: 0]       o_fpu_st2_wdata,
    output logic               o_fpu_st3_we,
    output logic [79: 0]       o_fpu_st3_wdata,
    output logic               o_fpu_st4_we,
    output logic [79: 0]       o_fpu_st4_wdata,
    output logic               o_fpu_st5_we,
    output logic [79: 0]       o_fpu_st5_wdata,
    output logic               o_fpu_st6_we,
    output logic [79: 0]       o_fpu_st6_wdata,
    output logic               o_fpu_st7_we,
    output logic [79: 0]       o_fpu_st7_wdata,
    output logic               o_fpu_fsw_we,
    output logic [15: 0]       o_fpu_fsw_wdata,
    output logic               o_fpu_fcw_we,
    output logic [15: 0]       o_fpu_fcw_wdata,
    output logic               o_fpu_exception,

    input  logic               clk,
    input  logic               rst_n
);

    logic [15: 0][ 7: 0] ifu_instruction;
    logic                ifu_instruction_valid;
    logic                ifu_segment_fault;
    logic                ifu_page_fault;
    logic [31: 0]        ifu_fault_linear;
    logic [ 5: 0]        ifu_fifo_count;
    logic [31: 0]        ifu_eip;
    logic                ifu_dec_ready;
    logic                ifu_dec_fire;
    logic [ 3: 0]        ifu_dec_consume_bytes;
    logic                ifu_dec_error;

    logic                uop_valid;
    micro_op_t           uop;
    micro_op_t           uop_queue_data;
    logic                uop_queue_valid;
    logic [31: 0]        reg_read_src1;
    logic [31: 0]        reg_read_src2;
    logic [31: 0]        reg_read_src3;
    logic                reg_stage_ready;
    logic                reg_stage_valid;
    logic                exu_stage_ready;

    micro_op_t           reg_uop;
    logic [31: 0]        reg_src1;
    logic [31: 0]        reg_src2;
    logic [31: 0]        reg_src3;
    logic                reg_cf;
    logic                reg_pf;
    logic                reg_af;
    logic                reg_zf;
    logic                reg_sf;
    logic                reg_of;

    logic                exu_valid;
    logic                mem_busy;
    logic                mem_stall;
    logic                multicycle_stall;
    logic                branch_taken;
    logic                pipe_flush;
    logic                pipe_flush_ctrl;
    logic                pipe_hlt;

    logic                eiu_flush;
    logic                eiu_ip_valid;
    logic [31: 0]        eiu_new_eip;
    logic                eiu_cs_valid;

    logic [15: 0]        eiu_cs_selector;
    logic                eiu_esp_we;
    logic [31: 0]        eiu_esp_data;
    logic                eiu_eflags_we;
    logic [31: 0]        eiu_eflags_data;
    logic                eiu_clear_if;

    logic                idu_busy;
    logic                slu_busy;
    logic                slu_seg_write_enable;
    logic [ 2: 0]        slu_seg_write_index;
    logic [15: 0]        slu_seg_write_selector;
    logic [63: 0]        slu_seg_write_descriptor;
    logic                slu_ip_write_enable;
    logic [31: 0]        slu_ip_write_data;
    logic                slu_seg_np_fault;
    logic                slu_seg_ss_fault;
    logic                slu_seg_gp_fault;
    logic                slu_bus_valid;
    logic                slu_bus_we;
    logic [31: 0]        slu_bus_addr;
    logic [31: 0]        slu_bus_wdata;

    logic                exu_exc_ud_valid;
    logic                exu_exc_de_valid;
    logic                exu_exc_gp_valid;
    logic                exu_exc_br_valid;

    logic [31: 0]        slu_far_ret_new_esp_r;
    logic                slu_far_ret_esp_we;

    logic                exu_gpr_esp_we;
    logic [31: 0]        exu_gpr_esp_data;
    logic                exu_software_int_valid;
    logic [ 7: 0]        exu_software_int_vector;
    logic [31: 0]        exu_software_int_eip;
    logic                exu_iret_valid;

    logic [31: 0]        eflags_if_cleared;
    logic                pipe_mem_valid;
    logic                pipe_mem_we;
    logic [31: 0]        pipe_mem_addr;
    logic [31: 0]        pipe_mem_wdata;
    logic                pipe_mem_ready;
    logic                eiu_mem_valid;
    logic                eiu_mem_we;
    logic [ 1: 0]        eiu_mem_size;
    logic [31: 0]        eiu_mem_addr;
    logic [31: 0]        eiu_mem_wdata;

    logic                v86_trap_gp;
    logic                x87_nm;

    logic                x87_pending;

    logic                mmx_ud;
    logic                mmx_nm;

    logic                exu_flags_enable;
    logic [31: 0]        exu_flags_data;

    logic                exu_mem_valid;
    logic                exu_mem_we;
    logic [ 1: 0]        exu_mem_size;
    logic [31: 0]        exu_mem_addr;
    logic [31: 0]        exu_mem_wdata;

    logic                exu_data_io;

    logic                exu_ip_enable;
    logic [31: 0]        exu_ip_data;

    logic                wbu_ip_enable;
    logic [31: 0]        wbu_ip_data;

    logic                exu_gdtr_we;
    logic [15: 0]        exu_gdtr_limit;
    logic [31: 0]        exu_gdtr_base;
    logic                exu_idtr_we;
    logic [15: 0]        exu_idtr_limit;
    logic [31: 0]        exu_idtr_base;
    logic                exu_cr_we;
    logic [ 2: 0]        exu_cr_index;
    logic [31: 0]        exu_cr_data;

    logic                exu_seg_es;
    logic                exu_seg_cs;
    logic                exu_seg_ss;
    logic                exu_seg_ds;
    logic                exu_seg_fs;
    logic                exu_seg_gs;
    logic [15: 0]        exu_seg_selector;
    logic [63: 0]        exu_seg_descriptor;

    logic                page_fault_event;

    logic [31: 0]        pf_cr2_addr;

    logic                fpu_exception_r;
    logic                stall_ifu;
    logic                stall_dec;
    logic                stall_reg;
    logic                stall_exu;
    logic                dec_reg_ready;
    assign pipe_flush = pipe_flush_ctrl | eiu_flush;
    assign mem_stall  = mem_busy | multicycle_stall | (i_lsu_mmu_busy & ~exu_data_io) |
                            idu_busy;
    // slu_busy is not in mem_stall: EXU seg_load_pending waits for SLU; including
    // slu_busy here deadlocks retirement on the SLU ready cycle.

    assign reg_stage_ready = exu_stage_ready & ~stall_exu;
    assign dec_reg_ready   = reg_stage_ready & ~stall_reg;

    pipeline_controller u_pipe_ctrl (
        .i_branch_taken     (branch_taken),
        .i_mem_stall        (mem_stall),
        .i_multicycle_stall (multicycle_stall),
        .i_exception_valid  (eiu_flush),
        .i_hlt              (pipe_hlt),
        .o_stall_ifu        (stall_ifu),
        .o_stall_dec        (stall_dec),
        .o_stall_reg        (stall_reg),
        .o_stall_exu        (stall_exu),
        .o_flush_ifu        (pipe_flush_ctrl),
        .o_flush_dec        (),
        .o_flush_reg        (),
        .o_flush_exu        (),
        .o_halted           (),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    ifu u_ifu (
        .o_code_valid               (o_code_valid),
        .i_code_ready               (i_code_ready),
        .o_code_address             (o_code_address),
        .i_code_data_read           (i_code_data_read),
        .o_mmu_req_valid            (o_ifu_mmu_valid),
        .o_mmu_effective_address    (o_ifu_mmu_effective_address),
        .i_mmu_req_ready            (i_ifu_mmu_ready),
        .i_mmu_physical_address     (i_ifu_mmu_physical_address),
        .i_mmu_segment_fault        (i_ifu_mmu_segment_fault),
        .i_mmu_page_fault           (i_ifu_mmu_page_fault),
        .i_mmu_fault_present        (i_ifu_mmu_fault_present),
        .i_mmu_fault_linear_address (i_ifu_mmu_fault_linear_address),
        .i_protected_mode           (i_protected_mode),
        .i_segment_descriptor       (i_segment_descriptor),
        .i_start                    (1'b1),
        .i_initial_eip              (32'h0000_FFF0),
        .i_reload_eip               (o_wrb_IP_write_enable),
        .i_reload_eip_value         (o_wrb_IP_write_data),
        .o_instruction              (ifu_instruction),
        .o_instruction_valid        (ifu_instruction_valid),
        .o_segment_fault            (ifu_segment_fault),
        .o_page_fault               (ifu_page_fault),
        .o_fault_linear_address     (ifu_fault_linear),
        .o_fifo_count               (ifu_fifo_count),
        .o_eip                      (ifu_eip),
        .i_dec_ready                (ifu_dec_ready),
        .i_dec_fire                 (ifu_dec_fire),
        .i_dec_consume_bytes        (ifu_dec_consume_bytes),
        .i_dec_error                (ifu_dec_error),
        .i_stall                    (stall_ifu),
        .clk                        (clk),
        .rst_n                      (rst_n)
    );

    dec_uop u_dec_uop (
        .i_ifu_instruction       (ifu_instruction),
        .i_ifu_instruction_valid (ifu_instruction_valid),
        .i_ifu_segment_fault     (ifu_segment_fault),
        .i_ifu_fifo_count        (ifu_fifo_count),
        .i_ifu_eip               (ifu_eip),
        .o_ifu_dec_ready         (ifu_dec_ready),
        .o_ifu_dec_fire          (ifu_dec_fire),
        .o_ifu_dec_consume_bytes (ifu_dec_consume_bytes),
        .o_ifu_dec_error         (ifu_dec_error),
        .i_uop_flush             (pipe_flush),
        .o_uop_valid             (uop_queue_valid),
        .o_uop                   (uop_queue_data),
        .i_reg_ready             (dec_reg_ready),
        .i_stall                 (stall_dec),
        .i_default_size_32       (i_segment_descriptor[`index_reg_seg__CS][22]),
        .clk                     (clk),
        .rst_n                   (rst_n)
    );

    uop_to_exu u_uop_to_exu (
        .i_uop_valid    (uop_queue_valid),
        .i_uop          (uop_queue_data),
        .i_exu_ready    (dec_reg_ready),
        .o_stage3_ready (),
        .o_uop_valid    (uop_valid),
        .o_uop          (uop),
        .i_flush        (pipe_flush),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    reg_read u_reg_read (
        .i_uop       (uop),
        .i_gpr_eax   (i_gpr_eax),
        .i_gpr_ebx   (i_gpr_ebx),
        .i_gpr_ecx   (i_gpr_ecx),
        .i_gpr_edx   (i_gpr_edx),
        .i_gpr_esp   (i_gpr_esp),
        .i_gpr_ebp   (i_gpr_ebp),
        .i_gpr_esi   (i_gpr_esi),
        .i_gpr_edi   (i_gpr_edi),
        .o_src1_data (reg_read_src1),
        .o_src2_data (reg_read_src2),
        .o_src3_data (reg_read_src3)
    );

    reg_exu_pipeline_reg u_reg_exu_pipeline_reg (
        .i_uop_valid   (uop_valid),
        .i_uop         (uop),
        .i_src1_data   (reg_read_src1),
        .i_src2_data   (reg_read_src2),
        .i_src3_data   (reg_read_src3),
        .i_flag_cf     (i_cf),
        .i_flag_pf     (i_pf),
        .i_flag_af     (i_af),
        .i_flag_zf     (i_zf),
        .i_flag_sf     (i_sf),
        .i_flag_of     (i_of),
        .i_enable      (reg_stage_ready),
        .i_flush       (pipe_flush),
        .o_stage_valid (reg_stage_valid),
        .o_uop         (reg_uop),
        .o_src1_data   (reg_src1),
        .o_src2_data   (reg_src2),
        .o_src3_data   (reg_src3),
        .o_flag_cf     (reg_cf),
        .o_flag_pf     (reg_pf),
        .o_flag_af     (reg_af),
        .o_flag_zf     (reg_zf),
        .o_flag_sf     (reg_sf),
        .o_flag_of     (reg_of),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    exu_pipeline u_exu_pipeline (
        .i_eiu_cs_selector           (eiu_cs_selector),
        .i_eiu_cs_valid              (eiu_cs_valid),
        .i_eiu_new_eip               (eiu_new_eip),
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
        .i_pipe_mem_ready            (pipe_mem_ready),
        .i_reg_af                    (reg_af),
        .i_reg_cf                    (reg_cf),
        .i_reg_of                    (reg_of),
        .i_reg_pf                    (reg_pf),
        .i_reg_sf                    (reg_sf),
        .i_reg_src1                  (reg_src1),
        .i_reg_src2                  (reg_src2),
        .i_reg_src3                  (reg_src3),
        .i_reg_stage_valid           (reg_stage_valid),
        .i_reg_uop                   (reg_uop),
        .i_reg_zf                    (reg_zf),
        .o_exu_cr_data               (exu_cr_data),
        .o_exu_cr_index              (exu_cr_index),
        .o_exu_cr_we                 (exu_cr_we),
        .o_exu_data_io               (exu_data_io),
        .o_exu_exc_br_valid          (exu_exc_br_valid),
        .o_exu_exc_de_valid          (exu_exc_de_valid),
        .o_exu_exc_gp_valid          (exu_exc_gp_valid),
        .o_exu_exc_ud_valid          (exu_exc_ud_valid),
        .o_exu_flags_data            (exu_flags_data),
        .o_exu_flags_enable          (exu_flags_enable),
        .o_exu_gdtr_base             (exu_gdtr_base),
        .o_exu_gdtr_limit            (exu_gdtr_limit),
        .o_exu_gdtr_we               (exu_gdtr_we),
        .o_exu_gpr_esp_data          (exu_gpr_esp_data),
        .o_exu_gpr_esp_we            (exu_gpr_esp_we),
        .o_exu_idtr_base             (exu_idtr_base),
        .o_exu_idtr_limit            (exu_idtr_limit),
        .o_exu_idtr_we               (exu_idtr_we),
        .o_exu_invlpg_cmd            (o_tlb_invlpg_cmd),
        .o_exu_invlpg_linear         (o_tlb_invlpg_linear),
        .o_exu_ip_data               (exu_ip_data),
        .o_exu_ip_enable             (exu_ip_enable),
        .o_exu_iret_valid            (exu_iret_valid),
        .o_exu_mem_addr              (exu_mem_addr),
        .o_exu_mem_size              (exu_mem_size),
        .o_exu_mem_valid             (exu_mem_valid),
        .o_exu_mem_wdata             (exu_mem_wdata),
        .o_exu_mem_we                (exu_mem_we),
        .o_exu_seg_cs                (exu_seg_cs),
        .o_exu_seg_descriptor        (exu_seg_descriptor),
        .o_exu_seg_ds                (exu_seg_ds),
        .o_exu_seg_es                (exu_seg_es),
        .o_exu_seg_fs                (exu_seg_fs),
        .o_exu_seg_gs                (exu_seg_gs),
        .o_exu_seg_selector          (exu_seg_selector),
        .o_exu_seg_ss                (exu_seg_ss),
        .o_exu_software_int_eip      (exu_software_int_eip),
        .o_exu_software_int_valid    (exu_software_int_valid),
        .o_exu_software_int_vector   (exu_software_int_vector),
        .o_exu_stage_ready           (exu_stage_ready),
        .o_exu_valid                 (exu_valid),
        .o_fpu_exception_r           (fpu_exception_r),
        .o_mem_busy                  (mem_busy),
        .o_mmx_nm                    (mmx_nm),
        .o_mmx_ud                    (mmx_ud),
        .o_multicycle_stall          (multicycle_stall),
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
        .o_pipe_hlt                  (pipe_hlt),
        .o_pipe_mem_addr             (pipe_mem_addr),
        .o_pipe_mem_valid            (pipe_mem_valid),
        .o_pipe_mem_wdata            (pipe_mem_wdata),
        .o_pipe_mem_we               (pipe_mem_we),
        .o_slu_bus_addr              (slu_bus_addr),
        .o_slu_bus_valid             (slu_bus_valid),
        .o_slu_bus_wdata             (slu_bus_wdata),
        .o_slu_bus_we                (slu_bus_we),
        .o_slu_busy                  (slu_busy),
        .o_slu_far_ret_esp_we        (slu_far_ret_esp_we),
        .o_slu_far_ret_new_esp_r     (slu_far_ret_new_esp_r),
        .o_slu_ip_write_data         (slu_ip_write_data),
        .o_slu_ip_write_enable       (slu_ip_write_enable),
        .o_slu_seg_gp_fault          (slu_seg_gp_fault),
        .o_slu_seg_np_fault          (slu_seg_np_fault),
        .o_slu_seg_ss_fault          (slu_seg_ss_fault),
        .o_slu_seg_write_descriptor  (slu_seg_write_descriptor),
        .o_slu_seg_write_enable      (slu_seg_write_enable),
        .o_slu_seg_write_index       (slu_seg_write_index),
        .o_slu_seg_write_selector    (slu_seg_write_selector),
        .o_v86_trap_gp               (v86_trap_gp),
        .o_x87_nm                    (x87_nm),
        .o_x87_pending               (x87_pending),
        .clk                         (clk),
        .rst_n                       (rst_n)
    );

    assign branch_taken = wbu_ip_enable & ~eiu_ip_valid;

    eiu_pipeline u_eiu_pipeline (
        .i_exu_exc_br_valid             (exu_exc_br_valid),
        .i_exu_exc_de_valid             (exu_exc_de_valid),
        .i_exu_exc_gp_valid             (exu_exc_gp_valid),
        .i_exu_exc_ud_valid             (exu_exc_ud_valid),
        .i_exu_flags_enable             (exu_flags_enable),
        .i_exu_gpr_esp_we               (exu_gpr_esp_we),
        .i_exu_ip_data                  (exu_ip_data),
        .i_exu_iret_valid               (exu_iret_valid),
        .i_exu_mem_valid                (exu_mem_valid),
        .i_exu_mem_we                   (exu_mem_we),
        .i_exu_software_int_eip         (exu_software_int_eip),
        .i_exu_software_int_valid       (exu_software_int_valid),
        .i_exu_software_int_vector      (exu_software_int_vector),
        .i_exu_valid                    (exu_valid),
        .i_af                           (i_af),
        .i_cf                           (i_cf),
        .i_cpl                          (i_cpl),
        .i_cr0_data                     (i_cr0_data),
        .i_data_data_read               (i_data_data_read),
        .i_data_ready                   (i_data_ready),
        .i_df                           (i_df),
        .i_fpu_fsw                      (i_fpu_fsw),
        .i_gpr_esp                      (i_gpr_esp),
        .i_idtr_base                    (i_idtr_base),
        .i_idtr_limit                   (i_idtr_limit),
        .i_if_flag                      (i_if_flag),
        .i_ifu_mmu_fault_present        (i_ifu_mmu_fault_present),
        .i_ifu_mmu_segment_fault        (i_ifu_mmu_segment_fault),
        .i_ifu_mmu_segment_not_present  (i_ifu_mmu_segment_not_present),
        .i_ifu_mmu_stack_segment_fault  (i_ifu_mmu_stack_segment_fault),
        .i_inta_vector                  (i_inta_vector),
        .i_intr                         (i_intr),
        .i_iopl                         (i_iopl),
        .i_lsu_mmu_fault_linear_address (i_lsu_mmu_fault_linear_address),
        .i_lsu_mmu_fault_present        (i_lsu_mmu_fault_present),
        .i_lsu_mmu_page_fault           (i_lsu_mmu_page_fault),
        .i_lsu_mmu_segment_fault        (i_lsu_mmu_segment_fault),
        .i_lsu_mmu_segment_not_present  (i_lsu_mmu_segment_not_present),
        .i_lsu_mmu_stack_segment_fault  (i_lsu_mmu_stack_segment_fault),
        .i_nmi                          (i_nmi),
        .i_of                           (i_of),
        .i_pf                           (i_pf),
        .i_protected_mode               (i_protected_mode),
        .i_segment_descriptor           (i_segment_descriptor),
        .i_segment_selector             (i_segment_selector),
        .i_sf                           (i_sf),
        .i_tss_base                     (i_tss_base),
        .i_vm                           (i_vm),
        .i_zf                           (i_zf),
        .i_ifu_dec_error                (ifu_dec_error),
        .i_ifu_fault_linear             (ifu_fault_linear),
        .i_ifu_page_fault               (ifu_page_fault),
        .i_mem_busy                     (mem_busy),
        .i_mmx_nm                       (mmx_nm),
        .i_mmx_ud                       (mmx_ud),
        .i_multicycle_stall             (multicycle_stall),
        .i_fpu_fsw_wdata                (o_fpu_fsw_wdata),
        .i_fpu_fsw_we                   (o_fpu_fsw_we),
        .i_reg_uop                      (reg_uop),
        .i_slu_busy                     (slu_busy),
        .i_slu_seg_gp_fault             (slu_seg_gp_fault),
        .i_slu_seg_np_fault             (slu_seg_np_fault),
        .i_slu_seg_ss_fault             (slu_seg_ss_fault),
        .i_stall_exu                    (stall_exu),
        .i_v86_trap_gp                  (v86_trap_gp),
        .i_wbu_ip_data                  (wbu_ip_data),
        .i_wbu_ip_enable                (wbu_ip_enable),
        .i_x87_nm                       (x87_nm),
        .i_x87_pending                  (x87_pending),
        .o_eflags_if_cleared            (eflags_if_cleared),
        .o_eiu_clear_if                 (eiu_clear_if),
        .o_eiu_cs_selector              (eiu_cs_selector),
        .o_eiu_cs_valid                 (eiu_cs_valid),
        .o_eiu_eflags_data              (eiu_eflags_data),
        .o_eiu_eflags_we                (eiu_eflags_we),
        .o_eiu_esp_data                 (eiu_esp_data),
        .o_eiu_esp_we                   (eiu_esp_we),
        .o_eiu_flush                    (eiu_flush),
        .o_eiu_ip_valid                 (eiu_ip_valid),
        .o_eiu_mem_addr                 (eiu_mem_addr),
        .o_eiu_mem_size                 (eiu_mem_size),
        .o_eiu_mem_valid                (eiu_mem_valid),
        .o_eiu_mem_wdata                (eiu_mem_wdata),
        .o_eiu_mem_we                   (eiu_mem_we),
        .o_eiu_new_eip                  (eiu_new_eip),
        .o_idu_busy                     (idu_busy),
        .o_ferr_n                       (o_ferr_n),
        .o_inta                         (o_inta),
        .o_page_fault_event             (page_fault_event),
        .o_pf_cr2_addr                  (pf_cr2_addr),
        .clk                            (clk),
        .rst_n                          (rst_n)
    );

    pipeline_bus_arbiter u_pipeline_bus_arbiter (
        .i_eiu_mem_addr      (eiu_mem_addr),
        .i_eiu_mem_size      (eiu_mem_size),
        .i_eiu_mem_valid     (eiu_mem_valid),
        .i_eiu_mem_wdata     (eiu_mem_wdata),
        .i_eiu_mem_we        (eiu_mem_we),
        .i_exu_data_io       (exu_data_io),
        .i_exu_mem_size      (exu_mem_size),
        .i_data_ready        (i_data_ready),
        .i_idu_busy          (idu_busy),
        .i_pipe_mem_addr     (pipe_mem_addr),
        .i_pipe_mem_valid    (pipe_mem_valid),
        .i_pipe_mem_wdata    (pipe_mem_wdata),
        .i_pipe_mem_we       (pipe_mem_we),
        .i_slu_bus_addr      (slu_bus_addr),
        .i_slu_bus_valid     (slu_bus_valid),
        .i_slu_bus_wdata     (slu_bus_wdata),
        .i_slu_bus_we        (slu_bus_we),
        .i_slu_busy          (slu_busy),
        .o_data_address      (o_data_address),
        .o_data_data_write   (o_data_data_write),
        .o_data_io_access    (o_data_io_access),
        .o_data_size         (o_data_size),
        .o_data_valid        (o_data_valid),
        .o_data_write_enable (o_data_write_enable),
        .o_pipe_mem_ready    (pipe_mem_ready)
    );

    wbu_pipeline u_wbu_pipeline (
        .i_eflags_if_cleared        (eflags_if_cleared),
        .i_eiu_clear_if             (eiu_clear_if),
        .i_eiu_cs_selector          (eiu_cs_selector),
        .i_eiu_cs_valid             (eiu_cs_valid),
        .i_eiu_eflags_data          (eiu_eflags_data),
        .i_eiu_eflags_we            (eiu_eflags_we),
        .i_eiu_esp_data             (eiu_esp_data),
        .i_eiu_esp_we               (eiu_esp_we),
        .i_eiu_ip_valid             (eiu_ip_valid),
        .i_eiu_new_eip              (eiu_new_eip),
        .i_exu_cr_data              (exu_cr_data),
        .i_exu_cr_index             (exu_cr_index),
        .i_exu_cr_we                (exu_cr_we),
        .i_exu_flags_data           (exu_flags_data),
        .i_exu_flags_enable         (exu_flags_enable),
        .i_exu_gdtr_base            (exu_gdtr_base),
        .i_exu_gdtr_limit           (exu_gdtr_limit),
        .i_exu_gdtr_we              (exu_gdtr_we),
        .i_exu_gpr_esp_data         (exu_gpr_esp_data),
        .i_exu_gpr_esp_we           (exu_gpr_esp_we),
        .i_exu_idtr_base            (exu_idtr_base),
        .i_exu_idtr_limit           (exu_idtr_limit),
        .i_exu_idtr_we              (exu_idtr_we),
        .i_exu_ip_data              (exu_ip_data),
        .i_exu_ip_enable            (exu_ip_enable),
        .i_exu_mem_addr             (exu_mem_addr),
        .i_exu_mem_valid            (exu_mem_valid),
        .i_exu_mem_wdata            (exu_mem_wdata),
        .i_exu_mem_we               (exu_mem_we),
        .i_exu_seg_cs               (exu_seg_cs),
        .i_exu_seg_descriptor       (exu_seg_descriptor),
        .i_exu_seg_ds               (exu_seg_ds),
        .i_exu_seg_es               (exu_seg_es),
        .i_exu_seg_fs               (exu_seg_fs),
        .i_exu_seg_gs               (exu_seg_gs),
        .i_exu_seg_selector         (exu_seg_selector),
        .i_exu_seg_ss               (exu_seg_ss),
        .i_exu_valid                (exu_valid),
        .i_fpu_exception_r          (fpu_exception_r),
        .i_protected_mode           (i_protected_mode),
        .i_page_fault_event         (page_fault_event),
        .i_pf_cr2_addr              (pf_cr2_addr),
        .i_slu_far_ret_esp_we       (slu_far_ret_esp_we),
        .i_slu_far_ret_new_esp_r    (slu_far_ret_new_esp_r),
        .i_slu_ip_write_data        (slu_ip_write_data),
        .i_slu_ip_write_enable      (slu_ip_write_enable),
        .i_slu_seg_write_descriptor (slu_seg_write_descriptor),
        .i_slu_seg_write_enable     (slu_seg_write_enable),
        .i_slu_seg_write_index      (slu_seg_write_index),
        .i_slu_seg_write_selector   (slu_seg_write_selector),
        .o_fpu_exception            (o_fpu_exception),
        .o_wrb_FLAGS_write_data     (o_wrb_FLAGS_write_data),
        .o_wrb_FLAGS_write_enable   (o_wrb_FLAGS_write_enable),
        .o_wrb_IP_write_data        (o_wrb_IP_write_data),
        .o_wrb_IP_write_enable      (o_wrb_IP_write_enable),
        .o_wrb_cr0_write_enable     (o_wrb_cr0_write_enable),
        .o_wrb_cr2_write_enable     (o_wrb_cr2_write_enable),
        .o_wrb_cr3_write_enable     (o_wrb_cr3_write_enable),
        .o_wrb_cr4_write_enable     (o_wrb_cr4_write_enable),
        .o_wrb_cr_write_data        (o_wrb_cr_write_data),
        .o_wrb_gdtr_write_base      (o_wrb_gdtr_write_base),
        .o_wrb_gdtr_write_enable    (o_wrb_gdtr_write_enable),
        .o_wrb_gdtr_write_limit     (o_wrb_gdtr_write_limit),
        .o_wrb_gpr_write_data_ESP   (o_wrb_gpr_write_data_ESP),
        .o_wrb_gpr_write_enable_ESP (o_wrb_gpr_write_enable_ESP),
        .o_wrb_idtr_write_base      (o_wrb_idtr_write_base),
        .o_wrb_idtr_write_enable    (o_wrb_idtr_write_enable),
        .o_wrb_idtr_write_limit     (o_wrb_idtr_write_limit),
        .o_wrb_seg_cs_write_enable  (o_wrb_seg_cs_write_enable),
        .o_wrb_seg_ds_write_enable  (o_wrb_seg_ds_write_enable),
        .o_wrb_seg_es_write_enable  (o_wrb_seg_es_write_enable),
        .o_wrb_seg_fs_write_enable  (o_wrb_seg_fs_write_enable),
        .o_wrb_seg_gs_write_enable  (o_wrb_seg_gs_write_enable),
        .o_wrb_seg_ss_write_enable  (o_wrb_seg_ss_write_enable),
        .o_wrb_seg_write_descriptor (o_wrb_seg_write_descriptor),
        .o_wrb_seg_write_selector   (o_wrb_seg_write_selector),
        .o_wbu_ip_data              (wbu_ip_data),
        .o_wbu_ip_enable            (wbu_ip_enable),
        .clk                        (clk),
        .rst_n                      (rst_n)
    );

endmodule
