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
//  File       : exu.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-02 09:09:07 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Top-level execute stage that receives micro-ops and operands, dispatches
//  them to parallel EXU units, sequences multi-cycle
//  memory/string/stack/MMX/x87 operations and produces write-back and flag
//  results.
// ----------------------------------------------------------------------------
//  Description:
//  The execute stage receives a micro-op and register operands from the
//  pipeline and dispatches them to arithmetic, logic, branch, memory, system,
//  MMX and x87 execution paths. It selects the resulting data and status flags
//  for the writeback interface and generates register write enables for the
//  affected architectural destinations.
//
//  Combinational dispatch selects the operation and operand sources from the
//  micro-op fields. Memory operations retain pending destination and address
//  information across clock cycles. Returned memory data is aligned and
//  interpreted according to the access size before writeback. Stack, string
//  and far control transfers can require multiple steps and retain their
//  progress in clocked state.
//
//  The stage reports multicycle stalls while required memory or translation
//  work is outstanding. Memory completion and downstream writeback readiness
//  participate in the stage completion handshake. Active-low asynchronous
//  reset initializes the control state and pending operations.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu (
    // =========================
    // Pipeline handshake
    // =========================
    input  logic                    i_uop_valid, // Indicates a valid micro-operation transfer
    input  micro_op_t               i_uop, // Micro-operation
    output logic                    o_stage_ready, // Indicates readiness for stage
    output logic                    o_stage_valid, // Indicates a valid stage transfer
    output logic                    o_multicycle_stall, // Multicycle stall
    input  logic                    i_wrb_ready, // Indicates readiness for writeback

    input  logic                    i_mem_done, // Memory done
    input  logic      [31: 0]       i_mem_rdata, // Memory read data
    input  logic      [31: 0]       i_gdtr_base, // GDTR base
    input  logic      [15: 0]       i_gdtr_limit, // GDTR limit
    input  logic      [31: 0]       i_idtr_base, // IDTR base
    input  logic      [15: 0]       i_idtr_limit, // IDTR limit

    // =========================
    // Operand data from reg_read
    // =========================
    input  logic      [31: 0]       i_src1_data, // Source 1 data
    input  logic      [31: 0]       i_src2_data, // Source 2 data
    input  logic      [31: 0]       i_src3_data, // Src3 data
    input  logic      [31: 0]       i_gpr_eax, // General-purpose register eax
    input  logic      [31: 0]       i_gpr_ebx, // General-purpose register ebx
    input  logic      [31: 0]       i_gpr_edx, // General-purpose register edx
    input  logic      [31: 0]       i_gpr_esp, // General-purpose register esp
    input  logic                    i_stack_addr_32, // Stack address 32
    input  logic      [31: 0]       i_gpr_ebp, // General-purpose register ebp
    input  logic      [31: 0]       i_gpr_ecx, // General-purpose register ecx
    input  logic      [31: 0]       i_gpr_esi, // General-purpose register esi
    input  logic      [31: 0]       i_gpr_edi, // General-purpose register edi
    input  logic      [31: 0]       i_cr0_data, // CR0 data
    input  logic      [1: 0]        i_cpl, // Current privilege level
    input  logic                    i_vm, // Virtual 8086 mode flag
    input  logic      [31: 0]       i_cr2_data, // Cr2 data
    input  logic      [31: 0]       i_cr3_data, // CR3 data
    input  logic      [31: 0]       i_cr4_data, // CR4 data
    input  logic      [31: 0]       i_eip, // Instruction pointer
    input  logic      [15: 0]       i_cs_selector, // Chip select selector
    input  logic      [5: 0][15: 0] i_segment_selector, // Segment selector
    input  logic                    i_slu_ready, // Indicates readiness for slu

    // =========================
    // Flag inputs from reg_read
    // =========================
    input  logic                    i_cf, // Carry flag
    input  logic                    i_pf, // Parity flag
    input  logic                    i_af, // Auxiliary carry flag
    input  logic                    i_zf, // Zero flag
    input  logic                    i_sf, // Sign flag
    input  logic                    i_of, // Overflow flag
    input  logic                    i_if_flag, // If flag
    input  logic                    i_df, // Direction flag
    input  logic      [1: 0]        i_iopl, // I/O privilege level

    // =========================
    // Write-back outputs to cpu_core
    // =========================
    output logic                    o_wrb_gpr_enable_EAX, // Writeback general-purpose register enable eax
    output logic                    o_wrb_gpr_enable_AX, // Writeback general-purpose register enable ax
    output logic                    o_wrb_gpr_enable_AL, // Writeback general-purpose register enable al
    output logic                    o_wrb_gpr_enable_AH, // Writeback general-purpose register enable ah
    output logic                    o_wrb_gpr_enable_EBX, // Writeback general-purpose register enable ebx
    output logic                    o_wrb_gpr_enable_BX, // Writeback general-purpose register enable bx
    output logic                    o_wrb_gpr_enable_BL, // Writeback general-purpose register enable bl
    output logic                    o_wrb_gpr_enable_BH, // Writeback general-purpose register enable bh
    output logic                    o_wrb_gpr_enable_ECX, // Writeback general-purpose register enable ecx
    output logic                    o_wrb_gpr_enable_CX, // Writeback general-purpose register enable cx
    output logic                    o_wrb_gpr_enable_CL, // Writeback general-purpose register enable count low
    output logic                    o_wrb_gpr_enable_CH, // Writeback general-purpose register enable ch
    output logic                    o_wrb_gpr_enable_EDX, // Writeback general-purpose register enable edx
    output logic                    o_wrb_gpr_enable_DX, // Writeback general-purpose register enable dx
    output logic                    o_wrb_gpr_enable_DL, // Writeback general-purpose register enable dl
    output logic                    o_wrb_gpr_enable_DH, // Writeback general-purpose register enable dh
    output logic                    o_wrb_gpr_enable_ESP, // Writeback general-purpose register enable esp
    output logic                    o_wrb_gpr_enable_SP, // Writeback general-purpose register enable sp
    output logic                    o_wrb_gpr_enable_EBP, // Writeback general-purpose register enable ebp
    output logic                    o_wrb_gpr_enable_BP, // Writeback general-purpose register enable bp
    output logic                    o_wrb_gpr_enable_ESI, // Writeback general-purpose register enable esi
    output logic                    o_wrb_gpr_enable_SI, // Writeback general-purpose register enable si
    output logic                    o_wrb_gpr_enable_EDI, // Writeback general-purpose register enable edi
    output logic                    o_wrb_gpr_enable_DI, // Writeback general-purpose register enable di
    output logic      [31: 0]       o_wrb_gpr_data_EAX, // Writeback general-purpose register data eax
    output logic      [15: 0]       o_wrb_gpr_data_AX, // Writeback general-purpose register data ax
    output logic      [7: 0]        o_wrb_gpr_data_AL, // Writeback general-purpose register data al
    output logic      [7: 0]        o_wrb_gpr_data_AH, // Writeback general-purpose register data ah
    output logic      [31: 0]       o_wrb_gpr_data_EBX, // Writeback general-purpose register data ebx
    output logic      [15: 0]       o_wrb_gpr_data_BX, // Writeback general-purpose register data bx
    output logic      [7: 0]        o_wrb_gpr_data_BL, // Writeback general-purpose register data bl
    output logic      [7: 0]        o_wrb_gpr_data_BH, // Writeback general-purpose register data bh
    output logic      [31: 0]       o_wrb_gpr_data_ECX, // Writeback general-purpose register data ecx
    output logic      [15: 0]       o_wrb_gpr_data_CX, // Writeback general-purpose register data cx
    output logic      [7: 0]        o_wrb_gpr_data_CL, // Writeback general-purpose register data count low
    output logic      [7: 0]        o_wrb_gpr_data_CH, // Writeback general-purpose register data ch
    output logic      [31: 0]       o_wrb_gpr_data_EDX, // Writeback general-purpose register data edx
    output logic      [15: 0]       o_wrb_gpr_data_DX, // Writeback general-purpose register data dx
    output logic      [7: 0]        o_wrb_gpr_data_DL, // Writeback general-purpose register data dl
    output logic      [7: 0]        o_wrb_gpr_data_DH, // Writeback general-purpose register data dh
    output logic      [31: 0]       o_wrb_gpr_data_ESP, // Writeback general-purpose register data esp
    output logic      [15: 0]       o_wrb_gpr_data_SP, // Writeback general-purpose register data sp
    output logic      [31: 0]       o_wrb_gpr_data_EBP, // Writeback general-purpose register data ebp
    output logic      [15: 0]       o_wrb_gpr_data_BP, // Writeback general-purpose register data bp
    output logic      [31: 0]       o_wrb_gpr_data_ESI, // Writeback general-purpose register data esi
    output logic      [15: 0]       o_wrb_gpr_data_SI, // Writeback general-purpose register data si
    output logic      [31: 0]       o_wrb_gpr_data_EDI, // Writeback general-purpose register data edi
    output logic      [15: 0]       o_wrb_gpr_data_DI, // Writeback general-purpose register data di
    output logic                    o_wrb_seg_enable_es, // Writeback segment enable es
    output logic                    o_wrb_seg_enable_cs, // Writeback segment enable chip select
    output logic                    o_wrb_seg_enable_ss, // Writeback segment enable ss
    output logic                    o_wrb_seg_enable_ds, // Writeback segment enable ds
    output logic                    o_wrb_seg_enable_fs, // Writeback segment enable fs
    output logic                    o_wrb_seg_enable_gs, // Writeback segment enable gs
    output logic      [15: 0]       o_wrb_seg_selector, // Writeback segment selector
    output logic      [63: 0]       o_wrb_seg_descriptor, // Writeback segment descriptor

    output logic                    o_seg_load_valid, // Indicates a valid segment load transfer
    output logic      [1: 0]        o_seg_load_op_type, // Segment load operation type
    output logic      [2: 0]        o_seg_load_target_index, // Segment load target index
    output logic      [15: 0]       o_seg_load_selector, // Segment load selector
    output logic      [31: 0]       o_seg_load_far_offset, // Segment load far offset
    output logic      [15: 0]       o_seg_load_far_selector, // Segment load far selector
    output logic                    o_fast_seg_valid, // Indicates a valid fast segment transfer
    output logic                    o_fast_seg_exit, // Fast segment exit
    output logic      [15: 0]       o_fast_seg_base, // Fast segment base

    output logic                    o_exc_ud_valid, // Indicates a valid exc ud transfer
    output logic                    o_exc_de_valid, // Indicates a valid exc de transfer
    output logic                    o_exc_gp_valid, // Indicates a valid exc gp transfer
    output logic                    o_exc_br_valid, // Indicates a valid exc br transfer

    output logic                    o_far_ret_new_esp_valid, // Indicates a valid far return new esp transfer
    output logic      [31: 0]       o_far_ret_new_esp, // Far return new esp
    output logic                    o_wrb_flags_enable, // Enables writeback flags
    output logic      [31: 0]       o_wrb_flags_data, // Writeback flags data
    output logic                    o_wrb_ip_enable, // Enables writeback instruction pointer
    output logic      [31: 0]       o_wrb_ip_data, // Writeback instruction pointer data

    output logic                    o_gdtr_write_enable, // Enables GDTR write
    output logic      [15: 0]       o_gdtr_write_limit, // GDTR write limit
    output logic      [31: 0]       o_gdtr_write_base, // GDTR write base
    output logic                    o_idtr_write_enable, // Enables IDTR write
    output logic      [15: 0]       o_idtr_write_limit, // IDTR write limit
    output logic      [31: 0]       o_idtr_write_base, // IDTR write base
    output logic                    o_cr_write_enable, // Enables control register write
    output logic      [2: 0]        o_cr_write_index, // Control register write index
    output logic      [31: 0]       o_cr_write_data, // Control register write data
    output logic                    o_invlpg_cmd, // Invalidate page command
    output logic      [31: 0]       o_invlpg_linear, // Invalidate page linear address
    output logic                    o_data_io_access, // Data I/O access

    output logic                    o_mem_valid, // Indicates a valid memory transfer
    output logic                    o_mem_write_enable, // Enables memory write
    output logic      [1: 0]        o_mem_size, // Memory size
    output logic      [31: 0]       o_mem_address, // Memory address
    output logic      [31: 0]       o_mem_write_data, // Memory write data
    // String source loads use the decoded source segment while the destination stays ES.
    output logic                    o_lsu_seg_force, // Load/store unit segment force
    output logic      [2: 0]        o_lsu_seg_index, // Load/store unit segment index

    input  logic      [79: 0]       i_fpu_st0, // Floating-point unit ST0
    input  logic      [79: 0]       i_fpu_st1, // Floating-point unit st1
    input  logic      [79: 0]       i_fpu_st2, // Floating-point unit st2
    input  logic      [79: 0]       i_fpu_st3, // Floating-point unit st3
    input  logic      [79: 0]       i_fpu_st4, // Floating-point unit st4
    input  logic      [79: 0]       i_fpu_st5, // Floating-point unit st5
    input  logic      [79: 0]       i_fpu_st6, // Floating-point unit st6
    input  logic      [79: 0]       i_fpu_st7, // Floating-point unit st7
    input  logic      [15: 0]       i_fpu_fcw, // Floating-point unit fcw
    input  logic      [15: 0]       i_fpu_fsw, // Floating-point unit fsw
    output logic                    o_fpu_st0_we, // Floating-point unit ST0 write enable
    output logic      [79: 0]       o_fpu_st0_wdata, // Floating-point unit ST0 write data
    output logic                    o_fpu_st1_we, // Floating-point unit st1 write enable
    output logic      [79: 0]       o_fpu_st1_wdata, // Floating-point unit st1 write data
    output logic                    o_fpu_st2_we, // Floating-point unit st2 write enable
    output logic      [79: 0]       o_fpu_st2_wdata, // Floating-point unit st2 write data
    output logic                    o_fpu_st3_we, // Floating-point unit st3 write enable
    output logic      [79: 0]       o_fpu_st3_wdata, // Floating-point unit st3 write data
    output logic                    o_fpu_st4_we, // Floating-point unit st4 write enable
    output logic      [79: 0]       o_fpu_st4_wdata, // Floating-point unit st4 write data
    output logic                    o_fpu_st5_we, // Floating-point unit st5 write enable
    output logic      [79: 0]       o_fpu_st5_wdata, // Floating-point unit st5 write data
    output logic                    o_fpu_st6_we, // Floating-point unit st6 write enable
    output logic      [79: 0]       o_fpu_st6_wdata, // Floating-point unit st6 write data
    output logic                    o_fpu_st7_we, // Floating-point unit st7 write enable
    output logic      [79: 0]       o_fpu_st7_wdata, // Floating-point unit st7 write data
    output logic                    o_fpu_fsw_we, // Floating-point unit fsw write enable
    output logic      [15: 0]       o_fpu_fsw_wdata, // Floating-point unit fsw write data
    output logic                    o_fpu_fcw_we, // Floating-point unit fcw write enable
    output logic      [15: 0]       o_fpu_fcw_wdata, // Floating-point unit fcw write data
    output logic                    o_fpu_exception, // Floating-point unit exception

    output logic                    o_software_int_valid, // Indicates a valid software interrupt transfer
    output logic      [7: 0]        o_software_int_vector, // Software interrupt vector
    output logic      [31: 0]       o_software_int_eip, // Software interrupt instruction pointer
    output logic                    o_iret_valid, // Indicates a valid iret transfer

    // =========================
    // Clock and tmp_reset
    // =========================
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

    logic [31: 0] src1_data;
    logic [31: 0] src2_data;
    logic [31: 0] src3_data;
    logic [31: 0] immediate;
    logic [31: 0] displacement;
    logic [ 3: 0] tttn;
    logic         has_imm;
    logic         has_disp;
    logic         mem_access;
    logic         is_store;
    logic [ 5: 0] uopcode;

    logic [31: 0] tmp_result;
    logic         new_cf;
    logic         new_pf;
    logic         new_af;
    logic         new_zf;
    logic         new_sf;
    logic         new_of;
    logic [31: 0] flags_data;
    logic [31: 0] eflags_base;
    // Preserve system flags across ALU flag writes (IF/DF/IOPL).
    assign eflags_base = {14'h0, 1'b0, 1'b0, 1'b0, 1'b0, i_iopl, 1'b0,
                          i_df, i_if_flag, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0,
                          1'b0, 1'b0, 1'b1, 1'b0};
    logic         write_gpr;
    logic         write_flags;
    logic         write_ip;
    logic [31: 0] ip_data;
    logic         mem_valid;
    logic         mem_write_enable;
    logic [31: 0] mem_address;
    logic [31: 0] mem_write_data;

    logic         load_pending_r;
    logic         seg_load_pending_r;
    logic         seg_load_complete_r;
    logic [ 2: 0] load_dest_r;
    logic         mem_op_complete_r;
    logic [ 7: 0] mem_op_gen_r;
    logic [ 7: 0] mem_op_complete_gen_r;
    // One-shot ALU writeback: write only once per uop residency. The stride-6 root cause was traced to repeated issue-side
    // pushes (ALWB confirmed the same instruction reaching EXU multiple times with increasing emit_seq, so add executed twice:
    // 0xFF+1 -> 0x00 then 0x00+1 -> 0x01); the fix belongs in the dec fire / queue push handshake
    // (see memory cpu_top-batch1-status).
    logic         alu_wb_done_r;
    logic         ret_redirect_r;
    logic         ret_redirect_bubble_r;
    logic         misc_load_pending_r;
    logic [ 7: 0] misc_subcode_r;
    logic         ret_pending_r;
    logic [ 1: 0] far_ind_step_r;
    // STRING FSM: phase0 = first access (load SI / store DI / I/O DX), phase1 = second access
    // (MOVS store, CMPS second load, INS store, OUTS I/O write); REP loops inside the FSM.
    logic         movs_active_r;
    logic         movs_store_phase_r;
    logic [ 2: 0] movs_kind_r;
    logic [31: 0] movs_data_r;
    logic [31: 0] movs_si_r;
    logic [31: 0] movs_di_r;
    logic [15: 0] movs_port_r;
    logic [31: 0] movs_cmp_r;
    logic [31: 0] movs_cx_r;
    logic         movs_rep_r;
    logic         movs_repne_r;
    logic [ 1: 0] movs_size_r;
    logic         movs_addr32_r;
    logic         movs_df_r;
    logic         movs_finish_r;
    logic         alu_rmw_store_r; // ADD/SUB imm → mem: load done, store pending
    logic [31: 0] alu_rmw_data_r;
    // PUSHA/POPA multi-cycle stack FSM (60/61: push/pop 8 registers, skipping the ESP slot)
    logic         pusha_active_r;
    logic         pusha_is_popa_r;
    logic [ 3: 0] pusha_step_r;
    logic [31: 0] pusha_esp_base_r;
    logic [ 1: 0] pusha_size_r;
    logic [31: 0] pusha_size_bytes;
    wire logic [31: 0] pusha_step_count = pusha_active_r ? {28'h0, pusha_step_r} : 32'd0;
    logic [31: 0] pusha_offset_bytes;
    logic [31: 0] pusha_pop_offset_bytes;
    wire logic         wrb_data_valid = (i_uop_valid && ~load_pending_r) |
                                     (load_pending_r & i_mem_done);
    logic         uop_issue_ok;
    wire logic         seg_load_reg_issue = uop_issue_ok & ~seg_load_pending_r;
    wire logic         seg_load_mem_done = load_pending_r & i_mem_done;
    logic         xchg_acc_wb;
    logic         str_io_hold;
    logic         str_ins_phase0;
    logic         str_outs_phase1;
    logic         pusha_finish_r;
    // ENTER multi-cycle stack FSM (C8: push EBP; level>0 copies outer frame pointers; ESP -= alloc)
    logic         enter_active_r;
    logic [ 5: 0] enter_step_r;
    logic [ 5: 0] enter_level_r;
    logic [31: 0] enter_frame_r;
    logic [31: 0] enter_top_r;
    logic [31: 0] enter_alloc_r;
    logic [ 1: 0] enter_size_r;
    logic [31: 0] enter_size_bytes;
    logic         enter_load_phase_r;
    logic [31: 0] far_ind_offset_r;
    logic [31: 0] far_ind_addr_r;
    // LGDT/LIDT beat2: set when beat0 is latched and addr+4 is issued; next mem_done
    // commits base[31:16]. Arm after one cycle so beat0's done/rdata cannot commit.
    // (Do not use rdata!=beat0: real-mode IDT base=0 makes beat1==0 while a stale
    //  beat0 replay of limit|base_lo can hang LIDT forever.)
    logic         far_ind_beat2_issued_r;
    logic         far_ind_beat2_arm_r;
    logic         far_ind_beat2_gap_r;
    logic [31: 0] far_ind_hi_r;
    logic         far_ind_gdtr_commit_r;
    logic         far_ind_beat2_ok;
    logic         far_ptr16;
    logic         far_ret_real;
    wire logic         far_ret_load_done = far_ret_real && load_pending_r && i_mem_done;
    wire logic         far_ret_commit = far_ret_load_done && (far_ind_step_r != 2'd0);
    logic [15: 0] far_ret_slot_bytes;
    wire logic [31: 0] far_ret_selector_address = {16'h0, far_ind_addr_r[15: 0] + far_ret_slot_bytes};
    logic [31: 0] stack_slot_bytes;
    opcode_groups_pkg::uopcode_flags_t uopcode_flags;
    logic         misc_is_lgdt;
    logic         misc_is_lidt;
    logic         misc_is_push_seg;
    logic         misc_is_far_jmp;
    logic         misc_is_far_call;
    logic         misc_is_pop_seg;
    logic         misc_is_out;
    logic         misc_is_mov_seg;
    logic         misc_is_lds;
    logic         misc_is_les;
    logic         misc_is_lfs;
    logic         misc_is_lgs;
    logic         misc_is_lss;
    logic         misc_is_in;
    logic         imm_sub_is_enter;
    logic         tag_is_pusha;
    logic         tag_is_popa;
    logic         imm_sub_is_far_call;
    logic         tag_is_popf;
    logic         imm_sub_is_rdmsr;
    logic         imm_sub_is_wrmsr;
    logic         imm_sub_is_leave;
    logic         imm_sub_is_cpuid;
    logic         mem_size_is_byte;
    logic         mem_size_is_word;
    logic         reg_form_sticky_exempt_opcode;
    wire logic         reg_form_sticky_exempt = reg_form_sticky_exempt_opcode & ~mem_access;
    wire logic         stack_mem_push_call = (uopcode_flags.stack_ops.op_push) || (uopcode_flags.control.op_call);
    logic [31: 0] stack_mem_push_addr;
    logic [31: 0] pop_mem_advance_addr;
    logic [31: 0] pop_mem_base_term;
    logic [31: 0] pop_mem_index_term;
    wire logic [31: 0] pop_mem_disp_term = displacement;
    wire logic [31: 0] far_ret_disp_adjust = has_disp ? displacement : 32'd0;
    wire logic [31: 0] far_ret_next_addr = far_ret_real ? far_ret_selector_address :
                                                          (far_ind_addr_r + 32'd4);
    wire logic         far_ptr_misc_inst = (misc_is_far_jmp) |
                               (misc_is_far_call) |
                               far_ret_real;
    wire logic         far_ind_second_beat_wait = load_pending_r & uopcode_flags.system_ops.op_misc &
        (((misc_is_lgdt) | (misc_is_lidt)) ?
         ~(far_ind_beat2_ok & i_mem_done) :
         (far_ptr_misc_inst & ~far_ptr16 & (far_ind_step_r == 2'd0)));
    logic         seg_load_valid;
    logic [ 1: 0] seg_load_op_type;
    logic [ 2: 0] seg_load_target_index;
    logic [15: 0] seg_load_selector;
    logic [31: 0] seg_load_far_offset;
    logic [15: 0] seg_load_far_selector;
    wire logic [31: 0] ret_stack_bytes = stack_slot_bytes;
    wire logic [31: 0] ret_argument_bytes = has_imm ? {16'h0, immediate[15: 0]} : 32'd0;
    wire logic         stack_mem_source = stack_mem_push_call && mem_access;
    logic         stack_mem_store_r;
    logic         stack_mem_stack16;
    logic [31: 0] stack_mem_next_sp;
    logic [31: 0] near_call_target_r;
    wire logic         pop_mem_inst = (uopcode_flags.stack_ops.op_pop) && mem_access;
    logic         pop_mem_store_r;
    logic         pop_mem_stack16;
    logic [31: 0] pop_mem_base;
    logic [31: 0] pop_mem_ea_full;
    logic [31: 0] pop_mem_ea;
    wire logic         far_call_inst = uopcode_flags.system_ops.op_misc &&
                                     (imm_sub_is_far_call);
    wire logic         far_call_op16 = immediate[24];
    logic         far_call_stack16;
    logic [31: 0] far_call_slot_bytes;
    logic [31: 0] far_call_stack_after_cs;
    logic         far_call_pending_r;
    logic [ 1: 0] far_call_step_r;
    logic [31: 0] far_call_esp_base_r;
    logic [31: 0] far_call_far_offset_r;
    logic [15: 0] far_call_far_selector_r;
    logic         far_ret_new_esp_valid;
    // Hold mem request while waiting for LSU/lsu_memory_stage (comb path clears when pending)
    logic         mem_hold_valid_r;
    logic         mem_hold_we_r;
    logic         mem_hold_io_r;
    logic [31: 0] mem_hold_addr_r;
    logic [31: 0] mem_hold_wdata_r;
    logic [31: 0] far_ret_new_esp;
    logic         exc_ud_valid;
    logic         exc_de_valid;
    logic         exc_gp_valid;
    logic         fast_seg_allowed;

    // Sticky complete is tagged with mem_op_gen so a later uop (pipe always
    // valid) cannot inherit the previous op's complete and skip its own issue.
    // gen_eff bumps combinationally on uop change so the new op can issue
    // the same cycle it arrives (NBA alone would leave one dead cycle with
    // stale moc_eff=1).
    logic [63: 0] uop_fp;
    logic [63: 0] uop_fp_r;
    wire logic         uop_changed = i_uop_valid & (uop_fp != uop_fp_r);
    wire logic [ 7: 0] mem_op_gen_eff = mem_op_gen_r + (uop_changed ? 8'd1 : 8'd0);
    logic         mem_op_complete_eff;
    // Include src1/has_imm/EIP[7:0] so consecutive identical PUSH encodings at
    // different PCs stay distinct (SeaBIOS insert_e820 / function prologs).
    // Do NOT fingerprint live ESP: PUSH/PUSH_SEG write ESP on mem_done, which
    // looked like a new uop, cleared sticky complete, and re-issued forever
    // (irqentry_arg hung on `push ds` at F000:D884 while ESP drained).
    // The fingerprint tag uses the instruction EIP carried by the uop (i_eip is the retired architectural EIP, which lagged - two
    // back-to-back identically encoded memory uops collided on the fingerprint and the second was suppressed by sticky).
    // Including uop_seq[15:0] (low 16 bits of the issue counter) in fp is the POST-verified form:
    // removing the tag instead hung POST at 0xF69E2 (sticky is timing-sensitive; do not add or remove fields casually).
    assign uop_fp = {7'b0, i_uop.uopcode, i_uop.uop_dest_reg,
                     i_uop.uop_src1_reg, i_uop.uop_has_imm,
                     i_uop.uop_seq[15: 0], i_uop.uop_immediate[23: 0],
                     i_uop.uop_reg_high, i_uop.uop_rm_high,
                     i_uop.uop_mem_size};
    wire logic         seg_load_complete_eff = seg_load_complete_r & ~uop_changed;
    wire logic         seg_load_start_wait = i_uop_valid & i_cr0_data[0] & seg_load_valid &
                                 ~load_pending_r & ~far_call_pending_r &
                                 ~seg_load_pending_r & ~seg_load_complete_eff;
    // ALU / register Jcc after IN/OUT must not inherit sticky complete.
    // Memory JMP/CALL (FF /4) still need sticky complete so the load is not
    // re-issued forever (SeaBIOS putc: jmp *(%eax) into BIOS ROM).
    // Mem-form ADD/SUB must KEEP sticky — excluding them left mem_valid=1 with
    // mem_op_complete_r=1 so load_pending never armed (FreeDOS ADD SI,[BP+disp]).
    assign reg_form_sticky_exempt_opcode = exu_opcode_is_alu(uopcode) |
                                           uopcode_flags.control.op_branch | uopcode_flags.system_ops.op_flag_ctrl |
                                           (uopcode == `UOP_SETCC) |
                                           uopcode_flags.mmx.op_mmx | uopcode_flags.arithmetic.op_cmpxchg8b |
                                           uopcode_flags.data.op_cmov | uopcode_flags.data.op_movbe |
                                           (uopcode == `UOP_EMMS) | (uopcode == `UOP_NOR);
    assign mem_op_complete_eff    = mem_op_complete_r &
                                 (mem_op_complete_gen_r == mem_op_gen_eff) &
                                 // Register forms (~mem_access) do not consume sticky - sticky only
                                 // serves to suppress re-issue after a memory-form completion. The allowlist once omitted
                                 // CMP/ADC/SBB/NEG/FLAG_CTRL/SETCC: CLC consumed sticky,
                                 // so CF was not written and the INT13 stub jc mispredicted with 26 retries;
                                 // a register-form CMP consumed sticky, skipping flag updates and causing a wrong 0F 84 decision.
                                 // (excluding all ~mem_access regresses POST - register forms such as OUT still
                                 // rely on sticky to suppress re-issue; do not change this)
                                 ~reg_form_sticky_exempt;

    assign far_ind_beat2_ok =
        far_ind_beat2_issued_r &&
        far_ind_beat2_arm_r &&
        (far_ind_step_r != 2'd0) &&
        (mem_hold_addr_r == (far_ind_addr_r + 32'd4));
    assign stack_slot_bytes     = exu_stack_slot_bytes(i_uop.uop_mem_size);
    wire logic [31: 0] ret_next_sp = src1_data + ret_stack_bytes + ret_argument_bytes;
    assign stack_mem_stack16    = !i_stack_addr_32;
    assign stack_mem_push_addr  = i_gpr_esp - stack_slot_bytes;
    assign stack_mem_next_sp    = f_stack_wrap(stack_mem_push_addr, stack_mem_stack16);
    assign pop_mem_stack16      = !i_cr0_data[0] || mem_size_is_word;
    assign pop_mem_advance_addr = src1_data + stack_slot_bytes;
    wire logic [31: 0] pop_mem_next_sp = f_stack_wrap(pop_mem_advance_addr, pop_mem_stack16);
    // POP [ESP] addresses its destination after the stack pointer advances.
    assign pop_mem_base = i_uop.uop_src2_reg == `index_reg_gpr_ESP ?
                          (pop_mem_stack16 ? {src1_data[31: 16], pop_mem_next_sp[15: 0]} :
                                             pop_mem_next_sp) : src2_data;
    assign pop_mem_base_term  = i_uop.uop_agu_base ? pop_mem_base : 32'd0;
    assign pop_mem_index_term = i_uop.uop_agu_index ? (src3_data << i_uop.uop_sib_scale) : 32'd0;
    assign pop_mem_ea_full    = pop_mem_base_term + pop_mem_index_term + pop_mem_disp_term;
    assign pop_mem_ea         = f_stack_wrap(pop_mem_ea_full, !i_uop.uop_addr_32);
    // Decoded uop opcode / immediate predicates shared across EXU logic.
    assign uopcode_flags.system_ops.op_misc      = (uopcode == `UOP_MISC);
    assign uopcode_flags.stack_ops.op_pop        = (uopcode == `UOP_POP);
    assign uopcode_flags.control.op_branch       = (uopcode == `UOP_BRANCH);
    assign uopcode_flags.mmx.op_mmx              = (uopcode == `UOP_MMX);
    assign uopcode_flags.arithmetic.op_cmpxchg8b = (uopcode == `UOP_CMPXCHG8B);
    assign uopcode_flags.system_ops.op_bound     = uopcode_flags.system_ops.op_misc && (immediate[7: 0] == `MISC_SUB_BOUND);
    assign uopcode_flags.string_ops.op_string    = (uopcode == `UOP_STRING);
    assign uopcode_flags.stack_ops.op_push       = (uopcode == `UOP_PUSH);
    assign uopcode_flags.data.op_mov             = (uopcode == `UOP_MOV);
    assign uopcode_flags.arithmetic.op_cmp       = (uopcode == `UOP_CMP);
    assign uopcode_flags.control.op_call         = (uopcode == `UOP_CALL);
    assign uopcode_flags.control.op_ret          = (uopcode == `UOP_RET);
    assign uopcode_flags.arithmetic.op_neg       = (uopcode == `UOP_NEG);
    assign uopcode_flags.arithmetic.op_sbb       = (uopcode == `UOP_SBB);
    assign uopcode_flags.data.op_cmov            = (uopcode == `UOP_CMOV);
    assign uopcode_flags.data.op_movbe           = (uopcode == `UOP_MOVBE);
    assign uopcode_flags.data.op_movsx           = (uopcode == `UOP_MOVSX);
    assign uopcode_flags.data.op_movzx           = (uopcode == `UOP_MOVZX);
    assign uopcode_flags.arithmetic.op_mul       = (uopcode == `UOP_MUL);
    assign uopcode_flags.logic_ops.op_not        = (uopcode == `UOP_NOT);
    assign uopcode_flags.logic_ops.op_test       = (uopcode == `UOP_TEST);
    assign uopcode_flags.logic_ops.op_and        = (uopcode == `UOP_AND);
    assign uopcode_flags.logic_ops.op_or         = (uopcode == `UOP_OR);
    assign uopcode_flags.logic_ops.op_xor        = (uopcode == `UOP_XOR);
    assign uopcode_flags.arithmetic.op_sub       = (uopcode == `UOP_SUB);
    assign uopcode_flags.arithmetic.op_dec       = (uopcode == `UOP_DEC);
    assign uopcode_flags.arithmetic.op_adc       = (uopcode == `UOP_ADC);
    assign uopcode_flags.system_ops.op_flag_ctrl = (uopcode == `UOP_FLAG_CTRL);
    assign uopcode_flags.data.op_xchg            = (uopcode == `UOP_XCHG);
    assign misc_is_lgdt        = (misc_subcode_r == `MISC_SUB_LGDT);
    assign misc_is_lidt        = (misc_subcode_r == `MISC_SUB_LIDT);
    assign misc_is_push_seg    = (misc_subcode_r == `MISC_SUB_PUSH_SEG);
    assign misc_is_far_jmp     = (misc_subcode_r == `MISC_SUB_FAR_JMP);
    assign misc_is_far_call    = (misc_subcode_r == `MISC_SUB_FAR_CALL);
    assign misc_is_pop_seg     = (misc_subcode_r == `MISC_SUB_POP_SEG);
    assign misc_is_out         = (misc_subcode_r == `MISC_SUB_OUT);
    assign misc_is_mov_seg     = (misc_subcode_r == `MISC_SUB_MOV_SEG);
    assign misc_is_lds         = (misc_subcode_r == `MISC_SUB_LDS);
    assign misc_is_les         = (misc_subcode_r == `MISC_SUB_LES);
    assign misc_is_lfs         = (misc_subcode_r == `MISC_SUB_LFS);
    assign misc_is_lgs         = (misc_subcode_r == `MISC_SUB_LGS);
    assign misc_is_lss         = (misc_subcode_r == `MISC_SUB_LSS);
    assign misc_is_in          = (misc_subcode_r == `MISC_SUB_IN);
    assign imm_sub_is_enter    = (immediate[ 7: 0] == `MISC_SUB_ENTER);
    assign tag_is_pusha        = (immediate[ 7: 0] == `UOP_TAG_PUSHA);
    assign tag_is_popa         = (immediate[ 7: 0] == `UOP_TAG_POPA);
    assign imm_sub_is_far_call = (immediate[ 7: 0] == `MISC_SUB_FAR_CALL);
    assign tag_is_popf         = (immediate[ 7: 0] == `UOP_TAG_POPF);
    assign imm_sub_is_rdmsr    = (immediate[ 7: 0] == `MISC_SUB_RDMSR);
    assign imm_sub_is_wrmsr    = (immediate[ 7: 0] == `MISC_SUB_WRMSR);
    assign imm_sub_is_leave    = (immediate[ 7: 0] == `MISC_SUB_LEAVE);
    assign imm_sub_is_cpuid    = (immediate[ 7: 0] == `MISC_SUB_CPUID);
    assign mem_size_is_byte    = (i_uop.uop_mem_size == 2'b00);
    assign mem_size_is_word    = (i_uop.uop_mem_size == 2'b01);
    wire logic         mem_size_is_dword = (i_uop.uop_mem_size == 2'b10);
    assign far_call_stack16        = !i_cr0_data[0] || far_call_op16;
    assign far_call_slot_bytes     = far_call_op16 ? 32'd2 : 32'd4;
    assign far_call_stack_after_cs = f_stack_wrap(far_call_esp_base_r - far_call_slot_bytes,
                                                  far_call_stack16);
    wire logic [31: 0] far_call_stack_after_ip = f_stack_wrap(far_call_stack_after_cs - far_call_slot_bytes,
                                                  far_call_stack16);
    wire logic         far_jmp_ptr16 = uopcode_flags.system_ops.op_misc &&
                            (misc_is_far_jmp) && immediate[8];
    wire logic         far_call_ptr16 = uopcode_flags.system_ops.op_misc &&
                            (misc_is_far_call) && far_call_op16;
    assign far_ptr16    = far_jmp_ptr16 || far_call_ptr16;
    assign far_ret_real = !i_cr0_data[0] && uopcode_flags.system_ops.op_misc &&
                          (immediate[ 7: 0] == `MISC_SUB_FAR_RET);
    assign far_ret_slot_bytes       = stack_slot_bytes[15: 0];
    wire logic [31: 0] far_call_mem_addr = (far_call_step_r == 2'd0) ?
                               far_call_stack_after_cs : far_call_stack_after_ip;

    logic         mov_seg_real_enable;
    logic [ 2: 0] mov_seg_real_index;
    logic [15: 0] mov_seg_real_selector;

    logic         gdtr_we;
    logic [15: 0] gdtr_limit;
    logic [31: 0] gdtr_base;
    logic         idtr_we;
    logic [15: 0] idtr_limit;
    logic [31: 0] idtr_base;
    logic         cr_we;
    logic [ 2: 0] cr_index;
    logic [31: 0] cr_data;
    logic         invlpg_cmd;
    logic [31: 0] invlpg_linear;
    logic         data_io_access;
    logic         software_int_valid;
    logic [ 7: 0] software_int_vector;
    logic [31: 0] software_int_eip;
    logic         iret_valid;

    logic         x87_valid;
    logic         trans_req;
    logic         trans_busy;
    logic         trans_done;
    logic         trans_range;
    logic         trans_rounded;
    logic [ 5: 0] trans_exceptions;
    logic [79: 0] trans_result;
    logic [79: 0] trans_aux;
    logic [79: 0] trans_phys [0: 7];
    wire logic [15: 0] trans_fsw = i_fpu_fsw;
    wire logic [15: 0] trans_fcw = i_fpu_fcw;
    wire logic [10: 0] trans_opcode = i_uop.uop_immediate[10: 0];
    logic         x87_compare_flags_we;
    logic         x87_stack_fault_unmasked;
    logic         x87_store_fault_unmasked;
    logic         x87_abort_store;
    logic         x87_mem64;
    logic         x87_mem80;
    exu_result_t  x87_result;
    logic [79: 0] x87_st0_out;
    logic [79: 0] x87_st1_out;
    logic [79: 0] x87_st2_out;
    logic [79: 0] x87_st3_out;
    logic [79: 0] x87_st4_out;
    logic [79: 0] x87_st5_out;
    logic [79: 0] x87_st6_out;
    logic [79: 0] x87_st7_out;
    logic         x87_st0_we;
    logic         x87_st1_we;
    logic         x87_st2_we;
    logic         x87_st3_we;
    logic         x87_st4_we;
    logic         x87_st5_we;
    logic         x87_st6_we;
    logic         x87_st7_we;
    logic [15: 0] x87_fsw_out;
    logic         x87_fsw_we;
    logic         x87_fcw_we;

    logic [31: 0] cpuid_eax;
    logic [31: 0] cpuid_ebx;
    logic [31: 0] cpuid_ecx;
    logic [31: 0] cpuid_edx;

    // ============================================================
    // MMX / system extension datapath signals
    // ============================================================
    logic [  7: 0] mmx_subop;
    wire logic [  7: 0] mmx_imm8 = i_uop.uop_immediate[15: 8];
    logic [  2: 0] mmx_src_idx;
    logic [ 63: 0] mmx_store_val;
    logic [ 63: 0] mmx_result;
    logic          mmx_rf_we;
    logic [ 7: 0] emms_tag_mask;
    logic [ 7: 0] ffree_tag_mask;
    logic [  2: 0] mmx_rf_waddr;
    logic [ 63: 0] mmx_rf_wdata;
    logic          aux_wb_done_r;
    wire logic          aux_reg_beat = i_uop_valid & ~load_pending_r & ~mem_op_complete_eff &
                           (~aux_wb_done_r | uop_changed) & ~mem_access;
    logic          aux_mem_beat;
    wire logic          aux_wr_en = aux_reg_beat | aux_mem_beat;
    wire logic [ 63: 0] tsc_value = i_sr_msr_tsc;
    logic [ 31: 0] msr_eax;
    logic [ 31: 0] msr_edx;
    logic [ 31: 0] msr_sysenter_cs;
    logic [ 31: 0] msr_sysenter_esp;
    logic [ 31: 0] msr_sysenter_eip;
    assign fast_seg_allowed = i_cr0_data[0] && !i_vm && (msr_sysenter_cs[15: 2] != 14'h0000) &&
                              ((immediate[7: 0] != `MISC_SUB_SYSEXIT) || (i_cpl == 2'b00));
    logic          msr_valid;
    wire logic          msr_write = (imm_sub_is_wrmsr);
    logic          msr_address_valid;
    wire logic          msr_access_fault = !msr_address_valid || i_vm || (i_cr0_data[0] && (i_cpl != 2'b00));
    wire logic          rdtsc_access_fault = i_cr4_data[2] && (i_vm || (i_cr0_data[0] && (i_cpl != 2'b00)));
    logic          rdpmc_access_fault;
    logic          pmc_valid;
    logic [63: 0]  pmc_data;
    wire logic [ 31: 0] msr_address = src2_data;
    logic          wide_active_r;
    logic [  2: 0] wide_beats_r;
    logic [  2: 0] wide_beat_r;
    logic [ 31: 0] wide_base_r;
    logic [ 95: 0] wide_rdata_r;
    logic [ 95: 0] wide_wdata_r;
    logic          fx_active_r;
    logic          fx_restore_r;
    logic [ 6: 0] fx_beat_r;
    logic [2303: 0] fx_image_r;
    logic [2303: 0] fx_save_image;
    logic [2303: 0] fx_restore_image;
    logic [ 7: 0] fx_tags_r;
    logic [ 7: 0] fx_tags_next;
    logic [31: 0] fx_fip_r;
    logic [31: 0] fx_fdp_r;
    logic [15: 0] fx_fcs_r;
    logic [15: 0] fx_fds_r;
    logic [10: 0] fx_fop_r;
    logic [79: 0] fx_st [0: 7];
    logic [79: 0] fx_restore_st [0: 7];
    logic         fx_op;
    logic         fx_restore;
    logic         fx_done;
    logic         fx_env_op;
    logic         fx_env_r;
    logic         fx_env_full_r;
    logic         fx_env_32_r;
    logic         fx_env_real_r;
    wire logic         fx_env_commit = fx_done && fx_restore_r && fx_env_r;
    wire logic         fx_env_save_done = fx_done && !fx_restore_r && fx_env_r;
    logic [6: 0] fx_last_beat_r;
    logic [2303: 0] fx_env_save_image;
    logic [15: 0] fx_full_tags_r;
    logic [15: 0] fx_full_tags_next;
    logic [15: 0] fx_env_tags;
    logic [15: 0] fx_env_fcw;
    logic [15: 0] fx_env_fsw;
    logic [15: 0] fx_env_fcs;
    logic [15: 0] fx_env_fds;
    logic [10: 0] fx_env_fop;
    logic [31: 0] fx_env_fip;
    logic [31: 0] fx_env_fdp;
    logic [31: 0] fx_env_linear_ip;
    logic [31: 0] fx_env_linear_dp;
    logic [79: 0] fx_env_restore_st [0: 7];
    logic [79: 0] fx_new_st [0: 7];
    wire logic [7: 0] fx_new_we = {x87_st7_we, x87_st6_we, x87_st5_we, x87_st4_we,
                        x87_st3_we, x87_st2_we, x87_st1_we, x87_st0_we};

    function automatic logic [1: 0] f_x87_tag(input logic [79: 0] value);
        if (value[78: 0] == 79'd0) return 2'b01;
        if (value[78: 64] != 15'd0 && value[78: 64] != 15'h7fff && value[63]) return 2'b00;
        return 2'b10;
    endfunction

    assign fx_new_st[0] = x87_st0_out;
    assign fx_new_st[1] = x87_st1_out;
    assign fx_new_st[2] = x87_st2_out;
    assign fx_new_st[3] = x87_st3_out;
    assign fx_new_st[4] = x87_st4_out;
    assign fx_new_st[5] = x87_st5_out;
    assign fx_new_st[6] = x87_st6_out;
    assign fx_new_st[7] = x87_st7_out;

    wire logic cond_i_cr0_data_or = !i_cr0_data[0] || i_vm;

    always_comb begin
        fx_env_save_image = 2304'd0;
        fx_env_save_image[15: 0] = i_fpu_fcw;
        fx_env_linear_ip = ({16'd0, fx_fcs_r} << 4) + fx_fip_r;
        fx_env_linear_dp = ({16'd0, fx_fds_r} << 4) + fx_fdp_r;
        if (i_uop.uop_immediate[12]) begin
            fx_env_save_image[31: 16] = 16'hffff;
            fx_env_save_image[47: 32] = i_fpu_fsw;
            fx_env_save_image[63: 48] = 16'hffff;
            fx_env_save_image[79: 64] = fx_full_tags_r;
            fx_env_save_image[95: 80] = 16'hffff;
            if (cond_i_cr0_data_or) begin
                fx_env_save_image[111: 96] = fx_env_linear_ip[15: 0];
                fx_env_save_image[138: 128] = fx_fop_r;
                fx_env_save_image[155: 140] = fx_env_linear_ip[31: 16];
                fx_env_save_image[175: 160] = fx_env_linear_dp[15: 0];
                fx_env_save_image[219: 204] = fx_env_linear_dp[31: 16];
                fx_env_save_image[223: 220] = 4'd0;
            end else begin
                fx_env_save_image[127: 96] = fx_fip_r;
                fx_env_save_image[143: 128] = fx_fcs_r;
                fx_env_save_image[154: 144] = fx_fop_r;
                fx_env_save_image[191: 160] = fx_fdp_r;
                fx_env_save_image[207: 192] = fx_fds_r;
                fx_env_save_image[223: 208] = 16'hffff;
            end
        end else begin
            fx_env_save_image[31: 16] = i_fpu_fsw;
            fx_env_save_image[47: 32] = fx_full_tags_r;
            if (cond_i_cr0_data_or) begin
                fx_env_save_image[63: 48] = fx_env_linear_ip[15: 0];
                fx_env_save_image[74: 64] = fx_fop_r;
                fx_env_save_image[79: 76] = fx_env_linear_ip[19: 16];
                fx_env_save_image[95: 80] = fx_env_linear_dp[15: 0];
                fx_env_save_image[111: 108] = fx_env_linear_dp[19: 16];
            end else begin
                fx_env_save_image[63: 48] = fx_fip_r[15: 0];
                fx_env_save_image[79: 64] = fx_fcs_r;
                fx_env_save_image[95: 80] = fx_fdp_r[15: 0];
                fx_env_save_image[111: 96] = fx_fds_r;
            end
        end
        if (i_uop.uop_immediate[10: 8] == 3'd5) begin
            for (int k = 0; k < 8; k++) begin
                if (i_uop.uop_immediate[12])
                    fx_env_save_image[224 + k * 80 +: 80] =
                        fx_st[3'((i_fpu_fsw[13: 11]) + 3'(k))];
                else
                    fx_env_save_image[112 + k * 80 +: 80] =
                        fx_st[3'((i_fpu_fsw[13: 11]) + 3'(k))];
            end
        end
    end

    wire logic cond_fx_env_32_r_and = fx_env_32_r && fx_env_real_r;

    always_comb begin
        fx_env_fcw = fx_restore_image[15: 0];
        fx_env_fsw = fx_env_32_r ? fx_restore_image[47: 32] : fx_restore_image[31: 16];
        fx_env_tags = fx_env_32_r ? fx_restore_image[79: 64] : fx_restore_image[47: 32];
        fx_env_fip = 32'd0;
        fx_env_fdp = 32'd0;
        fx_env_fcs = 16'd0;
        fx_env_fds = 16'd0;
        fx_env_fop = 11'd0;
        if (cond_fx_env_32_r_and) begin
            fx_env_fip = {fx_restore_image[155: 140], fx_restore_image[111: 96]};
            fx_env_fdp = {fx_restore_image[219: 204], fx_restore_image[175: 160]};
            fx_env_fop = fx_restore_image[138: 128];
        end else if (fx_env_32_r) begin
            fx_env_fip = fx_restore_image[127: 96];
            fx_env_fcs = fx_restore_image[143: 128];
            fx_env_fop = fx_restore_image[154: 144];
            fx_env_fdp = fx_restore_image[191: 160];
            fx_env_fds = fx_restore_image[207: 192];
        end else if (fx_env_real_r) begin
            fx_env_fip = {12'd0, fx_restore_image[79: 76], fx_restore_image[63: 48]};
            fx_env_fdp = {12'd0, fx_restore_image[111: 108], fx_restore_image[95: 80]};
            fx_env_fop = fx_restore_image[74: 64];
        end else begin
            fx_env_fip = {16'd0, fx_restore_image[63: 48]};
            fx_env_fcs = fx_restore_image[79: 64];
            fx_env_fdp = {16'd0, fx_restore_image[95: 80]};
            fx_env_fds = fx_restore_image[111: 96];
        end
    end

    generate
        genvar gen_env_restore_st_index;
        for (gen_env_restore_st_index = 0; gen_env_restore_st_index < 8; gen_env_restore_st_index++) begin : gen_env_restore_st
            assign fx_env_restore_st[gen_env_restore_st_index] = fx_restore_image[(fx_env_32_r ? 224 : 112) +
                                         80 * int'(3'(gen_env_restore_st_index - fx_env_fsw[13: 11])) +: 80];
        end
    endgenerate
    wire logic         mmx_state_op = uopcode_flags.mmx.op_mmx;
    wire logic [ 95: 0] wide_rdata_final = wide_rdata_r |
                              ((load_pending_r & i_mem_done & wide_active_r) ?
                               ({64'h0, i_mem_rdata} << (wide_beat_r * 32)) : 96'h0);
    wire logic          wide_done_now = load_pending_r & i_mem_done & wide_active_r &
                           (wide_beat_r + 3'd1 == wide_beats_r);
    logic          bound_outside;
    logic [ 95: 0] wide_req_wdata;
    logic         table_store;
    logic          ldt_we;
    logic [ 15: 0] ldt_wdata;
    logic          tr_sel_we;
    logic [ 15: 0] tr_sel_wdata;
    logic          dr_we;
    logic [  2: 0] dr_widx;
    logic [ 31: 0] dr_wdata;
    logic          testreg_we;
    logic [  2: 0] testreg_widx;
    logic [ 31: 0] testreg_wdata;
    logic          cmpxchg8b_eq;
    logic          cmpxchg8b_store_r;
    logic [63: 0]  cmpxchg8b_store_data;
    logic          rdtsc_wb;
    wire logic          rdmsr_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                      (uopcode_flags.system_ops.op_misc) & !msr_access_fault & (imm_sub_is_rdmsr);
    logic          rdpmc_wb;
    wire logic          cmpxchg8b_wb = wide_done_now & (uopcode_flags.arithmetic.op_cmpxchg8b) &
                          ~cmpxchg8b_store_r & ~cmpxchg8b_eq;
    logic [ 31: 0] desc_lar_result;
    logic [ 31: 0] desc_lsl_result;
    logic          desc_match;
    logic          desc_verr_ok;
    logic          desc_verw_ok;
    logic [ 63: 0] matched_descriptor;

    assign src1_data    = i_src1_data;
    assign src2_data    = i_src2_data;
    assign src3_data    = i_src3_data;
    assign immediate    = i_uop.uop_immediate;
    assign displacement = i_uop.uop_displacement;
    wire logic [ 2: 0] dest_reg = i_uop.uop_dest_reg;
    assign tttn         = i_uop.uop_tttn;
    assign has_imm      = i_uop.uop_has_imm;
    assign has_disp     = i_uop.uop_has_disp;
    assign mem_access   = i_uop.uop_mem_access;
    assign is_store     = i_uop.uop_is_store;
    assign uopcode   = i_uop.uopcode;
    wire logic [31: 0] branch_count_dec = i_uop.uop_addr_32 ? src1_data - 32'd1 :
                                                              {src1_data[31: 16], src1_data[15: 0] - 16'd1};
    wire logic         branch_count_zero = i_uop.uop_addr_32 ?
                               (src1_data == 32'd0) : (src1_data[15: 0] == 16'd0);
    wire logic         branch_count_dec_zero = i_uop.uop_addr_32 ?
                                   (branch_count_dec == 32'd0) : (branch_count_dec[15: 0] == 16'd0);

    logic [ 2: 0] string_kind;
    wire logic         string_is_str = (uopcode_flags.string_ops.op_string);
    assign string_kind   = i_uop.uop_immediate[ 4: 2];
    // For these string operations, phase0 accesses use the DS segment (loads of MOVS/CMPS/LODS/OUTS); others use the uop segment
    function automatic logic f_str_kind_uses_ds (input logic [ 2: 0] kind);
        f_str_kind_uses_ds = (kind == `STRING_KIND_MOVS) | (kind == `STRING_KIND_CMPS) |
                             (kind == `STRING_KIND_LODS) | (kind == `STRING_KIND_OUTS);
    endfunction
    // Functional block: Return the 16-bit selector for the addressed segment register, left-extended to 32 bits.
    function automatic logic [31: 0] f_seg_selector_word (input logic [ 2: 0] sreg_idx);
        unique case (sreg_idx)
            `sreg_index_ES: f_seg_selector_word = {16'h0, i_segment_selector[`index_reg_seg__ES]};
            `sreg_index_CS: f_seg_selector_word = {16'h0, i_segment_selector[`index_reg_seg__CS]};
            `sreg_index_SS: f_seg_selector_word = {16'h0, i_segment_selector[`index_reg_seg__SS]};
            `sreg_index_DS: f_seg_selector_word = {16'h0, i_segment_selector[`index_reg_seg__DS]};
            `sreg_index_FS: f_seg_selector_word = {16'h0, i_segment_selector[`index_reg_seg__FS]};
            default       : f_seg_selector_word = {16'h0, i_segment_selector[`index_reg_seg__GS]};
        endcase
    endfunction
    // Shared STRING FSM stepping and pointer advance (64 KB wraparound in 16-bit mode)
    wire logic [31: 0] str_step_size = (movs_size_r == 2'b00) ? 32'd1 :
                              (movs_size_r == 2'b01) ? 32'd2 : 32'd4;
    wire logic [31: 0] str_step_neg = ~str_step_size + 32'd1;
    logic [31: 0] str_si_n;
    logic [31: 0] str_di_n;
    logic [31: 0] str_cx_n;
    wire logic [31: 0] str_src1_addr = i_uop.uop_addr_32 ? src1_data : {16'h0, src1_data[15: 0]};
    wire logic [31: 0] str_src2_addr = i_uop.uop_addr_32 ? src2_data : {16'h0, src2_data[15: 0]};
    wire logic [31: 0] str_repeat_count = i_uop.uop_addr_32 ? src3_data : {16'h0, src3_data[15: 0]};
    wire logic [31: 0] str_step = movs_df_r ? str_step_neg : str_step_size;
    assign str_si_n     = movs_addr32_r ? (movs_si_r + str_step) :
                                          {16'h0, movs_si_r[15: 0] + str_step[15: 0]};
    assign str_di_n = movs_addr32_r ? (movs_di_r + str_step) :
                                      {16'h0, movs_di_r[15: 0] + str_step[15: 0]};
    assign str_cx_n = movs_cx_r - 32'd1;
    // Load element for this cycle: memory loads rotate lanes by low EA bits; for I/O loads (INS phase0) the BIU payload is already aligned low
    logic [31: 0] str_lane;
    wire logic         str_lane_full_width = mem_hold_io_r || (movs_size_r == 2'b10) ||
                                 ((movs_size_r == 2'b01) &&
                                  (mem_hold_addr_r[ 1: 0] == 2'b11));
    wire logic [ 1: 0] str_lane_byte_off = mem_hold_addr_r[ 1: 0];
    wire logic [31: 0] str_lane_shift8 = { 8'h0, i_mem_rdata[31: 8]};
    wire logic [31: 0] str_lane_shift16 = {16'h0, i_mem_rdata[31: 16]};
    wire logic [31: 0] str_lane_shift24 = {24'h0, i_mem_rdata[31: 24]};
    logic [31: 0] str_elem;
    exu_result_t string_compare_result;
    wire logic [31: 0] str_elem_byte = {24'h0, str_lane[ 7: 0]};
    wire logic [31: 0] str_elem_word = {16'h0, str_lane[15: 0]};
    assign str_lane          = str_lane_full_width          ? i_mem_rdata      :
                               (str_lane_byte_off == 2'b01) ? str_lane_shift8  :
                               (str_lane_byte_off == 2'b10) ? str_lane_shift16 :
                               (str_lane_byte_off == 2'b11) ? str_lane_shift24 :
                                                              i_mem_rdata;
    exu_string_compare u_string_compare (
        .i_lhs    ((movs_kind_r == `STRING_KIND_SCAS) ? movs_cmp_r : movs_data_r),
        .i_rhs    (i_mem_rdata >> {mem_hold_addr_r[1: 0], 3'b000}),
        .i_size   (movs_size_r),
        .o_result (string_compare_result)
    );

    assign str_elem      = (movs_size_r == 2'b00) ? str_elem_byte :
                      (movs_size_r == 2'b01) ? str_elem_word : str_lane;

    // STRING FSM advance/finish: hold the next-element access plus retirement cleanup (called only inside always_ff)
    task automatic t_str_next (input logic [31: 0] addr,
                               input  logic  we,
                               input  logic  io,
                               input  logic [31: 0] wdata);
        movs_store_phase_r <= 1'b0;
        load_pending_r     <= 1'b1;
        mem_hold_valid_r   <= 1'b1;
        mem_hold_we_r      <= we;
        mem_hold_io_r      <= io;
        mem_hold_addr_r    <= addr;
        mem_hold_wdata_r   <= wdata;
    endtask

    // Functional block: Finish a string operation by clearing the move/load state and asserting completion.
    task automatic t_str_finish ();
        movs_active_r         <= 1'b0;
        movs_store_phase_r    <= 1'b0;
        movs_finish_r         <= 1'b1;
        load_pending_r        <= 1'b0;
        mem_hold_valid_r      <= 1'b0;
        mem_op_complete_r     <= 1'b1;
        mem_op_complete_gen_r <= mem_op_gen_eff;
    endtask
    // EA = base + (index << scale) + disp. Index-only SIB (e.g. jmp *disp(,%ecx,4))
    // uses agu_index + src2; plain [reg] uses agu_base + src1.
    logic [31: 0] agu_addr;
    wire logic [31: 0] agu_index_term = i_uop.uop_agu_index ?
                            (src2_data << i_uop.uop_sib_scale) : 32'h0;
    wire logic [31: 0] agu_addr_full = (i_uop.uop_agu_base ? src1_data : 32'h0) +
                           agu_index_term + (has_disp ? displacement : 32'h0);
    assign agu_addr = i_uop.uop_addr_32 ? agu_addr_full : {16'h0, agu_addr_full[15: 0]};
    logic bit_mem_access;
    wire logic [31: 0] bit_mem_index = has_imm ? immediate : src3_data;
    wire logic [31: 0] bit_mem_offset = has_imm ? 32'd0 : mem_size_is_word ?
        {{19{bit_mem_index[15]}}, bit_mem_index[15: 4], 1'b0} :
        {{3{bit_mem_index[31]}}, bit_mem_index[31: 5], 2'b0};
    wire logic [31: 0] bit_mem_addr_full = agu_addr_full + bit_mem_offset;
    wire logic [31: 0] bit_mem_addr = i_uop.uop_addr_32 ? bit_mem_addr_full : {16'd0, bit_mem_addr_full[15: 0]};
    logic [31: 0] bit_mem_result;
    logic bit_mem_cf;
    logic [31: 0] mem_operand;
    assign bit_mem_access = mem_access && (uopcode == `UOP_BT || uopcode == `UOP_BTS ||
                                           uopcode == `UOP_BTR || uopcode == `UOP_BTC);
    wire logic [ 4: 0] bit_mem_i_index = bit_mem_index[4: 0] & (mem_size_is_word ? 5'h0f : 5'h1f);
    // Memory bit operations use the same execution unit with the loaded operand.
    exu_result_t bit_mem_exec_result;
    exu_bit u_bit_mem (
        .i_opcode    (uopcode),
        .i_src1_data (mem_operand),
        .i_src2_data ({27'd0, bit_mem_i_index}),
        .i_immediate ({27'd0, bit_mem_i_index}),
        .i_has_imm   (1'b1),
        .i_mem_size  (i_uop.uop_mem_size),
        .o_result    (bit_mem_exec_result)
    );
    wire logic cond_uopcode_eq = uopcode == `UOP_BTS || uopcode == `UOP_BTR || uopcode == `UOP_BTC;

    always_comb begin
        bit_mem_result = mem_operand;
        bit_mem_cf     = bit_mem_exec_result.cf;
        if (cond_uopcode_eq)
            bit_mem_result = bit_mem_exec_result.result;
    end

    // A cache read spanning two dwords returns the assembled operand in low bits.
    logic [31: 0] mem_operand_lane;
    wire logic [31: 0] load_lane_data = (mem_hold_io_r ||
                             (mem_hold_addr_r[1: 0] == 2'b11 && mem_size_is_word) ||
                             (mem_hold_addr_r[1: 0] != 2'b00 && mem_size_is_dword)) ?
                            i_mem_rdata : i_mem_rdata >> {mem_hold_addr_r[1: 0], 3'b000};
    logic [31: 0] nop_result;
    // Functional block: Extract and align the memory operand from returned bus data according to address and operand size.
    wire logic cond_mem_size_is_word_eq = (mem_size_is_word && mem_hold_addr_r[ 1: 0] == 2'b11) ||
            (mem_size_is_dword);

    always_comb begin
        if (cond_mem_size_is_word_eq) begin
            mem_operand_lane = i_mem_rdata;
        end else begin
            unique case (mem_hold_addr_r[ 1: 0])
                2'b00  : mem_operand_lane = i_mem_rdata;
                2'b01  : mem_operand_lane = { 8'h0, i_mem_rdata[31: 8]};
                2'b10  : mem_operand_lane = {16'h0, i_mem_rdata[31: 16]};
                default: mem_operand_lane = {24'h0, i_mem_rdata[31: 24]};
            endcase
        end
        unique case (i_uop.uop_mem_size)
            2'b00  : mem_operand = {24'h0, mem_operand_lane[ 7: 0]};
            2'b01  : mem_operand = {16'h0, mem_operand_lane[15: 0]};
            default: mem_operand = mem_operand_lane;
        endcase
    end

    exu_result_t data_mem_result;
    exu_data u_data_mem (
        .i_opcode       (uopcode),
        .i_src1_data    (load_pending_r ? mem_operand : src3_data),
        .i_src2_data    (load_lane_data),
        .i_immediate    (immediate),
        .i_has_imm      (has_imm),
        .i_displacement (displacement),
        .i_agu_base     (i_uop.uop_agu_base),
        .i_agu_index    (i_uop.uop_agu_index),
        .i_sib_scale    (i_uop.uop_sib_scale),
        .i_tttn         (tttn),
        .i_cf           (i_cf),
        .i_pf           (i_pf),
        .i_zf           (i_zf),
        .i_sf           (i_sf),
        .i_of           (i_of),
        .i_mem_size     (i_uop.uop_mem_size),
        .o_result       (data_mem_result)
    );
    logic [31: 0] lsu_address;
    logic [31: 0] lsu_data;
    logic lsu_valid;
    logic lsu_write;
    exu_lsu u_lsu (
        .i_store        (uopcode == `UOP_STORE),
        .i_base         (src1_data),
        .i_displacement (displacement),
        .i_data         (src2_data),
        .i_pending      (load_pending_r),
        .i_complete     (mem_op_complete_eff),
        .o_address      (lsu_address),
        .o_valid        (lsu_valid),
        .o_write        (lsu_write),
        .o_data         (lsu_data)
    );
    assign nop_result = 32'd0;

    // ============================================================
    // Unified ALU operand masking and size-aware flag computation
    // Shared by the dispatcher (register form) and memory completion path:
    // - Byte operations extract [7:0], or [15:8] for *H registers; 16-bit operations extract [15:0]
    // - CF/OF/ZF/SF/PF/AF for ADD/ADC and SUB/SBB/CMP are all computed at the operand width
    // ============================================================
    logic         alu_mask_en;
    logic [ 1: 0] alu_size;
    logic [ 4: 0] alu_sign_index;
    logic [31: 0] alu_a;
    logic [31: 0] alu_b;
    wire logic         alu_no_flags = (uopcode_flags.logic_ops.op_not); // NOT
    logic [31: 0] exchange_a;
    logic [31: 0] exchange_b;
    exu_result_t exchange_lane_result;
    logic [31: 0] exchange_result;
    logic         exchange_equal;
    logic         exchange_cf;
    logic         exchange_of;
    logic         exchange_af;
    logic         exchange_zf;
    logic         exchange_sf;
    logic         exchange_pf;
    logic         exchange_aux_wb;
    logic [ 2: 0] exchange_aux_reg;
    logic [31: 0] exchange_aux_data;
    logic         exchange_done_r;
    logic [63: 0] exchange_fp_r;
    logic         exchange_issue;
    logic         exchange_mem;
    logic [31: 0] exchange_mem_source;
    logic [31: 0] exchange_mem_old_r;
    logic [31: 0] exchange_mem_flags_r;
    logic         exchange_mem_equal_r;

    assign exchange_mem = mem_access && (uopcode == `UOP_XCHG ||
                                         uopcode == `UOP_XADD || uopcode == `UOP_CMPXCHG);
    assign exchange_mem_source = exu_lane_extract(src3_data, alu_size, i_uop.uop_reg_high);

    assign exchange_issue = i_uop_valid && !load_pending_r && !mem_op_complete_eff &&
                            !mem_access && ((uopcode == `UOP_XADD) ||
                                            (uopcode == `UOP_CMPXCHG)) &&
                            (!exchange_done_r || uop_fp != exchange_fp_r);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            exchange_done_r <= 1'b0;
            exchange_fp_r   <= 64'h0000_0000_0000_0000;
        end else if (exchange_issue) begin
            exchange_done_r <= 1'b1;
            exchange_fp_r   <= uop_fp;
        end else if (!i_uop_valid) begin
            exchange_done_r <= 1'b0;
        end
    end

    assign exchange_a = (uopcode == `UOP_CMPXCHG) ?
                        exu_lane_extract(i_gpr_eax, alu_size, 1'b0) :
                        exchange_mem ? mem_operand :
                        exu_lane_extract(src1_data, alu_size, i_uop.uop_rm_high);
    assign exchange_b = (uopcode == `UOP_CMPXCHG) ?
                        (exchange_mem ? mem_operand : exu_lane_extract(src1_data, alu_size, i_uop.uop_rm_high)) :
                        exchange_mem ? exchange_mem_source :
                        exu_lane_extract(src2_data, alu_size, i_uop.uop_reg_high);
    exu_data_exchange u_exchange (
        .i_compare    (uopcode == `UOP_CMPXCHG),
        .i_a          (exchange_a),
        .i_b          (exchange_b),
        .i_byte       (mem_size_is_byte),
        .i_word       (mem_size_is_word),
        .i_sign_index (alu_sign_index),
        .o_result     (exchange_lane_result),
        .o_equal      (exchange_equal)
    );
    assign exchange_result = exchange_lane_result.result;
    assign exchange_cf     = exchange_lane_result.cf;
    assign exchange_pf     = exchange_lane_result.pf;
    assign exchange_af     = exchange_lane_result.af;
    assign exchange_zf     = exchange_lane_result.zf;
    assign exchange_sf     = exchange_lane_result.sf;
    assign exchange_of     = exchange_lane_result.of;

    assign exchange_aux_wb = (exchange_issue &&
                              (((uopcode == `UOP_XADD) &&
                                (i_uop.uop_src1_reg != i_uop.uop_src2_reg ||
                                 i_uop.uop_rm_high != i_uop.uop_reg_high)) ||
                               ((uopcode == `UOP_CMPXCHG) && !exchange_equal))) ||
                             (i_uop_valid && !load_pending_r && !far_call_pending_r && !mem_access &&
                              uopcode_flags.data.op_xchg && !mem_size_is_byte && i_uop.uop_src1_reg != 3'd0 &&
                              i_uop.uop_src1_reg != dest_reg);
    assign exchange_aux_reg = uopcode_flags.data.op_xchg ? i_uop.uop_src1_reg :
                              (uopcode == `UOP_CMPXCHG) ? 3'd0 : i_uop.uop_src2_reg;
    assign exchange_aux_data = uopcode_flags.data.op_xchg ? src2_data :
                               exu_lane_extract(src1_data, alu_size, i_uop.uop_rm_high) <<
                               ((mem_size_is_byte && i_uop.uop_reg_high &&
                                 (uopcode == `UOP_XADD)) ? 8 : 0);

    assign alu_mask_en = exu_opcode_is_alu(uopcode) | (uopcode_flags.data.op_mov) |
                         ((uopcode_flags.system_ops.op_misc) & (immediate[ 7: 0] == `MISC_SUB_XLAT));
    assign alu_size       = i_uop.uop_mem_size;
    assign alu_sign_index = (mem_size_is_byte) ? 5'd7 : (mem_size_is_word) ? 5'd15 : 5'd31;
    // Memory-form ALU completion cycle: a/b switch to memory operand versus register value; other cycles use register-file data
    wire logic         alu_done_beat = load_pending_r & i_mem_done & exu_opcode_is_alu(uopcode) &
                           mem_access;
    wire logic         alu_load_dir = ~has_imm & immediate[8];
    logic         alu_rmw_load;
    wire logic [31: 0] alu_mem_val = exu_lane_extract(mem_operand, alu_size, 1'b0);
    wire logic [31: 0] alu_reg_val = has_imm ? exu_lane_extract(immediate, alu_size, 1'b0) :
                                               exu_lane_extract(src3_data, alu_size, i_uop.uop_reg_high);
    assign alu_rmw_load = load_pending_r && mem_access && !alu_rmw_store_r &&
                          ((exu_opcode_is_alu(uopcode) && !alu_load_dir &&
                            uopcode != `UOP_CMP && uopcode != `UOP_TEST) ||
                           (bit_mem_access && uopcode != `UOP_BT) || exchange_mem);
    // Dispatcher (register-form) inputs: src1 = r/m (dest), src2/imm = register field
    assign alu_a = uopcode_flags.arithmetic.op_neg    ? 32'h0000_0000                              :
                   alu_done_beat ? (alu_load_dir ? alu_reg_val : alu_mem_val) :
                                   exu_lane_extract(src1_data, alu_size, i_uop.uop_rm_high);
    assign alu_b = uopcode_flags.arithmetic.op_neg ? (alu_done_beat ? alu_mem_val :
                                   exu_lane_extract(src1_data, alu_size, i_uop.uop_rm_high)) :
                   alu_done_beat ? (alu_load_dir ? alu_mem_val : alu_reg_val) :
                   ((uopcode_flags.arithmetic.op_neg) ? 32'h0 :
                    (has_imm ? exu_lane_extract(immediate, alu_size, 1'b0) :
                     exu_lane_extract(src2_data, alu_size, i_uop.uop_reg_high)));
    // Write dispatcher results back by width/lane (*H writeback port takes [15:8])
    wire logic [31: 0] alu_res = alu_lane_result.result;
    wire logic alu_cf = alu_lane_result.cf;
    wire logic alu_pf = alu_lane_result.pf;
    wire logic alu_af = alu_lane_result.af;
    wire logic alu_zf = alu_lane_result.zf;
    wire logic alu_sf = alu_lane_result.sf;
    wire logic alu_of = alu_lane_result.of;
    wire logic         alu_dest_high = (mem_size_is_byte) &
                           (mem_access && !exchange_mem ? i_uop.uop_reg_high : i_uop.uop_rm_high);
    wire logic [31: 0] alu_disp_result = ~alu_mask_en ? 32'd0 :
                             (mem_size_is_byte) ?
                             (alu_dest_high ? {16'h0, alu_res[ 7: 0], 8'h0}
                                            : {24'h0, alu_res[ 7: 0]}) :
                             (mem_size_is_word) ? {16'h0, alu_res[15: 0]} :
                             alu_res;
    // Memory completion-cycle result: place load-direction results in the dest lane; RMW uses low-aligned store data
    wire logic [31: 0] alu_done_result = (mem_size_is_byte) ?
                             ((alu_load_dir & alu_dest_high) ?
                              {16'h0, alu_res[ 7: 0], 8'h0} : {24'h0, alu_res[ 7: 0]}) :
                             (mem_size_is_word) ? {16'h0, alu_res[15: 0]} :
                             alu_res;

    // ============================================================
    // PUSHA/POPA/ENTER stack FSM datapath
    // ============================================================
    assign pusha_size_bytes = (pusha_size_r == 2'b01) ? 32'd2 : 32'd4;
    wire logic [31: 0] pusha_cur_size = pusha_active_r ? pusha_size_bytes :
                                                         ((mem_size_is_word) ? 32'd2 : 32'd4);
    assign pusha_offset_bytes     = (pusha_step_count + 32'd1) * pusha_cur_size;
    assign pusha_pop_offset_bytes = pusha_step_count * pusha_cur_size;
    wire logic [31: 0] pusha_push_addr = f_stack_wrap((pusha_active_r ? pusha_esp_base_r : i_gpr_esp) -
                                          pusha_offset_bytes,
                                          (pusha_active_r ? pusha_size_r :
                                           i_uop.uop_mem_size) == 2'b01);
    wire logic [31: 0] pusha_pop_addr = f_stack_wrap((pusha_active_r ? pusha_esp_base_r : i_gpr_esp) +
                                         pusha_pop_offset_bytes,
                                         (pusha_active_r ? pusha_size_r :
                                          i_uop.uop_mem_size) == 2'b01);
    assign enter_size_bytes = (enter_size_r == 2'b01) ? 32'd2 : 32'd4;
    // 16-bit stack operations: address and SP wrap within 64 KB
    function automatic logic [31: 0] f_stack_wrap (
        input  logic [31: 0] val,
        input  logic         is16
    );
        f_stack_wrap = is16 ? {16'h0, val[15: 0]} : val;
    endfunction
    // PUSHA push order: EAX, ECX, EDX, EBX, original ESP, EBP, ESI, EDI
    function automatic logic [31: 0] f_pusha_data (
        input logic [ 3: 0] step
    );
        unique case (step)
            4'd0   : f_pusha_data = i_gpr_eax;
            4'd1   : f_pusha_data = i_gpr_ecx;
            4'd2   : f_pusha_data = i_gpr_edx;
            4'd3   : f_pusha_data = i_gpr_ebx;
            4'd4   : f_pusha_data = pusha_esp_base_r;
            4'd5   : f_pusha_data = i_gpr_ebp;
            4'd6   : f_pusha_data = i_gpr_esi;
            default: f_pusha_data = i_gpr_edi;
        endcase
    endfunction
    wire logic [31: 0] pusha_push_data = f_pusha_data(pusha_step_r);

    exu_dispatch_out_t disp_out;

    wire logic [63: 0] muldiv_dividend = (mem_size_is_byte) ?
                             {48'h0, i_gpr_eax[15: 0]} :
                             (mem_size_is_word) ?
                             {32'h0, i_gpr_edx[15: 0], i_gpr_eax[15: 0]} :
                             {i_gpr_edx, i_gpr_eax};
    logic [31: 0] muldiv_hi_r;
    logic [31: 0] muldiv_hi_wb;

    // Byte DIV/MUL use AX only; word uses DX:AX; dword uses EDX:EAX.

    wire logic [31: 0] mul_mem_multiplicand = exu_lane_extract(i_gpr_eax, i_uop.uop_mem_size, 1'b0);
    exu_result_t mul_mem_result;
    logic [31: 0] mul_mem_high;
    logic          divide_inst;
    logic          divide_error;
    logic          shift_high_byte;
    logic          imul_inst;
    logic          imul_accumulator;
    wire logic          mov_extend_inst = (uopcode_flags.data.op_movsx) || (uopcode_flags.data.op_movzx);
    wire logic          muldiv_accumulator = (uopcode_flags.arithmetic.op_mul) || divide_inst || imul_accumulator;
    wire logic [31: 0]  imul_left_operand = mem_access ? (has_imm ? mem_operand : src3_data) : src1_data;
    logic [31: 0]  dispatch_src2_data;
    wire logic [31: 0]  dispatch_src1_shift = shift_high_byte ? {24'h0, src1_data[15: 8]} : src1_data;
    wire logic [31: 0]  divide_src_lane = exu_lane_extract(src1_data, i_uop.uop_mem_size,
                                                 i_uop.uop_rm_high);
    wire logic [31: 0]  src2_lane_ext = exu_lane_extract(src2_data, i_uop.uop_mem_size,
                                               i_uop.uop_rm_high);
    wire logic          muldiv_wb_reg_issue = i_uop_valid && !mem_access && !load_pending_r &&
                                 !far_call_pending_r && !mem_op_complete_eff;
    wire logic          muldiv_wb_mem_done = load_pending_r && i_mem_done && mem_access;

    exu_alu u_mul_mem (
        .i_opcode       (`UOP_MUL),
        .i_src1_data    (mul_mem_multiplicand),
        .i_src2_data    (mem_operand),
        .i_immediate    (32'd0),
        .i_has_imm      (1'b0),
        .i_cf           (1'b0),
        .i_lane_enable  (1'b0),
        .i_mem_size     (i_uop.uop_mem_size),
        .i_dividend     (64'd0),
        .o_result       (mul_mem_result),
        .o_lane_result  (),
        .o_result_high  (mul_mem_high),
        .o_divide_error ()
    );
    assign divide_inst     = (uopcode == `UOP_DIV) || (uopcode == `UOP_IDIV);
    wire logic [31: 0]  divide_operand = mem_access ? mem_operand : divide_src_lane;
    assign shift_high_byte = exu_opcode_is_shift(uopcode) &&
                             (mem_size_is_byte) && i_uop.uop_rm_high;
    assign imul_inst           = (uopcode == `UOP_IMUL);
    assign imul_accumulator    = imul_inst && i_uop.uop_eee[5];
    wire logic         muldiv_wb = muldiv_accumulator && write_gpr &&
                       (muldiv_wb_reg_issue || muldiv_wb_mem_done);
    wire logic [31: 0]  imul_right_operand = mem_access ? mem_operand : src2_lane_ext;
    wire logic [31: 0]  dispatch_src1_data = alu_mask_en ? alu_a                                                 :
                                             uopcode_flags.arithmetic.op_mul  ? exu_lane_extract(src1_data, i_uop.uop_mem_size, 1'b0) :
                                             divide_inst ? divide_operand                                        :
                                             imul_inst   ? imul_left_operand                                     :
                                                           dispatch_src1_shift;
    assign dispatch_src2_data = alu_mask_en ? alu_b :
                                uopcode_flags.arithmetic.op_mul ? src2_lane_ext :
                                imul_inst ? imul_right_operand :
                                mov_extend_inst ? src2_lane_ext : src2_data;

    always_comb begin
        muldiv_hi_wb = muldiv_hi_r;
        if (load_pending_r && i_mem_done && mem_access && uopcode_flags.arithmetic.op_mul) begin
            unique case (i_uop.uop_mem_size)
                2'b00  : muldiv_hi_wb = 32'h0;
                2'b01  : muldiv_hi_wb = {16'h0, mul_mem_result.result[31: 16]};
                default: muldiv_hi_wb = mul_mem_high;
            endcase
        end
    end

    wire logic int_exec_i_valid = i_uop_valid & ~load_pending_r;
    logic [31: 0] int_exec_i_immediate;
    assign int_exec_i_immediate = alu_mask_en ? exu_lane_extract(immediate, alu_size, 1'b0) : immediate;
    logic [ 1: 0] int_exec_i_mem_size;
    assign int_exec_i_mem_size = i_uop.uop_mem_size;
    wire logic int_exec_i_agu_base = i_uop.uop_agu_base;
    wire logic int_exec_i_agu_index = i_uop.uop_agu_index;
    wire logic [ 1: 0] int_exec_i_sib_scale = i_uop.uop_sib_scale;
    logic int_exec_i_rep;
    assign int_exec_i_rep = i_uop.uop_rep;
    logic int_exec_i_repne;
    assign int_exec_i_repne = i_uop.uop_repne;
    exu_result_t alu_result;
    exu_result_t alu_lane_result;
    logic [31: 0] alu_result_high;
    logic alu_divide_error;
    exu_result_t shift_result;
    exu_result_t bit_result;
    exu_result_t stack_result;
    exu_result_t data_result;
    // Dispatcher
    exu_data u_data (
        .i_opcode       (uopcode),
        .i_src1_data    (dispatch_src1_data),
        .i_src2_data    (dispatch_src2_data),
        .i_immediate    (int_exec_i_immediate),
        .i_has_imm      (has_imm),
        .i_displacement (displacement),
        .i_agu_base     (int_exec_i_agu_base),
        .i_agu_index    (int_exec_i_agu_index),
        .i_sib_scale    (int_exec_i_sib_scale),
        .i_tttn         (tttn),
        .i_cf           (i_cf),
        .i_pf           (i_pf),
        .i_zf           (i_zf),
        .i_sf           (i_sf),
        .i_of           (i_of),
        .i_mem_size     (int_exec_i_mem_size),
        .o_result       (data_result)
    );
    exu_stack u_stack (
        .i_opcode       (uopcode),
        .i_src1_data    (dispatch_src1_data),
        .i_src2_data    (dispatch_src2_data),
        .i_immediate    (int_exec_i_immediate),
        .i_displacement (displacement),
        .i_has_imm      (has_imm),
        .i_has_disp     (has_disp),
        .i_mem_size     (int_exec_i_mem_size),
        .o_result       (stack_result)
    );
    exu_bit u_bit (
        .i_opcode    (uopcode),
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (bit_result)
    );
    exu_shift u_shift (
        .i_opcode    (uopcode),
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .i_cf        (i_cf),
        .i_ecx       (i_gpr_ecx),
        .o_result    (shift_result)
    );
    exu_alu u_alu (
        .i_opcode       (uopcode),
        .i_src1_data    (dispatch_src1_data),
        .i_src2_data    (dispatch_src2_data),
        .i_immediate    (int_exec_i_immediate),
        .i_has_imm      (has_imm),
        .i_cf           (i_cf),
        .i_lane_enable  (alu_mask_en),
        .i_mem_size     (int_exec_i_mem_size),
        .i_dividend     (muldiv_dividend),
        .o_result       (alu_result),
        .o_lane_result  (alu_lane_result),
        .o_result_high  (alu_result_high),
        .o_divide_error (alu_divide_error)
    );

    exu_result_t int_exec_string_r;
    exu_result_t int_exec_flag_ctrl_r;
    exu_result_t int_exec_misc_r;

    logic         int_exec_handled_opcode;
    logic         int_exec_mov_ext_mem_access;
    logic         int_exec_branch_mem_access;
    logic         int_exec_uop_is_mov;
    logic         int_exec_uop_is_xchg;
    logic         int_exec_uop_is_cmov;
    logic         int_exec_uop_is_movbe;
    logic         int_exec_mem_size_is_word;
    wire logic         int_exec_movbe_mem_access = int_exec_uop_is_movbe & mem_access;
    wire logic         int_exec_cmov_mem_access = int_exec_uop_is_cmov & mem_access;

    exu_dispatch_out_t int_exec_xchg_entry;
    exu_dispatch_out_t int_exec_branch_entry;
    exu_dispatch_out_t int_exec_call_entry;
    exu_dispatch_out_t int_exec_ret_entry;

    wire logic         int_exec_reg_mov_only = int_exec_uop_is_mov & ~mem_access;
    logic         int_exec_misc_simple;
    logic         int_exec_condition_met;
    wire logic [31: 0] int_exec_branch_target = has_disp ? displacement : dispatch_src1_data;
    wire logic [31: 0] int_exec_call_target = has_disp ? displacement : dispatch_src1_data;

    assign int_exec_uop_is_mov       = (uopcode == `UOP_MOV);
    assign int_exec_uop_is_xchg      = (uopcode == `UOP_XCHG);
    assign int_exec_uop_is_cmov      = (uopcode == `UOP_CMOV);
    assign int_exec_uop_is_movbe     = (uopcode == `UOP_MOVBE);
    assign int_exec_mem_size_is_word = (int_exec_i_mem_size == 2'b01);
    assign int_exec_misc_simple      = (uopcode == `UOP_MISC) &
                          exu_opcode_is_misc_simple(int_exec_i_immediate[ 7: 0]);
    // Near CALL: disp = direct target; !has_disp → indirect reg target in src1.
    // (Immediate always holds the return EIP from dec_to_uop.)
    assign int_exec_condition_met = (has_imm & (int_exec_i_immediate[ 2: 0] == `UOP_BRANCH_ALWAYS)) |
                           compute_condition(tttn, i_of, i_cf, i_zf, i_sf, i_pf);

    // Functional block: Build a dispatch result that writes both the GPR and the flags.
    function automatic exu_dispatch_out_t int_exec_pack_gpr_flags(
        input exu_result_t data
    );
        exu_dispatch_out_t out;
        out.data        = data;
        out.write_gpr   = 1'b1;
        out.write_flags = 1'b1;
        out.write_ip    = 1'b0;
        out.ip_data     = 32'd0;
        return out;
    endfunction

    // Functional block: Build a dispatch result that writes only the GPR.
    function automatic exu_dispatch_out_t int_exec_pack_gpr_only(
        input exu_result_t data
    );
        exu_dispatch_out_t out;
        out.data        = data;
        out.write_gpr   = 1'b1;
        out.write_flags = 1'b0;
        out.write_ip    = 1'b0;
        out.ip_data     = 32'd0;
        return out;
    endfunction

    // Functional block: Build a dispatch result that writes only the flags.
    function automatic exu_dispatch_out_t int_exec_pack_flags_only(
        input exu_result_t data
    );
        exu_dispatch_out_t out;
        out.data        = data;
        out.write_gpr   = 1'b0;
        out.write_flags = 1'b1;
        out.write_ip    = 1'b0;
        out.ip_data     = 32'd0;
        return out;
    endfunction

    assign divide_error = ((uopcode == `UOP_DIV) && alu_divide_error) ||
                            ((uopcode == `UOP_IDIV) && alu_divide_error);

    exu_string u_int_exec_string (
        .i_src1_data   (dispatch_src1_data),
        .i_src2_data   (dispatch_src2_data),
        .i_ecx         (i_gpr_ecx),
        .i_mem_size    (int_exec_i_mem_size),
        .i_is_store    (is_store),
        .i_df          (i_df),
        .i_rep         (int_exec_i_rep),
        .i_repne       (int_exec_i_repne),
        .i_zf          (i_zf),
        .o_result      (int_exec_string_r),
        .o_rep_restart (),
        .o_ecx_next    ()
    );

    // Flag ctrl

    logic [31: 0] lahf_result;
    exu_result_t sahf_result;
    exu_flag u_flag (
        .i_subcode   (int_exec_i_immediate[7: 0]),
        .i_cf        (i_cf),
        .i_pf        (i_pf),
        .i_af        (i_af),
        .i_zf        (i_zf),
        .i_sf        (i_sf),
        .i_of        (i_of),
        .i_src1_data (src1_data),
        .o_result    (int_exec_flag_ctrl_r),
        .o_lahf      (lahf_result),
        .o_sahf      (sahf_result)
    );

    // Misc

    exu_misc u_misc (
        .i_subcode             (int_exec_i_immediate[7: 0]),
        .i_src1_data  (dispatch_src1_data),
        .i_cpuid_eax           (cpuid_eax),
        .i_mem_size (int_exec_i_mem_size),
        .i_af                  (i_af),
        .i_cf                  (i_cf),
        .o_result              (int_exec_misc_r)
    );

    // Functional block: Build a dispatch result for carry-rotate, updating only the flags affected by the rotation count.
    function automatic exu_dispatch_out_t int_exec_pack_carry_rotate(input exu_result_t data);
        logic [ 4: 0] masked_count;
        logic [ 4: 0] rotate_count;
        exu_dispatch_out_t dispatch;
        masked_count         = exu_select_count(has_imm, int_exec_i_immediate, dispatch_src2_data);
        rotate_count         = ((uopcode == `UOP_ROL) || (uopcode == `UOP_ROR)) ?
                               masked_count : carry_rotate_count(masked_count, int_exec_i_mem_size);
        dispatch             = int_exec_pack_gpr_flags(data);
        dispatch.write_flags = (rotate_count != 5'd0);
        dispatch.data.pf     = i_pf;
        dispatch.data.af     = i_af;
        dispatch.data.zf     = i_zf;
        dispatch.data.sf     = i_sf;
        dispatch.data.of     = (rotate_count == 5'd1) ? data.of : i_of;
        return dispatch;
    endfunction

    // Defer RET ESP writeback until pop completes (same hazard as CALL): early
    // write_gpr is often blocked by sticky mem_op_complete after OUT/POP, so ESP
    // never advances; fall-through then walks into panic and low RAM.
    always_comb begin
        int_exec_ret_entry           = int_exec_pack_gpr_only(stack_result);
        int_exec_ret_entry.write_gpr = 1'b0;
        int_exec_ret_entry.write_ip  = 1'b0;
        int_exec_ret_entry.ip_data   = 32'd0;
    end

    assign int_exec_branch_entry.data.result           = int_exec_branch_target;
    assign int_exec_branch_entry.data.cf               = 1'b0;
    assign int_exec_branch_entry.data.pf               = 1'b0;
    assign int_exec_branch_entry.data.af               = 1'b0;
    assign int_exec_branch_entry.data.zf               = 1'b0;
    assign int_exec_branch_entry.data.sf               = 1'b0;
    assign int_exec_branch_entry.data.of               = 1'b0;
    assign int_exec_branch_entry.data.mem_valid        = 1'b0;
    assign int_exec_branch_entry.data.mem_write_enable = 1'b0;
    assign int_exec_branch_entry.data.mem_address      = 32'd0;
    assign int_exec_branch_entry.data.mem_write_data   = 32'd0;
    assign int_exec_branch_entry.write_gpr             = 1'b0;
    assign int_exec_branch_entry.write_flags           = 1'b0;
    assign int_exec_branch_entry.write_ip              = int_exec_condition_met;
    assign int_exec_branch_entry.ip_data               = int_exec_branch_target;

    // Single driver for int_exec_call_entry (avoid whole-struct + field assign conflict
    // that left write_ip stuck at 0 in Verilator).
    // Defer ESP and IP writeback until store completes — issuing write_ip early
    // redirects before the return address is pushed; write_gpr early lets a
    // re-issue push again with ESP already decremented (clobbering the arg).
    always_comb begin
        int_exec_call_entry           = int_exec_pack_gpr_only(stack_result);
        int_exec_call_entry.write_gpr = 1'b0;
        int_exec_call_entry.write_ip  = 1'b0;
        int_exec_call_entry.ip_data   = int_exec_call_target;
    end

    assign int_exec_xchg_entry.data        = data_result;
    assign int_exec_xchg_entry.write_gpr   = 1'b1;
    assign int_exec_xchg_entry.write_flags = 1'b0;
    assign int_exec_xchg_entry.write_ip    = 1'b0;
    assign int_exec_xchg_entry.ip_data     = 32'd0;

    // Select the execution result directly from the uop opcode.
    always_comb begin
        disp_out = '0;
        unique case (uopcode)
            `UOP_ADD, `UOP_SUB, `UOP_AND, `UOP_OR, `UOP_XOR,
            `UOP_ADC, `UOP_SBB, `UOP_INC, `UOP_DEC, `UOP_NEG,
            `UOP_NOR, `UOP_MUL, `UOP_IMUL: disp_out = int_exec_pack_gpr_flags(alu_result);
            `UOP_NOT, `UOP_DIV, `UOP_IDIV: disp_out = int_exec_pack_gpr_only(alu_result);
            `UOP_CMP, `UOP_TEST          : disp_out = int_exec_pack_flags_only(alu_result);
            `UOP_SHL, `UOP_SHR, `UOP_SAR, `UOP_SHLD, `UOP_SHRD:
                disp_out = int_exec_pack_gpr_flags(shift_result);
            `UOP_ROL, `UOP_ROR, `UOP_RCL, `UOP_RCR:
                disp_out = int_exec_pack_carry_rotate(shift_result);
            `UOP_BT: disp_out = int_exec_pack_flags_only(bit_result);
            `UOP_BTS, `UOP_BTR, `UOP_BTC, `UOP_BSF, `UOP_BSR:
                disp_out = int_exec_pack_gpr_flags(bit_result);
            `UOP_LEA, `UOP_SETCC, `UOP_CMOV, `UOP_MOVBE:
                disp_out = int_exec_pack_gpr_only(data_result);
            `UOP_XADD, `UOP_CMPXCHG: disp_out                            = int_exec_pack_gpr_flags(data_result);
            `UOP_CALL              : disp_out                            = int_exec_call_entry;
            `UOP_RET               : disp_out                            = int_exec_ret_entry;
            `UOP_PUSH, `UOP_POP    : disp_out                            = int_exec_pack_gpr_only(stack_result);
            `UOP_STRING            : disp_out                            = int_exec_pack_gpr_only(int_exec_string_r);
            `UOP_FLAG_CTRL         : disp_out                            = int_exec_pack_flags_only(int_exec_flag_ctrl_r);
            `UOP_MOV               : if (int_exec_reg_mov_only) disp_out = int_exec_pack_gpr_only(data_result);
            `UOP_MOVSX, `UOP_MOVZX : if (!mem_access) disp_out           = int_exec_pack_gpr_only(data_result);
            `UOP_BRANCH            : if (!mem_access) disp_out           = int_exec_branch_entry;
            `UOP_MISC: if (int_exec_misc_simple)
                disp_out = int_exec_pack_gpr_only(int_exec_misc_r);
            `UOP_XCHG: disp_out = int_exec_xchg_entry;
            default  : ;
        endcase
    end

    // High half for MUL/IMUL/DIV/IDIV → EDX writeback in EXU.
    wire logic cond_int_exec_i_mem_size_eq = int_exec_i_mem_size == 2'b00;

    always_comb begin
        unique case (uopcode)
            `UOP_MUL: begin
                // Byte: AX only (hi unused). Word: DX = product[31:16].
                // Dword: EDX = alu_result_high.
                muldiv_hi_r = ((|(cond_int_exec_i_mem_size_eq)) === 1'b1) ? 32'h0                              :
                              ((|(int_exec_mem_size_is_word)) === 1'b1)    ? {16'h0, alu_result.result[31: 16]} :
                                                                             alu_result_high;
            end
            `UOP_IMUL: muldiv_hi_r = alu_result_high;
            `UOP_DIV : muldiv_hi_r = alu_result_high;
            `UOP_IDIV: muldiv_hi_r = alu_result_high;
            default  : muldiv_hi_r = 32'h0;
        endcase
    end

    assign int_exec_handled_opcode = exu_opcode_dispatched(uopcode) |
                            int_exec_misc_simple |
                            int_exec_uop_is_xchg |
                            (uopcode == `UOP_NOR) |
                            int_exec_uop_is_cmov |
                            int_exec_uop_is_movbe;
    wire logic         int_exec_mov_mem_access = int_exec_uop_is_mov & mem_access;
    assign int_exec_mov_ext_mem_access = ((uopcode == `UOP_MOVZX) |
                                 (uopcode == `UOP_MOVSX)) & mem_access;
    assign int_exec_branch_mem_access = (uopcode == `UOP_BRANCH) & mem_access;
    wire logic         disp_handled = int_exec_i_valid & int_exec_handled_opcode &
                       ~(int_exec_mov_mem_access | int_exec_mov_ext_mem_access | int_exec_branch_mem_access |
                         int_exec_movbe_mem_access | int_exec_cmov_mem_access);

    assign x87_mem64 = (uopcode == `UOP_X87) && mem_access && i_uop.uop_mem_size == 2'b11;
    assign x87_mem80 = x87_mem64 && ((i_uop.uop_eee == `EXE_X87_FLD80) ||
                                    (i_uop.uop_eee == `EXE_X87_FSTP80) ||
                                    (i_uop.uop_immediate[10: 8] == 3'd7 &&
                                     (i_uop.uop_immediate[5: 3] == 3'b100 ||
                                      i_uop.uop_immediate[5: 3] == 3'b110)));
    assign x87_abort_store = (uopcode == `UOP_X87) && mem_access && is_store && !fx_env_op &&
                             (x87_stack_fault_unmasked || x87_store_fault_unmasked);
    assign fx_env_op = uopcode == `UOP_X87 && mem_access && i_uop.uop_eee == `EXE_X87_ENV &&
                       (i_uop.uop_immediate[10: 8] == 3'd1 || i_uop.uop_immediate[10: 8] == 3'd5) &&
                       (i_uop.uop_immediate[5: 3] == 3'b100 || i_uop.uop_immediate[5: 3] == 3'b110);
    assign fx_op = fx_env_op || (uopcode_flags.system_ops.op_misc && ((immediate[7: 0] == `MISC_SUB_FXSAVE) ||
                                                (immediate[7: 0] == `MISC_SUB_FXRSTOR)));
    assign fx_restore = (fx_env_op && i_uop.uop_immediate[5: 3] == 3'b100) ||
                        (uopcode_flags.system_ops.op_misc && immediate[7: 0] == `MISC_SUB_FXRSTOR);
    assign fx_done          = fx_active_r && load_pending_r && i_mem_done && fx_beat_r == fx_last_beat_r;
    wire logic         fx_commit = fx_done && fx_restore_r && !fx_env_r;
    assign fx_st[0]         = i_fpu_st0;
    assign fx_st[1]         = i_fpu_st1;
    assign fx_st[2]         = i_fpu_st2;
    assign fx_st[3]         = i_fpu_st3;
    assign fx_st[4]         = i_fpu_st4;
    assign fx_st[5]         = i_fpu_st5;
    assign fx_st[6]         = i_fpu_st6;
    assign fx_st[7]         = i_fpu_st7;
    generate
        genvar gen_fx_restore_st_index;
        for (gen_fx_restore_st_index = 0; gen_fx_restore_st_index < 8; gen_fx_restore_st_index++) begin : gen_fx_restore_st
            assign fx_restore_st[gen_fx_restore_st_index] = fx_restore_image[256 + 128 * int'(3'(gen_fx_restore_st_index - fx_restore_image[29: 27])) +: 80];
        end
    endgenerate

    always_comb begin
        fx_save_image = 2304'd0;
        fx_save_image[15: 0] = i_fpu_fcw;
        fx_save_image[31: 16] = i_fpu_fsw;
        fx_save_image[39: 32] = fx_tags_r;
        fx_save_image[58: 48] = fx_fop_r;
        fx_save_image[95: 64] = fx_fip_r;
        fx_save_image[111: 96] = fx_fcs_r;
        fx_save_image[159: 128] = fx_fdp_r;
        fx_save_image[175: 160] = fx_fds_r;
        for (int k = 0; k < 8; k++) begin
            fx_save_image[256 + k * 128 +: 80] =
                fx_st[3'((i_fpu_fsw[13: 11]) + 3'(k))];
        end
        if (fx_env_op)
            fx_save_image = fx_env_save_image;
    end
    always_comb begin
        fx_restore_image = fx_image_r;
        if (fx_done)
            fx_restore_image[fx_beat_r * 32 +: 32] = i_mem_rdata;
    end
    wire logic cond_x87_fsw_out_eq = x87_fsw_out[13: 11] ==
                        3'((i_fpu_fsw[13: 11]) + 3'd1);
    wire logic cond_x87_fsw_out_eq_2 = x87_fsw_out[13: 11] ==
                        3'((i_fpu_fsw[13: 11]) + 3'd2);
    wire logic cond_mmx_state_op_and = mmx_state_op && aux_wr_en;
    wire logic cond_uopcode_eq_2 = uopcode == `UOP_EMMS && aux_reg_beat;
    wire logic cond_fx_env_save_done_and = fx_env_save_done && fx_env_full_r;

    always_comb begin
        fx_tags_next = fx_tags_r;
        if (x87_valid) begin
            if (i_uop.uop_eee == `EXE_X87_FINIT) begin
                fx_tags_next = 8'd0;
            end else begin
                fx_tags_next = fx_tags_r | {x87_st7_we, x87_st6_we, x87_st5_we, x87_st4_we,
                                            x87_st3_we, x87_st2_we, x87_st1_we, x87_st0_we};
                if (i_uop.uop_eee == `EXE_X87_FFREE)
                    fx_tags_next = fx_tags_next & ffree_tag_mask;
                if (x87_fsw_we && i_uop.uop_eee != `EXE_X87_FINCSTP &&
                    i_uop.uop_eee != `EXE_X87_FDECSTP) begin
                    if (cond_x87_fsw_out_eq)
                        fx_tags_next[i_fpu_fsw[13: 11]] = 1'b0;
                    if (cond_x87_fsw_out_eq_2) begin
                        fx_tags_next[i_fpu_fsw[13: 11]] = 1'b0;
                        fx_tags_next[3'((i_fpu_fsw[13: 11]) + 3'd1)] = 1'b0;
                    end
                end
            end
        end
        if (cond_mmx_state_op_and)
            fx_tags_next = 8'hff;
        if (cond_uopcode_eq_2)
            fx_tags_next = fx_tags_next & emms_tag_mask;
        if (fx_commit)
            fx_tags_next = fx_restore_image[39: 32];
        if (fx_env_commit) begin
            for (int k = 0; k < 8; k++)
                fx_tags_next[k] = fx_env_tags[k * 2 +: 2] != 2'b11;
        end
        if (cond_fx_env_save_done_and)
            fx_tags_next = 8'd0;
    end

    always_comb begin
        fx_full_tags_next = fx_full_tags_r;
        for (int k = 0; k < 8; k++) begin
            if (fx_env_commit)
                fx_full_tags_next[k * 2 +: 2] = fx_env_tags[k * 2 +: 2];
            else if (!fx_tags_next[k])
                fx_full_tags_next[k * 2 +: 2] = 2'b11;
            else if (fx_commit)
                fx_full_tags_next[k * 2 +: 2] = f_x87_tag(fx_restore_st[k]);
            else if (cond_mmx_state_op_and)
                fx_full_tags_next[k * 2 +: 2] = 2'b00;
            else if (x87_valid && fx_new_we[k])
                fx_full_tags_next[k * 2 +: 2] = f_x87_tag(fx_new_st[k]);
        end
    end
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fx_tags_r <= 8'd0;
            fx_full_tags_r <= 16'hffff;
            fx_fip_r <= 32'd0;
            fx_fdp_r <= 32'd0;
            fx_fcs_r <= 16'd0;
            fx_fds_r <= 16'd0;
            fx_fop_r <= 11'd0;
        end else begin
            fx_tags_r <= fx_tags_next;
            fx_full_tags_r <= fx_full_tags_next;
            if (fx_env_commit) begin
                fx_fip_r <= fx_env_fip;
                fx_fcs_r <= fx_env_fcs;
                fx_fdp_r <= fx_env_fdp;
                fx_fds_r <= fx_env_fds;
                fx_fop_r <= fx_env_fop;
            end else if (fx_env_save_done && fx_env_full_r) begin
                fx_fip_r <= 32'd0;
                fx_fdp_r <= 32'd0;
                fx_fcs_r <= 16'd0;
                fx_fds_r <= 16'd0;
                fx_fop_r <= 11'd0;
            end else if (fx_commit) begin
                fx_fip_r <= fx_restore_image[95: 64];
                fx_fcs_r <= fx_restore_image[111: 96];
                fx_fdp_r <= fx_restore_image[159: 128];
                fx_fds_r <= fx_restore_image[175: 160];
                fx_fop_r <= fx_restore_image[58: 48];
            end else if (x87_valid && i_uop.uop_eee == `EXE_X87_FINIT) begin
                fx_fip_r <= 32'd0;
                fx_fdp_r <= 32'd0;
                fx_fcs_r <= 16'd0;
                fx_fds_r <= 16'd0;
                fx_fop_r <= 11'd0;
            end else if (x87_valid && i_uop.uop_eee != `EXE_X87_FWAIT &&
                         i_uop.uop_eee != `EXE_X87_FCLEX &&
                         i_uop.uop_eee != `EXE_X87_FLDCW &&
                         i_uop.uop_eee != `EXE_X87_FSTCW &&
                         i_uop.uop_eee != `EXE_X87_FSTSW) begin
                fx_fip_r <= i_uop.uop_insn_eip;
                fx_fcs_r <= i_cs_selector;
                fx_fop_r <= i_uop.uop_immediate[10: 0];
                if (mem_access) begin
                    fx_fdp_r <= agu_addr;
                    fx_fds_r <= i_segment_selector[i_uop.uop_seg_index];
                end
            end
        end
    end
    assign trans_req    = i_uop_valid && uopcode == `UOP_X87 && i_uop.uop_eee == `EXE_X87_FNOP &&
                       trans_opcode[10: 4] == 7'h1f &&
                       (trans_opcode[3: 0] <= 4'h3 || trans_opcode[3: 0] == 4'h9 ||
                        trans_opcode[3: 0] == 4'hb || trans_opcode[3: 0] == 4'he ||
                        trans_opcode[3: 0] == 4'hf);
    assign trans_phys[0] = i_fpu_st0;
    assign trans_phys[1] = i_fpu_st1;
    assign trans_phys[2] = i_fpu_st2;
    assign trans_phys[3] = i_fpu_st3;
    assign trans_phys[4] = i_fpu_st4;
    assign trans_phys[5] = i_fpu_st5;
    assign trans_phys[6] = i_fpu_st6;
    assign trans_phys[7] = i_fpu_st7;

    logic [ 3: 0] trans_special_op;
    logic [79: 0] trans_special_a;
    logic [79: 0] trans_special_b;
    logic signed [31: 0] trans_special_exp;
    logic [63: 0] trans_special_sig;
    logic [ 1: 0] trans_special_round;
    exu_x87_trans_special_t trans_special;

    exu_x87_trans u_x87_trans (
        .i_start          (trans_req && !trans_busy && !trans_done && (~aux_wb_done_r || uop_changed)),
        .i_accept         (trans_req && trans_done && i_wrb_ready),
        .i_cancel         (!trans_req),
        .i_op             (trans_opcode[3: 0]),
        .i_st0            (trans_phys[trans_fsw[13: 11]]),
        .i_st1            (trans_phys[3'(trans_fsw[13: 11] + 3'd1)]),
        .i_round          (trans_fcw[11: 10]),
        .i_exception_mask (trans_fcw[5: 0]),
        .i_special        (trans_special),
        .o_special_op     (trans_special_op),
        .o_special_a      (trans_special_a),
        .o_special_b      (trans_special_b),
        .o_special_exp    (trans_special_exp),
        .o_special_sig    (trans_special_sig),
        .o_special_round  (trans_special_round),
        .o_busy           (trans_busy),
        .o_done           (trans_done),
        .o_range          (trans_range),
        .o_result         (trans_result),
        .o_aux            (trans_aux),
        .o_exceptions     (trans_exceptions),
        .o_rounded_up     (trans_rounded),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    // Select the transcendental operation special cases from the registered operands.

    exu_x87_trans_special u_x87_trans_special (
        .i_op     (trans_special_op),
        .i_a      (trans_special_a),
        .i_b      (trans_special_b),
        .i_exp    (trans_special_exp),
        .i_sig    (trans_special_sig),
        .i_round  (trans_special_round),
        .o_result (trans_special)
    );

    assign x87_valid = i_uop_valid & (uopcode == `UOP_X87) & ~fx_env_op & (~trans_req | trans_done) &
                       (mem_access ? (x87_abort_store ? (~load_pending_r & ~mem_op_complete_eff) :
                                      x87_mem64 ? wide_done_now : (load_pending_r & i_mem_done)) :
                        (~load_pending_r & (~aux_wb_done_r | uop_changed)));

    wire logic [ 5: 0] fpu_exec_i_x87_subop = i_uop.uop_eee;
    logic [10: 0] fpu_exec_i_x87_opcode;
    assign fpu_exec_i_x87_opcode = i_uop.uop_immediate[10: 0];
    wire logic [ 2: 0] fpu_exec_i_sti_index = i_uop.uop_src2_reg;
    wire logic [79: 0] fpu_exec_i_mem_data = x87_mem64        ? wide_rdata_final[79: 0]                            :
                                             mem_size_is_word ? {48'd0, {16{mem_operand[15]}}, mem_operand[15: 0]} :
                                                                {48'd0, i_mem_rdata};
    wire logic fpu_exec_i_integer_mem = i_uop.uop_immediate[11];
    wire logic [79: 0] fpu_exec_i_st0 = i_fpu_st0;
    wire logic [79: 0] fpu_exec_i_st1 = i_fpu_st1;
    wire logic [79: 0] fpu_exec_i_st2 = i_fpu_st2;
    wire logic [79: 0] fpu_exec_i_st3 = i_fpu_st3;
    wire logic [79: 0] fpu_exec_i_st4 = i_fpu_st4;
    wire logic [79: 0] fpu_exec_i_st5 = i_fpu_st5;
    wire logic [79: 0] fpu_exec_i_st6 = i_fpu_st6;
    wire logic [79: 0] fpu_exec_i_st7 = i_fpu_st7;
    wire logic [15: 0] fpu_exec_i_fcw = i_fpu_fcw;
    wire logic [15: 0] fpu_exec_i_fsw = i_fpu_fsw;
    // X87
    logic         fpu_exec_mem_valid;
    logic         fpu_exec_mem_we;
    logic [79: 0] fpu_exec_mem_wdata;

    logic fpu_stack_o_stack_push;
    logic fpu_stack_o_stack_pop;
    // X87 core
    logic [79: 0] fpu_stack_st_phys [0: 7];
    logic [79: 0] fpu_stack_st_next  [0: 7];
    logic [ 7: 0] fpu_stack_st_we;
    logic [ 2: 0] fpu_stack_stack_top;
    logic [ 2: 0] fpu_stack_phys_sti;
    wire logic [79: 0] fpu_stack_st0_val = fpu_stack_st_phys[fpu_stack_stack_top];
    wire logic [79: 0] fpu_stack_sti_val = fpu_stack_st_phys[fpu_stack_phys_sti[2: 0]];
    logic [79: 0] fpu_stack_alu_result;
    logic [79: 0] fpu_stack_ls_result;
    logic [ 5: 0] fpu_stack_alu_exceptions;
    logic         fpu_stack_alu_rounded_up;
    logic [79: 0] fpu_stack_ls_mem_data;
    logic         fpu_stack_ls_mem_we;
    logic [5: 0]  fpu_stack_store_exceptions;
    logic [5: 0]  fpu_stack_load_exceptions;
    logic         fpu_stack_store_rounded_up;
    logic [5: 0]  fpu_stack_operation_exceptions;
    logic [15: 0] fpu_stack_fsw_next;
    logic [ 2: 0] fpu_stack_top_next;
    logic [15: 0] fpu_stack_fcw_next;

    exu_x87_arith_req_t fpu_stack_arith_req;
    logic fpu_stack_op_add;
    logic fpu_stack_op_fstp;
    logic fpu_stack_op_sub;
    logic fpu_stack_op_mul;
    logic fpu_stack_op_div;
    logic fpu_stack_op_sqrt;
    logic fpu_stack_op_round;
    logic fpu_stack_op_fcmov;
    logic fpu_stack_op_fxam;
    logic fpu_stack_op_fxtract;
    logic fpu_stack_op_trans;
    wire logic fpu_stack_trans_push = fpu_stack_op_trans && (fpu_exec_i_x87_opcode[3: 0] == 4'h2 || fpu_exec_i_x87_opcode[3: 0] == 4'hb) &&
                        !trans_range;
    wire logic fpu_stack_trans_pop = fpu_stack_op_trans && (fpu_exec_i_x87_opcode[3: 0] == 4'h1 || fpu_exec_i_x87_opcode[3: 0] == 4'h3 ||
                                    fpu_exec_i_x87_opcode[3: 0] == 4'h9);
    logic fpu_stack_op_fprem;
    logic fpu_stack_op_fprem1;
    logic fpu_stack_op_fscale;
    logic fpu_stack_op_fbld;
    logic fpu_stack_op_fbstp;
    logic [3: 0] fpu_stack_remainder_cc;
    logic fpu_stack_move_condition;
    logic [2: 0] fpu_stack_examine_class;
    logic [79: 0] fpu_stack_extract_significand;
    logic [79: 0] fpu_stack_extract_exponent;

    logic fpu_stack_op_dst_sti;
    logic fpu_stack_op_store;
    logic fpu_stack_op_fld_sti;
    logic fpu_stack_op_fxch;
    logic fpu_stack_op_fldcw;
    logic fpu_stack_op_fstcw;
    logic fpu_stack_op_fstsw;
    logic fpu_stack_op_finit;
    logic fpu_stack_op_compare;
    logic fpu_stack_compare_unordered;
    logic fpu_stack_compare_equal;
    logic fpu_stack_compare_less;
    logic [79: 0] fpu_stack_compare_operand;
    logic [ 5: 0] fpu_stack_compare_exceptions;
    logic fpu_stack_compare_quiet;
    logic fpu_stack_compare_eflags;
    logic fpu_stack_stack_push;
    logic fpu_stack_op_constant;
    logic [79: 0] fpu_stack_constant_value;
    logic fpu_stack_stack_pop;
    logic fpu_stack_stack_need_st0;
    logic fpu_stack_stack_need_sti;
    wire logic fpu_stack_stack_overflow = fpu_stack_stack_push && fx_tags_r[3'(fpu_stack_stack_top - 3'd1)];
    wire logic fpu_stack_stack_fault = fpu_stack_stack_overflow || (fpu_stack_stack_need_st0 && !fx_tags_r[fpu_stack_stack_top]) ||
                         (fpu_stack_stack_need_sti && !fx_tags_r[fpu_stack_phys_sti]) ||
                         ((fpu_stack_op_fprem || fpu_stack_op_fprem1 || fpu_stack_op_fscale || fpu_stack_trans_pop) && !fx_tags_r[3'(fpu_stack_stack_top + 3'd1)]);

    assign fpu_stack_stack_top = fpu_exec_i_fsw[13: 11];
    assign fpu_stack_phys_sti  = fpu_stack_stack_top + fpu_exec_i_sti_index;

    assign fpu_stack_st_phys[0] = fpu_exec_i_st0;
    assign fpu_stack_st_phys[1] = fpu_exec_i_st1;
    assign fpu_stack_st_phys[2] = fpu_exec_i_st2;
    assign fpu_stack_st_phys[3] = fpu_exec_i_st3;
    assign fpu_stack_st_phys[4] = fpu_exec_i_st4;
    assign fpu_stack_st_phys[5] = fpu_exec_i_st5;
    assign fpu_stack_st_phys[6] = fpu_exec_i_st6;
    assign fpu_stack_st_phys[7] = fpu_exec_i_st7;

    exu_x87_mem_req_t fpu_stack_mem_req;

    // X87 mem dispatch

    exu_x87_mem_decode u_x87_mem_decode (
        .i_subop  (fpu_exec_i_x87_subop),
        .i_opcode (fpu_exec_i_x87_opcode),
        .i_sti    (fpu_stack_sti_val),
        .o_result (fpu_stack_mem_req)
    );

    assign fpu_stack_op_add   = fpu_stack_arith_req.add;
    assign fpu_stack_op_fstp  = fpu_stack_mem_req.pop;
    assign fpu_stack_op_sub   = fpu_stack_arith_req.sub;
    assign fpu_stack_op_mul   = fpu_stack_arith_req.mul;
    assign fpu_stack_op_div   = fpu_stack_arith_req.div;
    assign fpu_stack_op_sqrt  = fpu_stack_arith_req.sqrt;
    assign fpu_stack_op_round = fpu_stack_arith_req.round;
    assign fpu_stack_op_fcmov = fpu_exec_i_x87_subop == `EXE_X87_FCMOV &&
                        (fpu_exec_i_x87_opcode[10: 8] == 3'd2 || fpu_exec_i_x87_opcode[10: 8] == 3'd3);
    assign fpu_stack_op_fxam    = fpu_exec_i_x87_subop == `EXE_X87_FXAM && fpu_exec_i_x87_opcode == 11'h1e5;
    assign fpu_stack_op_fxtract = fpu_exec_i_x87_subop == `EXE_X87_FXTRACT && fpu_exec_i_x87_opcode == 11'h1f4;
    assign fpu_stack_op_trans   = fpu_exec_i_x87_subop == `EXE_X87_FNOP && fpu_exec_i_x87_opcode[10: 4] == 7'h1f &&
                      (fpu_exec_i_x87_opcode[3: 0] <= 4'h3 || fpu_exec_i_x87_opcode[3: 0] == 4'h9 ||
                       fpu_exec_i_x87_opcode[3: 0] == 4'hb || fpu_exec_i_x87_opcode[3: 0] == 4'he ||
                       fpu_exec_i_x87_opcode[3: 0] == 4'hf);
    assign fpu_stack_op_fprem  = fpu_stack_arith_req.rem;
    assign fpu_stack_op_fprem1 = fpu_stack_arith_req.rem_nearest;
    assign fpu_stack_op_fscale = fpu_stack_arith_req.scale;
    assign fpu_stack_op_fbld   = (fpu_stack_mem_req.bcd && fpu_stack_mem_req.load);
    assign fpu_stack_op_fbstp  = (fpu_stack_mem_req.bcd && fpu_stack_mem_req.store);
    logic [ 5: 0] fpu_stack_fxtract_exceptions;

    exu_x87_fxtract u_fpu_stack_fxtract (
        .i_st0         (fpu_stack_st0_val),
        .o_significand (fpu_stack_extract_significand),
        .o_exponent    (fpu_stack_extract_exponent),
        .o_exceptions  (fpu_stack_fxtract_exceptions)
    );

    wire logic [5: 0] fpu_stack_extract_exceptions = fpu_stack_op_fxtract ? fpu_stack_fxtract_exceptions : 6'd0;
    exu_x87_fcmov u_fpu_stack_fcmov (
        .i_opcode (fpu_exec_i_x87_opcode),
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_zf     (i_zf),
        .o_move   (fpu_stack_move_condition)
    );
    exu_x87_fxam u_fpu_stack_fxam (
        .i_tag   (fx_tags_r[fpu_stack_stack_top]),
        .i_st0   (fpu_stack_st0_val),
        .o_class (fpu_stack_examine_class)
    );
    exu_x87_compare_req_t fpu_stack_compare_req;
    wire logic fpu_stack_op_arith_pop = fpu_stack_arith_req.pop;
    assign fpu_stack_op_dst_sti      = fpu_stack_arith_req.dst_sti;
    wire logic fpu_stack_op_load = fpu_stack_mem_req.load;
    assign fpu_stack_op_store        = fpu_stack_mem_req.store;
    assign fpu_stack_op_fld_sti      = fpu_stack_mem_req.fld_sti;
    assign fpu_stack_op_fxch         = fpu_exec_i_x87_subop == `EXE_X87_FXCH;
    assign fpu_stack_op_fldcw        = fpu_stack_mem_req.fldcw;
    assign fpu_stack_op_fstcw        = fpu_stack_mem_req.fstcw;
    assign fpu_stack_op_fstsw        = fpu_stack_mem_req.fstsw;
    assign fpu_stack_op_finit        = fpu_stack_mem_req.finit;
    assign fpu_stack_op_compare      = fpu_stack_compare_req.active;
    assign fpu_stack_compare_eflags  = fpu_stack_compare_req.eflags;
    assign fpu_stack_compare_operand = fpu_stack_compare_req.operand;
    assign fpu_stack_op_constant     = fpu_exec_i_x87_subop == `EXE_X87_FLD1 || fpu_exec_i_x87_subop == `EXE_X87_FLDZ ||
                         fpu_exec_i_x87_subop == `EXE_X87_FLDL2T || fpu_exec_i_x87_subop == `EXE_X87_FLDL2E ||
                         fpu_exec_i_x87_subop == `EXE_X87_FLDPI || fpu_exec_i_x87_subop == `EXE_X87_FLDLG2 ||
                         fpu_exec_i_x87_subop == `EXE_X87_FLDLN2;

    exu_x87_constants u_x87_constants (
        .i_subop  (fpu_exec_i_x87_subop),
        .i_round  (fpu_exec_i_fcw[11: 10]),
        .o_result (fpu_stack_constant_value)
    );
    logic [79: 0] fpu_stack_fchs_value;
    logic [79: 0] fpu_stack_fabs_value;
    logic [79: 0] fpu_stack_sign_value;

    exu_x87_fchs u_fpu_stack_fchs (
        .i_st0   (fpu_stack_st0_val),
        .o_value (fpu_stack_fchs_value)
    );
    exu_x87_fabs u_fpu_stack_fabs (
        .i_st0   (fpu_stack_st0_val),
        .o_value (fpu_stack_fabs_value)
    );
    assign fpu_stack_sign_value = (fpu_exec_i_x87_subop == `EXE_X87_FCHS) ? fpu_stack_fchs_value : fpu_stack_fabs_value;

    wire logic [79: 0] fpu_stack_exchange_st0 = fpu_stack_sti_val;
    wire logic [79: 0] fpu_stack_exchange_sti = fpu_stack_st0_val;

    assign fpu_stack_stack_push = fpu_stack_op_load || fpu_stack_op_fld_sti || fpu_stack_op_constant || fpu_stack_op_fxtract || fpu_stack_trans_push;
    assign fpu_stack_stack_pop  = fpu_stack_op_fstp || fpu_stack_op_arith_pop || fpu_stack_trans_pop || fpu_exec_i_x87_subop == `EXE_X87_FCOMP ||
                       fpu_exec_i_x87_subop == `EXE_X87_FUCOMP || fpu_exec_i_x87_subop == `EXE_X87_FCOMIP ||
                       fpu_exec_i_x87_subop == `EXE_X87_FUCOMIP;
    assign fpu_stack_stack_need_st0 = fpu_stack_op_add || fpu_stack_op_sub || fpu_stack_op_mul || fpu_stack_op_div || fpu_stack_op_sqrt || fpu_stack_op_round || fpu_stack_op_fcmov || fpu_stack_op_fxtract || fpu_stack_op_trans ||
                            fpu_stack_op_fprem || fpu_stack_op_fprem1 || fpu_stack_op_fscale || fpu_stack_op_compare || fpu_stack_op_store || fpu_stack_op_fxch ||
                            fpu_exec_i_x87_subop == `EXE_X87_FCHS || fpu_exec_i_x87_subop == `EXE_X87_FABS;
    assign fpu_stack_stack_need_sti = fpu_stack_op_fld_sti || fpu_stack_op_fxch || fpu_stack_op_fcmov ||
                            (!mem_access && (fpu_stack_op_add || fpu_stack_op_sub || fpu_stack_op_mul || fpu_stack_op_div ||
                             (fpu_stack_op_compare && fpu_exec_i_x87_subop != `EXE_X87_FTST)));

    // X87 compare dispatch

    exu_x87_compare_decode u_x87_compare_decode (
        .i_subop      (fpu_exec_i_x87_subop),
        .i_opcode     (fpu_exec_i_x87_opcode),
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_result     (fpu_stack_compare_req)
    );

    exu_x87_compare u_fpu_stack_compare (
        .i_st0        (fpu_stack_st0_val),
        .i_operand    (fpu_stack_compare_operand),
        .i_active     (fpu_stack_op_compare),
        .i_quiet      (fpu_stack_compare_quiet),
        .o_unordered  (fpu_stack_compare_unordered),
        .o_equal      (fpu_stack_compare_equal),
        .o_less       (fpu_stack_compare_less),
        .o_exceptions (fpu_stack_compare_exceptions)
    );

    assign fpu_stack_compare_quiet = fpu_stack_compare_req.quiet;

    wire logic               [79: 0] fpu_arith_req_i_st1 = fpu_stack_st_phys[3'(fpu_stack_stack_top + 3'd1)];
    // X87 arith dispatch

    exu_x87_arith_decode u_x87_arith_decode (
        .i_subop      (fpu_exec_i_x87_subop),
        .i_opcode     (fpu_exec_i_x87_opcode),
        .i_st0        (fpu_stack_st0_val),
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .i_st1        (fpu_arith_req_i_st1),
        .o_result     (fpu_stack_arith_req)
    );
    exu_x87_alu u_fpu_stack_alu (
        .i_op_add         (fpu_stack_op_add),
        .i_op_sub         (fpu_stack_op_sub),
        .i_op_mul         (fpu_stack_op_mul),
        .i_op_div         (fpu_stack_op_div),
        .i_op_sqrt        (fpu_stack_op_sqrt),
        .i_op_round       (fpu_stack_op_round),
        .i_op_rem         (fpu_stack_op_fprem || fpu_stack_op_fprem1),
        .i_rem_nearest    (fpu_stack_op_fprem1),
        .i_op_scale       (fpu_stack_op_fscale),
        .i_round_mode     (fpu_exec_i_fcw[11: 10]),
        .i_precision      (fpu_exec_i_fcw[9: 8]),
        .i_exception_mask (fpu_exec_i_fcw[5: 0]),
        .i_st0            (fpu_stack_arith_req.lhs),
        .i_sti            (fpu_stack_arith_req.rhs),
        .o_result         (fpu_stack_alu_result),
        .o_exceptions     (fpu_stack_alu_exceptions),
        .o_rounded_up     (fpu_stack_alu_rounded_up),
        .o_divide_by_zero (),
        .o_invalid_op     (),
        .o_remainder_cc   (fpu_stack_remainder_cc)
    );

    exu_x87_load_store u_fpu_stack_ls (
        .i_load             (mem_access && (fpu_stack_op_load || fpu_stack_op_add || fpu_stack_op_sub || fpu_stack_op_mul || fpu_stack_op_div || fpu_stack_op_compare)),
        .i_store            (fpu_stack_op_store && mem_access),
        .i_real64           (x87_mem64),
        .i_real80           (fpu_stack_mem_req.real80),
        .i_int16            (fpu_stack_mem_req.int16),
        .i_round_mode       (fpu_exec_i_fcw[11: 10]),
        .i_bcd              (fpu_stack_mem_req.bcd),
        .i_integer          (fpu_exec_i_integer_mem || fpu_stack_mem_req.int_mode),
        .i_mem_data         (fpu_exec_i_mem_data),
        .i_st_val           (fpu_stack_stack_fault ? 80'hffff_c000_0000_0000_0000 : fpu_stack_st0_val),
        .o_st_val           (fpu_stack_ls_result),
        .o_mem_data         (fpu_stack_ls_mem_data),
        .o_mem_write_enable (fpu_stack_ls_mem_we),
        .o_store_exceptions (fpu_stack_store_exceptions),
        .o_load_exceptions  (fpu_stack_load_exceptions),
        .o_store_rounded_up (fpu_stack_store_rounded_up)
    );

    wire logic cond_fpu_stack_store_exceptions_reduced = |(fpu_stack_store_exceptions[4: 0] & ~fpu_exec_i_fcw[4: 0]);

    always_comb begin
        fpu_stack_operation_exceptions = fpu_stack_alu_exceptions | fpu_stack_compare_exceptions | fpu_stack_store_exceptions | fpu_stack_load_exceptions | fpu_stack_extract_exceptions;
        if (fpu_stack_op_trans)
            fpu_stack_operation_exceptions = fpu_stack_operation_exceptions | trans_exceptions;
        if (cond_fpu_stack_store_exceptions_reduced)
            fpu_stack_operation_exceptions[5] = 1'b0;
    end
    wire logic         fpu_stack_result_suppressed = |(fpu_stack_operation_exceptions & ~fpu_exec_i_fcw[5: 0] & 6'h07) ||
                               |(fpu_stack_store_exceptions & ~fpu_exec_i_fcw[5: 0] & 6'h18) ||
                               (fpu_stack_stack_fault && !fpu_exec_i_fcw[0]);

    // Functional block: x87 core FSM: update stack registers and status/control words, and raise FPU exceptions.
    wire logic cond_fpu_exec_i_x87_opcode_eq = fpu_exec_i_x87_opcode[3: 0] == 4'h2 || fpu_exec_i_x87_opcode[3: 0] == 4'hb ||
                    fpu_exec_i_x87_opcode[3: 0] == 4'he || fpu_exec_i_x87_opcode[3: 0] == 4'hf;
    wire logic cond_fpu_stack_op_add_or = fpu_stack_op_add || fpu_stack_op_sub || fpu_stack_op_mul || fpu_stack_op_div || fpu_stack_op_sqrt || fpu_stack_op_round || fpu_stack_op_fscale;
    wire logic cond_fpu_stack_op_fprem_or = fpu_stack_op_fprem || fpu_stack_op_fprem1;
    wire logic cond_fpu_stack_op_store_and = fpu_stack_op_store && mem_access;
    wire logic cond_fpu_stack_operation_exceptions_reduced = |fpu_stack_operation_exceptions;
    wire logic cond_fpu_stack_op_trans_and = fpu_stack_op_trans && !trans_range && !fpu_stack_result_suppressed;
    wire logic cond_fpu_stack_op_fxtract_and = fpu_stack_op_fxtract && !fpu_stack_result_suppressed;
    wire logic cond_fpu_stack_op_fcmov_and = fpu_stack_op_fcmov && !fpu_stack_result_suppressed;
    wire logic cond_fpu_stack_op_compare_and = fpu_stack_op_compare && !fpu_stack_result_suppressed;
    wire logic cond_fpu_exec_i_x87_subop_eq = fpu_exec_i_x87_subop == `EXE_X87_FCHS || fpu_exec_i_x87_subop == `EXE_X87_FABS;
    wire logic cond_fpu_stack_op_load_and = fpu_stack_op_load && !fpu_stack_result_suppressed;
    wire logic cond_fpu_stack_op_store_and_2 = fpu_stack_op_store && !mem_access;
    wire logic cond_fpu_stack_op_add_and = (fpu_stack_op_add || fpu_stack_op_sub || fpu_stack_op_mul || fpu_stack_op_div || fpu_stack_op_sqrt || fpu_stack_op_round ||
                          fpu_stack_op_fprem || fpu_stack_op_fprem1 || fpu_stack_op_fscale) && !fpu_stack_result_suppressed;
    wire logic cond_fpu_stack_stack_push_and = fpu_stack_stack_push && !fpu_stack_result_suppressed;
    wire logic cond_fpu_exec_i_x87_subop_eq_2 = (fpu_exec_i_x87_subop == `EXE_X87_FCOMPP || fpu_exec_i_x87_subop == `EXE_X87_FUCOMPP) &&
                         !fpu_stack_result_suppressed;
    wire logic cond_fpu_stack_op_fstp_eq = (fpu_stack_op_fstp || fpu_stack_op_arith_pop || fpu_stack_trans_pop || fpu_exec_i_x87_subop == `EXE_X87_FCOMP ||
                          fpu_exec_i_x87_subop == `EXE_X87_FUCOMP || fpu_exec_i_x87_subop == `EXE_X87_FCOMIP ||
                          fpu_exec_i_x87_subop == `EXE_X87_FUCOMIP) &&
                         !fpu_stack_result_suppressed;
    wire logic cond_fpu_stack_op_fxtract_and_2 = (fpu_stack_op_fxtract || fpu_stack_trans_push) && !fpu_stack_stack_overflow;
    wire logic cond_fpu_stack_op_compare_and_2 = fpu_stack_op_compare && !fpu_stack_compare_eflags;
    wire logic cond_fpu_stack_op_trans_eq = fpu_stack_op_trans || fpu_stack_op_add || fpu_stack_op_sub || fpu_stack_op_mul || fpu_stack_op_div || fpu_stack_op_sqrt || fpu_stack_op_round || fpu_stack_op_fcmov ||
                                 fpu_stack_op_fprem || fpu_stack_op_fprem1 || fpu_stack_op_fscale ||
                                 (fpu_stack_op_store && !mem_access) ||
                                 fpu_exec_i_x87_subop == `EXE_X87_FCHS || fpu_exec_i_x87_subop == `EXE_X87_FABS;
    wire logic cond_fpu_exec_i_x87_subop_eq_3 = fpu_exec_i_x87_subop == `EXE_X87_FCOMPP || fpu_exec_i_x87_subop == `EXE_X87_FUCOMPP;

    always_comb begin
        for (int k = 0; k < 8; k++) begin
            fpu_stack_st_next[k] = fpu_stack_st_phys[k];
        end
        fpu_stack_st_we      = 8'h0;
        fpu_stack_fsw_next   = fpu_exec_i_fsw;
        fpu_stack_fcw_next   = fpu_exec_i_fcw;
        fpu_stack_top_next   = fpu_stack_stack_top;
        x87_fsw_we   = 1'b0;
        x87_fcw_we   = 1'b0;
        o_fpu_exception = 1'b0;

        if (x87_valid) begin
            if (fpu_stack_op_trans) begin
                fpu_stack_fsw_next[9] = trans_rounded;
                if (cond_fpu_exec_i_x87_opcode_eq)
                    fpu_stack_fsw_next[10] = trans_range;
                x87_fsw_we = 1'b1;
            end
            if (cond_fpu_stack_op_add_or) begin
                fpu_stack_fsw_next[9] = fpu_stack_alu_rounded_up;
                x87_fsw_we = 1'b1;
            end
            if (cond_fpu_stack_op_fprem_or) begin
                {fpu_stack_fsw_next[14], fpu_stack_fsw_next[10], fpu_stack_fsw_next[9], fpu_stack_fsw_next[8]} = fpu_stack_remainder_cc;
                x87_fsw_we = 1'b1;
            end
            if (cond_fpu_stack_op_store_and) begin
                fpu_stack_fsw_next[9] = fpu_stack_store_rounded_up && !fpu_stack_result_suppressed;
                x87_fsw_we = 1'b1;
            end
            o_fpu_exception = |(fpu_stack_operation_exceptions & ~fpu_exec_i_fcw[5: 0]);
            if (cond_fpu_stack_operation_exceptions_reduced) begin
                fpu_stack_fsw_next[5: 0] = fpu_exec_i_fsw[5: 0] | fpu_stack_operation_exceptions;
                if (o_fpu_exception) begin
                    fpu_stack_fsw_next[7] = 1'b1;
                    fpu_stack_fsw_next[15] = 1'b1;
                end
                x87_fsw_we = 1'b1;
            end

            if (fpu_stack_op_finit) begin
                fpu_stack_fcw_next = 16'h037F;
                fpu_stack_fsw_next = 16'h0000;
                x87_fcw_we = 1'b1;
                x87_fsw_we = 1'b1;
            end else if (fpu_stack_mem_req.fclex) begin
                fpu_stack_fsw_next[7: 0] = 8'h00;
                fpu_stack_fsw_next[15]   = 1'b0;
                x87_fsw_we       = 1'b1;
            end else if (fpu_stack_op_fldcw) begin
                fpu_stack_fcw_next = fpu_exec_i_mem_data[15: 0];
                fpu_stack_fsw_next[7]  = |(fpu_exec_i_fsw[5: 0] & ~fpu_exec_i_mem_data[5: 0]);
                fpu_stack_fsw_next[15] = fpu_stack_fsw_next[7];
                o_fpu_exception = fpu_stack_fsw_next[7] && !fpu_exec_i_fsw[7];
                x87_fcw_we     = 1'b1;
                x87_fsw_we     = 1'b1;
            end else if (cond_fpu_stack_op_trans_and) begin
                if (fpu_stack_trans_pop) begin
                    fpu_stack_st_next[3'(fpu_stack_stack_top + 3'd1)] = trans_result;
                    fpu_stack_st_we[3'(fpu_stack_stack_top + 3'd1)] = 1'b1;
                end else begin
                    fpu_stack_st_next[fpu_stack_stack_top] = trans_result;
                    fpu_stack_st_we[fpu_stack_stack_top] = 1'b1;
                    if (fpu_stack_trans_push) begin
                        fpu_stack_st_next[3'(fpu_stack_stack_top - 3'd1)] = trans_aux;
                        fpu_stack_st_we[3'(fpu_stack_stack_top - 3'd1)] = 1'b1;
                    end
                end
            end else if (cond_fpu_stack_op_fxtract_and) begin
                fpu_stack_st_next[fpu_stack_stack_top] = fpu_stack_extract_exponent;
                fpu_stack_st_we[fpu_stack_stack_top] = 1'b1;
                fpu_stack_st_next[3'(fpu_stack_stack_top - 3'd1)] = fpu_stack_extract_significand;
                fpu_stack_st_we[3'(fpu_stack_stack_top - 3'd1)] = 1'b1;
                fpu_stack_fsw_next[9] = 1'b0;
                x87_fsw_we = 1'b1;
            end else if (fpu_stack_op_fxam) begin
                {fpu_stack_fsw_next[14], fpu_stack_fsw_next[10], fpu_stack_fsw_next[8]} = fpu_stack_examine_class;
                fpu_stack_fsw_next[9] = fpu_stack_st0_val[79];
                x87_fsw_we = 1'b1;
            end else if (cond_fpu_stack_op_fcmov_and) begin
                if (fpu_stack_move_condition) begin
                    fpu_stack_st_next[fpu_stack_stack_top] = fpu_stack_sti_val;
                    fpu_stack_st_we[fpu_stack_stack_top] = 1'b1;
                end
            end else if (fpu_stack_op_fxch) begin
                fpu_stack_st_next[fpu_stack_stack_top]       = fpu_stack_exchange_st0;
                fpu_stack_st_next[fpu_stack_phys_sti[2: 0]]  = fpu_stack_exchange_sti;
                fpu_stack_st_we[fpu_stack_stack_top]         = 1'b1;
                fpu_stack_st_we[fpu_stack_phys_sti[2: 0]]    = 1'b1;
            end else if (cond_fpu_stack_op_compare_and) begin
                fpu_stack_fsw_next[9]  = 1'b0;
                if (!fpu_stack_compare_eflags) begin
                    fpu_stack_fsw_next[14] = fpu_stack_compare_unordered || fpu_stack_compare_equal;
                    fpu_stack_fsw_next[10] = fpu_stack_compare_unordered;
                    fpu_stack_fsw_next[8]  = fpu_stack_compare_unordered || (!fpu_stack_compare_equal && fpu_stack_compare_less);
                end
                x87_fsw_we     = 1'b1;
            end else if (cond_fpu_exec_i_x87_subop_eq) begin
                fpu_stack_st_next[fpu_stack_stack_top]     = fpu_stack_sign_value;
                fpu_stack_st_we[fpu_stack_stack_top]       = 1'b1;
            end else if (fpu_stack_op_constant) begin
                fpu_stack_st_next[3'(fpu_stack_stack_top - 3'd1)] = fpu_stack_constant_value;
                fpu_stack_st_we[3'(fpu_stack_stack_top - 3'd1)] = 1'b1;
                fpu_stack_fsw_next[9] = 1'b0;
                x87_fsw_we = 1'b1;
            end else if (fpu_stack_op_fld_sti) begin
                fpu_stack_st_next[3'(fpu_stack_stack_top - 3'd1)] = fpu_stack_mem_req.stack_value;
                fpu_stack_st_we[3'(fpu_stack_stack_top - 3'd1)] = 1'b1;
            end else if (cond_fpu_stack_op_load_and) begin
                fpu_stack_st_next[3'(fpu_stack_stack_top - 3'd1)] = fpu_stack_ls_result;
                fpu_stack_st_we[3'(fpu_stack_stack_top - 3'd1)] = 1'b1;
            end else if (cond_fpu_stack_op_store_and_2) begin
                fpu_stack_st_next[fpu_stack_phys_sti] = fpu_stack_st0_val;
                fpu_stack_st_we[fpu_stack_phys_sti] = 1'b1;
            end else if (cond_fpu_stack_op_add_and) begin
                fpu_stack_st_next[fpu_stack_op_dst_sti ? fpu_stack_phys_sti : fpu_stack_stack_top] = fpu_stack_alu_result;
                fpu_stack_st_we[fpu_stack_op_dst_sti ? fpu_stack_phys_sti : fpu_stack_stack_top]   = 1'b1;
            end

            if (fpu_stack_mem_req.inc_top || fpu_stack_mem_req.dec_top) begin
                fpu_stack_top_next = fpu_stack_mem_req.inc_top ? fpu_stack_stack_top + 3'd1 : fpu_stack_stack_top - 3'd1;
                fpu_stack_fsw_next[13: 11] = fpu_stack_top_next;
                fpu_stack_fsw_next[9]      = 1'b0;
                x87_fsw_we         = 1'b1;
            end else if (cond_fpu_stack_stack_push_and) begin
                fpu_stack_top_next = fpu_stack_stack_top - 3'd1;
                fpu_stack_fsw_next[13: 11] = fpu_stack_top_next;
                x87_fsw_we = 1'b1;
            end else if (cond_fpu_exec_i_x87_subop_eq_2) begin
                fpu_stack_top_next         = fpu_stack_stack_top + 3'd2;
                fpu_stack_fsw_next[13: 11] = fpu_stack_top_next;
                x87_fsw_we         = 1'b1;
            end else if (cond_fpu_stack_op_fstp_eq) begin
                fpu_stack_top_next         = fpu_stack_stack_top + 3'd1;
                fpu_stack_fsw_next[13: 11] = fpu_stack_top_next;
                x87_fsw_we         = 1'b1;
            end
            if (fpu_stack_stack_fault) begin
                for (int k = 0; k < 8; k++)
                    fpu_stack_st_next[k] = fpu_stack_st_phys[k];
                fpu_stack_st_we = 8'd0;
                fpu_stack_fsw_next = fpu_exec_i_fsw;
                fpu_stack_fsw_next[0] = 1'b1;
                fpu_stack_fsw_next[6] = 1'b1;
                fpu_stack_fsw_next[9] = fpu_stack_stack_overflow;
                o_fpu_exception = !fpu_exec_i_fcw[0];
                x87_fsw_we = 1'b1;
                if (o_fpu_exception) begin
                    fpu_stack_fsw_next[7] = 1'b1;
                    fpu_stack_fsw_next[15] = 1'b1;
                end else if (fpu_stack_stack_push) begin
                    fpu_stack_fsw_next[13: 11] = fpu_stack_stack_top - 3'd1;
                    fpu_stack_st_next[3'(fpu_stack_stack_top - 3'd1)] = 80'hffff_c000_0000_0000_0000;
                    fpu_stack_st_we[3'(fpu_stack_stack_top - 3'd1)] = 1'b1;
                    if (cond_fpu_stack_op_fxtract_and_2) begin
                        fpu_stack_st_next[fpu_stack_stack_top] = 80'hffff_c000_0000_0000_0000;
                        fpu_stack_st_we[fpu_stack_stack_top] = 1'b1;
                    end
                end else begin
                    if (cond_fpu_stack_op_compare_and_2) begin
                        fpu_stack_fsw_next[14] = 1'b1;
                        fpu_stack_fsw_next[10] = 1'b1;
                        fpu_stack_fsw_next[8]  = 1'b1;
                    end else if (fpu_stack_op_fxch) begin
                        fpu_stack_st_next[fpu_stack_stack_top] = fx_tags_r[fpu_stack_phys_sti] ? fpu_stack_sti_val : 80'hffff_c000_0000_0000_0000;
                        fpu_stack_st_next[fpu_stack_phys_sti] = fx_tags_r[fpu_stack_stack_top] ? fpu_stack_st0_val : 80'hffff_c000_0000_0000_0000;
                        fpu_stack_st_we[fpu_stack_stack_top] = 1'b1;
                        fpu_stack_st_we[fpu_stack_phys_sti] = 1'b1;
                    end else if (fpu_stack_trans_pop) begin
                        fpu_stack_st_next[3'(fpu_stack_stack_top + 3'd1)] = 80'hffff_c000_0000_0000_0000;
                        fpu_stack_st_we[3'(fpu_stack_stack_top + 3'd1)] = 1'b1;
                    end else if (cond_fpu_stack_op_trans_eq) begin
                        fpu_stack_st_next[(fpu_stack_op_dst_sti || (fpu_stack_op_store && !mem_access)) ? fpu_stack_phys_sti : fpu_stack_stack_top] =
                            80'hffff_c000_0000_0000_0000;
                        fpu_stack_st_we[(fpu_stack_op_dst_sti || (fpu_stack_op_store && !mem_access)) ? fpu_stack_phys_sti : fpu_stack_stack_top] = 1'b1;
                    end
                    if (fpu_stack_stack_pop)
                        fpu_stack_fsw_next[13: 11] = fpu_stack_stack_top + 3'd1;
                    if (cond_fpu_exec_i_x87_subop_eq_3)
                        fpu_stack_fsw_next[13: 11] = fpu_stack_stack_top + 3'd2;
                end
            end
        end
    end

    assign x87_st0_out              = fpu_stack_st_next[0];
    assign x87_st1_out              = fpu_stack_st_next[1];
    assign x87_st2_out              = fpu_stack_st_next[2];
    assign x87_st3_out              = fpu_stack_st_next[3];
    assign x87_st4_out              = fpu_stack_st_next[4];
    assign x87_st5_out              = fpu_stack_st_next[5];
    assign x87_st6_out              = fpu_stack_st_next[6];
    assign x87_st7_out              = fpu_stack_st_next[7];
    assign x87_fsw_out              = fpu_stack_fsw_next;
    wire logic [15: 0] x87_fcw_out = fpu_stack_fcw_next;
    assign x87_compare_flags_we     = x87_valid && fpu_stack_compare_eflags && !fpu_stack_result_suppressed;
    assign x87_stack_fault_unmasked = fpu_stack_stack_fault && !fpu_exec_i_fcw[0];
    assign x87_store_fault_unmasked = |(fpu_stack_store_exceptions & ~fpu_exec_i_fcw[5: 0] & 6'h1f);
    wire logic [ 2: 0] fpu_exec_compare_flags = {fpu_stack_stack_fault || fpu_stack_compare_unordered || fpu_stack_compare_equal,
                              fpu_stack_stack_fault || fpu_stack_compare_unordered,
                              fpu_stack_stack_fault || fpu_stack_compare_unordered || (!fpu_stack_compare_equal && fpu_stack_compare_less)};

    assign x87_st0_we = x87_valid & fpu_stack_st_we[0];
    assign x87_st1_we = x87_valid & fpu_stack_st_we[1];
    assign x87_st2_we = x87_valid & fpu_stack_st_we[2];
    assign x87_st3_we = x87_valid & fpu_stack_st_we[3];
    assign x87_st4_we = x87_valid & fpu_stack_st_we[4];
    assign x87_st5_we = x87_valid & fpu_stack_st_we[5];
    assign x87_st6_we = x87_valid & fpu_stack_st_we[6];
    assign x87_st7_we = x87_valid & fpu_stack_st_we[7];

    // Functional block: Drive x87 memory write data for FSTCW/FSTSW and store operations.
    always_comb begin
        fpu_stack_o_stack_push       = 1'b0;
        fpu_stack_o_stack_pop        = (fpu_stack_op_fstp);
        fpu_exec_mem_valid        = x87_valid & (fpu_stack_op_fstcw | fpu_stack_op_fstsw | fpu_stack_ls_mem_we);
        fpu_exec_mem_we = fpu_stack_op_fstcw | fpu_stack_op_fstsw | fpu_stack_ls_mem_we;
        fpu_exec_mem_wdata = ((|(fpu_stack_op_fstcw)) === 1'b1) ? {64'h0, fpu_exec_i_fcw} :
                             ((|(fpu_stack_op_fstsw)) === 1'b1) ? {64'h0, fpu_exec_i_fsw} :
                                                                  fpu_stack_ls_mem_data;
    end

    assign x87_result.result           = 32'd0;
    assign x87_result.cf               = fpu_exec_compare_flags[0];
    assign x87_result.pf               = fpu_exec_compare_flags[1];
    assign x87_result.af               = 1'b0;
    assign x87_result.zf               = fpu_exec_compare_flags[2];
    assign x87_result.sf               = 1'b0;
    assign x87_result.of               = 1'b0;
    assign x87_result.mem_valid        = fpu_exec_mem_valid;
    assign x87_result.mem_write_enable = fpu_exec_mem_we;
    assign x87_result.mem_address      = 32'd0;
    assign x87_result.mem_write_data   = fpu_exec_mem_wdata[31: 0];
    wire logic [47: 0] x87_mem_wdata_hi = fpu_exec_mem_wdata[79: 32];

    logic [ 7: 0] fpu_st_we_comb;
    logic [79: 0] fpu_st_wdata_comb [0: 7];

    // Functional block: Route x87 stack write enables and data from the FPU core to the register-file ports.
    always_comb begin
        fpu_st_we_comb[0]    = x87_st0_we;
        fpu_st_we_comb[1]    = x87_st1_we;
        fpu_st_we_comb[2]    = x87_st2_we;
        fpu_st_we_comb[3]    = x87_st3_we;
        fpu_st_we_comb[4]    = x87_st4_we;
        fpu_st_we_comb[5]    = x87_st5_we;
        fpu_st_we_comb[6]    = x87_st6_we;
        fpu_st_we_comb[7]    = x87_st7_we;
        fpu_st_wdata_comb[0] = x87_st0_out;
        fpu_st_wdata_comb[1] = x87_st1_out;
        fpu_st_wdata_comb[2] = x87_st2_out;
        fpu_st_wdata_comb[3] = x87_st3_out;
        fpu_st_wdata_comb[4] = x87_st4_out;
        fpu_st_wdata_comb[5] = x87_st5_out;
        fpu_st_wdata_comb[6] = x87_st6_out;
        fpu_st_wdata_comb[7] = x87_st7_out;
        if (mmx_rf_we) begin
            fpu_st_we_comb[mmx_rf_waddr]    = 1'b1;
            fpu_st_wdata_comb[mmx_rf_waddr] = {16'hFFFF, mmx_rf_wdata};
        end
    end

    // Route current execution results to writeback in the same cycle.

    always_comb begin
        o_fpu_st0_we    = fpu_st_we_comb[0];
        o_fpu_st1_we    = fpu_st_we_comb[1];
        o_fpu_st2_we    = fpu_st_we_comb[2];
        o_fpu_st3_we    = fpu_st_we_comb[3];
        o_fpu_st4_we    = fpu_st_we_comb[4];
        o_fpu_st5_we    = fpu_st_we_comb[5];
        o_fpu_st6_we    = fpu_st_we_comb[6];
        o_fpu_st7_we    = fpu_st_we_comb[7];
        o_fpu_fsw_we    = x87_fsw_we;
        o_fpu_fcw_we    = x87_fcw_we;
        o_fpu_st0_wdata = fpu_st_wdata_comb[0];
        o_fpu_st1_wdata = fpu_st_wdata_comb[1];
        o_fpu_st2_wdata = fpu_st_wdata_comb[2];
        o_fpu_st3_wdata = fpu_st_wdata_comb[3];
        o_fpu_st4_wdata = fpu_st_wdata_comb[4];
        o_fpu_st5_wdata = fpu_st_wdata_comb[5];
        o_fpu_st6_wdata = fpu_st_wdata_comb[6];
        o_fpu_st7_wdata = fpu_st_wdata_comb[7];
        o_fpu_fsw_wdata = x87_fsw_out;
        o_fpu_fcw_wdata = x87_fcw_out;
        if (cond_mmx_state_op_and) begin
            o_fpu_fsw_we = 1'b1;
            o_fpu_fsw_wdata = {(x87_fsw_we ? x87_fsw_out[15: 14] : i_fpu_fsw[15: 14]),
                                 3'd0, (x87_fsw_we ? x87_fsw_out[10: 0] : i_fpu_fsw[10: 0])};
        end
        if (fx_commit) begin
            o_fpu_st0_we    = 1'b1;
            o_fpu_st1_we    = 1'b1;
            o_fpu_st2_we    = 1'b1;
            o_fpu_st3_we    = 1'b1;
            o_fpu_st4_we    = 1'b1;
            o_fpu_st5_we    = 1'b1;
            o_fpu_st6_we    = 1'b1;
            o_fpu_st7_we    = 1'b1;
            o_fpu_st0_wdata = fx_restore_st[0];
            o_fpu_st1_wdata = fx_restore_st[1];
            o_fpu_st2_wdata = fx_restore_st[2];
            o_fpu_st3_wdata = fx_restore_st[3];
            o_fpu_st4_wdata = fx_restore_st[4];
            o_fpu_st5_wdata = fx_restore_st[5];
            o_fpu_st6_wdata = fx_restore_st[6];
            o_fpu_st7_wdata = fx_restore_st[7];
            o_fpu_fsw_we    = 1'b1;
            o_fpu_fcw_we    = 1'b1;
            o_fpu_fsw_wdata = fx_restore_image[31: 16];
            o_fpu_fcw_wdata = fx_restore_image[15: 0];
        end
        if (fx_env_commit) begin
            o_fpu_fsw_we = 1'b1;
            o_fpu_fcw_we = 1'b1;
            o_fpu_fsw_wdata = fx_env_fsw;
            o_fpu_fcw_wdata = fx_env_fcw;
            if (fx_env_full_r) begin
                o_fpu_st0_we = 1'b1;
                o_fpu_st1_we = 1'b1;
                o_fpu_st2_we = 1'b1;
                o_fpu_st3_we = 1'b1;
                o_fpu_st4_we = 1'b1;
                o_fpu_st5_we = 1'b1;
                o_fpu_st6_we = 1'b1;
                o_fpu_st7_we = 1'b1;
                o_fpu_st0_wdata = fx_env_restore_st[0];
                o_fpu_st1_wdata = fx_env_restore_st[1];
                o_fpu_st2_wdata = fx_env_restore_st[2];
                o_fpu_st3_wdata = fx_env_restore_st[3];
                o_fpu_st4_wdata = fx_env_restore_st[4];
                o_fpu_st5_wdata = fx_env_restore_st[5];
                o_fpu_st6_wdata = fx_env_restore_st[6];
                o_fpu_st7_wdata = fx_env_restore_st[7];
            end
        end
        if (fx_env_save_done) begin
            o_fpu_fcw_we = 1'b1;
            o_fpu_fcw_wdata = fx_env_full_r ? 16'h037f : (i_fpu_fcw | 16'h003f);
            if (fx_env_full_r) begin
                o_fpu_fsw_we = 1'b1;
                o_fpu_fsw_wdata = 16'd0;
            end
        end
    end

    exu_misc_system_effect_t misc_system_effect;

    wire logic                    [31: 0] system_exec_i_segment_word = f_seg_selector_word(immediate[10: 8]);
    wire logic                    [31: 0] system_exec_i_dr_read_data = i_sr_dr_data[i_uop.uop_eee[2: 0]];
    wire logic                    [31: 0] system_exec_i_testreg_read_data = i_sr_testreg_data[i_uop.uop_eee[2: 0]];
    wire logic                    [ 2: 0] system_exec_i_eee = i_uop.uop_eee[2: 0];
    wire logic                    [31: 0] system_exec_i_fx_save_word = fx_save_image[31: 0];
    // Misc system dispatch

    exu_sys u_sys (
        .i_subcode                         (immediate[7: 0]),
        .i_zf                              (i_zf),
        .i_agu_addr                        (agu_addr),
        .i_mem_op_complete_eff             (mem_op_complete_eff),
        .i_misc_load_pending_r             (misc_load_pending_r),
        .i_gdtr_base                       (i_gdtr_base),
        .i_gdtr_limit                      (i_gdtr_limit),
        .i_idtr_base                       (i_idtr_base),
        .i_idtr_limit                      (i_idtr_limit),
        .i_cr0_data                        (i_cr0_data),
        .i_src2_data                       (src2_data),
        .i_gpr_ebp                         (i_gpr_ebp),
        .i_load_pending_r                  (load_pending_r),
        .i_mem_size_is_word                (mem_size_is_word),
        .i_dest_reg                        (dest_reg),
        .i_cr2_data                        (i_cr2_data),
        .i_cr3_data                        (i_cr3_data),
        .i_cr4_data                        (i_cr4_data),
        .i_eee               (system_exec_i_eee),
        .i_immediate                       (immediate),
        .i_src1_data                       (src1_data),
        .i_displacement                    (displacement),
        .i_has_disp                        (has_disp),
        .i_eip                             (i_eip),
        .i_of                              (i_of),
        .i_mem_access                      (mem_access),
        .i_segment_word      (system_exec_i_segment_word),
        .i_gpr_esp                         (i_gpr_esp),
        .i_gpr_eax                         (i_gpr_eax),
        .i_gpr_ebx                         (i_gpr_ebx),
        .i_enter_active_r                  (enter_active_r),
        .i_far_call_pending_r              (far_call_pending_r),
        .i_far_ret_disp_adjust             (far_ret_disp_adjust),
        .i_far_ret_real                    (far_ret_real),
        .i_desc_verr_ok                    (desc_verr_ok),
        .i_desc_verw_ok                    (desc_verw_ok),
        .i_desc_lar_result                 (desc_lar_result),
        .i_desc_match                      (desc_match),
        .i_desc_lsl_result                 (desc_lsl_result),
        .i_rdtsc_access_fault              (rdtsc_access_fault),
        .i_tsc_value                       (tsc_value),
        .i_msr_access_fault                (msr_access_fault),
        .i_msr_eax                         (msr_eax),
        .i_pmc_data                        (pmc_data),
        .i_rdpmc_access_fault              (rdpmc_access_fault),
        .i_sr_ldt_selector                 (i_sr_ldt_selector),
        .i_sr_tr_selector                  (i_sr_tr_selector),
        .i_dr_read_data      (system_exec_i_dr_read_data),
        .i_testreg_read_data (system_exec_i_testreg_read_data),
        .i_fast_seg_allowed                (fast_seg_allowed),
        .i_msr_sysenter_eip                (msr_sysenter_eip),
        .i_msr_sysenter_esp                (msr_sysenter_esp),
        .i_fx_restore                      (fx_restore),
        .i_fx_save_word      (system_exec_i_fx_save_word),
        .o_effect                          (misc_system_effect)
    );

    exu_string_req_t string_req;

    wire logic            [ 2: 0] string_req_i_kind = (load_pending_r && movs_active_r) ? movs_kind_r : string_kind;
    wire logic string_req_i_hold = load_pending_r && movs_active_r;
    wire logic string_req_i_suppress = (i_uop.uop_rep || i_uop.uop_repne) && (str_repeat_count == 32'd0) && !movs_active_r;
    wire logic            [ 1: 0] string_req_i_size = i_uop.uop_mem_size;
    // String dispatch

    exu_string_requests u_string_requests (
        .i_kind     (string_req_i_kind),
        .i_hold     (string_req_i_hold),
        .i_phase    (movs_store_phase_r),
        .i_suppress (string_req_i_suppress),
        .i_done     (i_mem_done),
        .i_src_addr (str_src1_addr),
        .i_si       (movs_si_r),
        .i_di       (movs_di_r),
        .i_data     (movs_data_r),
        .i_src2     (src2_data),
        .i_size     (string_req_i_size),
        .i_port     (movs_port_r),
        .i_src1     (src1_data),
        .o_result   (string_req)
    );

    logic branch_count_valid;
    logic branch_count_taken;
    logic branch_count_we;
    logic [31: 0] branch_count_value;

    wire logic [ 2: 0] branch_count_i_kind = immediate[2: 0];
    exu_branch u_branch (
        .i_kind       (branch_count_i_kind),
        .i_count_zero (branch_count_zero),
        .i_dec_zero   (branch_count_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (branch_count_dec),
        .o_valid      (branch_count_valid),
        .o_taken      (branch_count_taken),
        .o_count_we   (branch_count_we),
        .o_count      (branch_count_value)
    );

    logic mmx_move_rf_we;
    logic [63: 0] mmx_move_rf_data;
    logic [31: 0] mmx_move_gpr_data;

    exu_x87_ffree u_ffree (
        .i_top      (i_fpu_fsw[13: 11]),
        .i_index    (i_uop.uop_src2_reg),
        .o_tag_mask (ffree_tag_mask)
    );

    // Functional block: Main execute combinational block: decode the uop, compute its result, and drive memory, register, and flag outputs.
    wire logic cond_i_uop_valid_and = i_uop_valid && ~load_pending_r && ~mem_op_complete_eff;
    wire logic cond_uopcode_eq_3 = uopcode == `UOP_SETCC && alu_dest_high;
    wire logic cond_uopcode_eq_4 = (uopcode == `UOP_ROL) || (uopcode == `UOP_ROR) ||
                                     (uopcode == `UOP_RCL) || (uopcode == `UOP_RCR);
    wire logic cond_uopcode_eq_5 = (uopcode == `UOP_BT) || (uopcode == `UOP_BTS) ||
                                 (uopcode == `UOP_BTR) || (uopcode == `UOP_BTC);
    wire logic cond_uopcode_eq_6 = (uopcode == `UOP_BSF) || (uopcode == `UOP_BSR);
    wire logic cond_uopcode_eq_7 = (uopcode == `UOP_XADD) || (uopcode == `UOP_CMPXCHG);
    wire logic cond_uopcode_eq_8 = uopcode == `UOP_SETCC && mem_access;
    wire logic cond_is_store_eq = is_store && (mmx_subop == `MMX_OP_MOVD);
    wire logic cond_mem_access_and = mem_access && is_store;
    wire logic cond_disp_handled_and = disp_handled && divide_inst && !mem_access;
    wire logic cond_load_pending_r_masked = |(load_pending_r & i_mem_done);
    wire logic cond_exchange_mem_and = exchange_mem && !alu_rmw_store_r;
    wire logic cond_exchange_mem_and_2 = exchange_mem && alu_rmw_store_r;
    wire logic cond_bit_mem_access_and = bit_mem_access && !alu_rmw_store_r;
    wire logic cond_imul_inst_and = imul_inst && mem_access;
    wire logic cond_divide_inst_and = divide_inst && mem_access;
    wire logic cond_far_ind_step_r_eq = (far_ind_step_r == 2'd0) && ~far_ptr16;
    wire logic cond_far_call_step_r_eq = far_call_step_r == 2'd1 && i_mem_done;

    always_comb begin
        tmp_result            = 32'd0;
        new_cf                = i_cf;
        new_pf                = i_pf;
        new_af                = i_af;
        new_zf                = i_zf;
        new_sf                = i_sf;
        new_of                = i_of;
        flags_data            = pack_eflags_status(eflags_base, i_cf, i_pf, i_af, i_zf, i_sf, i_of);
        write_gpr             = 1'b0;
        write_flags           = 1'b0;
        write_ip              = 1'b0;
        ip_data               = 32'd0;
        mem_valid             = 1'b0;
        mem_write_enable      = 1'b0;
        mem_address           = 32'd0;
        mem_write_data        = 32'd0;
        gdtr_we               = 1'b0;
        gdtr_limit            = 16'd0;
        gdtr_base             = 32'd0;
        idtr_we               = 1'b0;
        idtr_limit            = 16'd0;
        idtr_base             = 32'd0;
        cr_we                 = 1'b0;
        cr_index              = 3'd0;
        cr_data               = 32'd0;
        invlpg_cmd            = 1'b0;
        invlpg_linear         = 32'h0;
        data_io_access        = 1'b0;
        software_int_valid    = 1'b0;
        software_int_vector   = 8'h0;
        software_int_eip      = 32'h0;
        iret_valid            = 1'b0;
        seg_load_valid        = 1'b0;
        seg_load_op_type      = 2'b00;
        seg_load_target_index = 3'b0;
        seg_load_selector     = 16'h0;
        seg_load_far_offset   = 32'h0;
        seg_load_far_selector = 16'h0;
        exc_ud_valid          = 1'b0;
        exc_de_valid          = 1'b0;
        exc_gp_valid          = 1'b0;
        far_ret_new_esp_valid = 1'b0;
        far_ret_new_esp       = 32'h0;
        mov_seg_real_enable   = 1'b0;
        mov_seg_real_index    = 3'b0;
        mov_seg_real_selector = 16'h0;
        ldt_we                = 1'b0;
        ldt_wdata             = 16'h0;
        tr_sel_we             = 1'b0;
        tr_sel_wdata          = 16'h0;
        dr_we                 = 1'b0;
        dr_widx               = 3'b0;
        dr_wdata              = 32'h0;
        testreg_we            = 1'b0;
        testreg_widx          = 3'b0;
        testreg_wdata         = 32'h0;

        if (cond_i_uop_valid_and) begin
            // Memory-form ALU/MUL/DIV: load operand first; finish on i_mem_done.
            if (mem_access && ~is_store &&
                (stack_mem_source |
                 exu_opcode_is_alu(uopcode) | bit_mem_access | exchange_mem |
                 muldiv_accumulator | imul_inst |
                 (uopcode_flags.data.op_cmov) |
                 (uopcode_flags.data.op_movbe))) begin
                mem_address      = bit_mem_access ? bit_mem_addr : agu_addr;
                mem_valid        = 1'b1;
                mem_write_enable = 1'b0;
            end else if (disp_handled) begin
                tmp_result       = alu_mask_en     ? alu_disp_result                            :
                                   shift_high_byte ? {16'h0, disp_out.data.result[ 7: 0], 8'h0} :
                                                     disp_out.data.result;
                if (cond_uopcode_eq_3)
                    tmp_result = {16'h0, disp_out.data.result[7: 0], 8'h0};
                if (uopcode_flags.data.op_xchg && mem_size_is_word)
                    tmp_result = {src2_data[31: 16], src1_data[15: 0]};
                new_cf           = disp_out.data.cf;
                new_pf           = disp_out.data.pf;
                new_af           = disp_out.data.af;
                new_zf           = disp_out.data.zf;
                new_sf           = disp_out.data.sf;
                new_of           = disp_out.data.of;
                write_gpr        = disp_out.write_gpr;
                write_flags      = disp_out.write_flags;
                if (uopcode_flags.system_ops.op_flag_ctrl && immediate[7: 0] == 8'h08) begin
                    tmp_result  = lahf_result;
                    write_gpr   = 1'b1;
                    write_flags = 1'b0;
                end else if (uopcode_flags.system_ops.op_flag_ctrl && immediate[7: 0] == 8'h09) begin
                    new_cf = sahf_result.cf;
                    new_pf = sahf_result.pf;
                    new_af = sahf_result.af;
                    new_zf = sahf_result.zf;
                    new_sf = sahf_result.sf;
                    new_of = i_of;
                    write_flags = 1'b1;
                end
                if (uopcode_flags.system_ops.op_misc && immediate[7: 0] >= `MISC_SUB_AAA &&
                    immediate[7: 0] <= `MISC_SUB_AAM) begin
                    write_flags = 1'b1;
                    if (immediate[7: 0] <= `MISC_SUB_AAS) begin
                        new_cf = disp_out.data.cf;
                        new_af = disp_out.data.af;
                    end else begin
                        new_pf = compute_pf(disp_out.data.result);
                        new_zf = disp_out.data.result[7: 0] == 8'h00;
                        new_sf = disp_out.data.result[7];
                        if (immediate[7: 0] <= `MISC_SUB_DAS) begin
                            new_cf = disp_out.data.cf;
                            new_af = disp_out.data.af;
                        end
                    end
                end
                if (disp_out.write_flags) begin
                    if (exu_opcode_is_shift(uopcode)) begin
                        if (exu_select_count(has_imm, immediate, src2_data) == 5'd0) begin
                            write_flags = 1'b0;
                        end else if (cond_uopcode_eq_4) begin
                            new_pf = i_pf;
                            new_af = i_af;
                            new_zf = i_zf;
                            new_sf = i_sf;
                            flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                            new_zf, new_sf, new_of);
                        end else begin
                            new_zf = mem_size_is_byte ? (disp_out.data.result[7: 0] == 8'h00)     :
                                     mem_size_is_word ? (disp_out.data.result[15: 0] == 16'h0000) :
                                                        (disp_out.data.result == 32'h0000_0000);
                            new_sf = disp_out.data.result[alu_sign_index];
                            new_pf = compute_pf(disp_out.data.result);
                            new_af = i_af;
                            flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                            new_zf, new_sf, new_of);
                        end
                    end else if (cond_uopcode_eq_5) begin
                        new_pf = i_pf;
                        new_af = i_af;
                        new_zf = i_zf;
                        new_sf = i_sf;
                        new_of = i_of;
                        flags_data = pack_eflags_status(eflags_base, new_cf, i_pf, i_af,
                                                        i_zf, i_sf, i_of);
                    end else if (cond_uopcode_eq_6) begin
                        new_cf = i_cf;
                        new_pf = i_pf;
                        new_af = i_af;
                        new_sf = i_sf;
                        new_of = i_of;
                        flags_data = pack_eflags_status(eflags_base, i_cf, i_pf, i_af,
                                                        new_zf, i_sf, i_of);
                    end else begin
                        flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                        new_zf, new_sf, new_of);
                    end
                end
                if (cond_uopcode_eq_7) begin
                    tmp_result = (uopcode == `UOP_XADD) ? exchange_result :
                                                             exu_lane_extract(src2_data, alu_size, i_uop.uop_reg_high);
                    if (mem_size_is_byte && i_uop.uop_rm_high)
                        tmp_result = {16'h0000, tmp_result[7: 0], 8'h00};
                    write_gpr = exchange_issue && ((uopcode == `UOP_XADD) || exchange_equal);
                    write_flags = exchange_issue;
                    new_cf = exchange_cf;
                    new_pf = exchange_pf;
                    new_af = exchange_af;
                    new_zf = exchange_zf;
                    new_sf = exchange_sf;
                    new_of = exchange_of;
                    flags_data = pack_eflags_status(eflags_base, exchange_cf, exchange_pf,
                                                    exchange_af, exchange_zf, exchange_sf, exchange_of);
                end
                if (uopcode_flags.arithmetic.op_mul) begin
                    new_cf = mem_size_is_byte ? (disp_out.data.result[15: 8] != 8'h00)     :
                             mem_size_is_word ? (disp_out.data.result[31: 16] != 16'h0000) :
                                                disp_out.data.cf;
                    new_of = new_cf;
                    new_pf = i_pf;
                    new_af = i_af;
                    new_zf = i_zf;
                    new_sf = i_sf;
                    flags_data = pack_eflags_status(eflags_base, new_cf, i_pf, i_af,
                                                    i_zf, i_sf, new_cf);
                end
                write_ip         = disp_out.write_ip;
                ip_data          = disp_out.ip_data;
                mem_address      = disp_out.data.mem_address;
                mem_write_data   = disp_out.data.mem_write_data;
                mem_write_enable = disp_out.data.mem_write_enable;
                // Keep mem_valid while load_pending so LSU completion can handshake
                // (mem_start needs exu_mem_valid & lsu_done). Gating with
                // ~load_pending dropped the request after the first cycle.
                mem_valid        = disp_out.data.mem_valid;
                if (cond_uopcode_eq_8) begin
                    mem_address      = agu_addr;
                    mem_valid        = 1'b1;
                    mem_write_enable = 1'b1;
                    mem_write_data   = {24'd0, disp_out.data.result[7: 0]};
                    write_gpr        = 1'b0;
                end
                // Unified ALU flag override: the dispatcher computes at full width; correct here for the operand width
                if (exu_opcode_is_alu(uopcode) & ~alu_no_flags) begin
                    new_cf      = alu_cf;
                    new_pf      = alu_pf;
                    new_af      = alu_af;
                    new_zf      = alu_zf;
                    new_sf      = alu_sf;
                    new_of      = alu_of;
                    write_flags = 1'b1;
                    flags_data  = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                     new_zf, new_sf, new_of);
                end
                // PUSHA (UOP_TAG_PUSHA): the FSM takes over the 8-cycle push sequence. The first beat issues using current uop values,
                // emitting the first store (mem_valid=1 prevents uop retirement this cycle); subsequent beats advance via
                // the pusha_active_r FSM through mem_hold.
                if ((uopcode_flags.stack_ops.op_push) &&
                    (tag_is_pusha)) begin
                    mem_address      = pusha_push_addr;
                    mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                    mem_write_enable = 1'b1;
                    mem_write_data   = pusha_active_r ? pusha_push_data : i_gpr_eax;
                end
                // PUSHF: push EFLAGS (status + IF/DF/IOPL; TF/NT currently 0)
                if ((uopcode_flags.stack_ops.op_push) &&
                    (i_uop.uop_immediate[ 7: 0] == `UOP_TAG_PUSHF)) begin
                    mem_write_data = pack_eflags_status(eflags_base, i_cf, i_pf, i_af,
                                                        i_zf, i_sf, i_of);
                end
                // POPA (UOP_TAG_POPA): the FSM takes over the 8-cycle pop sequence. The first beat issues using current uop values,
                // emitting the first load ([ESP]=DI); subsequent beats advance via the FSM through mem_hold.
                if ((uopcode_flags.stack_ops.op_pop) &&
                    (tag_is_popa)) begin
                    mem_address      = pusha_pop_addr;
                    mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                    mem_write_enable = 1'b0;
                end
                // STRING: unified phase0 access. REP with CX=0 is a no-op; the FSM steps element by element inside EXU
                // (without re-fetching), and phase1+ is driven by the hold path according to kind/phase.
                if (string_is_str) begin
                    write_gpr        = 1'b0;
                    write_flags      = 1'b0;
                    write_ip         = 1'b0;
                    mem_address      = string_req.address;
                    mem_valid        = string_req.valid;
                    mem_write_enable = string_req.write_enable;
                    mem_write_data   = string_req.data;
                    data_io_access   = string_req.io_access;
                end
                if (uopcode_flags.control.op_ret)
                    mem_address = f_stack_wrap(src1_data, !i_stack_addr_32);
                // POP: mem data → dest on done; do not write new_esp to dest on issue
                if (uopcode_flags.stack_ops.op_pop) begin
                    write_gpr = 1'b0;
                    if (pop_mem_inst)
                        mem_address = f_stack_wrap(src1_data, pop_mem_stack16);
                end
                // A2/A3 moffs store (UOP_MOV + is_store): the dispatcher MOV entry
                // had no mem field (mem_valid=0), so stores never issued (hit during SeaBIOS protected-mode
                // IVT initialization). Address = moffs disp, data = acc (src3 defaults to EAX).
                if ((uopcode_flags.data.op_mov) & is_store & mem_access) begin
                    mem_address      = agu_addr;
                    mem_valid        = 1'b1;
                    mem_write_enable = 1'b1;
                    mem_write_data   = src3_data;
                end
                if (uopcode_flags.control.op_branch && has_imm && branch_count_valid) begin
                    write_ip = branch_count_taken;
                    if (branch_count_we) begin
                        tmp_result = branch_count_value;
                        write_gpr  = 1'b1;
                    end
                end
                // FF /4 mem JMP: dispatcher branch_entry has mem_valid=0 and would
                // early-write IP to the AGU displacement (often 0). Load the
                // target dword and redirect only on mem_done.
                if ((uopcode_flags.control.op_branch) && mem_access) begin
                    write_ip         = 1'b0;
                    ip_data          = 32'd0;
                    mem_address      = agu_addr;
                    mem_valid        = ~mem_op_complete_eff;
                    mem_write_enable = 1'b0;
                end
            end else begin
            case (uopcode)
                `UOP_MOV: begin
                    if (mem_access) begin
                        mem_address = agu_addr;
                        mem_valid   = ~load_pending_r & ~mem_op_complete_eff;
                        if (is_store) begin
                            mem_write_enable = 1'b1;
                            // reg-store data is in src3 (imm-store still uses immediate;
                            // for A2/A3 acc<->moffs, src3 default 0 selects EAX).
                            // Byte stores must select the *H lane when uop_reg_high is set
                            // (e.g. MOV [BP+disp], CH must write CH, not the low CL byte).
                            mem_write_data   = has_imm ? immediate :
                                               exu_lane_extract(src3_data, i_uop.uop_mem_size,
                                                              i_uop.uop_reg_high);
                        end else begin
                            mem_write_enable = 1'b0;
                        end
                    end
                end
                `UOP_MOVZX, `UOP_MOVSX: begin
                    if (mem_access) begin
                        mem_address      = agu_addr;
                        mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                        mem_write_enable = 1'b0;
                    end
                end
                `UOP_BRANCH: begin
                    if (mem_access) begin
                        mem_address      = agu_addr;
                        mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                        mem_write_enable = 1'b0;
                        write_ip         = 1'b0;
                        ip_data          = 32'd0;
                    end
                end
                `UOP_LOAD: begin
                    mem_address      = lsu_address;
                    mem_valid        = lsu_valid;
                    mem_write_enable = lsu_write;
                end
                `UOP_STORE: begin
                    mem_address      = lsu_address;
                    mem_write_data   = lsu_data;
                    mem_valid        = lsu_valid;
                    mem_write_enable = lsu_write;
                end
                `UOP_MISC: begin
                    tmp_result = misc_system_effect.tmp_result;
                    new_zf = misc_system_effect.new_zf;
                    write_gpr = misc_system_effect.write_gpr;
                    write_flags = misc_system_effect.write_flags;
                    write_ip = misc_system_effect.write_ip;
                    ip_data = misc_system_effect.ip_data;
                    mem_address = misc_system_effect.mem_address;
                    mem_valid = misc_system_effect.mem_valid;
                    mem_write_enable = misc_system_effect.mem_write_enable;
                    mem_write_data = misc_system_effect.mem_write_data;
                    cr_we = misc_system_effect.cr_we;
                    cr_index = misc_system_effect.cr_index;
                    cr_data = misc_system_effect.cr_data;
                    invlpg_cmd = misc_system_effect.invlpg_cmd;
                    invlpg_linear = misc_system_effect.invlpg_linear;
                    data_io_access = misc_system_effect.data_io_access;
                    software_int_valid = misc_system_effect.software_int_valid;
                    software_int_vector = misc_system_effect.software_int_vector;
                    software_int_eip = misc_system_effect.software_int_eip;
                    iret_valid = misc_system_effect.iret_valid;
                    seg_load_valid = misc_system_effect.seg_load_valid;
                    seg_load_op_type = misc_system_effect.seg_load_op_type;
                    seg_load_target_index = misc_system_effect.seg_load_target_index;
                    seg_load_selector = misc_system_effect.seg_load_selector;
                    seg_load_far_offset = misc_system_effect.seg_load_far_offset;
                    seg_load_far_selector = misc_system_effect.seg_load_far_selector;
                    exc_ud_valid = misc_system_effect.exc_ud_valid;
                    exc_gp_valid = misc_system_effect.exc_gp_valid;
                    far_ret_new_esp_valid = misc_system_effect.far_ret_new_esp_valid;
                    far_ret_new_esp = misc_system_effect.far_ret_new_esp;
                    mov_seg_real_enable = misc_system_effect.mov_seg_real_enable;
                    mov_seg_real_index = misc_system_effect.mov_seg_real_index;
                    mov_seg_real_selector = misc_system_effect.mov_seg_real_selector;
                    ldt_we = misc_system_effect.ldt_we;
                    ldt_wdata = misc_system_effect.ldt_wdata;
                    tr_sel_we = misc_system_effect.tr_sel_we;
                    tr_sel_wdata = misc_system_effect.tr_sel_wdata;
                    dr_we = misc_system_effect.dr_we;
                    dr_widx = misc_system_effect.dr_widx;
                    dr_wdata = misc_system_effect.dr_wdata;
                    testreg_we = misc_system_effect.testreg_we;
                    testreg_widx = misc_system_effect.testreg_widx;
                    testreg_wdata = misc_system_effect.testreg_wdata;
                end
                `UOP_X87: begin
                    if (mem_access) begin
                        mem_address      = agu_addr;
                        mem_valid        = ~load_pending_r & ~mem_op_complete_eff & ~x87_abort_store;
                        mem_write_enable = is_store;
                        mem_write_data   = fx_env_op ? fx_save_image[31: 0] : x87_result.mem_write_data;
                    end else if (i_uop.uop_eee == `EXE_X87_FSTSW) begin
                        tmp_result = {16'h0, (i_fpu_fsw)};
                        write_gpr  = x87_valid;
                    end else if (x87_compare_flags_we) begin
                        write_flags = 1'b1;
                        new_cf = x87_result.cf;
                        new_pf = x87_result.pf;
                        new_zf = x87_result.zf;
                        new_af = 1'b0;
                        new_sf = 1'b0;
                        new_of = 1'b0;
                        flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                       new_zf, new_sf, new_of);
                    end
                end
                `UOP_MMX: begin
                    if (mem_access) begin
                        mem_address      = agu_addr;
                        mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                        mem_write_enable = is_store;
                        mem_write_data   = mmx_store_val[31: 0];
                    end else if (cond_is_store_eq) begin
                        tmp_result = mmx_move_gpr_data;
                        write_gpr  = ~aux_wb_done_r;
                    end
                end
                `UOP_EMMS: begin
                    tmp_result = 32'd0;
                end
                `UOP_MOVBE: begin
                    if (cond_mem_access_and) begin
                        mem_address      = agu_addr;
                        mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                        mem_write_enable = 1'b1;
                        mem_write_data   = data_mem_result.result;
                    end
                end
                `UOP_CMPXCHG8B: begin
                    if (mem_access) begin
                        mem_address      = agu_addr;
                        mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                        mem_write_enable = 1'b0;
                    end
                end
                `UOP_NOP: begin
                    tmp_result = nop_result;
                end
                default: begin
                    tmp_result = 32'd0;
                end
            endcase
            end

            if (cond_disp_handled_and) begin
                exc_de_valid = divide_error;
                write_gpr    = !divide_error;
            end

            flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af, new_zf, new_sf, new_of);
            if (uopcode_flags.system_ops.op_misc && immediate[7: 0] == `MISC_SUB_SYSENTER && fast_seg_allowed)
                flags_data[9] = 1'b0;
            if (uopcode_flags.system_ops.op_flag_ctrl && write_flags) begin
                unique case (immediate[ 7: 0])
                    8'h04, 8'h05: flags_data[10] = disp_out.data.result[10];
                    8'h06, 8'h07: flags_data[ 9] = disp_out.data.result[ 9];
                    default     : ;
                endcase
            end
        end

        if (cond_load_pending_r_masked) begin
            if ((uopcode_flags.data.op_cmov) && !wide_active_r) begin
                tmp_result = compute_condition(tttn, i_of, i_cf, i_zf, i_sf, i_pf) ?
                             mem_operand : src2_data;
                write_gpr  = 1'b1;
            end else if ((uopcode_flags.data.op_movbe) && !wide_active_r) begin
                tmp_result = data_mem_result.result;
                write_gpr  = 1'b1;
            end else if (wide_done_now && (uopcode_flags.arithmetic.op_cmpxchg8b) && ~cmpxchg8b_store_r) begin
                write_flags = 1'b1;
                new_zf      = cmpxchg8b_eq;
                flags_data  = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                 new_zf, new_sf, new_of);
                if (!cmpxchg8b_eq) begin
                    tmp_result = wide_rdata_final[31: 0];
                    write_gpr  = 1'b1;
                end
            end else if (wide_active_r) begin
                // Intermediate and store beats must not use the scalar load path.
            end else if (uopcode_flags.control.op_branch) begin
                write_ip = 1'b1;
                ip_data  = mem_operand;
            end else if (cond_exchange_mem_and) begin
                tmp_result = uopcode == `UOP_XADD                       ? exchange_result :
                             uopcode == `UOP_CMPXCHG && !exchange_equal ? mem_operand     :
                                                                             exchange_mem_source;
            end else if (cond_exchange_mem_and_2) begin
                tmp_result = mem_size_is_byte && i_uop.uop_rm_high ?
                             {16'd0, exchange_mem_old_r[7: 0], 8'd0} : exchange_mem_old_r;
                write_gpr = uopcode != `UOP_CMPXCHG || !exchange_mem_equal_r;
                write_flags = uopcode != `UOP_XCHG;
                flags_data = exchange_mem_flags_r;
            end else if (cond_bit_mem_access_and) begin
                tmp_result = bit_mem_result;
                write_flags = 1'b1;
                flags_data = pack_eflags_status(eflags_base, bit_mem_cf, i_pf, i_af, i_zf, i_sf, i_of);
            end else if (exu_opcode_is_alu(uopcode) & mem_access & ~alu_rmw_store_r) begin
                // Memory-form ALU completion cycle: alu_a/alu_b are switched to memory operand / register value,
                // flags and result are computed at operand width (including *H lanes); the RMW direction then arms the store beat.
                tmp_result = alu_done_result;
                write_gpr  = alu_load_dir & ~((uopcode_flags.arithmetic.op_cmp) |
                                               (uopcode_flags.logic_ops.op_test));
                write_flags = ~alu_no_flags;
                if (~alu_no_flags) begin
                    new_cf     = alu_cf;
                    new_pf     = alu_pf;
                    new_af     = alu_af;
                    new_zf     = alu_zf;
                    new_sf     = alu_sf;
                    new_of     = alu_of;
                    flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                     new_zf, new_sf, new_of);
                end
            end else if ((uopcode_flags.arithmetic.op_mul) & mem_access) begin
                tmp_result = mul_mem_result.result;
                write_gpr   = 1'b1;
                write_flags = 1'b1;
                if (mem_size_is_byte)
                    new_cf = (tmp_result[15: 8] != 8'h0);
                else
                    new_cf = (muldiv_hi_wb != 32'h0);
                new_of     = new_cf;
                flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af, new_zf, new_sf, new_of);
            end else if (cond_imul_inst_and) begin
                tmp_result  = disp_out.data.result;
                write_gpr   = 1'b1;
                write_flags = 1'b1;
                flags_data  = pack_eflags_status(eflags_base, disp_out.data.cf, i_pf, i_af,
                                                 i_zf, i_sf, disp_out.data.of);
            end else if (cond_divide_inst_and) begin
                exc_de_valid = divide_error;
                tmp_result   = disp_out.data.result;
                write_gpr    = !divide_error;
            end else if ((uopcode_flags.string_ops.op_string) &
                         (string_kind == `STRING_KIND_LODS)) begin
                // LODS: completion cycle writes the [DS:ESI] element into AL/AX/EAX (pointer committed at finish).
                tmp_result = str_elem;
                write_gpr  = 1'b1;
            end else if ((uopcode_flags.string_ops.op_string) & movs_active_r &
                         ((movs_kind_r == `STRING_KIND_SCAS) |
                          (movs_kind_r == `STRING_KIND_CMPS)) &
                         (movs_store_phase_r |
                          (movs_kind_r == `STRING_KIND_SCAS))) begin
                // SCAS/CMPS compare completion cycle: a - b sets all status flags at the operand width
                //(SCAS compares at phase0, CMPS at phase1; REP termination reuses this cycle's ZF)
                write_flags = 1'b1;
                new_cf = string_compare_result.cf;
                new_pf = string_compare_result.pf;
                new_af = string_compare_result.af;
                new_zf = string_compare_result.zf;
                new_sf = string_compare_result.sf;
                new_of = string_compare_result.of;
                flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                new_zf, new_sf, new_of);
            end else if (stack_mem_source) begin
                tmp_result = stack_mem_next_sp;
                if ((uopcode_flags.control.op_call) && stack_mem_store_r) begin
                    write_ip = 1'b1;
                    ip_data  = near_call_target_r;
                end
            end else if (pop_mem_inst) begin
                tmp_result = pop_mem_next_sp;
                write_gpr  = pop_mem_store_r;
            end else if ((uopcode_flags.stack_ops.op_pop) &
                         (tag_is_popf)) begin
                // POPF: pop value into EFLAGS (bit 1 is always 1; privileged-bit masking to be completed in batch 3)
                write_gpr   = 1'b0;
                write_flags = 1'b1;
                if (mem_size_is_word)
                    flags_data = {16'h0, mem_operand[15: 0]} | 32'h0000_0002;
                else
                    flags_data = mem_operand | 32'h0000_0002;
            end else if (~((uopcode_flags.stack_ops.op_push) | (uopcode_flags.control.op_call) |
                  (uopcode_flags.control.op_ret) |
                  (uopcode == `UOP_STORE) |
                  (uopcode_flags.control.op_branch) |
                  (uopcode_flags.string_ops.op_string) |
                  (uopcode == `UOP_X87) |
                  ((uopcode == `UOP_SETCC) & mem_access) |
                  // Memory-form ALU already wrote back at completion (load direction); the RMW store beat must not
                  // write the GPR again (otherwise the store beat writes memory data into the destination register)
                  (exu_opcode_is_alu(uopcode) & mem_access) |
                  // POPF: popped value goes to EFLAGS rather than a GPR (handled by a dedicated branch)
                  ((uopcode_flags.stack_ops.op_pop) &
                   (tag_is_popf)) |
                  ((uopcode_flags.data.op_mov) & is_store) |
                  ((uopcode_flags.system_ops.op_misc) &
                   ((misc_is_mov_seg) |
                    (misc_is_far_jmp) |
                    (misc_is_far_call) |
                    (misc_subcode_r == `MISC_SUB_FAR_RET) |
                    (misc_is_lgdt) |
                    (misc_is_lidt) |
                    (misc_is_lds) |
                    (misc_is_les) |
                    (misc_is_lfs) |
                    (misc_is_lgs) |
                    (misc_is_lss) |
                    (misc_is_push_seg) |
                    (misc_subcode_r == `MISC_SUB_STORE_SEG) |
                    (misc_is_pop_seg) |
                    (misc_is_out))))) begin
                // Cache returns aligned dword (lane-select), except:
                //  - spanning halfword EA[1:0]==11 (size-extracted to low 16)
                //  - unaligned dword EA[1:0]!=00 (size-extracted to low 32)
                // IO: BIU payload is already in low bits.
                begin
                    logic [31: 0] lane_data;
                    logic         sized_extract;
                    sized_extract = mem_hold_io_r |
                                    ((mem_hold_addr_r[ 1: 0] == 2'b11) &
                                     (mem_size_is_word)) |
                                    ((mem_hold_addr_r[ 1: 0] != 2'b00) &
                                     (mem_size_is_dword));
                    if (sized_extract) begin
                        lane_data = i_mem_rdata;
                    end else begin
                        unique case (mem_hold_addr_r[ 1: 0])
                            2'b00: lane_data = i_mem_rdata;
                            2'b01: lane_data = { 8'h0, i_mem_rdata[31: 8]};
                            2'b10: lane_data = {16'h0, i_mem_rdata[31: 16]};
                            2'b11: lane_data = {24'h0, i_mem_rdata[31: 24]};
                        endcase
                    end
                    if (uopcode_flags.data.op_movzx) begin
                        tmp_result = data_mem_result.result;
                    end else if (uopcode_flags.data.op_movsx) begin
                        tmp_result = data_mem_result.result;
                    end else begin
                        // *H lane of a byte load (mov ah/ch/dh/bh,[mem]): writeback places the byte into
                        // [15:8] per uop_reg_high; otherwise always writing [7:0] once pushed AH into AL
                        // (the INT13 stub's 36 8A 47/67 01 pattern). Word/dword accesses have no lane concept.
                        unique case (i_uop.uop_mem_size)
                            2'b00:   tmp_result = i_uop.uop_reg_high ?
                                                  {16'h0, lane_data[ 7: 0], 8'h0} :
                                                  {24'h0, lane_data[ 7: 0]};
                            2'b01  : tmp_result = {16'h0, lane_data[15: 0]};
                            default: tmp_result = lane_data;
                        endcase
                    end
                end
                write_gpr  = 1'b1;
            end
            // CALL: commit ESP and redirect only after return address is stored.
            if ((uopcode_flags.control.op_call) && !stack_mem_source) begin
                tmp_result = (mem_size_is_word) ?
                             {16'h0, 16'(src2_data - 32'd2)} :
                             (src2_data - 32'd4);
                write_gpr = 1'b1;
                write_ip  = 1'b1;
                // Match dispatcher call_target: direct uses disp; reg-indirect uses src1.
                // Do not use immediate here — that is the return EIP on the stack.
                ip_data    = has_disp ? displacement : src1_data;
            end
            // RET pops the return address before discarding any arguments.
            if (ret_pending_r) begin
                tmp_result = ret_next_sp;
                write_gpr  = 1'b1;
                write_ip   = 1'b1;
                ip_data    = mem_operand;
            end
            if ((uopcode_flags.system_ops.op_misc) && (misc_is_mov_seg)) begin
                seg_load_valid        = 1'b1;
                seg_load_op_type      = 2'b00;
                seg_load_target_index = immediate[10: 8];
                seg_load_selector     = mem_operand[15: 0];
                mov_seg_real_enable   = 1'b1;
                mov_seg_real_index    = immediate[10: 8];
                mov_seg_real_selector = mem_operand[15: 0];
            end else if ((uopcode_flags.system_ops.op_misc) && (misc_is_pop_seg)) begin
                mov_seg_real_enable   = 1'b1;
                mov_seg_real_index    = immediate[10: 8];
                mov_seg_real_selector = mem_operand[15: 0];
                tmp_result = (mem_size_is_word) ?
                             {16'h0, 16'(i_gpr_esp + 32'd2)} :
                             (i_gpr_esp + 32'd4);
                write_gpr  = 1'b1;
            end else if ((uopcode_flags.system_ops.op_misc) && (misc_is_push_seg)) begin
                tmp_result = (mem_size_is_word) ?
                             {16'h0, 16'(i_gpr_esp - 32'd2)} :
                             (i_gpr_esp - 32'd4);
                write_gpr  = 1'b1;
            end else if ((uopcode_flags.system_ops.op_misc) &&
                         ((misc_is_lds) |
                          (misc_is_les) |
                          (misc_is_lfs) |
                          (misc_is_lgs) |
                          (misc_is_lss))) begin
                // Far pointer: [15:0]=offset → GPR, [31:16]=selector → sreg
                tmp_result            = {src3_data[31: 16], i_mem_rdata[15: 0]};
                write_gpr             = 1'b1;
                mov_seg_real_enable   = 1'b1;
                mov_seg_real_selector = i_mem_rdata[31: 16];
                unique case (misc_subcode_r)
                    `MISC_SUB_LES: mov_seg_real_index = `sreg_index_ES;
                    `MISC_SUB_LDS: mov_seg_real_index = `sreg_index_DS;
                    `MISC_SUB_LFS: mov_seg_real_index = `sreg_index_FS;
                    `MISC_SUB_LGS: mov_seg_real_index = `sreg_index_GS;
                    default      : mov_seg_real_index = `sreg_index_SS;
                endcase
                seg_load_valid        = 1'b1;
                seg_load_op_type      = 2'b00;
                seg_load_target_index = mov_seg_real_index;
                seg_load_selector     = i_mem_rdata[31: 16];
            end else if (far_ret_real) begin
                if (far_ret_commit) begin
                    mov_seg_real_enable   = 1'b1;
                    mov_seg_real_index    = `sreg_index_CS;
                    mov_seg_real_selector = mem_operand[15: 0];
                    write_ip              = 1'b1;
                    ip_data               = far_ind_offset_r;
                end
            end else if ((uopcode_flags.system_ops.op_misc) &&
                         ((misc_is_far_jmp) ||
                          (misc_is_far_call))) begin
                if (cond_far_ind_step_r_eq) begin
                    mem_address      = far_ind_addr_r + 32'd4;
                    mem_valid        = 1'b1;
                    mem_write_enable = 1'b0;
                end else if (misc_is_far_jmp) begin
                    seg_load_valid        = 1'b1;
                    seg_load_op_type      = 2'b01;
                    seg_load_far_offset   = far_ptr16 ? {16'h0, i_mem_rdata[15: 0]} : far_ind_offset_r;
                    seg_load_far_selector = far_ptr16 ? i_mem_rdata[31: 16] : i_mem_rdata[15: 0];
                    if (~i_cr0_data[0]) begin
                        mov_seg_real_enable   = 1'b1;
                        mov_seg_real_index    = `sreg_index_CS;
                        mov_seg_real_selector = seg_load_far_selector;
                        write_ip              = 1'b1;
                        ip_data               = seg_load_far_offset;
                    end
                end
            end
        end else if (mem_op_complete_eff & (uopcode_flags.stack_ops.op_pop)) begin
            // Sticky POP retirement: dest write used latched mem rdata path via
            // load_pending&done; ESP adjust is enabled separately below.
            write_gpr = 1'b0;
        end else if (load_pending_r &
                     (exu_opcode_is_alu(uopcode) || bit_mem_access || exchange_mem)) begin
            // Hold mem request until MMU+memory complete (one-cycle pulse is not enough).
            // Drop valid on the done beat so the cache cannot re-issue from IDLE.
            // ALU RMW store beat: write enable via hold.
            mem_address      = mem_hold_addr_r;
            mem_valid        = ~i_mem_done;
            mem_write_enable = alu_rmw_store_r;
            mem_write_data   = alu_rmw_data_r;
        end else if (load_pending_r &
                     (((uopcode_flags.data.op_mov) & ~is_store) |
                      (uopcode_flags.data.op_movzx) |
                      (uopcode_flags.data.op_movsx) |
                      (uopcode_flags.control.op_branch))) begin
            mem_address      = (uopcode_flags.control.op_branch) ? mem_hold_addr_r : agu_addr;
            mem_valid        = ~i_mem_done;
            mem_write_enable = 1'b0;
        end else if (load_pending_r & (uopcode_flags.string_ops.op_string)) begin
            // STRING FSM hold: drives the current access by kind/phase until the LSU/BIU completes.
            // I/O direction is latched in mem_hold_io_r at issue/advance and exported via o_data_io_access.
            if (movs_active_r) begin
                mem_valid        = string_req.valid;
                mem_address      = string_req.address;
                mem_write_enable = string_req.write_enable;
                mem_write_data   = string_req.data;
            end else begin
                mem_address      = mem_hold_addr_r;
                mem_valid        = ~i_mem_done;
                mem_write_enable = is_store;
                mem_write_data   = mem_hold_wdata_r;
            end
        end else if (load_pending_r & (uopcode_flags.data.op_mov) & is_store) begin
            mem_address      = agu_addr;
            mem_valid        = ~i_mem_done;
            mem_write_enable = 1'b1;
            mem_write_data   = has_imm ? immediate :
                                         exu_lane_extract(src3_data, i_uop.uop_mem_size, i_uop.uop_reg_high);
        end else if (load_pending_r & (uopcode_flags.system_ops.op_misc) &
                     ((misc_is_lgdt) |
                      (misc_is_lidt))) begin
            // step0: original addr; step1+: addr+4 for base[31:16]
            mem_address      = (far_ind_step_r == 2'd0) ?
                               far_ind_addr_r :
                               (far_ind_addr_r + 32'd4);
            mem_valid        = ~i_mem_done;
            mem_write_enable = 1'b0;
        end else if (load_pending_r & (uopcode_flags.system_ops.op_misc) &
                     ((misc_is_lds) |
                      (misc_is_les) |
                      (misc_is_lfs) |
                      (misc_is_lgs) |
                      (misc_is_lss) |
                      (misc_is_mov_seg) |
                      (misc_is_push_seg) |
                      (misc_is_pop_seg))) begin
            mem_address      = mem_hold_addr_r;
            mem_valid        = ~i_mem_done;
            mem_write_enable = (misc_is_push_seg);
            mem_write_data   = mem_hold_wdata_r;
        end else if (load_pending_r & (uopcode_flags.system_ops.op_misc) &
                     ((misc_is_in) |
                      (misc_is_out))) begin
            // Hold IN/OUT until BIU completes — same one-cycle-pulse issue as CMP.
            // Deassert on done so IO is not written twice (UART THR duplicates).
            data_io_access = 1'b1;
            mem_address    = immediate[31] ?
                               {16'h0, src1_data[15: 0]} :
                               {24'h0, immediate[15: 8]};
            mem_valid        = ~i_mem_done;
            mem_write_enable = (misc_is_out);
            mem_write_data   = src2_data;
        end

        // LGDT/LIDT GDTR/IDTR write: one cycle after a fresh beat2 latch.
        if (far_ind_gdtr_commit_r) begin
            if (misc_is_lgdt) begin
                gdtr_we    = 1'b1;
                gdtr_limit = far_ind_offset_r[15: 0];
                gdtr_base  = (i_uop.uop_mem_size == 2'b01) ?
                             {8'h00, far_ind_hi_r[7: 0], far_ind_offset_r[31: 16]} :
                             {far_ind_hi_r[15: 0], far_ind_offset_r[31: 16]};
            end else if (misc_is_lidt) begin
                idtr_we    = 1'b1;
                idtr_limit = far_ind_offset_r[15: 0];
                idtr_base  = (i_uop.uop_mem_size == 2'b01) ?
                             {8'h00, far_ind_hi_r[7: 0], far_ind_offset_r[31: 16]} :
                             {far_ind_hi_r[15: 0], far_ind_offset_r[31: 16]};
            end
        end

        if (far_call_pending_r) begin
            mem_address      = far_call_mem_addr;
            mem_valid        = !i_mem_done;
            mem_write_enable = 1'b1;
            mem_write_data   = (far_call_step_r == 2'd0) ? {16'h0, i_cs_selector} :
                                                           i_uop.uop_next_eip;
            if (cond_far_call_step_r_eq) begin
                seg_load_valid        = 1'b1;
                seg_load_op_type      = 2'b10;
                seg_load_far_offset   = far_call_far_offset_r;
                seg_load_far_selector = far_call_far_selector_r;
                if (!i_cr0_data[0]) begin
                    mov_seg_real_enable   = 1'b1;
                    mov_seg_real_index    = `sreg_index_CS;
                    mov_seg_real_selector = far_call_far_selector_r;
                    write_ip              = 1'b1;
                    ip_data               = far_call_far_offset_r;
                end
                tmp_result = far_call_stack_after_ip;
                write_gpr  = 1'b1;
            end
        end
    end

    exu_cpuid u_cpuid (
        .i_eax_in (src1_data),
        .i_ecx_in (src2_data),
        .o_eax    (cpuid_eax),
        .o_ebx    (cpuid_ebx),
        .o_ecx    (cpuid_ecx),
        .o_edx    (cpuid_edx)
    );

    // ============================================================
    // MMX / system extension execution
    // ============================================================
    function automatic logic [63: 0] f_mm_read(input logic [2: 0] idx);
        unique case (idx)
            3'd0   : f_mm_read = i_fpu_st0[63: 0];
            3'd1   : f_mm_read = i_fpu_st1[63: 0];
            3'd2   : f_mm_read = i_fpu_st2[63: 0];
            3'd3   : f_mm_read = i_fpu_st3[63: 0];
            3'd4   : f_mm_read = i_fpu_st4[63: 0];
            3'd5   : f_mm_read = i_fpu_st5[63: 0];
            3'd6   : f_mm_read = i_fpu_st6[63: 0];
            default: f_mm_read = i_fpu_st7[63: 0];
        endcase
    endfunction

    function automatic logic [2: 0] f_wide_beats(input logic [7: 0] subop);
        return (subop == `MMX_OP_MOVD) ? 3'd1 : 3'd2;
    endfunction

    assign mmx_subop   = i_uop.uop_immediate[ 7: 0];
    assign mmx_src_idx = ((uopcode_flags.mmx.op_mmx) && is_store) ?
                         i_uop.uop_src3_reg : i_uop.uop_src1_reg;
    wire logic [ 63: 0] mmx_dest_val = f_mm_read(i_uop.uop_dest_reg);
    wire logic [ 63: 0] mmx_src_reg_val = f_mm_read(mmx_src_idx);
    wire logic [ 63: 0] mmx_src_val = (mem_access && !is_store && (uopcode_flags.mmx.op_mmx)) ?
                             wide_rdata_final[63: 0] : mmx_src_reg_val;
    assign mmx_store_val  = f_mm_read(i_uop.uop_src3_reg);
    wire logic [  2: 0] wide_req_beats = f_wide_beats(mmx_subop);
    assign table_store    = uopcode_flags.system_ops.op_misc && ((immediate[7: 0] == `MISC_SUB_SGDT) ||
                                         (immediate[7: 0] == `MISC_SUB_SIDT));
    assign wide_req_wdata = table_store ?
                             ((immediate[7: 0] == `MISC_SUB_SGDT) ?
                              {48'h0, i_gdtr_base, i_gdtr_limit} :
                              {48'h0, i_idtr_base, i_idtr_limit}) :
                             x87_mem64 ? {16'd0, x87_mem_wdata_hi, x87_result.mem_write_data} :
                             (uopcode_flags.mmx.op_mmx) ? {32'h0, mmx_store_val} :
                             96'h0;
    exu_bound_check u_bound_check (
        .i_word    (mem_size_is_word),
        .i_value   (src3_data),
        .i_lower   (wide_rdata_r[31: 0]),
        .i_upper   (mem_operand),
        .o_outside (bound_outside)
    );
    assign aux_mem_beat = wide_done_now;

    // Mmx

    exu_mmx u_mmx (
        .i_subcode      (mmx_subop),
        .i_dest (mmx_dest_val),
        .i_src  (mmx_src_val),
        .i_imm8     (mmx_imm8),
        .i_store        (is_store),
        .i_mem_access   (mem_access),
        .i_mem_data     (wide_rdata_final[63: 0]),
        .i_reg_data     (f_mm_read(i_uop.uop_src1_reg)),
        .i_gpr_data     (src1_data),
        .i_store_data   (mmx_store_val),
        .o_move_rf_we   (mmx_move_rf_we),
        .o_move_rf_data (mmx_move_rf_data),
        .o_move_gpr_data (mmx_move_gpr_data),
        .o_emms_tag_mask (emms_tag_mask),
        .o_result       (mmx_result)
    );

    assign o_sr_msr_write_valid = msr_valid && msr_write;
    assign o_sr_msr_address = msr_address;
    assign o_sr_msr_wdata = {i_gpr_edx, src1_data};
    assign o_sr_pmc_user = i_vm || (i_cr0_data[0] && (i_cpl != 2'b00));
    assign o_sr_ldt_we = ldt_we;
    assign o_sr_ldt_wdata = ldt_wdata;
    assign o_sr_tr_sel_we = tr_sel_we;
    assign o_sr_tr_sel_wdata = tr_sel_wdata;
    assign o_sr_dr_we = dr_we;
    assign o_sr_dr_widx = dr_widx;
    assign o_sr_dr_wdata = dr_wdata;
    assign o_sr_testreg_we = testreg_we;
    assign o_sr_testreg_widx = testreg_widx;
    assign o_sr_testreg_wdata = testreg_wdata;

    assign rdpmc_access_fault = !pmc_valid ||
                                (!i_cr4_data[8] && (i_vm || (i_cr0_data[0] && (i_cpl != 2'b00))));
    assign msr_valid          = uop_issue_ok & !msr_access_fault & (uopcode_flags.system_ops.op_misc) &
                         ((imm_sub_is_rdmsr) |
                          (imm_sub_is_wrmsr));

    exu_msr u_msr (
        .i_write                (msr_write),
        .i_address              (msr_address),
        .i_tsc                  (i_sr_msr_tsc),
        .i_pmc                  (i_sr_msr_pmc),
        .i_event_select         (i_sr_msr_event_select),
        .i_sysenter_cs          (i_sr_msr_sysenter_cs),
        .i_sysenter_esp         (i_sr_msr_sysenter_esp),
        .i_sysenter_eip         (i_sr_msr_sysenter_eip),
        .i_pat                  (i_sr_msr_pat),
        .i_mtrrdef              (i_sr_msr_mtrrdef),
        .i_mtrr_base            (i_sr_msr_mtrr_base),
        .i_mtrr_mask            (i_sr_msr_mtrr_mask),
        .o_pmc_valid            (pmc_valid),
        .o_pmc_data             (pmc_data),
        .o_address_valid        (msr_address_valid),
        .o_eax                  (msr_eax),
        .o_edx                  (msr_edx),
        .o_sysenter_cs          (msr_sysenter_cs),
        .o_sysenter_esp         (msr_sysenter_esp),
        .o_sysenter_eip         (msr_sysenter_eip)
    );

    exu_cmpxchg8b u_cmpxchg8b (
        .i_accumulator ({i_gpr_edx, i_gpr_eax}),
        .i_source      ({i_gpr_ecx, i_gpr_ebx}),
        .i_memory      (wide_rdata_final[63: 0]),
        .o_equal       (cmpxchg8b_eq),
        .o_store_data  (cmpxchg8b_store_data)
    );

    // Segment descriptor cache lookup for LAR/LSL/VERR/VERW. The EXU only sees
    // the loaded selector set; synthesize the standard flat descriptor for the
    // matched selector (present, DPL0, 4GB limit, 32-bit, code/data type).
    always_comb begin
        desc_match         = 1'b0;
        matched_descriptor = 64'h0;
        for (int i = 0; i < 6; i++) begin
            if (i_segment_selector[i] == src1_data[15: 0]) begin
                desc_match         = 1'b1;
                matched_descriptor = (3'(i) == `index_reg_seg__CS) ?
                                     64'h0000_FFFF_00CF_9B00 :
                                     64'h0000_FFFF_00CF_9300;
            end
        end
        desc_lar_result = {8'h0, matched_descriptor[23: 16],
                           matched_descriptor[15: 8], 8'h0};
        desc_lsl_result = matched_descriptor[23] ?
                          {matched_descriptor[19: 16],
                           matched_descriptor[47: 32], 12'hFFF} :
                          {12'h0, matched_descriptor[19: 16],
                           matched_descriptor[47: 32]};
        desc_verr_ok = desc_match & matched_descriptor[15] &
                       (matched_descriptor[12] ? 1'b1 :
                        (matched_descriptor[11] ? matched_descriptor[9] : 1'b1));
        desc_verw_ok = desc_match & matched_descriptor[15] & matched_descriptor[12] &
                       ~matched_descriptor[11] & matched_descriptor[9];
    end

    // Select MMX move or arithmetic writeback.
    wire logic cond_mmx_subop_eq = mmx_subop == `MMX_OP_MOVD || mmx_subop == `MMX_OP_MOVQ;

    always_comb begin
        mmx_rf_we    = 1'b0;
        mmx_rf_waddr = i_uop.uop_dest_reg;
        mmx_rf_wdata = 64'd0;
        if (aux_wr_en && uopcode_flags.mmx.op_mmx) begin
            if (cond_mmx_subop_eq) begin
                mmx_rf_we    = mmx_move_rf_we;
                mmx_rf_wdata = mmx_move_rf_data;
            end else begin
                mmx_rf_we    = 1'b1;
                mmx_rf_wdata = mmx_result;
            end
        end
    end

    assign rdtsc_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                      (uopcode_flags.system_ops.op_misc) & !rdtsc_access_fault & (immediate[7: 0] == `MISC_SUB_RDTSC);
    assign rdpmc_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                      (uopcode_flags.system_ops.op_misc) & !rdpmc_access_fault & (immediate[7: 0] == `MISC_SUB_RDPMC);

    // Functional block: Load-completion FSM: track pending loads, segment loads, and control-flow redirections.
    always_ff @(posedge clk or negedge rst_n) begin : ff_load_pending
        if (~rst_n) begin
            load_pending_r          <= 1'b0;
            seg_load_pending_r      <= 1'b0;
            seg_load_complete_r     <= 1'b0;
            load_dest_r             <= 3'b0;
            mem_op_complete_r       <= 1'b0;
            mem_op_gen_r            <= 8'h0;
            mem_op_complete_gen_r   <= 8'h0;
            alu_wb_done_r           <= 1'b0;
            ret_redirect_r          <= 1'b0;
            ret_redirect_bubble_r   <= 1'b0;
            uop_fp_r                <= 64'h0;
            misc_load_pending_r     <= 1'b0;
            misc_subcode_r          <= 8'h0;
            ret_pending_r           <= 1'b0;
            far_ind_step_r          <= 2'd0;
            movs_active_r           <= 1'b0;
            movs_store_phase_r      <= 1'b0;
            movs_kind_r             <= 3'd0;
            movs_data_r             <= 32'd0;
            movs_si_r               <= 32'd0;
            movs_di_r               <= 32'd0;
            movs_port_r             <= 16'd0;
            movs_cmp_r              <= 32'd0;
            movs_cx_r               <= 32'd0;
            movs_rep_r              <= 1'b0;
            movs_repne_r            <= 1'b0;
            movs_size_r             <= 2'b00;
            movs_addr32_r           <= 1'b0;
            movs_df_r               <= 1'b0;
            movs_finish_r           <= 1'b0;
            alu_rmw_store_r         <= 1'b0;
            alu_rmw_data_r          <= 32'd0;
            exchange_mem_old_r      <= 32'd0;
            exchange_mem_flags_r    <= 32'd0;
            exchange_mem_equal_r    <= 1'b0;
            far_ind_offset_r        <= 32'd0;
            far_ind_addr_r          <= 32'd0;
            far_ind_beat2_issued_r  <= 1'b0;
            far_ind_beat2_arm_r     <= 1'b0;
            far_ind_beat2_gap_r     <= 1'b0;
            far_ind_hi_r            <= 32'd0;
            far_ind_gdtr_commit_r   <= 1'b0;
            far_call_pending_r      <= 1'b0;
            far_call_step_r         <= 2'd0;
            far_call_esp_base_r     <= 32'd0;
            far_call_far_offset_r   <= 32'h0;
            far_call_far_selector_r <= 16'h0;
            mem_hold_valid_r        <= 1'b0;
            mem_hold_we_r           <= 1'b0;
            mem_hold_io_r           <= 1'b0;
            pop_mem_store_r         <= 1'b0;
            stack_mem_store_r        <= 1'b0;
            near_call_target_r   <= 32'h0;
            mem_hold_addr_r         <= 32'h0;
            mem_hold_wdata_r        <= 32'h0;
            wide_active_r           <= 1'b0;
            fx_active_r             <= 1'b0;
            fx_restore_r            <= 1'b0;
            fx_env_r                <= 1'b0;
            fx_env_full_r           <= 1'b0;
            fx_env_32_r             <= 1'b0;
            fx_env_real_r           <= 1'b0;
            fx_last_beat_r          <= 7'd0;
            fx_beat_r               <= 7'd0;
            fx_image_r              <= 2304'd0;
            wide_beats_r            <= 3'd0;
            wide_beat_r             <= 3'd0;
            wide_base_r             <= 32'h0;
            wide_rdata_r            <= 96'h0;
            wide_wdata_r            <= 96'h0;
            cmpxchg8b_store_r       <= 1'b0;
            aux_wb_done_r           <= 1'b0;
        end else begin
            if (movs_finish_r)
                movs_finish_r <= 1'b0;
            if (pusha_finish_r)
                pusha_finish_r <= 1'b0;
            // Keep mem_op_complete sticky across brief ~valid bubbles (IFU reload
            // after CALL write_ip). Clearing it here allowed the same CALL uop to
            // re-arm and push a second return address over the stack argument.
            // Near RET: after a redirect bubble, drop sticky complete so a second
            // consecutive RET (identical uop fingerprint) still pops the stack.
            if (load_pending_r & i_mem_done & ret_pending_r) begin
                ret_redirect_r        <= 1'b1;
                ret_redirect_bubble_r <= 1'b0;
            end else if (~i_uop_valid & ret_redirect_r) begin
                ret_redirect_bubble_r <= 1'b1;
                seg_load_complete_r   <= 1'b0;
            end else if (i_uop_valid & ret_redirect_r & ret_redirect_bubble_r) begin
                mem_op_complete_r     <= 1'b0;
                alu_wb_done_r         <= 1'b0;
                mem_op_gen_r          <= mem_op_gen_r + 8'd1;
                uop_fp_r              <= uop_fp;
                ret_redirect_r        <= 1'b0;
                ret_redirect_bubble_r <= 1'b0;
            end else if (~i_uop_valid) begin
                seg_load_complete_r  <= 1'b0;
            end else if (uop_changed) begin
                mem_op_complete_r <= 1'b0;
                alu_wb_done_r     <= 1'b0;
                aux_wb_done_r     <= 1'b0;
                alu_rmw_store_r   <= 1'b0;
                mem_op_gen_r      <= mem_op_gen_eff;
                uop_fp_r          <= uop_fp;
            end
            if (aux_wr_en && uopcode_flags.mmx.op_mmx)
                aux_wb_done_r <= 1'b1;
            if (x87_valid && !mem_access)
                aux_wb_done_r <= 1'b1;
            // One-cycle GDTR/IDTR commit strobe from latched beat2 dword.
            if (far_ind_gdtr_commit_r) begin
                far_ind_gdtr_commit_r <= 1'b0;
            end
            // Arm beat2 one cycle after issue so beat0 done/rdata cannot commit.
            if (far_ind_beat2_issued_r & ~far_ind_beat2_arm_r) begin
                far_ind_beat2_arm_r <= 1'b1;
            end
            // LGDT/LIDT: one-cycle request gap after beat0 so BIU/cache drop
            // the old beat before addr+4 is issued (avoids base=limit<<16).
            if (far_ind_beat2_gap_r) begin
                far_ind_beat2_gap_r    <= 1'b0;
                mem_hold_addr_r        <= far_ind_addr_r + 32'd4;
                mem_hold_valid_r       <= 1'b1;
                mem_hold_we_r          <= 1'b0;
                mem_hold_io_r          <= 1'b0;
                pop_mem_store_r        <= 1'b0;
                far_ind_beat2_issued_r <= 1'b1;
                far_ind_beat2_arm_r    <= 1'b0;
            end
            // PUSHA/POPA start: uop arrival enters the 8-cycle FSM (suppressing single-beat PUSH/POP issue)
            if (i_uop_valid & i_wrb_ready & ~load_pending_r & ~far_call_pending_r &
                ~mem_op_complete_eff &
                (((uopcode_flags.stack_ops.op_push) &
                  (tag_is_pusha)) |
                 ((uopcode_flags.stack_ops.op_pop) &
                  (tag_is_popa))) &
                ~pusha_active_r) begin
                pusha_active_r   <= 1'b1;
                pusha_is_popa_r  <= (uopcode_flags.stack_ops.op_pop);
                pusha_step_r     <= 4'd0;
                pusha_esp_base_r <= i_gpr_esp;
                pusha_size_r     <= i_uop.uop_mem_size;
            end
            // Protected-mode segment loads: wait for SLU before retiring (avoids re-issue).
            if (i_uop_valid & i_wrb_ready & i_cr0_data[0] & ~load_pending_r &
                ~far_call_pending_r & ~seg_load_pending_r & ~seg_load_complete_eff &
                seg_load_valid) begin
                seg_load_pending_r <= 1'b1;
            end else if (seg_load_pending_r & i_slu_ready) begin
                seg_load_pending_r  <= 1'b0;
                seg_load_complete_r <= 1'b1;
            end
            if (i_uop_valid & i_wrb_ready & ~load_pending_r & ~far_call_pending_r &
                ~seg_load_pending_r & ~mem_op_complete_eff & mem_valid) begin
                load_pending_r   <= 1'b1;
                load_dest_r      <= dest_reg;
                mem_hold_valid_r <= 1'b1;
                mem_hold_we_r    <= mem_write_enable;
                mem_hold_io_r    <= data_io_access;
                mem_hold_addr_r  <= mem_address;
                mem_hold_wdata_r <= mem_write_data;
                stack_mem_store_r <= 1'b0;
                if (fx_op) begin
                    fx_active_r  <= 1'b1;
                    fx_restore_r <= fx_restore;
                    fx_env_r <= fx_env_op;
                    fx_env_full_r <= i_uop.uop_immediate[10: 8] == 3'd5;
                    fx_env_32_r <= i_uop.uop_immediate[12];
                    fx_env_real_r <= !i_cr0_data[0] || i_vm;
                    if (!fx_env_op)
                        fx_last_beat_r <= 7'd71;
                    else if (i_uop.uop_immediate[10: 8] == 3'd5)
                        fx_last_beat_r <= i_uop.uop_immediate[12] ? 7'd26 : 7'd23;
                    else
                        fx_last_beat_r <= i_uop.uop_immediate[12] ? 7'd6 : 7'd3;
                    fx_beat_r    <= 7'd0;
                    fx_image_r   <= fx_restore ? 2304'd0 : fx_save_image;
                end else if (((uopcode_flags.mmx.op_mmx) || table_store || uopcode_flags.system_ops.op_bound || x87_mem64 ||
                     (uopcode_flags.arithmetic.op_cmpxchg8b)) && mem_access) begin
                    wide_active_r <= 1'b1;
                    wide_beats_r  <= x87_mem80 ? 3'd3 :
                                     (uopcode_flags.arithmetic.op_cmpxchg8b || table_store || uopcode_flags.system_ops.op_bound || x87_mem64) ? 3'd2 : wide_req_beats;
                    wide_beat_r   <= 3'd0;
                    wide_base_r   <= mem_address;
                    wide_rdata_r  <= 96'h0;
                    wide_wdata_r  <= (uopcode_flags.arithmetic.op_cmpxchg8b) ? 96'h0 : wide_req_wdata;
                end
                if (string_is_str & ~movs_active_r) begin
                    movs_active_r      <= 1'b1;
                    movs_store_phase_r <= 1'b0;
                    movs_finish_r      <= 1'b0;
                    movs_kind_r        <= string_kind;
                    // REP count follows Address/Operand size: 16-bit uses CX only.
                    // Count comes from src3 (ECX read via the register station) - the i_gpr_ecx bypass has a RAW hazard;
                    // REPNE (F2) loops in the same way; together with REP (F3) it enables count-based repetition
                    movs_cx_r          <= (i_uop.uop_rep | i_uop.uop_repne) ?
                                         str_repeat_count : 32'd1;
                    movs_rep_r    <= i_uop.uop_rep | i_uop.uop_repne;
                    movs_repne_r  <= i_uop.uop_repne;
                    movs_size_r   <= i_uop.uop_mem_size;
                    movs_addr32_r <= i_uop.uop_addr_32;
                    movs_df_r     <= i_df;
                    // Pointers/port/compare operands are latched by kind (pipeline stalls after issue, so source data is stable)
                    if ((string_kind == `STRING_KIND_MOVS) |
                        (string_kind == `STRING_KIND_CMPS)) begin
                        movs_si_r <= str_src1_addr;
                        movs_di_r <= str_src2_addr;
                    end
                    if ((string_kind == `STRING_KIND_LODS) |
                        (string_kind == `STRING_KIND_OUTS)) begin
                        movs_si_r <= str_src1_addr;
                    end
                    if ((string_kind == `STRING_KIND_STOS) |
                        (string_kind == `STRING_KIND_SCAS)) begin
                        movs_di_r <= str_src1_addr;
                    end
                    if (string_kind == `STRING_KIND_INS) begin
                        // INS: src1 = EDX (port), src2 = EDI (pointer)
                        movs_di_r   <= str_src2_addr;
                        movs_port_r <= src1_data[15: 0];
                    end
                    if (string_kind == `STRING_KIND_OUTS) begin
                        movs_port_r <= src2_data[15: 0];
                    end
                    if (string_kind == `STRING_KIND_STOS) begin
                        movs_data_r <= exu_lane_extract(src2_data, i_uop.uop_mem_size, 1'b0);
                    end
                    if (string_kind == `STRING_KIND_SCAS) begin
                        movs_cmp_r <= exu_lane_extract(src2_data, i_uop.uop_mem_size, 1'b0);
                    end
                end
                if (uopcode_flags.control.op_ret) begin
                    ret_pending_r <= 1'b1;
                end
                if (uopcode_flags.system_ops.op_misc) begin
                    misc_load_pending_r <= 1'b1;
                    misc_subcode_r      <= immediate[ 7: 0];
                    if (imm_sub_is_leave) begin
                        load_dest_r <= 3'd5; // POP into EBP
                    end
                    if ((immediate[ 7: 0] == `MISC_SUB_FAR_JMP) ||
                        (imm_sub_is_far_call) ||
                        far_ret_real ||
                        (immediate[ 7: 0] == `MISC_SUB_LGDT) ||
                        (immediate[ 7: 0] == `MISC_SUB_LIDT)) begin
                        far_ind_step_r         <= 2'd0;
                        far_ind_addr_r         <= mem_address;
                        far_ind_beat2_issued_r <= 1'b0;
                        far_ind_beat2_arm_r    <= 1'b0;
                        far_ind_beat2_gap_r    <= 1'b0;
                        far_ind_gdtr_commit_r  <= 1'b0;
                    end
                end else begin
                    // Non-MISC mem ops must not inherit a prior LGDT/LIDT/FAR_*
                    // misc_subcode: PUSH after LGDT would otherwise treat mem_done
                    // as LGDT beat0 and redirect the hold address to addr+4.
                    misc_load_pending_r    <= 1'b0;
                    misc_subcode_r         <= 8'h0;
                    far_ind_step_r         <= 2'd0;
                    far_ind_beat2_issued_r <= 1'b0;
                    far_ind_beat2_arm_r    <= 1'b0;
                end
            end else if (i_uop_valid & i_wrb_ready & ~load_pending_r & ~far_call_pending_r &
                         far_call_inst && !mem_access && !mem_op_complete_eff) begin
                far_call_pending_r      <= 1'b1;
                far_call_step_r         <= 2'd0;
                far_call_esp_base_r     <= i_gpr_esp;
                far_call_far_offset_r   <= displacement;
                far_call_far_selector_r <= immediate[23: 8];
            end else if (load_pending_r & i_mem_done) begin
                // Wide (64/128-bit) MMX and CMPXCHG8B multi-beat completion
                if (fx_active_r) begin
                    if (fx_restore_r)
                        fx_image_r[fx_beat_r * 32 +: 32] <= i_mem_rdata;
                    if (fx_beat_r == fx_last_beat_r) begin
                        fx_active_r           <= 1'b0;
                        load_pending_r        <= 1'b0;
                        mem_hold_valid_r      <= 1'b0;
                        mem_op_complete_r     <= 1'b1;
                        mem_op_complete_gen_r <= mem_op_gen_eff;
                    end else begin
                        fx_beat_r         <= fx_beat_r + 7'd1;
                        mem_hold_addr_r   <= mem_hold_addr_r + 32'd4;
                        load_pending_r    <= 1'b1;
                        mem_hold_valid_r  <= 1'b1;
                        mem_op_complete_r <= 1'b0;
                    end
                end else if (wide_active_r) begin
                    wide_rdata_r[wide_beat_r * 32 +: 32] <= uopcode_flags.system_ops.op_bound ? mem_operand : i_mem_rdata;
                    if (wide_beat_r + 3'd1 < wide_beats_r) begin
                        wide_beat_r      <= wide_beat_r + 3'd1;
                        mem_hold_addr_r  <= uopcode_flags.system_ops.op_bound ?
                                            wide_base_r + (mem_size_is_word ? 32'd2 : 32'd4) :
                                            wide_base_r + {27'h0, wide_beat_r + 3'd1, 2'b00};
                        load_pending_r   <= 1'b1;
                        mem_hold_valid_r <= 1'b1;
                        mem_op_complete_r <= 1'b0;
                    end else if ((uopcode_flags.arithmetic.op_cmpxchg8b) && !cmpxchg8b_store_r) begin
                        cmpxchg8b_store_r  <= 1'b1;
                        wide_beat_r        <= 3'd0;
                        wide_beats_r       <= 3'd2;
                        wide_wdata_r       <= {32'h0, cmpxchg8b_store_data};
                        mem_hold_addr_r    <= wide_base_r;
                        mem_hold_we_r      <= 1'b1;
                        mem_hold_valid_r   <= 1'b1;
                        load_pending_r     <= 1'b1;
                        mem_op_complete_r  <= 1'b0;
                    end else begin
                        wide_active_r         <= 1'b0;
                        cmpxchg8b_store_r     <= 1'b0;
                        load_pending_r        <= 1'b0;
                        mem_hold_valid_r      <= 1'b0;
                        mem_op_complete_r     <= 1'b1;
                        mem_op_complete_gen_r <= mem_op_gen_eff;
                    end
                // STRING FSM: element advance / two-phase access / REP looping (no re-fetch inside EXU).
                // SCAS/CMPS flags are set in the completion combinational chain; REP termination reuses this cycle's ZF.
                end else if (movs_active_r) begin
                    unique case (movs_kind_r)
                        `STRING_KIND_MOVS: begin
                            if (~movs_store_phase_r) begin
                                movs_data_r        <= str_elem;
                                mem_hold_wdata_r   <= str_elem;
                                movs_store_phase_r <= 1'b1;
                                load_pending_r     <= 1'b1;
                                mem_hold_valid_r   <= 1'b1;
                                mem_hold_we_r      <= 1'b1;
                                mem_hold_io_r      <= 1'b0;
                                mem_hold_addr_r    <= movs_di_r;
                            end else begin
                                movs_si_r <= str_si_n;
                                movs_di_r <= str_di_n;
                                movs_cx_r <= str_cx_n;
                                if (movs_rep_r & (str_cx_n != 32'd0)) begin
                                    t_str_next(str_si_n, 1'b0, 1'b0, 32'd0);
                                end else begin
                                    t_str_finish();
                                end
                            end
                        end
                        `STRING_KIND_STOS: begin
                            movs_di_r <= str_di_n;
                            movs_cx_r <= str_cx_n;
                            if (movs_rep_r & (str_cx_n != 32'd0)) begin
                                t_str_next(str_di_n, 1'b1, 1'b0, movs_data_r);
                            end else begin
                                t_str_finish();
                            end
                        end
                        `STRING_KIND_LODS: begin
                            // EAX writeback is already asserted in the completion chain (LODS branch)
                            movs_si_r <= str_si_n;
                            movs_cx_r <= str_cx_n;
                            if (movs_rep_r & (str_cx_n != 32'd0)) begin
                                t_str_next(str_si_n, 1'b0, 1'b0, 32'd0);
                            end else begin
                                t_str_finish();
                            end
                        end
                        `STRING_KIND_CMPS: begin
                            if (~movs_store_phase_r) begin
                                movs_data_r        <= str_elem;
                                movs_store_phase_r <= 1'b1;
                                load_pending_r     <= 1'b1;
                                mem_hold_valid_r   <= 1'b1;
                                mem_hold_we_r      <= 1'b0;
                                mem_hold_io_r      <= 1'b0;
                                mem_hold_addr_r    <= movs_di_r;
                            end else begin
                                movs_si_r <= str_si_n;
                                movs_di_r <= str_di_n;
                                movs_cx_r <= str_cx_n;
                                if (movs_rep_r & (str_cx_n != 32'd0) &
                                    (movs_repne_r ? ~new_zf : new_zf)) begin
                                    t_str_next(str_si_n, 1'b0, 1'b0, 32'd0);
                                end else begin
                                    t_str_finish();
                                end
                            end
                        end
                        `STRING_KIND_SCAS: begin
                            movs_di_r <= str_di_n;
                            movs_cx_r <= str_cx_n;
                            if (movs_rep_r & (str_cx_n != 32'd0) &
                                (movs_repne_r ? ~new_zf : new_zf)) begin
                                t_str_next(str_di_n, 1'b0, 1'b0, 32'd0);
                            end else begin
                                t_str_finish();
                            end
                        end
                        `STRING_KIND_INS: begin
                            if (~movs_store_phase_r) begin
                                movs_data_r        <= str_elem;
                                movs_store_phase_r <= 1'b1;
                                load_pending_r     <= 1'b1;
                                mem_hold_valid_r   <= 1'b1;
                                mem_hold_we_r      <= 1'b1;
                                mem_hold_io_r      <= 1'b0;
                                mem_hold_addr_r    <= movs_di_r;
                                mem_hold_wdata_r   <= str_elem;
                            end else begin
                                movs_di_r <= str_di_n;
                                movs_cx_r <= str_cx_n;
                                if (movs_rep_r & (str_cx_n != 32'd0)) begin
                                    t_str_next({16'h0, movs_port_r}, 1'b0, 1'b1, 32'd0);
                                end else begin
                                    t_str_finish();
                                end
                            end
                        end
                        default: begin
                            // OUTS: p0 load [DS:SI],p1 IO writeport DX
                            if (~movs_store_phase_r) begin
                                movs_data_r        <= str_elem;
                                movs_store_phase_r <= 1'b1;
                                load_pending_r     <= 1'b1;
                                mem_hold_valid_r   <= 1'b1;
                                mem_hold_we_r      <= 1'b1;
                                mem_hold_io_r      <= 1'b1;
                                mem_hold_addr_r    <= {16'h0, movs_port_r};
                                mem_hold_wdata_r   <= str_elem;
                            end else begin
                                movs_si_r <= str_si_n;
                                movs_cx_r <= str_cx_n;
                                if (movs_rep_r & (str_cx_n != 32'd0)) begin
                                    t_str_next(str_si_n, 1'b0, 1'b0, 32'd0);
                                end else begin
                                    t_str_finish();
                                end
                            end
                        end
                    endcase
                end else if (alu_rmw_load) begin
                    // Memory-form ALU RMW: load complete - commit flags/result and arm the store beat
                    // (uniform for immediate and register-value operands; CMP/TEST are read-only; load direction needs no store)
                    alu_rmw_store_r  <= 1'b1;
                    alu_rmw_data_r   <= tmp_result;
                    load_pending_r   <= 1'b1;
                    mem_hold_valid_r <= 1'b1;
                    mem_hold_we_r    <= 1'b1;
                    mem_hold_wdata_r <= tmp_result;
                    mem_hold_io_r    <= 1'b0;
                    if (exchange_mem) begin
                        exchange_mem_old_r   <= mem_operand;
                        exchange_mem_equal_r <= exchange_equal;
                        exchange_mem_flags_r <= pack_eflags_status(eflags_base, exchange_cf, exchange_pf,
                                                                   exchange_af, exchange_zf, exchange_sf, exchange_of);
                    end
                end else if (alu_rmw_store_r) begin
                    alu_rmw_store_r       <= 1'b0;
                    load_pending_r        <= 1'b0;
                    mem_hold_valid_r      <= 1'b0;
                    mem_op_complete_r     <= 1'b1;
                    mem_op_complete_gen_r <= mem_op_gen_eff;
                end else if ((uopcode_flags.stack_ops.op_push) &
                             (tag_is_pusha)) begin
                    // PUSHA store-beat advance: finish on the last step and commit ESP
                    if (pusha_step_r == 4'd7) begin
                        pusha_active_r        <= 1'b0;
                        pusha_finish_r        <= 1'b1;
                        load_pending_r        <= 1'b0;
                        mem_hold_valid_r      <= 1'b0;
                        mem_op_complete_r     <= 1'b1;
                        mem_op_complete_gen_r <= mem_op_gen_eff;
                    end else begin
                        pusha_step_r     <= pusha_step_r + 4'd1;
                        load_pending_r   <= 1'b1;
                        mem_hold_valid_r <= 1'b1;
                        mem_hold_we_r    <= 1'b1;
                        mem_hold_addr_r  <= f_stack_wrap(
                                             pusha_esp_base_r -
                                             (({28'h0, pusha_step_r} + 32'd2) *
                                              pusha_size_bytes),
                                             pusha_size_r == 2'b01);
                        mem_hold_wdata_r <= f_pusha_data(pusha_step_r + 4'd1);
                    end
                end else if ((uopcode_flags.stack_ops.op_pop) &
                             (tag_is_popa)) begin
                    // POPA load-beat advance: finish on the last step and commit ESP
                    if (pusha_step_r == 4'd7) begin
                        pusha_active_r        <= 1'b0;
                        pusha_finish_r        <= 1'b1;
                        load_pending_r        <= 1'b0;
                        mem_hold_valid_r      <= 1'b0;
                        mem_op_complete_r     <= 1'b1;
                        mem_op_complete_gen_r <= mem_op_gen_eff;
                    end else begin
                        pusha_step_r     <= pusha_step_r + 4'd1;
                        load_pending_r   <= 1'b1;
                        mem_hold_valid_r <= 1'b1;
                        mem_hold_we_r    <= 1'b0;
                        mem_hold_addr_r  <= f_stack_wrap(
                                             pusha_esp_base_r +
                                             (({28'h0, pusha_step_r} + 32'd1) *
                                              pusha_size_bytes),
                                             pusha_size_r == 2'b01);
                    end
                end else if ((uopcode_flags.system_ops.op_misc) &
                             (imm_sub_is_enter) & ~enter_active_r) begin
                    // ENTER first beat (push EBP) complete: initialize the FSM
                    enter_active_r <= 1'b1;
                    enter_step_r   <= 6'd0;
                    enter_level_r  <= {1'b0, immediate[12: 8]};
                    enter_frame_r  <= (mem_size_is_word) ?
                                        {16'h0, mem_hold_addr_r[15: 0]} : mem_hold_addr_r;
                    enter_top_r      <= (mem_size_is_word) ?
                                        {16'h0, mem_hold_addr_r[15: 0]} : mem_hold_addr_r;
                    enter_alloc_r <= i_uop.uop_displacement;
                    enter_size_r  <= i_uop.uop_mem_size;
                    if (immediate[12: 8] == 5'd0) begin
                        // level=0: finish immediately (ESP = frame - alloc, EBP = frame)
                        enter_active_r        <= 1'b0;
                        enter_load_phase_r    <= 1'b0;
                        load_pending_r        <= 1'b0;
                        mem_hold_valid_r      <= 1'b0;
                        mem_op_complete_r     <= 1'b1;
                        mem_op_complete_gen_r <= mem_op_gen_eff;
                    end else begin
                        enter_load_phase_r <= 1'b1;
                        load_pending_r     <= 1'b1;
                        mem_hold_valid_r   <= 1'b1;
                        mem_hold_we_r      <= 1'b0;
                        mem_hold_addr_r    <= f_stack_wrap(
                                             mem_hold_addr_r -
                                             ((mem_size_is_word) ? 32'd2 : 32'd4),
                                             mem_size_is_word);
                    end
                end else if (enter_active_r) begin
                    if (enter_load_phase_r) begin
                        // Copy-loop load complete -> store to top - size
                        enter_load_phase_r <= 1'b0;
                        load_pending_r     <= 1'b1;
                        mem_hold_valid_r   <= 1'b1;
                        mem_hold_we_r      <= 1'b1;
                        mem_hold_addr_r    <= f_stack_wrap(enter_top_r - enter_size_bytes,
                                                           enter_size_r == 2'b01);
                        mem_hold_wdata_r   <= mem_operand;
                    end else begin
                        // Copy-loop store complete -> next nesting level or finish
                        enter_top_r <= enter_top_r - enter_size_bytes;
                        if (enter_step_r == enter_level_r) begin
                            enter_active_r        <= 1'b0;
                            load_pending_r        <= 1'b0;
                            mem_hold_valid_r      <= 1'b0;
                            mem_op_complete_r     <= 1'b1;
                            mem_op_complete_gen_r <= mem_op_gen_eff;
                        end else begin
                            enter_step_r       <= enter_step_r + 6'd1;
                            enter_load_phase_r <= 1'b1;
                            load_pending_r     <= 1'b1;
                            mem_hold_valid_r   <= 1'b1;
                            mem_hold_we_r      <= 1'b0;
                            mem_hold_addr_r    <= f_stack_wrap(
                                                enter_frame_r -
                                                (({26'h0, enter_step_r} + 32'd1) *
                                                 enter_size_bytes),
                                                enter_size_r == 2'b01);
                        end
                    end
                end else if (stack_mem_source) begin
                    if (!stack_mem_store_r) begin
                        stack_mem_store_r <= 1'b1;
                        mem_hold_we_r    <= 1'b1;
                        mem_hold_addr_r  <= stack_mem_next_sp;
                        mem_hold_wdata_r   <= (uopcode_flags.control.op_call) ? immediate : mem_operand;
                        near_call_target_r <= mem_operand;
                    end else begin
                        stack_mem_store_r      <= 1'b0;
                        load_pending_r        <= 1'b0;
                        mem_hold_valid_r      <= 1'b0;
                        mem_op_complete_r     <= 1'b1;
                        mem_op_complete_gen_r <= mem_op_gen_eff;
                    end
                end else if (pop_mem_inst) begin
                    if (!pop_mem_store_r) begin
                        pop_mem_store_r  <= 1'b1;
                        mem_hold_we_r    <= 1'b1;
                        mem_hold_addr_r  <= pop_mem_ea;
                        mem_hold_wdata_r <= mem_operand;
                    end else begin
                        pop_mem_store_r       <= 1'b0;
                        load_pending_r        <= 1'b0;
                        mem_hold_valid_r      <= 1'b0;
                        mem_op_complete_r     <= 1'b1;
                        mem_op_complete_gen_r <= mem_op_gen_eff;
                    end
                end else begin
                load_pending_r   <= 1'b0;
                mem_hold_valid_r <= 1'b0;
                if ((uopcode_flags.arithmetic.op_cmp) ||
                    ((uopcode_flags.system_ops.op_misc) &&
                     ((misc_is_in) ||
                      (misc_is_out)))) begin
                    // Sticky complete prevents IN/OUT from re-asserting mem_valid
                    // (decode path uses ~load_pending) and double-issuing IO.
                    mem_op_complete_r     <= 1'b1;
                    mem_op_complete_gen_r <= mem_op_gen_eff;
                end
                // Multi-beat continuation only applies to the active UOP_MISC that
                // started the pending sequence — never to PUSH/POP/etc.
                if ((uopcode_flags.system_ops.op_misc) &&
                    ((misc_is_far_jmp) ||
                     (misc_is_far_call) ||
                     far_ret_real ||
                     (misc_is_lgdt) ||
                     (misc_is_lidt))) begin
                    if ((far_ind_step_r == 2'd0) &&
                        (~far_ptr16 || misc_is_lgdt || misc_is_lidt)) begin
                        far_ind_offset_r    <= far_ret_real ? mem_operand : i_mem_rdata;
                        load_pending_r      <= 1'b1;
                        misc_load_pending_r <= 1'b1;
                        far_ind_step_r      <= 2'd1;
                        if ((misc_is_lgdt) ||
                            (misc_is_lidt)) begin
                            // Drop request for one cycle, then issue addr+4.
                            mem_hold_valid_r       <= 1'b0;
                            far_ind_beat2_gap_r    <= 1'b1;
                            far_ind_beat2_issued_r <= 1'b0;
                            far_ind_beat2_arm_r    <= 1'b0;
                        end else begin
                            mem_hold_addr_r        <= far_ret_next_addr;
                            mem_hold_valid_r       <= 1'b1;
                            mem_hold_we_r          <= 1'b0;
                            mem_hold_io_r          <= 1'b0;
                            far_ind_beat2_issued_r <= 1'b0;
                            far_ind_beat2_arm_r    <= 1'b0;
                        end
                    end else if (misc_is_far_call) begin
                        misc_load_pending_r    <= 1'b0;
                        far_ind_step_r         <= 2'd0;
                        far_ind_beat2_issued_r <= 1'b0;
                        far_ind_beat2_arm_r    <= 1'b0;
                        far_call_pending_r     <= 1'b1;
                        far_call_step_r        <= 2'd0;
                        far_call_esp_base_r    <= i_gpr_esp;
                        far_call_far_offset_r  <= far_ptr16 ? {16'h0, i_mem_rdata[15: 0]} :
                                                              far_ind_offset_r;
                        far_call_far_selector_r <= far_ptr16 ? i_mem_rdata[31: 16] :
                                                               i_mem_rdata[15: 0];
                    end else if ((misc_is_lgdt) ||
                                 (misc_is_lidt)) begin
                        if (far_ind_beat2_ok) begin
                            far_ind_hi_r           <= i_mem_rdata;
                            far_ind_gdtr_commit_r  <= 1'b1;
                            misc_load_pending_r    <= 1'b0;
                            far_ind_step_r         <= 2'd0;
                            far_ind_beat2_issued_r <= 1'b0;
                            far_ind_beat2_arm_r    <= 1'b0;
                            far_ind_beat2_gap_r    <= 1'b0;
                            mem_op_complete_r      <= 1'b1;
                            mem_op_complete_gen_r  <= mem_op_gen_eff;
                        end else begin
                            // Wait for armed beat2 done (or re-issue addr+4)
                            load_pending_r         <= 1'b1;
                            misc_load_pending_r    <= 1'b1;
                            mem_hold_addr_r        <= far_ind_addr_r + 32'd4;
                            mem_hold_valid_r       <= 1'b1;
                            mem_hold_we_r          <= 1'b0;
                            far_ind_step_r         <= 2'd1;
                            far_ind_beat2_issued_r <= 1'b1;
                            far_ind_beat2_arm_r    <= 1'b0;
                        end
                    end else begin
                        // FAR_JMP beat1
                        misc_load_pending_r    <= 1'b0;
                        far_ind_step_r         <= 2'd0;
                        far_ind_beat2_issued_r <= 1'b0;
                        far_ind_beat2_arm_r    <= 1'b0;
                        mem_op_complete_r      <= 1'b1;
                        mem_op_complete_gen_r  <= mem_op_gen_eff;
                    end
                end else begin
                    // PUSH/POP/LOAD/STORE/etc: sticky complete so mem_valid stays
                    // low after done (lsu_access_memory would otherwise re-start while
                    // load_pending still holds the request high for one cycle).
                    misc_load_pending_r <= 1'b0;
                    mem_op_complete_r   <= 1'b1;
                    // Tag with stable gen_r (not gen_eff): on the done beat the next
                    // uop may already be combinationally visible and bump gen_eff.
                    mem_op_complete_gen_r <= mem_op_gen_eff;
                end
                ret_pending_r <= 1'b0;
                end // ~movs
            end else if (far_call_pending_r & i_mem_done) begin
                if (far_call_step_r == 2'd0) begin
                    far_call_step_r <= 2'd1;
                end else begin
                    far_call_pending_r    <= 1'b0;
                    far_call_step_r       <= 2'd0;
                    mem_op_complete_r     <= 1'b1;
                    mem_op_complete_gen_r <= mem_op_gen_eff;
                end
            end
        end
    end

    // All memory ops (loads, stores, IO) wait for mem_done. Stores previously
    // retired while LSU was still translating; after retire exu_mem_* dropped
    // and the store never committed (and LSU saw wrong seg/addr).
    wire logic mem_needs_wait = mem_valid ||
                            (far_call_inst && !mem_access && !mem_op_complete_eff &&
                             !far_call_pending_r);
    wire logic multi_beat_mid = (movs_active_r & ~movs_finish_r) |
        (fx_active_r & ~fx_done) |
        (wide_active_r & load_pending_r & ~wide_done_now) |
        (wide_done_now & uopcode_flags.arithmetic.op_cmpxchg8b & ~cmpxchg8b_store_r) |
        alu_rmw_load |
        (pusha_active_r) |
        (enter_active_r) |
        (far_call_inst && load_pending_r) |
        (stack_mem_source && load_pending_r && !stack_mem_store_r) |
        (pop_mem_inst && load_pending_r && !pop_mem_store_r) |
        (far_call_pending_r && far_call_step_r == 2'd0) |
        far_ind_second_beat_wait |
        (load_pending_r & i_mem_done & far_ind_beat2_ok &
         (misc_is_lgdt | misc_is_lidt));
    // Keep multi-beat uops in EXU until the final data beat retires.
    // LGDT/LIDT: retain the uop through the registered table-write strobe.
    // Far-ind JMP/CALL: retire only after selector beat (step!=0 + done).
    // MOVS REP: keep uop until all elements finish.

    // Allow ready on the mem_done beat even while load_pending is still set,
    // otherwise IN/OUT never handshake and re-issue forever after each done pulse.
    // Block ready on multi-beat mid so the uop (and CS override) stays in EXU.
    assign o_stage_ready = i_wrb_ready & ~far_call_pending_r & ~multi_beat_mid & ~seg_load_start_wait & (~trans_req | trans_done) &
                                 ~seg_load_pending_r &
                                 (~load_pending_r | i_mem_done) &
                                 ~(mem_needs_wait & ~load_pending_r);
    assign o_multicycle_stall = (load_pending_r & ~i_mem_done) | far_call_pending_r | seg_load_start_wait | (trans_req & ~trans_done) |
                                 multi_beat_mid |
                                 seg_load_pending_r |
                                 (mem_needs_wait & ~load_pending_r);
    assign o_stage_valid = ((i_uop_valid & mem_op_complete_eff) |
                                 (movs_finish_r) |
                                 ((load_pending_r | far_call_pending_r) & i_mem_done &
                                  ~multi_beat_mid) |
                                 (i_uop_valid & seg_load_complete_eff) |
                                 (i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                                  ~seg_load_pending_r & ~seg_load_complete_eff & ~mem_needs_wait &
                                  ~movs_active_r &
                                  ~(i_cr0_data[0] & seg_load_valid))) & (~trans_req | trans_done);

    // Functional block: Drive GPR write enables for the active destination register and its sub-register forms.
    wire logic cond_mem_size_is_byte_and = mem_size_is_byte && !mov_extend_inst;
    wire logic cond_alu_dest_high_or = alu_dest_high || shift_high_byte;
    wire logic cond_load_pending_r_and = load_pending_r && i_mem_done && stack_mem_source && stack_mem_store_r;
    wire logic cond_load_pending_r_masked_2 = |(load_pending_r & i_mem_done & pusha_active_r & pusha_is_popa_r);
    wire logic cond_pusha_step_r_ne = pusha_step_r != 4'd3;
    wire logic cond_rdtsc_wb_reduced = |(rdtsc_wb | rdmsr_wb | rdpmc_wb | cmpxchg8b_wb);
    wire logic cond_far_call_pending_r_eq = far_call_pending_r && far_call_step_r == 2'd1 && i_mem_done;
    wire logic cond_muldiv_wb_and = muldiv_wb && !exc_de_valid;

    always_comb begin
        logic [ 2: 0] active_dest;
        active_dest = (far_call_pending_r & i_mem_done) ? 3'd4 :
                      (load_pending_r & i_mem_done &
                       (uopcode_flags.string_ops.op_string) &
                       (string_kind == `STRING_KIND_LODS)) ? 3'd0 :
                      (load_pending_r & i_mem_done) ? load_dest_r : dest_reg;

        o_wrb_gpr_enable_EAX = 1'b0;
        o_wrb_gpr_enable_AX  = 1'b0;
        o_wrb_gpr_enable_AL  = 1'b0;
        o_wrb_gpr_enable_AH  = 1'b0;
        o_wrb_gpr_enable_EBX = 1'b0;
        o_wrb_gpr_enable_BX  = 1'b0;
        o_wrb_gpr_enable_BL  = 1'b0;
        o_wrb_gpr_enable_BH  = 1'b0;
        o_wrb_gpr_enable_ECX = 1'b0;
        o_wrb_gpr_enable_CX  = 1'b0;
        o_wrb_gpr_enable_CL  = 1'b0;
        o_wrb_gpr_enable_CH  = 1'b0;
        o_wrb_gpr_enable_EDX = 1'b0;
        o_wrb_gpr_enable_DX  = 1'b0;
        o_wrb_gpr_enable_DL  = 1'b0;
        o_wrb_gpr_enable_DH  = 1'b0;
        o_wrb_gpr_enable_ESP = 1'b0;
        o_wrb_gpr_enable_SP  = 1'b0;
        o_wrb_gpr_enable_EBP = 1'b0;
        o_wrb_gpr_enable_BP  = 1'b0;
        o_wrb_gpr_enable_ESI = 1'b0;
        o_wrb_gpr_enable_SI  = 1'b0;
        o_wrb_gpr_enable_EDI = 1'b0;
        o_wrb_gpr_enable_DI  = 1'b0;

        // Do not arm RF writes on sticky mem_op_complete alone — that re-applied
        // the prior IN's AL=LSR value after NOT had already written ~LSR, so
        // TEST/JZ never saw the inverted result (SeaBIOS serial wait spin).
        // alu_wb_done_r: one write per ALU uop while it remains in EXU.
        // stride-6/BDA cross-iteration write suppression was fixed (2026-11-22): at the uop queue entry,
        // push_tag_r assigns a unique uop_seq to each dynamic instance; including the tag in the fingerprint means cross-iteration
        // uop_changed re-fires to permit writeback, while re-delivery of the same instance keeps the same tag and stays suppressed. Design note:
        // see memory cpu_top-batch1-status. Remaining issue: decode-ahead can expose a same-cycle race between stage_4 operand
        // capture and writeback (progA 0x1235 pattern); root fix = stage_4 directed writeback
        // bypass, scheduled for R2.
        if (((i_uop_valid & ~load_pending_r & ~far_call_pending_r & ~mem_op_complete_eff &
              (~exu_opcode_is_alu(uopcode) | (uopcode_flags.arithmetic.op_cmp) |
               uop_changed | ~alu_wb_done_r)) |
             (load_pending_r & i_mem_done) |
             (far_call_pending_r & i_mem_done & (far_call_step_r == 2'd1))) && write_gpr) begin
            case (active_dest)
                3'd0: begin
                    o_wrb_gpr_enable_EAX = 1'b1;
                    o_wrb_gpr_enable_AX  = 1'b1;
                    o_wrb_gpr_enable_AL  = 1'b1;
                    o_wrb_gpr_enable_AH  = 1'b1;
                end
                3'd1: begin
                    o_wrb_gpr_enable_ECX = 1'b1;
                    o_wrb_gpr_enable_CX  = 1'b1;
                    o_wrb_gpr_enable_CL  = 1'b1;
                    o_wrb_gpr_enable_CH  = 1'b1;
                end
                3'd2: begin
                    o_wrb_gpr_enable_EDX = 1'b1;
                    o_wrb_gpr_enable_DX  = 1'b1;
                    o_wrb_gpr_enable_DL  = 1'b1;
                    o_wrb_gpr_enable_DH  = 1'b1;
                end
                3'd3: begin
                    o_wrb_gpr_enable_EBX = 1'b1;
                    o_wrb_gpr_enable_BX  = 1'b1;
                    o_wrb_gpr_enable_BL  = 1'b1;
                    o_wrb_gpr_enable_BH  = 1'b1;
                end
                3'd4: begin
                    o_wrb_gpr_enable_ESP = 1'b1;
                    o_wrb_gpr_enable_SP  = 1'b1;
                end
                3'd5: begin
                    o_wrb_gpr_enable_EBP = 1'b1;
                    o_wrb_gpr_enable_BP  = 1'b1;
                end
                3'd6: begin
                    o_wrb_gpr_enable_ESI = 1'b1;
                    o_wrb_gpr_enable_SI  = 1'b1;
                end
                3'd7: begin
                    o_wrb_gpr_enable_EDI = 1'b1;
                    o_wrb_gpr_enable_DI  = 1'b1;
                end
            endcase
        end
        // Byte MOV r8,imm: only AL/*L or AH/*H (eee[0]), never full EAX/ESP.
        if (i_uop_valid & ~load_pending_r & ~far_call_pending_r & ~mem_op_complete_eff &
            (uopcode_flags.data.op_mov) & ~mem_access & has_imm &
            (mem_size_is_byte) & write_gpr) begin
            o_wrb_gpr_enable_EAX = 1'b0;
            o_wrb_gpr_enable_AX  = 1'b0;
            o_wrb_gpr_enable_AL  = 1'b0;
            o_wrb_gpr_enable_AH  = 1'b0;
            o_wrb_gpr_enable_ECX = 1'b0;
            o_wrb_gpr_enable_CX  = 1'b0;
            o_wrb_gpr_enable_CL  = 1'b0;
            o_wrb_gpr_enable_CH  = 1'b0;
            o_wrb_gpr_enable_EDX = 1'b0;
            o_wrb_gpr_enable_DX  = 1'b0;
            o_wrb_gpr_enable_DL  = 1'b0;
            o_wrb_gpr_enable_DH  = 1'b0;
            o_wrb_gpr_enable_EBX = 1'b0;
            o_wrb_gpr_enable_BX  = 1'b0;
            o_wrb_gpr_enable_BL  = 1'b0;
            o_wrb_gpr_enable_BH  = 1'b0;
            o_wrb_gpr_enable_ESP = 1'b0;
            o_wrb_gpr_enable_SP  = 1'b0;
            if (i_uop.uop_eee[0]) begin
                unique case (active_dest)
                    3'd0   : o_wrb_gpr_enable_AH = 1'b1;
                    3'd1   : o_wrb_gpr_enable_CH = 1'b1;
                    3'd2   : o_wrb_gpr_enable_DH = 1'b1;
                    3'd3   : o_wrb_gpr_enable_BH = 1'b1;
                    default: ;
                endcase
            end else begin
                unique case (active_dest)
                    3'd0   : o_wrb_gpr_enable_AL = 1'b1;
                    3'd1   : o_wrb_gpr_enable_CL = 1'b1;
                    3'd2   : o_wrb_gpr_enable_DL = 1'b1;
                    3'd3   : o_wrb_gpr_enable_BL = 1'b1;
                    default: ;
                endcase
            end
        end
        // Narrow byte and 16-bit writeback for ALU/MOV: write only the *L/*H or AX lane of the destination register,
        // preventing a full-width result from clobbering the upper parent register (ADD AL,1 once wrote a 32-bit sum into EAX).
        // dest lane: register form = r/m (rm_high); memory load direction = eee (reg_high).
        if (write_gpr &&
            (((alu_mask_en || exu_opcode_is_shift(uopcode) ||
               (uopcode == `UOP_SETCC) || (uopcode == `UOP_BTS) ||
               (uopcode == `UOP_BTR) || (uopcode == `UOP_BTC) ||
               (uopcode == `UOP_XADD) || (uopcode == `UOP_CMPXCHG) || (uopcode == `UOP_XCHG) ||
               (uopcode_flags.system_ops.op_flag_ctrl && immediate[7: 0] == 8'h08) ||
               (uopcode_flags.system_ops.op_misc && immediate[7: 0] >= `MISC_SUB_AAA &&
                immediate[7: 0] <= `MISC_SUB_AAM)) && i_uop.uop_mem_size != 2'b10) ||
             (mov_extend_inst && !immediate[1]) ||
             (imul_inst && !imul_accumulator && mem_size_is_word))) begin
            o_wrb_gpr_enable_EAX = 1'b0;
            o_wrb_gpr_enable_AX  = 1'b0;
            o_wrb_gpr_enable_AL  = 1'b0;
            o_wrb_gpr_enable_AH  = 1'b0;
            o_wrb_gpr_enable_ECX = 1'b0;
            o_wrb_gpr_enable_CX  = 1'b0;
            o_wrb_gpr_enable_CL  = 1'b0;
            o_wrb_gpr_enable_CH  = 1'b0;
            o_wrb_gpr_enable_EDX = 1'b0;
            o_wrb_gpr_enable_DX  = 1'b0;
            o_wrb_gpr_enable_DL  = 1'b0;
            o_wrb_gpr_enable_DH  = 1'b0;
            o_wrb_gpr_enable_EBX = 1'b0;
            o_wrb_gpr_enable_BX  = 1'b0;
            o_wrb_gpr_enable_BL  = 1'b0;
            o_wrb_gpr_enable_BH  = 1'b0;
            o_wrb_gpr_enable_ESP = 1'b0;
            o_wrb_gpr_enable_SP  = 1'b0;
            o_wrb_gpr_enable_EBP = 1'b0;
            o_wrb_gpr_enable_BP  = 1'b0;
            o_wrb_gpr_enable_ESI = 1'b0;
            o_wrb_gpr_enable_SI  = 1'b0;
            o_wrb_gpr_enable_EDI = 1'b0;
            o_wrb_gpr_enable_DI  = 1'b0;
            if (cond_mem_size_is_byte_and) begin
                if (cond_alu_dest_high_or) begin
                    unique case (active_dest)
                        3'd0   : o_wrb_gpr_enable_AH = 1'b1;
                        3'd1   : o_wrb_gpr_enable_CH = 1'b1;
                        3'd2   : o_wrb_gpr_enable_DH = 1'b1;
                        3'd3   : o_wrb_gpr_enable_BH = 1'b1;
                        default: ;
                    endcase
                end else begin
                    unique case (active_dest)
                        3'd0   : o_wrb_gpr_enable_AL = 1'b1;
                        3'd1   : o_wrb_gpr_enable_CL = 1'b1;
                        3'd2   : o_wrb_gpr_enable_DL = 1'b1;
                        3'd3   : o_wrb_gpr_enable_BL = 1'b1;
                        default: ;
                    endcase
                end
            end else begin
                unique case (active_dest)
                    3'd0   : o_wrb_gpr_enable_AX = 1'b1;
                    3'd1   : o_wrb_gpr_enable_CX = 1'b1;
                    3'd2   : o_wrb_gpr_enable_DX = 1'b1;
                    3'd3   : o_wrb_gpr_enable_BX = 1'b1;
                    3'd4   : o_wrb_gpr_enable_SP = 1'b1;
                    3'd5   : o_wrb_gpr_enable_BP = 1'b1;
                    3'd6   : o_wrb_gpr_enable_SI = 1'b1;
                    3'd7   : o_wrb_gpr_enable_DI = 1'b1;
                    default: ;
                endcase
            end
        end
        // LODSB/LODSW: only touch AL or AX; do not clear AH via full EAX enable.
        if (load_pending_r & i_mem_done & (uopcode_flags.string_ops.op_string) &
            (string_kind == `STRING_KIND_LODS) & write_gpr) begin
            o_wrb_gpr_enable_EAX = (mem_size_is_dword);
            o_wrb_gpr_enable_AX  = (i_uop.uop_mem_size != 2'b00);
            o_wrb_gpr_enable_AL  = 1'b1;
            o_wrb_gpr_enable_AH  = (i_uop.uop_mem_size != 2'b00);
        end
        // STRING finish: commit final pointers by kind (ECX only for REP; 16-bit segment wraparound)
        if (movs_finish_r) begin
            case (movs_kind_r)
                `STRING_KIND_MOVS, `STRING_KIND_CMPS: begin
                    o_wrb_gpr_enable_ESI = movs_addr32_r;
                    o_wrb_gpr_enable_SI  = 1'b1;
                    o_wrb_gpr_enable_EDI = movs_addr32_r;
                    o_wrb_gpr_enable_DI  = 1'b1;
                end
                `STRING_KIND_LODS, `STRING_KIND_OUTS: begin
                    o_wrb_gpr_enable_ESI = movs_addr32_r;
                    o_wrb_gpr_enable_SI  = 1'b1;
                end
                default: begin
                    // STOS/SCAS/INS: advance EDI only
                    o_wrb_gpr_enable_EDI = movs_addr32_r;
                    o_wrb_gpr_enable_DI  = 1'b1;
                end
            endcase
            if (movs_rep_r) begin
                o_wrb_gpr_enable_ECX = movs_addr32_r;
                o_wrb_gpr_enable_CX  = 1'b1;
                o_wrb_gpr_enable_CL  = 1'b1;
                o_wrb_gpr_enable_CH  = 1'b1;
            end
        end
        // LEAVE: also write ESP := EBP+4 on issue cycle
        if (i_uop_valid & ~load_pending_r & ~far_call_pending_r & ~mem_op_complete_eff &
            (uopcode_flags.system_ops.op_misc) & (imm_sub_is_leave)) begin
            o_wrb_gpr_enable_ESP = 1'b1;
            o_wrb_gpr_enable_SP  = 1'b1;
        end
        // POP/RET: update ESP only on the mem_done cycle (not while
        // mem_op_complete is sticky — RF may already hold ESP+4 and src1 may
        // have been refreshed, which would add 4 again).
        if (load_pending_r & i_mem_done &
            ((uopcode_flags.stack_ops.op_pop) | (uopcode_flags.control.op_ret) |
             ((uopcode_flags.system_ops.op_misc) &
              ((misc_is_pop_seg) |
               (misc_is_push_seg))))) begin
            o_wrb_gpr_enable_ESP = (uopcode_flags.control.op_ret) ? i_stack_addr_32 :
                                   pop_mem_inst ? (pop_mem_store_r && !pop_mem_stack16) : 1'b1;
            o_wrb_gpr_enable_SP  = !pop_mem_inst || pop_mem_store_r;
        end
        if (cond_load_pending_r_and) begin
            o_wrb_gpr_enable_ESP = !stack_mem_stack16;
            o_wrb_gpr_enable_SP  = stack_mem_stack16;
        end
        // POPA: write the destination register at each step (step 3 corresponds to the original ESP slot and is skipped); commit final ESP separately
        if (cond_load_pending_r_masked_2) begin
            o_wrb_gpr_enable_EAX = 1'b0;
            o_wrb_gpr_enable_AX  = 1'b0;
            o_wrb_gpr_enable_AL  = 1'b0;
            o_wrb_gpr_enable_AH  = 1'b0;
            o_wrb_gpr_enable_ESP = 1'b0;
            o_wrb_gpr_enable_SP  = 1'b0;
            if (cond_pusha_step_r_ne) begin
                if (mem_size_is_word) begin
                    unique case (pusha_step_r)
                        4'd0   : o_wrb_gpr_enable_DI = 1'b1;
                        4'd1   : o_wrb_gpr_enable_SI = 1'b1;
                        4'd2   : o_wrb_gpr_enable_BP = 1'b1;
                        4'd4   : o_wrb_gpr_enable_BX = 1'b1;
                        4'd5   : o_wrb_gpr_enable_DX = 1'b1;
                        4'd6   : o_wrb_gpr_enable_CX = 1'b1;
                        4'd7   : o_wrb_gpr_enable_AX = 1'b1;
                        default: ;
                    endcase
                end else begin
                    unique case (pusha_step_r)
                        4'd0   : o_wrb_gpr_enable_EDI = 1'b1;
                        4'd1   : o_wrb_gpr_enable_ESI = 1'b1;
                        4'd2   : o_wrb_gpr_enable_EBP = 1'b1;
                        4'd4   : o_wrb_gpr_enable_EBX = 1'b1;
                        4'd5   : o_wrb_gpr_enable_EDX = 1'b1;
                        4'd6   : o_wrb_gpr_enable_ECX = 1'b1;
                        4'd7   : o_wrb_gpr_enable_EAX = 1'b1;
                        default: ;
                    endcase
                end
            end
        end
        // PUSHA/POPA finish: commit final ESP
        if (pusha_finish_r) begin
            o_wrb_gpr_enable_ESP = 1'b1;
            o_wrb_gpr_enable_SP  = 1'b1;
        end
        // ENTER finish: commit ESP (= top - alloc) and EBP (= frame).
        // At level=0 active_r is cleared in the same cycle, so gate on uop match rather than active;
        // on the first beat frame/top come from the current store address (registers are not yet updated).
        if (load_pending_r & i_mem_done &
            (uopcode_flags.system_ops.op_misc) & (imm_sub_is_enter) &
            (enter_step_r == enter_level_r) & ~enter_load_phase_r) begin
            o_wrb_gpr_enable_ESP = 1'b1;
            o_wrb_gpr_enable_SP  = 1'b1;
            o_wrb_gpr_enable_EBP = 1'b1;
            o_wrb_gpr_enable_BP  = 1'b1;
        end
        // RDTSC/RDMSR/CMPXCHG8B: write EAX/EDX (or EAX only) together
        if (cond_rdtsc_wb_reduced) begin
            o_wrb_gpr_enable_EAX = 1'b1;
            o_wrb_gpr_enable_AX  = 1'b1;
            o_wrb_gpr_enable_AL  = 1'b1;
            o_wrb_gpr_enable_AH  = 1'b1;
            if (cond_rdtsc_wb_reduced) begin
                o_wrb_gpr_enable_EDX = 1'b1;
                o_wrb_gpr_enable_DX  = 1'b1;
                o_wrb_gpr_enable_DL  = 1'b1;
                o_wrb_gpr_enable_DH  = 1'b1;
            end
        end
        // CPUID: write EAX/EBX/ECX/EDX together
        if (i_uop_valid & ~load_pending_r & ~far_call_pending_r &
            (uopcode_flags.system_ops.op_misc) & (imm_sub_is_cpuid)) begin
            o_wrb_gpr_enable_EAX = 1'b1;
            o_wrb_gpr_enable_AX  = 1'b1;
            o_wrb_gpr_enable_AL  = 1'b1;
            o_wrb_gpr_enable_AH  = 1'b1;
            o_wrb_gpr_enable_EBX = 1'b1;
            o_wrb_gpr_enable_BX  = 1'b1;
            o_wrb_gpr_enable_BL  = 1'b1;
            o_wrb_gpr_enable_BH  = 1'b1;
            o_wrb_gpr_enable_ECX = 1'b1;
            o_wrb_gpr_enable_CX  = 1'b1;
            o_wrb_gpr_enable_CL  = 1'b1;
            o_wrb_gpr_enable_CH  = 1'b1;
            o_wrb_gpr_enable_EDX = 1'b1;
            o_wrb_gpr_enable_DX  = 1'b1;
            o_wrb_gpr_enable_DL  = 1'b1;
            o_wrb_gpr_enable_DH  = 1'b1;
        end
        if (write_gpr && i_uop_valid && !load_pending_r && (uopcode_flags.system_ops.op_misc)) begin
            if (immediate[7: 0] == `MISC_SUB_CDQ) begin
                o_wrb_gpr_enable_EDX = (mem_size_is_dword);
                o_wrb_gpr_enable_DX  = (mem_size_is_word);
                o_wrb_gpr_enable_DL  = 1'b0;
                o_wrb_gpr_enable_DH  = 1'b0;
            end else if (immediate[7: 0] == `MISC_SUB_CBW) begin
                o_wrb_gpr_enable_EAX = 1'b0;
                o_wrb_gpr_enable_AX  = 1'b1;
                o_wrb_gpr_enable_AL  = 1'b0;
                o_wrb_gpr_enable_AH  = 1'b0;
            end
        end
        if (write_gpr && uopcode == `UOP_X87 && i_uop.uop_eee == `EXE_X87_FSTSW && !mem_access) begin
            o_wrb_gpr_enable_EAX = 1'b0;
            o_wrb_gpr_enable_AX  = 1'b1;
            o_wrb_gpr_enable_AL  = 1'b0;
            o_wrb_gpr_enable_AH  = 1'b0;
        end
        if (far_ret_commit)
            o_wrb_gpr_enable_SP = 1'b1;
        if (cond_far_call_pending_r_eq)
            o_wrb_gpr_enable_ESP = !far_call_stack16;
        // Accumulator multiply and divide write both halves of the result.
        if (cond_muldiv_wb_and) begin
            o_wrb_gpr_enable_EAX = (mem_size_is_dword);
            o_wrb_gpr_enable_AX  = (i_uop.uop_mem_size != 2'b10);
            o_wrb_gpr_enable_AL  = 1'b0;
            o_wrb_gpr_enable_AH  = 1'b0;
            o_wrb_gpr_enable_EDX = (mem_size_is_dword);
            o_wrb_gpr_enable_DX  = (mem_size_is_word);
            o_wrb_gpr_enable_DL  = 1'b0;
            o_wrb_gpr_enable_DH  = 1'b0;
        end
        // XCHG r,acc: also write EAX := old r (src2)
        if (xchg_acc_wb) begin
            o_wrb_gpr_enable_EAX = 1'b1;
            o_wrb_gpr_enable_AX  = 1'b1;
            o_wrb_gpr_enable_AL  = 1'b1;
            o_wrb_gpr_enable_AH  = 1'b1;
        end
        if (exchange_aux_wb) begin
            case (exchange_aux_reg)
                3'd0: begin
                    o_wrb_gpr_enable_EAX = mem_size_is_dword;
                    o_wrb_gpr_enable_AX = mem_size_is_word;
                    o_wrb_gpr_enable_AL = mem_size_is_byte && !i_uop.uop_reg_high;
                    o_wrb_gpr_enable_AH = mem_size_is_byte && i_uop.uop_reg_high;
                end
                3'd1: begin
                    o_wrb_gpr_enable_ECX = mem_size_is_dword;
                    o_wrb_gpr_enable_CX = mem_size_is_word;
                    o_wrb_gpr_enable_CL = mem_size_is_byte && !i_uop.uop_reg_high;
                    o_wrb_gpr_enable_CH = mem_size_is_byte && i_uop.uop_reg_high;
                end
                3'd2: begin
                    o_wrb_gpr_enable_EDX = mem_size_is_dword;
                    o_wrb_gpr_enable_DX = mem_size_is_word;
                    o_wrb_gpr_enable_DL = mem_size_is_byte && !i_uop.uop_reg_high;
                    o_wrb_gpr_enable_DH = mem_size_is_byte && i_uop.uop_reg_high;
                end
                3'd3: begin
                    o_wrb_gpr_enable_EBX = mem_size_is_dword;
                    o_wrb_gpr_enable_BX = mem_size_is_word;
                    o_wrb_gpr_enable_BL = mem_size_is_byte && !i_uop.uop_reg_high;
                    o_wrb_gpr_enable_BH = mem_size_is_byte && i_uop.uop_reg_high;
                end
                3'd4: begin
                    o_wrb_gpr_enable_ESP = mem_size_is_dword;
                    o_wrb_gpr_enable_SP = mem_size_is_word;
                end
                3'd5: begin
                    o_wrb_gpr_enable_EBP = mem_size_is_dword;
                    o_wrb_gpr_enable_BP = mem_size_is_word;
                end
                3'd6: begin
                    o_wrb_gpr_enable_ESI = mem_size_is_dword;
                    o_wrb_gpr_enable_SI = mem_size_is_word;
                end
                3'd7: begin
                    o_wrb_gpr_enable_EDI = mem_size_is_dword;
                    o_wrb_gpr_enable_DI = mem_size_is_word;
                end
            endcase
        end
    end

    wire logic [31: 0] xchg_acc_data = (mem_size_is_word) ?
                           {src1_data[31: 16], src2_data[15: 0]} : src2_data;
    assign xchg_acc_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                           (uopcode_flags.data.op_xchg) & (dest_reg != 3'd0) &
                           (i_uop.uop_src1_reg == 3'd0);

    wire logic         cpuid_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                      (uopcode_flags.system_ops.op_misc) & (imm_sub_is_cpuid);

    assign o_wrb_gpr_data_EAX = (exchange_aux_wb && exchange_aux_reg == 3'd0) ? exchange_aux_data       :
                                cpuid_wb                                      ? cpuid_eax               :
                                rdtsc_wb                                      ? tsc_value[31: 0]        :
                                rdmsr_wb                                      ? msr_eax                 :
                                rdpmc_wb                                      ? pmc_data[31: 0]         :
                                cmpxchg8b_wb                                  ? wide_rdata_final[31: 0] :
                                                                                (xchg_acc_wb ? xchg_acc_data : tmp_result);
    assign o_wrb_gpr_data_AX  = o_wrb_gpr_data_EAX[15: 0];
    assign o_wrb_gpr_data_AL  = o_wrb_gpr_data_EAX[ 7: 0];
    assign o_wrb_gpr_data_AH  = o_wrb_gpr_data_EAX[15: 8];
    assign o_wrb_gpr_data_EBX = (exchange_aux_wb && exchange_aux_reg == 3'd3) ? exchange_aux_data :
                                cpuid_wb ? cpuid_ebx : tmp_result;
    assign o_wrb_gpr_data_BX  = o_wrb_gpr_data_EBX[15: 0];
    assign o_wrb_gpr_data_BL  = o_wrb_gpr_data_EBX[ 7: 0];
    assign o_wrb_gpr_data_BH  = o_wrb_gpr_data_EBX[15: 8];
    assign o_wrb_gpr_data_ECX = (exchange_aux_wb && exchange_aux_reg == 3'd1) ? exchange_aux_data :
                                cpuid_wb ? cpuid_ecx :
                                movs_finish_r ? movs_cx_r : tmp_result;
    assign o_wrb_gpr_data_CX  = o_wrb_gpr_data_ECX[15: 0];
    assign o_wrb_gpr_data_CL  = o_wrb_gpr_data_ECX[ 7: 0];
    assign o_wrb_gpr_data_CH  = o_wrb_gpr_data_ECX[15: 8];
    assign o_wrb_gpr_data_EDX = (exchange_aux_wb && exchange_aux_reg == 3'd2) ? exchange_aux_data :
                                cpuid_wb ? cpuid_edx :
                                rdtsc_wb ? tsc_value[63: 32] :
                                rdmsr_wb ? msr_edx :
                                rdpmc_wb ? pmc_data[63: 32] :
                                cmpxchg8b_wb ? wide_rdata_final[63: 32] :
                                muldiv_wb ? muldiv_hi_wb : tmp_result;
    assign o_wrb_gpr_data_DX  = o_wrb_gpr_data_EDX[15: 0];
    assign o_wrb_gpr_data_DL  = o_wrb_gpr_data_EDX[ 7: 0];
    assign o_wrb_gpr_data_DH  = o_wrb_gpr_data_EDX[15: 8];
    assign o_wrb_gpr_data_ESP = (exchange_aux_wb && exchange_aux_reg == 3'd4) ? exchange_aux_data :
                                (uopcode_flags.system_ops.op_misc && imm_sub_is_leave) ?
                                (mem_size_is_word ? {16'h0, 16'(i_gpr_ebp + 32'd2)} :
                                                    (i_gpr_ebp + 32'd4)) :
                                pop_mem_inst ? pop_mem_next_sp :
                                pusha_finish_r ?
                                (pusha_is_popa_r ?
                                 f_stack_wrap(pusha_esp_base_r +
                                              (32'd8 * pusha_size_bytes),
                                              pusha_size_r == 2'b01) :
                                 f_stack_wrap(pusha_esp_base_r -
                                              (32'd8 * pusha_size_bytes),
                                              pusha_size_r == 2'b01)) :
                                (load_pending_r & i_mem_done &
                                 (uopcode_flags.system_ops.op_misc) &
                                 (imm_sub_is_enter) &
                                 (enter_step_r == enter_level_r) &
                                 ~enter_load_phase_r) ?
                                f_stack_wrap(((enter_step_r == 6'd0) ?
                                              mem_hold_addr_r :
                                              (enter_top_r - enter_size_bytes)) -
                                             ((enter_step_r == 6'd0) ?
                                              i_uop.uop_displacement : enter_alloc_r),
                                             (enter_step_r == 6'd0) ?
                                             (mem_size_is_word) :
                                             (enter_size_r == 2'b01)) :
                                (load_pending_r & i_mem_done &
                                 ((uopcode_flags.stack_ops.op_pop) |
                                  ((uopcode_flags.system_ops.op_misc) &
                                   ((misc_is_pop_seg) |
                                    (misc_is_push_seg))))) ?
                                ((uopcode_flags.system_ops.op_misc) &
                                 (misc_is_push_seg)) ?
                                ((mem_size_is_word) ?
                                 {16'h0, 16'(i_gpr_esp - 32'd2)} :
                                 (i_gpr_esp - 32'd4)) :
                                ((mem_size_is_word) ?
                                 {16'h0, 16'(src1_data + 32'd2)} :
                                 (src1_data + 32'd4)) :
                                tmp_result;
    assign o_wrb_gpr_data_EBP = (exchange_aux_wb && exchange_aux_reg == 3'd5) ? exchange_aux_data :
                                (load_pending_r & i_mem_done &
                                 (uopcode_flags.system_ops.op_misc) &
                                 (imm_sub_is_enter) &
                                 (enter_step_r == enter_level_r) &
                                 ~enter_load_phase_r) ?
                                ((enter_step_r == 6'd0) ? mem_hold_addr_r :
                                                         enter_frame_r) :
                                tmp_result;
    wire logic [15: 0] far_ret_sp16 = i_gpr_esp[15: 0] + far_ret_slot_bytes + far_ret_slot_bytes +
                          (has_disp ? displacement[15: 0] : 16'd0);
    assign o_wrb_gpr_data_SP  = far_ret_commit ? far_ret_sp16 : o_wrb_gpr_data_ESP[15: 0];
    assign o_wrb_gpr_data_BP  = o_wrb_gpr_data_EBP[15: 0];
    assign o_wrb_gpr_data_ESI = (exchange_aux_wb && exchange_aux_reg == 3'd6) ? exchange_aux_data :
                                movs_finish_r ? movs_si_r : tmp_result;
    assign o_wrb_gpr_data_SI  = o_wrb_gpr_data_ESI[15: 0];
    assign o_wrb_gpr_data_EDI = (exchange_aux_wb && exchange_aux_reg == 3'd7) ? exchange_aux_data :
                                movs_finish_r ? movs_di_r : tmp_result;
    assign o_wrb_gpr_data_DI = o_wrb_gpr_data_EDI[15: 0];

    assign o_wrb_seg_enable_es = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_ES);
    assign o_wrb_seg_enable_cs = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_CS);
    assign o_wrb_seg_enable_ss = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_SS);
    assign o_wrb_seg_enable_ds = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_DS);
    assign o_wrb_seg_enable_fs = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_FS);
    assign o_wrb_seg_enable_gs = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_GS);
    assign o_wrb_seg_selector  = mov_seg_real_selector;
    // Real-mode MOV/JMP to Sreg must fill hidden cache (base=sel<<4, limit=FFFF).
    // SLU is PE-only; writing descriptor 0 causes #GP on fetch after PE=1.
    assign o_wrb_seg_descriptor = {
        {mov_seg_real_selector[11: 0], 4'h0},
        16'hFFFF,
        8'h00,
        8'h00,
        (mov_seg_real_index == `sreg_index_CS) ? 8'h9B : 8'h93,
        {4'h0, mov_seg_real_selector[15: 12]}
    };

    // Start SLU once; hold off while pending/complete so ready→idle does not re-pulse.
    assign uop_issue_ok       = i_uop_valid & ~load_pending_r & ~far_call_pending_r;
    wire logic         seg_load_far_done = far_call_pending_r & i_mem_done & (far_call_step_r == 2'd1);
    assign o_seg_load_valid   = seg_load_valid & ~seg_load_complete_eff &
                                    (seg_load_reg_issue | seg_load_mem_done | seg_load_far_done);
    assign o_seg_load_op_type      = seg_load_op_type;
    assign o_seg_load_target_index = seg_load_target_index;
    assign o_seg_load_selector     = seg_load_selector;
    assign o_seg_load_far_offset   = seg_load_far_offset;
    assign o_seg_load_far_selector = seg_load_far_selector;
    assign o_exc_ud_valid          = exc_ud_valid & uop_issue_ok;
    assign o_exc_de_valid          = exc_de_valid && !far_call_pending_r && wrb_data_valid;
    assign o_exc_gp_valid          = exc_gp_valid & uop_issue_ok;
    assign o_exc_br_valid          = wide_done_now & uopcode_flags.system_ops.op_bound & bound_outside;
    assign o_far_ret_new_esp_valid = far_ret_new_esp_valid & uop_issue_ok;
    assign o_far_ret_new_esp       = far_ret_new_esp;

    assign o_wrb_flags_enable = wrb_data_valid && write_flags;
    assign o_wrb_flags_data   = flags_data;

    assign o_wrb_ip_enable  = wrb_data_valid && write_ip;
    assign o_wrb_ip_data    = ip_data;
    assign o_fast_seg_valid = wrb_data_valid && fast_seg_allowed && (i_uop.uopcode == `UOP_MISC) &&
                              ((immediate[7: 0] == `MISC_SUB_SYSENTER) ||
                               (immediate[7: 0] == `MISC_SUB_SYSEXIT));
    assign o_fast_seg_exit = (immediate[7: 0] == `MISC_SUB_SYSEXIT);
    assign o_fast_seg_base = {msr_sysenter_cs[15: 2], 2'b00};

    // While load_pending: non-IO keeps request for LSU→mem_start handshake; IO was a
    // one-cycle pulse (holding it high re-fires lsu_memory_stage forever).
    // Drop valid on mem_done / mem_op_complete so lsu_access_memory cannot re-enter
    // S_WAIT from S_IDLE while EXU still has load_pending set.
    wire logic         mem_valid_hold = (mem_hold_io_r & ~str_io_hold) ? 1'b0 :
                                                                         (mem_hold_valid_r & ~i_mem_done);
    wire logic         mem_valid_issue = (i_uop_valid | far_call_pending_r) && mem_valid;
    assign o_mem_valid     = mem_op_complete_eff ? 1'b0 :
                             load_pending_r ? mem_valid_hold : mem_valid_issue;
    assign o_mem_write_enable = load_pending_r ? mem_hold_we_r :
                                                 (i_uop_valid && mem_write_enable);
    wire logic [ 1: 0] mem_size_far_call = far_call_op16 ? 2'b01 : 2'b10;
    // Each table-register load beat is a dword, including at unaligned addresses.
    assign o_mem_size        =
                               (uopcode_flags.system_ops.op_misc && ((immediate[7: 0] == `MISC_SUB_LGDT) ||
                                               (immediate[7: 0] == `MISC_SUB_LIDT))) ? 2'b10 :
                               (fx_active_r && fx_env_r && !fx_env_32_r && fx_beat_r == fx_last_beat_r) ? 2'b01 :
                               (fx_op || fx_active_r) ? 2'b10 :
                               (x87_mem64 && !wide_active_r) ? 2'b10 :
                               (wide_active_r && uopcode_flags.system_ops.op_bound) ? i_uop.uop_mem_size :
                               wide_active_r ? (((table_store && wide_beat_r == 3'd1) ||
                                                 (x87_mem80 && wide_beat_r == 3'd2)) ? 2'b01 : 2'b10) :
                               table_store ? 2'b10 :
                               far_call_pending_r ? mem_size_far_call :
                               (movs_active_r | movs_finish_r) ? movs_size_r :
                               i_uop.uop_mem_size;
    assign o_mem_address       = load_pending_r ? mem_hold_addr_r : mem_address;
    wire logic [31: 0] mem_write_data_hold = fx_active_r ? fx_image_r[fx_beat_r * 32 +: 32] :
                                 wide_active_r ?
                                 wide_wdata_r[wide_beat_r * 32 +: 32] : mem_hold_wdata_r;
    assign o_mem_write_data = load_pending_r ? mem_write_data_hold : mem_write_data;
    assign o_data_io_access = load_pending_r ? mem_hold_io_r : data_io_access;
    // STRING segment selection: phase0 loads use the decoded source segment;
    // MOVS store, CMPS second load, and STOS/SCAS/INS use the uop segment (ES).
    wire logic str_ds_phase = movs_active_r ?
                          (f_str_kind_uses_ds(movs_kind_r) & ~movs_store_phase_r) :
                          (string_is_str & f_str_kind_uses_ds(string_kind));
    // I/O requests in FSM hold phases (INS loop phase0 read, OUTS phase1 write):
    // use the same multi-cycle handshake as memory accesses until done (MISC IN/OUT remain single-pulse at issue)
    assign str_ins_phase0  = (movs_kind_r == `STRING_KIND_INS) & ~movs_store_phase_r;
    assign str_outs_phase1 = (movs_kind_r == `STRING_KIND_OUTS) & movs_store_phase_r;
    assign str_io_hold     = movs_active_r & mem_hold_io_r &
                         (str_ins_phase0 | str_outs_phase1);
    // Memory-form PUSH/CALL first reads its operand segment. POP to memory
    // writes its operand segment after reading the stack.
    wire logic         stack_segment_override = far_call_pending_r || far_ret_real ||
                                    (((uopcode_flags.stack_ops.op_push || uopcode_flags.control.op_call || uopcode_flags.stack_ops.op_pop) && !mem_access) ||
                                     uopcode_flags.control.op_ret || (uopcode_flags.system_ops.op_misc && (misc_is_push_seg || misc_is_pop_seg))) ||
                                    (stack_mem_source && stack_mem_store_r) ||
                                    (pop_mem_inst && !pop_mem_store_r);
    wire logic         str_ds_force = str_ds_phase && (load_pending_r || mem_valid);
    assign o_lsu_seg_force = stack_segment_override || str_ds_force;
    assign o_lsu_seg_index = stack_segment_override ? `index_reg_seg__SS : i_uop.uop_eee[2:0];

    assign o_gdtr_write_enable   = gdtr_we;
    assign o_gdtr_write_limit    = gdtr_limit;
    assign o_gdtr_write_base     = gdtr_base;
    assign o_idtr_write_enable   = idtr_we;
    assign o_idtr_write_limit    = idtr_limit;
    assign o_idtr_write_base     = idtr_base;
    assign o_cr_write_enable     = cr_we;
    assign o_cr_write_index      = cr_index;
    assign o_cr_write_data       = cr_data;
    assign o_invlpg_cmd          = invlpg_cmd & i_uop_valid;
    assign o_invlpg_linear       = invlpg_linear;
    assign o_software_int_valid  = software_int_valid & i_uop_valid & ~load_pending_r;
    assign o_software_int_vector = software_int_vector;
    assign o_software_int_eip    = software_int_eip;
    assign o_iret_valid          = iret_valid & i_uop_valid & ~load_pending_r;

endmodule
