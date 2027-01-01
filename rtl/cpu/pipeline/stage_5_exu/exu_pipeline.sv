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
//  File       : exu_pipeline.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-30 21:27:07 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Connect execution, translation and segment control.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_eiu_cs_selector, i_eiu_cs_valid,
//  i_eiu_new_eip, i_cpl, i_cr0_data, i_cr2_data, i_cr3_data, among others.
//
//  The output interface includes o_exu_cr_data, o_exu_cr_index, o_exu_cr_we,
//  o_exu_data_io, o_exu_exc_br_valid, o_exu_exc_de_valid, o_exu_exc_gp_valid,
//  among others.
//
//  The module instantiates exu (u_exu), exu_memory_control
//  (u_exu_memory_control), exu_segment_control (u_exu_segment_control) and
//  exu_issue_control (u_exu_issue_control).
// ============================================================================

`include "openx86_defs.h.sv"

module exu_pipeline (
    input  logic      [15: 0]       i_eiu_cs_selector, // Interrupt delivery unit chip select selector
    input  logic                    i_eiu_cs_valid, // Indicates a valid interrupt delivery unit chip select transfer
    input  logic      [31: 0]       i_eiu_new_eip, // Interrupt delivery unit new instruction pointer
    input  logic      [1: 0]        i_cpl, // Current privilege level
    input  logic      [31: 0]       i_cr0_data, // CR0 data
    input  logic      [31: 0]       i_cr2_data, // Cr2 data
    input  logic      [31: 0]       i_cr3_data, // CR3 data
    input  logic      [31: 0]       i_cr4_data, // CR4 data
    input  logic      [31: 0]       i_data_data_read, // Data read data
    input  logic                    i_data_ready, // Indicates readiness for data
    input  logic                    i_df, // Direction flag
    input  logic      [31: 0]       i_eip, // Instruction pointer
    input  logic      [15: 0]       i_fpu_fcw, // Floating-point unit fcw
    input  logic      [15: 0]       i_fpu_fsw, // Floating-point unit fsw
    input  logic      [79: 0]       i_fpu_st0, // Floating-point unit ST0
    input  logic      [79: 0]       i_fpu_st1, // Floating-point unit st1
    input  logic      [79: 0]       i_fpu_st2, // Floating-point unit st2
    input  logic      [79: 0]       i_fpu_st3, // Floating-point unit st3
    input  logic      [79: 0]       i_fpu_st4, // Floating-point unit st4
    input  logic      [79: 0]       i_fpu_st5, // Floating-point unit st5
    input  logic      [79: 0]       i_fpu_st6, // Floating-point unit st6
    input  logic      [79: 0]       i_fpu_st7, // Floating-point unit st7
    input  logic      [31: 0]       i_gdtr_base, // GDTR base
    input  logic      [15: 0]       i_gdtr_limit, // GDTR limit
    input  logic      [31: 0]       i_gpr_eax, // General-purpose register eax
    input  logic      [31: 0]       i_gpr_ebp, // General-purpose register ebp
    input  logic      [31: 0]       i_gpr_ebx, // General-purpose register ebx
    input  logic      [31: 0]       i_gpr_ecx, // General-purpose register ecx
    input  logic      [31: 0]       i_gpr_edi, // General-purpose register edi
    input  logic      [31: 0]       i_gpr_edx, // General-purpose register edx
    input  logic      [31: 0]       i_gpr_esi, // General-purpose register esi
    input  logic      [31: 0]       i_gpr_esp, // General-purpose register esp
    input  logic      [31: 0]       i_idtr_base, // IDTR base
    input  logic      [15: 0]       i_idtr_limit, // IDTR limit
    input  logic                    i_if_flag, // If flag
    input  logic      [1: 0]        i_iopl, // I/O privilege level
    input  logic                    i_lsu_mmu_busy, // Indicates load/store unit MMU is busy
    input  logic                    i_lsu_mmu_done, // Load/store unit MMU done
    input  logic                    i_lsu_mmu_page_fault, // Load/store unit MMU page fault
    input  logic      [31: 0]       i_lsu_mmu_physical_address, // Load/store unit MMU physical address
    input  logic                    i_lsu_mmu_segment_fault, // Load/store unit MMU segment fault
    input  logic                    i_protected_mode, // Protected mode
    input  logic      [5: 0][63: 0] i_segment_descriptor, // Segment descriptor
    input  logic      [5: 0][15: 0] i_segment_selector, // Segment selector
    input  logic                    i_vm, // Virtual 8086 mode flag
    input  logic                    i_pipe_mem_ready, // Indicates readiness for pipe memory
    input  logic                    i_reg_af, // Register auxiliary carry flag
    input  logic                    i_reg_cf, // Register carry flag
    input  logic                    i_reg_of, // Register of
    input  logic                    i_reg_pf, // Register page fault
    input  logic                    i_reg_sf, // Register sf
    input  logic      [31: 0]       i_reg_src1, // Register source 1
    input  logic      [31: 0]       i_reg_src2, // Register source 2
    input  logic      [31: 0]       i_reg_src3, // Register src3
    input  logic                    i_reg_stage_valid, // Indicates a valid register stage transfer
    input  micro_op_t               i_reg_uop, // Register micro-operation
    input  logic                    i_reg_zf, // Register zero flag
    output logic      [31: 0]       o_exu_cr_data, // Execution unit control register data
    output logic      [2: 0]        o_exu_cr_index, // Execution unit control register index
    output logic                    o_exu_cr_we, // Execution unit control register write enable
    output logic                    o_exu_data_io, // Execution unit data I/O
    output logic                    o_exu_exc_br_valid, // Indicates a valid execution unit exc br transfer
    output logic                    o_exu_exc_de_valid, // Indicates a valid execution unit exc de transfer
    output logic                    o_exu_exc_gp_valid, // Indicates a valid execution unit exc gp transfer
    output logic                    o_exu_exc_ud_valid, // Indicates a valid execution unit exc ud transfer
    output logic      [31: 0]       o_exu_flags_data, // Execution unit flags data
    output logic                    o_exu_flags_enable, // Enables execution unit flags
    output logic      [31: 0]       o_exu_gdtr_base, // Execution unit GDTR base
    output logic      [15: 0]       o_exu_gdtr_limit, // Execution unit GDTR limit
    output logic                    o_exu_gdtr_we, // Execution unit GDTR write enable
    output logic      [31: 0]       o_exu_gpr_esp_data, // Execution unit general-purpose register esp data
    output logic                    o_exu_gpr_esp_we, // Execution unit general-purpose register esp write enable
    output logic      [31: 0]       o_exu_idtr_base, // Execution unit IDTR base
    output logic      [15: 0]       o_exu_idtr_limit, // Execution unit IDTR limit
    output logic                    o_exu_idtr_we, // Execution unit IDTR write enable
    output logic                    o_exu_invlpg_cmd, // Execution unit invalidate page command
    output logic      [31: 0]       o_exu_invlpg_linear, // Execution unit invalidate page linear address
    output logic      [31: 0]       o_exu_ip_data, // Execution unit instruction pointer data
    output logic                    o_exu_ip_enable, // Enables execution unit instruction pointer
    output logic                    o_exu_iret_valid, // Indicates a valid execution unit iret transfer
    output logic      [31: 0]       o_exu_mem_addr, // Execution unit memory address
    output logic      [1: 0]        o_exu_mem_size, // Execution unit memory size
    output logic                    o_exu_mem_valid, // Indicates a valid execution unit memory transfer
    output logic      [31: 0]       o_exu_mem_wdata, // Execution unit memory write data
    output logic                    o_exu_mem_we, // Execution unit memory write enable
    output logic                    o_exu_seg_cs, // Execution unit segment chip select
    output logic      [63: 0]       o_exu_seg_descriptor, // Execution unit segment descriptor
    output logic                    o_exu_seg_ds, // Execution unit segment ds
    output logic                    o_exu_seg_es, // Execution unit segment es
    output logic                    o_exu_seg_fs, // Execution unit segment fs
    output logic                    o_exu_seg_gs, // Execution unit segment gs
    output logic      [15: 0]       o_exu_seg_selector, // Execution unit segment selector
    output logic                    o_exu_seg_ss, // Execution unit segment ss
    output logic      [31: 0]       o_exu_software_int_eip, // Execution unit software interrupt instruction pointer
    output logic                    o_exu_software_int_valid, // Indicates a valid execution unit software interrupt transfer
    output logic      [7: 0]        o_exu_software_int_vector, // Execution unit software interrupt vector
    output logic                    o_exu_stage_ready, // Indicates readiness for execution unit stage
    output logic                    o_exu_valid, // Indicates a valid execution unit transfer
    output logic                    o_mem_busy, // Indicates memory is busy
    output logic                    o_mmx_nm, // MMX nm
    output logic                    o_mmx_ud, // MMX ud
    output logic                    o_multicycle_stall, // Multicycle stall
    output logic      [15: 0]       o_fast_seg_base, // Fast segment base
    output logic                    o_fast_seg_exit, // Fast segment exit
    output logic                    o_fast_seg_valid, // Indicates a valid fast segment transfer
    output logic      [15: 0]       o_fpu_fcw_wdata, // Floating-point unit fcw write data
    output logic                    o_fpu_fcw_we, // Floating-point unit fcw write enable
    output logic      [15: 0]       o_fpu_fsw_wdata, // Floating-point unit fsw write data
    output logic                    o_fpu_fsw_we, // Floating-point unit fsw write enable
    output logic      [79: 0]       o_fpu_st0_wdata, // Floating-point unit ST0 write data
    output logic                    o_fpu_st0_we, // Floating-point unit ST0 write enable
    output logic      [79: 0]       o_fpu_st1_wdata, // Floating-point unit st1 write data
    output logic                    o_fpu_st1_we, // Floating-point unit st1 write enable
    output logic      [79: 0]       o_fpu_st2_wdata, // Floating-point unit st2 write data
    output logic                    o_fpu_st2_we, // Floating-point unit st2 write enable
    output logic      [79: 0]       o_fpu_st3_wdata, // Floating-point unit st3 write data
    output logic                    o_fpu_st3_we, // Floating-point unit st3 write enable
    output logic      [79: 0]       o_fpu_st4_wdata, // Floating-point unit st4 write data
    output logic                    o_fpu_st4_we, // Floating-point unit st4 write enable
    output logic      [79: 0]       o_fpu_st5_wdata, // Floating-point unit st5 write data
    output logic                    o_fpu_st5_we, // Floating-point unit st5 write enable
    output logic      [79: 0]       o_fpu_st6_wdata, // Floating-point unit st6 write data
    output logic                    o_fpu_st6_we, // Floating-point unit st6 write enable
    output logic      [79: 0]       o_fpu_st7_wdata, // Floating-point unit st7 write data
    output logic                    o_fpu_st7_we, // Floating-point unit st7 write enable
    output logic      [31: 0]       o_lsu_mmu_effective_address, // Load/store unit MMU effective address
    output logic                    o_lsu_mmu_is_write, // Load/store unit MMU is write
    output logic      [2: 0]        o_lsu_mmu_segment_index, // Load/store unit MMU segment index
    output logic                    o_lsu_mmu_start, // Load/store unit MMU start
    output logic      [7: 0]        o_wrb_gpr_write_data_AH, // Writeback general-purpose register write data ah
    output logic      [7: 0]        o_wrb_gpr_write_data_AL, // Writeback general-purpose register write data al
    output logic      [15: 0]       o_wrb_gpr_write_data_AX, // Writeback general-purpose register write data ax
    output logic      [7: 0]        o_wrb_gpr_write_data_BH, // Writeback general-purpose register write data bh
    output logic      [7: 0]        o_wrb_gpr_write_data_BL, // Writeback general-purpose register write data bl
    output logic      [15: 0]       o_wrb_gpr_write_data_BP, // Writeback general-purpose register write data bp
    output logic      [15: 0]       o_wrb_gpr_write_data_BX, // Writeback general-purpose register write data bx
    output logic      [7: 0]        o_wrb_gpr_write_data_CH, // Writeback general-purpose register write data ch
    output logic      [7: 0]        o_wrb_gpr_write_data_CL, // Writeback general-purpose register write data count low
    output logic      [15: 0]       o_wrb_gpr_write_data_CX, // Writeback general-purpose register write data cx
    output logic      [7: 0]        o_wrb_gpr_write_data_DH, // Writeback general-purpose register write data dh
    output logic      [15: 0]       o_wrb_gpr_write_data_DI, // Writeback general-purpose register write data di
    output logic      [7: 0]        o_wrb_gpr_write_data_DL, // Writeback general-purpose register write data dl
    output logic      [15: 0]       o_wrb_gpr_write_data_DX, // Writeback general-purpose register write data dx
    output logic      [31: 0]       o_wrb_gpr_write_data_EAX, // Writeback general-purpose register write data eax
    output logic      [31: 0]       o_wrb_gpr_write_data_EBP, // Writeback general-purpose register write data ebp
    output logic      [31: 0]       o_wrb_gpr_write_data_EBX, // Writeback general-purpose register write data ebx
    output logic      [31: 0]       o_wrb_gpr_write_data_ECX, // Writeback general-purpose register write data ecx
    output logic      [31: 0]       o_wrb_gpr_write_data_EDI, // Writeback general-purpose register write data edi
    output logic      [31: 0]       o_wrb_gpr_write_data_EDX, // Writeback general-purpose register write data edx
    output logic      [31: 0]       o_wrb_gpr_write_data_ESI, // Writeback general-purpose register write data esi
    output logic      [15: 0]       o_wrb_gpr_write_data_SI, // Writeback general-purpose register write data si
    output logic      [15: 0]       o_wrb_gpr_write_data_SP, // Writeback general-purpose register write data sp
    output logic                    o_wrb_gpr_write_enable_AH, // Writeback general-purpose register write enable ah
    output logic                    o_wrb_gpr_write_enable_AL, // Writeback general-purpose register write enable al
    output logic                    o_wrb_gpr_write_enable_AX, // Writeback general-purpose register write enable ax
    output logic                    o_wrb_gpr_write_enable_BH, // Writeback general-purpose register write enable bh
    output logic                    o_wrb_gpr_write_enable_BL, // Writeback general-purpose register write enable bl
    output logic                    o_wrb_gpr_write_enable_BP, // Writeback general-purpose register write enable bp
    output logic                    o_wrb_gpr_write_enable_BX, // Writeback general-purpose register write enable bx
    output logic                    o_wrb_gpr_write_enable_CH, // Writeback general-purpose register write enable ch
    output logic                    o_wrb_gpr_write_enable_CL, // Writeback general-purpose register write enable count low
    output logic                    o_wrb_gpr_write_enable_CX, // Writeback general-purpose register write enable cx
    output logic                    o_wrb_gpr_write_enable_DH, // Writeback general-purpose register write enable dh
    output logic                    o_wrb_gpr_write_enable_DI, // Writeback general-purpose register write enable di
    output logic                    o_wrb_gpr_write_enable_DL, // Writeback general-purpose register write enable dl
    output logic                    o_wrb_gpr_write_enable_DX, // Writeback general-purpose register write enable dx
    output logic                    o_wrb_gpr_write_enable_EAX, // Writeback general-purpose register write enable eax
    output logic                    o_wrb_gpr_write_enable_EBP, // Writeback general-purpose register write enable ebp
    output logic                    o_wrb_gpr_write_enable_EBX, // Writeback general-purpose register write enable ebx
    output logic                    o_wrb_gpr_write_enable_ECX, // Writeback general-purpose register write enable ecx
    output logic                    o_wrb_gpr_write_enable_EDI, // Writeback general-purpose register write enable edi
    output logic                    o_wrb_gpr_write_enable_EDX, // Writeback general-purpose register write enable edx
    output logic                    o_wrb_gpr_write_enable_ESI, // Writeback general-purpose register write enable esi
    output logic                    o_wrb_gpr_write_enable_SI, // Writeback general-purpose register write enable si
    output logic                    o_wrb_gpr_write_enable_SP, // Writeback general-purpose register write enable sp
    output logic                    o_pipe_hlt, // Pipe hlt
    output logic      [31: 0]       o_pipe_mem_addr, // Pipe memory address
    output logic                    o_pipe_mem_valid, // Indicates a valid pipe memory transfer
    output logic      [31: 0]       o_pipe_mem_wdata, // Pipe memory write data
    output logic                    o_pipe_mem_we, // Pipe memory write enable
    output logic      [31: 0]       o_slu_bus_addr, // Slu bus address
    output logic                    o_slu_bus_valid, // Indicates a valid slu bus transfer
    output logic      [31: 0]       o_slu_bus_wdata, // Slu bus write data
    output logic                    o_slu_bus_we, // Slu bus write enable
    output logic                    o_slu_busy, // Indicates slu is busy
    output logic                    o_slu_idu_busy, // Indicates slu idu is busy
    output logic                    o_slu_far_ret_esp_we, // Slu far return esp write enable
    output logic      [31: 0]       o_slu_far_ret_new_esp_r, // Slu far return new esp read
    output logic      [31: 0]       o_slu_ip_write_data, // Slu instruction pointer write data
    output logic                    o_slu_ip_write_enable, // Enables slu instruction pointer write
    output logic                    o_slu_seg_gp_fault, // Slu segment gp fault
    output logic                    o_slu_seg_np_fault, // Slu segment np fault
    output logic                    o_slu_seg_ss_fault, // Slu segment ss fault
    output logic      [63: 0]       o_slu_seg_write_descriptor, // Slu segment write descriptor
    output logic                    o_slu_seg_write_enable, // Enables slu segment write
    output logic      [2: 0]        o_slu_seg_write_index, // Slu segment write index
    output logic      [15: 0]       o_slu_seg_write_selector, // Slu segment write selector
    output logic                    o_v86_trap_gp, // V86 trap gp
    output logic                    o_x87_nm, // X87 nm
    output logic                    o_x87_pending, // X87 pending
    input  logic [63: 0]            i_sr_msr_tsc, // Sr MSR tsc
    input  logic [1: 0][39: 0]      i_sr_msr_pmc, // Sr MSR pmc
    input  logic [1: 0][31: 0]      i_sr_msr_event_select, // Sr MSR event select
    input  logic [63: 0]            i_sr_msr_sysenter_cs, // Sr MSR sysenter chip select
    input  logic [63: 0]            i_sr_msr_sysenter_esp, // Sr MSR sysenter esp
    input  logic [63: 0]            i_sr_msr_sysenter_eip, // Sr MSR sysenter instruction pointer
    input  logic [63: 0]            i_sr_msr_pat, // Sr MSR pat
    input  logic [63: 0]            i_sr_msr_mtrrdef, // Sr MSR mtrrdef
    input  logic [7: 0][63: 0]      i_sr_msr_mtrr_base, // Sr MSR mtrr base
    input  logic [7: 0][63: 0]      i_sr_msr_mtrr_mask, // Sr MSR mtrr mask
    input  logic [15: 0]            i_sr_ldt_selector, // Sr ldt selector
    input  logic [15: 0]            i_sr_tr_selector, // Sr tr selector
    input  logic [7: 0][31: 0]      i_sr_dr_data, // Sr debug register data
    input  logic [7: 0][31: 0]      i_sr_testreg_data, // Sr testreg data
    output logic                    o_sr_msr_write_valid, // Indicates a valid sr MSR write transfer
    output logic [31: 0]            o_sr_msr_address, // Sr MSR address
    output logic [63: 0]            o_sr_msr_wdata, // Sr MSR write data
    output logic                    o_sr_pmc_user, // Sr pmc user
    output logic                    o_sr_ldt_we, // Sr ldt write enable
    output logic [15: 0]            o_sr_ldt_wdata, // Sr ldt write data
    output logic                    o_sr_tr_sel_we, // Sr tr select write enable
    output logic [15: 0]            o_sr_tr_sel_wdata, // Sr tr select write data
    output logic                    o_sr_dr_we, // Sr debug register write enable
    output logic [2: 0]             o_sr_dr_widx, // Sr debug register widx
    output logic [31: 0]            o_sr_dr_wdata, // Sr debug register write data
    output logic                    o_sr_testreg_we, // Sr testreg write enable
    output logic [2: 0]             o_sr_testreg_widx, // Sr testreg widx
    output logic [31: 0]            o_sr_testreg_wdata, // Sr testreg write data
    input  logic                    clk, // Module clock
    input  logic                    rst_n // Active-low reset
);

    logic [31: 0]             exu_far_ret_new_esp;
    logic                     exu_far_ret_new_esp_valid;
    logic                     exu_issue_valid;
    logic                     exu_lsu_seg_force;
    logic [ 2: 0]             exu_lsu_seg_index;
    logic [31: 0]             exu_seg_load_far_offset;
    logic [15: 0]             exu_seg_load_far_selector;
    logic [ 1: 0]             exu_seg_load_op_type;
    logic [15: 0]             exu_seg_load_selector;
    logic [ 2: 0]             exu_seg_load_target_index;
    logic                     exu_seg_load_valid;
    logic                     fpu_exception_r;
    logic                     mem_done;
    logic [31: 0]             mem_rdata;
    logic                     reg_uop_is_misc;
    logic                     slu_ready;
    logic                     stack_addr_32;

    exu u_exu (
        .i_uop_valid             (exu_issue_valid),
        .i_uop                   (i_reg_uop),
        .o_stage_ready           (o_exu_stage_ready),
        .o_stage_valid           (o_exu_valid),
        .o_multicycle_stall      (o_multicycle_stall),
        .i_wrb_ready             (1'b1),
        .i_mem_done              (mem_done),
        .i_mem_rdata             (mem_rdata),
        .i_gdtr_base             (i_gdtr_base),
        .i_gdtr_limit            (i_gdtr_limit),
        .i_idtr_base             (i_idtr_base),
        .i_idtr_limit            (i_idtr_limit),
        .i_src1_data             (i_reg_src1),
        .i_src2_data             (i_reg_src2),
        .i_src3_data             (i_reg_src3),
        .i_gpr_eax               (i_gpr_eax),
        .i_gpr_ebx               (i_gpr_ebx),
        .i_gpr_edx               (i_gpr_edx),
        .i_gpr_esp               (i_gpr_esp),
        .i_stack_addr_32         (stack_addr_32),
        .i_gpr_ebp               (i_gpr_ebp),
        .i_gpr_ecx               (i_gpr_ecx),
        .i_gpr_esi               (i_gpr_esi),
        .i_gpr_edi               (i_gpr_edi),
        .i_cr0_data              (i_cr0_data),
        .i_cpl                   (i_cpl),
        .i_vm                    (i_vm),
        .i_cr2_data              (i_cr2_data),
        .i_cr3_data              (i_cr3_data),
        .i_cr4_data              (i_cr4_data),
        .i_eip                   (i_eip),
        .i_cs_selector           (i_segment_selector[`index_reg_seg__CS]),
        .i_segment_selector      (i_segment_selector),
        .i_slu_ready             (slu_ready),
        .i_cf                    (i_reg_cf),
        .i_pf                    (i_reg_pf),
        .i_af                    (i_reg_af),
        .i_zf                    (i_reg_zf),
        .i_sf                    (i_reg_sf),
        .i_of                    (i_reg_of),
        .i_if_flag               (i_if_flag),
        .i_df                    (i_df),
        .i_iopl                  (i_iopl),
        .o_wrb_gpr_enable_EAX    (o_wrb_gpr_write_enable_EAX),
        .o_wrb_gpr_enable_AX     (o_wrb_gpr_write_enable_AX),
        .o_wrb_gpr_enable_AL     (o_wrb_gpr_write_enable_AL),
        .o_wrb_gpr_enable_AH     (o_wrb_gpr_write_enable_AH),
        .o_wrb_gpr_enable_EBX    (o_wrb_gpr_write_enable_EBX),
        .o_wrb_gpr_enable_BX     (o_wrb_gpr_write_enable_BX),
        .o_wrb_gpr_enable_BL     (o_wrb_gpr_write_enable_BL),
        .o_wrb_gpr_enable_BH     (o_wrb_gpr_write_enable_BH),
        .o_wrb_gpr_enable_ECX    (o_wrb_gpr_write_enable_ECX),
        .o_wrb_gpr_enable_CX     (o_wrb_gpr_write_enable_CX),
        .o_wrb_gpr_enable_CL     (o_wrb_gpr_write_enable_CL),
        .o_wrb_gpr_enable_CH     (o_wrb_gpr_write_enable_CH),
        .o_wrb_gpr_enable_EDX    (o_wrb_gpr_write_enable_EDX),
        .o_wrb_gpr_enable_DX     (o_wrb_gpr_write_enable_DX),
        .o_wrb_gpr_enable_DL     (o_wrb_gpr_write_enable_DL),
        .o_wrb_gpr_enable_DH     (o_wrb_gpr_write_enable_DH),
        .o_wrb_gpr_enable_ESP    (o_exu_gpr_esp_we),
        .o_wrb_gpr_enable_SP     (o_wrb_gpr_write_enable_SP),
        .o_wrb_gpr_enable_EBP    (o_wrb_gpr_write_enable_EBP),
        .o_wrb_gpr_enable_BP     (o_wrb_gpr_write_enable_BP),
        .o_wrb_gpr_enable_ESI    (o_wrb_gpr_write_enable_ESI),
        .o_wrb_gpr_enable_SI     (o_wrb_gpr_write_enable_SI),
        .o_wrb_gpr_enable_EDI    (o_wrb_gpr_write_enable_EDI),
        .o_wrb_gpr_enable_DI     (o_wrb_gpr_write_enable_DI),
        .o_wrb_seg_enable_es     (o_exu_seg_es),
        .o_wrb_seg_enable_cs     (o_exu_seg_cs),
        .o_wrb_seg_enable_ss     (o_exu_seg_ss),
        .o_wrb_seg_enable_ds     (o_exu_seg_ds),
        .o_wrb_seg_enable_fs     (o_exu_seg_fs),
        .o_wrb_seg_enable_gs     (o_exu_seg_gs),
        .o_wrb_seg_selector      (o_exu_seg_selector),
        .o_wrb_seg_descriptor    (o_exu_seg_descriptor),
        .o_seg_load_valid        (exu_seg_load_valid),
        .o_seg_load_op_type      (exu_seg_load_op_type),
        .o_seg_load_target_index (exu_seg_load_target_index),
        .o_seg_load_selector     (exu_seg_load_selector),
        .o_seg_load_far_offset   (exu_seg_load_far_offset),
        .o_seg_load_far_selector (exu_seg_load_far_selector),
        .o_fast_seg_valid        (o_fast_seg_valid),
        .o_fast_seg_exit         (o_fast_seg_exit),
        .o_fast_seg_base         (o_fast_seg_base),
        .o_exc_ud_valid          (o_exu_exc_ud_valid),
        .o_exc_de_valid          (o_exu_exc_de_valid),
        .o_exc_gp_valid          (o_exu_exc_gp_valid),
        .o_exc_br_valid          (o_exu_exc_br_valid),
        .o_far_ret_new_esp_valid (exu_far_ret_new_esp_valid),
        .o_far_ret_new_esp       (exu_far_ret_new_esp),
        .o_wrb_gpr_data_EAX      (o_wrb_gpr_write_data_EAX),
        .o_wrb_gpr_data_AX       (o_wrb_gpr_write_data_AX),
        .o_wrb_gpr_data_AL       (o_wrb_gpr_write_data_AL),
        .o_wrb_gpr_data_AH       (o_wrb_gpr_write_data_AH),
        .o_wrb_gpr_data_EBX      (o_wrb_gpr_write_data_EBX),
        .o_wrb_gpr_data_BX       (o_wrb_gpr_write_data_BX),
        .o_wrb_gpr_data_BL       (o_wrb_gpr_write_data_BL),
        .o_wrb_gpr_data_BH       (o_wrb_gpr_write_data_BH),
        .o_wrb_gpr_data_ECX      (o_wrb_gpr_write_data_ECX),
        .o_wrb_gpr_data_CX       (o_wrb_gpr_write_data_CX),
        .o_wrb_gpr_data_CL       (o_wrb_gpr_write_data_CL),
        .o_wrb_gpr_data_CH       (o_wrb_gpr_write_data_CH),
        .o_wrb_gpr_data_EDX      (o_wrb_gpr_write_data_EDX),
        .o_wrb_gpr_data_DX       (o_wrb_gpr_write_data_DX),
        .o_wrb_gpr_data_DL       (o_wrb_gpr_write_data_DL),
        .o_wrb_gpr_data_DH       (o_wrb_gpr_write_data_DH),
        .o_wrb_gpr_data_ESP      (o_exu_gpr_esp_data),
        .o_wrb_gpr_data_SP       (o_wrb_gpr_write_data_SP),
        .o_wrb_gpr_data_EBP      (o_wrb_gpr_write_data_EBP),
        .o_wrb_gpr_data_BP       (o_wrb_gpr_write_data_BP),
        .o_wrb_gpr_data_ESI      (o_wrb_gpr_write_data_ESI),
        .o_wrb_gpr_data_SI       (o_wrb_gpr_write_data_SI),
        .o_wrb_gpr_data_EDI      (o_wrb_gpr_write_data_EDI),
        .o_wrb_gpr_data_DI       (o_wrb_gpr_write_data_DI),
        .o_wrb_flags_enable      (o_exu_flags_enable),
        .o_wrb_flags_data        (o_exu_flags_data),
        .o_wrb_ip_enable         (o_exu_ip_enable),
        .o_wrb_ip_data           (o_exu_ip_data),
        .o_gdtr_write_enable     (o_exu_gdtr_we),
        .o_gdtr_write_limit      (o_exu_gdtr_limit),
        .o_gdtr_write_base       (o_exu_gdtr_base),
        .o_idtr_write_enable     (o_exu_idtr_we),
        .o_idtr_write_limit      (o_exu_idtr_limit),
        .o_idtr_write_base       (o_exu_idtr_base),
        .o_cr_write_enable       (o_exu_cr_we),
        .o_cr_write_index        (o_exu_cr_index),
        .o_cr_write_data         (o_exu_cr_data),
        .o_invlpg_cmd            (o_exu_invlpg_cmd),
        .o_invlpg_linear         (o_exu_invlpg_linear),
        .o_data_io_access        (o_exu_data_io),
        .o_mem_valid             (o_exu_mem_valid),
        .o_mem_write_enable      (o_exu_mem_we),
        .o_mem_size              (o_exu_mem_size),
        .o_mem_address           (o_exu_mem_addr),
        .o_mem_write_data        (o_exu_mem_wdata),
        .o_lsu_seg_force         (exu_lsu_seg_force),
        .o_lsu_seg_index         (exu_lsu_seg_index),
        .i_fpu_st0               (i_fpu_st0),
        .i_fpu_st1               (i_fpu_st1),
        .i_fpu_st2               (i_fpu_st2),
        .i_fpu_st3               (i_fpu_st3),
        .i_fpu_st4               (i_fpu_st4),
        .i_fpu_st5               (i_fpu_st5),
        .i_fpu_st6               (i_fpu_st6),
        .i_fpu_st7               (i_fpu_st7),
        .i_fpu_fcw               (i_fpu_fcw),
        .i_fpu_fsw               (i_fpu_fsw),
        .o_fpu_st0_we            (o_fpu_st0_we),
        .o_fpu_st0_wdata         (o_fpu_st0_wdata),
        .o_fpu_st1_we            (o_fpu_st1_we),
        .o_fpu_st1_wdata         (o_fpu_st1_wdata),
        .o_fpu_st2_we            (o_fpu_st2_we),
        .o_fpu_st2_wdata         (o_fpu_st2_wdata),
        .o_fpu_st3_we            (o_fpu_st3_we),
        .o_fpu_st3_wdata         (o_fpu_st3_wdata),
        .o_fpu_st4_we            (o_fpu_st4_we),
        .o_fpu_st4_wdata         (o_fpu_st4_wdata),
        .o_fpu_st5_we            (o_fpu_st5_we),
        .o_fpu_st5_wdata         (o_fpu_st5_wdata),
        .o_fpu_st6_we            (o_fpu_st6_we),
        .o_fpu_st6_wdata         (o_fpu_st6_wdata),
        .o_fpu_st7_we            (o_fpu_st7_we),
        .o_fpu_st7_wdata         (o_fpu_st7_wdata),
        .o_fpu_fsw_we            (o_fpu_fsw_we),
        .o_fpu_fsw_wdata         (o_fpu_fsw_wdata),
        .o_fpu_fcw_we            (o_fpu_fcw_we),
        .o_fpu_fcw_wdata         (o_fpu_fcw_wdata),
        .o_fpu_exception         (fpu_exception_r),
        .o_software_int_valid    (o_exu_software_int_valid),
        .o_software_int_vector   (o_exu_software_int_vector),
        .o_software_int_eip      (o_exu_software_int_eip),
        .o_iret_valid            (o_exu_iret_valid),
        .i_sr_msr_tsc                 (i_sr_msr_tsc),
        .i_sr_msr_pmc                 (i_sr_msr_pmc),
        .i_sr_msr_event_select        (i_sr_msr_event_select),
        .i_sr_msr_sysenter_cs         (i_sr_msr_sysenter_cs),
        .i_sr_msr_sysenter_esp        (i_sr_msr_sysenter_esp),
        .i_sr_msr_sysenter_eip        (i_sr_msr_sysenter_eip),
        .i_sr_msr_pat                 (i_sr_msr_pat),
        .i_sr_msr_mtrrdef             (i_sr_msr_mtrrdef),
        .i_sr_msr_mtrr_base           (i_sr_msr_mtrr_base),
        .i_sr_msr_mtrr_mask           (i_sr_msr_mtrr_mask),
        .i_sr_ldt_selector            (i_sr_ldt_selector),
        .i_sr_tr_selector             (i_sr_tr_selector),
        .i_sr_dr_data                 (i_sr_dr_data),
        .i_sr_testreg_data            (i_sr_testreg_data),
        .o_sr_msr_write_valid         (o_sr_msr_write_valid),
        .o_sr_msr_address             (o_sr_msr_address),
        .o_sr_msr_wdata               (o_sr_msr_wdata),
        .o_sr_pmc_user                (o_sr_pmc_user),
        .o_sr_ldt_we                  (o_sr_ldt_we),
        .o_sr_ldt_wdata               (o_sr_ldt_wdata),
        .o_sr_tr_sel_we               (o_sr_tr_sel_we),
        .o_sr_tr_sel_wdata            (o_sr_tr_sel_wdata),
        .o_sr_dr_we                   (o_sr_dr_we),
        .o_sr_dr_widx                 (o_sr_dr_widx),
        .o_sr_dr_wdata                (o_sr_dr_wdata),
        .o_sr_testreg_we              (o_sr_testreg_we),
        .o_sr_testreg_widx            (o_sr_testreg_widx),
        .o_sr_testreg_wdata           (o_sr_testreg_wdata),
        .clk                     (clk),
        .rst_n                   (rst_n)
    );

    exu_memory_control u_exu_memory_control (
        .i_exu_data_io               (o_exu_data_io),
        .i_exu_lsu_seg_force         (exu_lsu_seg_force),
        .i_exu_lsu_seg_index         (exu_lsu_seg_index),
        .i_exu_mem_addr              (o_exu_mem_addr),
        .i_exu_mem_valid             (o_exu_mem_valid),
        .i_exu_mem_wdata             (o_exu_mem_wdata),
        .i_exu_mem_we                (o_exu_mem_we),
        .i_data_data_read            (i_data_data_read),
        .i_lsu_mmu_busy              (i_lsu_mmu_busy),
        .i_lsu_mmu_done              (i_lsu_mmu_done),
        .i_lsu_mmu_page_fault        (i_lsu_mmu_page_fault),
        .i_lsu_mmu_physical_address  (i_lsu_mmu_physical_address),
        .i_lsu_mmu_segment_fault     (i_lsu_mmu_segment_fault),
        .i_pipe_mem_ready            (i_pipe_mem_ready),
        .i_reg_uop                   (i_reg_uop),
        .i_reg_uop_is_misc           (reg_uop_is_misc),
        .o_mem_busy                  (o_mem_busy),
        .o_mem_done                  (mem_done),
        .o_mem_rdata                 (mem_rdata),
        .o_lsu_mmu_effective_address (o_lsu_mmu_effective_address),
        .o_lsu_mmu_is_write          (o_lsu_mmu_is_write),
        .o_lsu_mmu_segment_index     (o_lsu_mmu_segment_index),
        .o_lsu_mmu_start             (o_lsu_mmu_start),
        .o_pipe_mem_addr             (o_pipe_mem_addr),
        .o_pipe_mem_valid            (o_pipe_mem_valid),
        .o_pipe_mem_wdata            (o_pipe_mem_wdata),
        .o_pipe_mem_we               (o_pipe_mem_we),
        .clk                         (clk),
        .rst_n                       (rst_n)
    );

    exu_segment_control u_exu_segment_control (
        .i_eiu_cs_selector           (i_eiu_cs_selector),
        .i_eiu_cs_valid              (i_eiu_cs_valid),
        .i_eiu_new_eip               (i_eiu_new_eip),
        .i_exu_far_ret_new_esp       (exu_far_ret_new_esp),
        .i_exu_seg_load_far_offset   (exu_seg_load_far_offset),
        .i_exu_seg_load_far_selector (exu_seg_load_far_selector),
        .i_exu_seg_load_op_type      (exu_seg_load_op_type),
        .i_exu_seg_load_selector     (exu_seg_load_selector),
        .i_exu_seg_load_target_index (exu_seg_load_target_index),
        .i_exu_seg_load_valid        (exu_seg_load_valid),
        .i_cpl                       (i_cpl),
        .i_data_data_read            (i_data_data_read),
        .i_data_ready                (i_data_ready),
        .i_gdtr_base                 (i_gdtr_base),
        .i_gdtr_limit                (i_gdtr_limit),
        .i_protected_mode            (i_protected_mode),
        .o_slu_bus_addr              (o_slu_bus_addr),
        .o_slu_bus_valid             (o_slu_bus_valid),
        .o_slu_bus_wdata             (o_slu_bus_wdata),
        .o_slu_bus_we                (o_slu_bus_we),
        .o_slu_busy                  (o_slu_busy),
        .o_slu_idu_busy              (o_slu_idu_busy),
        .o_slu_far_ret_esp_we        (o_slu_far_ret_esp_we),
        .o_slu_far_ret_new_esp_r     (o_slu_far_ret_new_esp_r),
        .o_slu_ip_write_data         (o_slu_ip_write_data),
        .o_slu_ip_write_enable       (o_slu_ip_write_enable),
        .o_slu_ready                 (slu_ready),
        .o_slu_seg_gp_fault          (o_slu_seg_gp_fault),
        .o_slu_seg_np_fault          (o_slu_seg_np_fault),
        .o_slu_seg_ss_fault          (o_slu_seg_ss_fault),
        .o_slu_seg_write_descriptor  (o_slu_seg_write_descriptor),
        .o_slu_seg_write_enable      (o_slu_seg_write_enable),
        .o_slu_seg_write_index       (o_slu_seg_write_index),
        .o_slu_seg_write_selector    (o_slu_seg_write_selector),
        .clk                         (clk),
        .rst_n                       (rst_n)
    );

    exu_issue_control u_exu_issue_control (
        .i_fpu_exception_r    (fpu_exception_r),
        .i_cr0_data           (i_cr0_data),
        .i_fpu_fsw            (i_fpu_fsw),
        .i_iopl               (i_iopl),
        .i_protected_mode     (i_protected_mode),
        .i_segment_descriptor (i_segment_descriptor),
        .i_vm                 (i_vm),
        // The architectural status register already contains the last commit.
        .i_fpu_fsw_wdata      (i_fpu_fsw),
        .i_fpu_fsw_we         (1'b0),
        .i_reg_stage_valid    (i_reg_stage_valid),
        .i_reg_uop            (i_reg_uop),
        .o_issue_valid        (exu_issue_valid),
        .o_mmx_nm             (o_mmx_nm),
        .o_mmx_ud             (o_mmx_ud),
        .o_pipe_hlt           (o_pipe_hlt),
        .o_reg_uop_is_misc    (reg_uop_is_misc),
        .o_stack_addr_32      (stack_addr_32),
        .o_v86_trap_gp        (o_v86_trap_gp),
        .o_x87_nm             (o_x87_nm),
        .o_x87_pending        (o_x87_pending),
        .clk                  (clk),
        .rst_n                (rst_n)
    );

endmodule
