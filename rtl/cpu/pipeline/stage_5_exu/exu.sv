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
//  File        : exu.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Execute unit — receives micro_op_t and operand data from
//                reg, decodes uop to sub-unit control signals,
//                dispatches to ALU/branch/muldiv/FPU/AGU/LSU
// ----------------------------------------------------------------------------
//  Module Overview:
//  Top-level execute stage that receives micro-ops and operands, dispatches
//  them to parallel EXU units, sequences multi-cycle
//  memory/string/stack/MMX/x87 operations and produces write-back and
//  flag results.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_x87_trans_special.h.sv"
`include "exu_x87_arith_req.h.sv"
`include "exu_x87_compare_req.h.sv"
`include "exu_x87_mem_req.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu (
    // =========================
    // Pipeline handshake
    // =========================
    input  logic                     i_uop_valid,
    input  micro_op_t                i_uop,
    output logic                     o_stage_ready,
    output logic                     o_stage_valid,
    output logic                     o_multicycle_stall,
    input  logic                     i_wrb_ready,

    input  logic                     i_mem_done,
    input  logic      [31: 0]        i_mem_rdata,
    input  logic      [31: 0]        i_gdtr_base,
    input  logic      [15: 0]        i_gdtr_limit,
    input  logic      [31: 0]        i_idtr_base,
    input  logic      [15: 0]        i_idtr_limit,

    // =========================
    // Operand data from reg_read
    // =========================
    input  logic      [31: 0]        i_src1_data,
    input  logic      [31: 0]        i_src2_data,
    input  logic      [31: 0]        i_src3_data,
    input  logic      [31: 0]        i_gpr_eax,
    input  logic      [31: 0]        i_gpr_ebx,
    input  logic      [31: 0]        i_gpr_edx,
    input  logic      [31: 0]        i_gpr_esp,
    input  logic                     i_stack_addr_32,
    input  logic      [31: 0]        i_gpr_ebp,
    input  logic      [31: 0]        i_gpr_ecx,
    input  logic      [31: 0]        i_gpr_esi,
    input  logic      [31: 0]        i_gpr_edi,
    input  logic      [31: 0]        i_cr0_data,
    input  logic      [ 1: 0]        i_cpl,
    input  logic                     i_vm,
    input  logic      [31: 0]        i_cr2_data,
    input  logic      [31: 0]        i_cr3_data,
    input  logic      [31: 0]        i_cr4_data,
    input  logic      [31: 0]        i_eip,
    input  logic      [15: 0]        i_cs_selector,
    input  logic      [ 5: 0][15: 0] i_segment_selector,
    input  logic                     i_slu_ready,

    // =========================
    // Flag inputs from reg_read
    // =========================
    input  logic                     i_cf,
    input  logic                     i_pf,
    input  logic                     i_af,
    input  logic                     i_zf,
    input  logic                     i_sf,
    input  logic                     i_of,
    input  logic                     i_if_flag,
    input  logic                     i_df,
    input  logic      [ 1: 0]        i_iopl,

    // =========================
    // Write-back outputs to cpu_core
    // =========================
    output logic                     o_wrb_gpr_enable_EAX,
    output logic                     o_wrb_gpr_enable_AX,
    output logic                     o_wrb_gpr_enable_AL,
    output logic                     o_wrb_gpr_enable_AH,
    output logic                     o_wrb_gpr_enable_EBX,
    output logic                     o_wrb_gpr_enable_BX,
    output logic                     o_wrb_gpr_enable_BL,
    output logic                     o_wrb_gpr_enable_BH,
    output logic                     o_wrb_gpr_enable_ECX,
    output logic                     o_wrb_gpr_enable_CX,
    output logic                     o_wrb_gpr_enable_CL,
    output logic                     o_wrb_gpr_enable_CH,
    output logic                     o_wrb_gpr_enable_EDX,
    output logic                     o_wrb_gpr_enable_DX,
    output logic                     o_wrb_gpr_enable_DL,
    output logic                     o_wrb_gpr_enable_DH,
    output logic                     o_wrb_gpr_enable_ESP,
    output logic                     o_wrb_gpr_enable_SP,
    output logic                     o_wrb_gpr_enable_EBP,
    output logic                     o_wrb_gpr_enable_BP,
    output logic                     o_wrb_gpr_enable_ESI,
    output logic                     o_wrb_gpr_enable_SI,
    output logic                     o_wrb_gpr_enable_EDI,
    output logic                     o_wrb_gpr_enable_DI,
    output logic      [31: 0]        o_wrb_gpr_data_EAX,
    output logic      [15: 0]        o_wrb_gpr_data_AX,
    output logic      [ 7: 0]        o_wrb_gpr_data_AL,
    output logic      [ 7: 0]        o_wrb_gpr_data_AH,
    output logic      [31: 0]        o_wrb_gpr_data_EBX,
    output logic      [15: 0]        o_wrb_gpr_data_BX,
    output logic      [ 7: 0]        o_wrb_gpr_data_BL,
    output logic      [ 7: 0]        o_wrb_gpr_data_BH,
    output logic      [31: 0]        o_wrb_gpr_data_ECX,
    output logic      [15: 0]        o_wrb_gpr_data_CX,
    output logic      [ 7: 0]        o_wrb_gpr_data_CL,
    output logic      [ 7: 0]        o_wrb_gpr_data_CH,
    output logic      [31: 0]        o_wrb_gpr_data_EDX,
    output logic      [15: 0]        o_wrb_gpr_data_DX,
    output logic      [ 7: 0]        o_wrb_gpr_data_DL,
    output logic      [ 7: 0]        o_wrb_gpr_data_DH,
    output logic      [31: 0]        o_wrb_gpr_data_ESP,
    output logic      [15: 0]        o_wrb_gpr_data_SP,
    output logic      [31: 0]        o_wrb_gpr_data_EBP,
    output logic      [15: 0]        o_wrb_gpr_data_BP,
    output logic      [31: 0]        o_wrb_gpr_data_ESI,
    output logic      [15: 0]        o_wrb_gpr_data_SI,
    output logic      [31: 0]        o_wrb_gpr_data_EDI,
    output logic      [15: 0]        o_wrb_gpr_data_DI,
    output logic                     o_wrb_seg_enable_es,
    output logic                     o_wrb_seg_enable_cs,
    output logic                     o_wrb_seg_enable_ss,
    output logic                     o_wrb_seg_enable_ds,
    output logic                     o_wrb_seg_enable_fs,
    output logic                     o_wrb_seg_enable_gs,
    output logic      [15: 0]        o_wrb_seg_selector,
    output logic      [63: 0]        o_wrb_seg_descriptor,

    output logic                     o_seg_load_valid,
    output logic      [ 1: 0]        o_seg_load_op_type,
    output logic      [ 2: 0]        o_seg_load_target_index,
    output logic      [15: 0]        o_seg_load_selector,
    output logic      [31: 0]        o_seg_load_far_offset,
    output logic      [15: 0]        o_seg_load_far_selector,
    output logic                     o_fast_seg_valid,
    output logic                     o_fast_seg_exit,
    output logic      [15: 0]        o_fast_seg_base,

    output logic                     o_exc_ud_valid,
    output logic                     o_exc_de_valid,
    output logic                     o_exc_gp_valid,
    output logic                     o_exc_br_valid,

    output logic                     o_far_ret_new_esp_valid,
    output logic      [31: 0]        o_far_ret_new_esp,
    output logic                     o_wrb_flags_enable,
    output logic      [31: 0]        o_wrb_flags_data,
    output logic                     o_wrb_ip_enable,
    output logic      [31: 0]        o_wrb_ip_data,

    output logic                     o_gdtr_write_enable,
    output logic      [15: 0]        o_gdtr_write_limit,
    output logic      [31: 0]        o_gdtr_write_base,
    output logic                     o_idtr_write_enable,
    output logic      [15: 0]        o_idtr_write_limit,
    output logic      [31: 0]        o_idtr_write_base,
    output logic                     o_cr_write_enable,
    output logic      [ 2: 0]        o_cr_write_index,
    output logic      [31: 0]        o_cr_write_data,
    output logic                     o_invlpg_cmd,
    output logic      [31: 0]        o_invlpg_linear,
    output logic                     o_data_io_access,

    output logic                     o_mem_valid,
    output logic                     o_mem_write_enable,
    output logic      [ 1: 0]        o_mem_size,
    output logic      [31: 0]        o_mem_address,
    output logic      [31: 0]        o_mem_write_data,
    // MOVS load phase forces DS while uop_seg_index stays ES for the store.
    output logic                     o_lsu_seg_force,
    output logic      [ 2: 0]        o_lsu_seg_index,

    input  logic      [79: 0]        i_fpu_st0,
    input  logic      [79: 0]        i_fpu_st1,
    input  logic      [79: 0]        i_fpu_st2,
    input  logic      [79: 0]        i_fpu_st3,
    input  logic      [79: 0]        i_fpu_st4,
    input  logic      [79: 0]        i_fpu_st5,
    input  logic      [79: 0]        i_fpu_st6,
    input  logic      [79: 0]        i_fpu_st7,
    input  logic      [15: 0]        i_fpu_fcw,
    input  logic      [15: 0]        i_fpu_fsw,
    output logic                     o_fpu_st0_we,
    output logic      [79: 0]        o_fpu_st0_wdata,
    output logic                     o_fpu_st1_we,
    output logic      [79: 0]        o_fpu_st1_wdata,
    output logic                     o_fpu_st2_we,
    output logic      [79: 0]        o_fpu_st2_wdata,
    output logic                     o_fpu_st3_we,
    output logic      [79: 0]        o_fpu_st3_wdata,
    output logic                     o_fpu_st4_we,
    output logic      [79: 0]        o_fpu_st4_wdata,
    output logic                     o_fpu_st5_we,
    output logic      [79: 0]        o_fpu_st5_wdata,
    output logic                     o_fpu_st6_we,
    output logic      [79: 0]        o_fpu_st6_wdata,
    output logic                     o_fpu_st7_we,
    output logic      [79: 0]        o_fpu_st7_wdata,
    output logic                     o_fpu_fsw_we,
    output logic      [15: 0]        o_fpu_fsw_wdata,
    output logic                     o_fpu_fcw_we,
    output logic      [15: 0]        o_fpu_fcw_wdata,
    output logic                     o_fpu_exception,

    output logic                     o_software_int_valid,
    output logic      [ 7: 0]        o_software_int_vector,
    output logic      [31: 0]        o_software_int_eip,
    output logic                     o_iret_valid,

    // =========================
    // Clock and tmp_reset
    // =========================
    input  logic                     clk,
    input  logic                     rst_n
);

    logic [31: 0] src1_data;
    logic [31: 0] src2_data;
    logic [31: 0] src3_data;
    logic [31: 0] immediate;
    logic [31: 0] displacement;
    logic [ 2: 0] dest_reg;
    logic [ 3: 0] tttn;
    logic         has_imm;
    logic         has_disp;
    logic         mem_access;
    logic         is_store;
    logic [ 5: 0] uop_opcode;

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
    logic [31: 0] pusha_cur_size;
    logic [31: 0] pusha_step_count;
    logic [31: 0] pusha_offset_bytes;
    logic [31: 0] pusha_pop_offset_bytes;
    logic [31: 0] pusha_push_addr;
    logic [31: 0] pusha_pop_addr;
    logic         wrb_data_valid;
    logic         uop_issue_ok;
    logic         seg_load_reg_issue;
    logic         seg_load_mem_done;
    logic         seg_load_far_done;
    logic         mem_valid_hold;
    logic         xchg_acc_wb;
    logic         str_io_hold;
    logic         mem_valid_issue;
    logic [ 1: 0] mem_size_far_call;
    logic [31: 0] mem_write_data_hold;
    logic [15: 0] far_ret_sp16;
    logic         str_ins_phase0;
    logic         str_outs_phase1;
    logic         str_ds_force;
    logic [31: 0] pusha_push_data;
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
    logic         far_jmp_ptr16;
    logic         far_call_ptr16;
    logic         far_ret_real;
    logic         far_ret_load_done;
    logic         far_ret_commit;
    logic [15: 0] far_ret_slot_bytes;
    logic [31: 0] far_ret_selector_address;
    logic [31: 0] stack_slot_bytes;
    logic         uop_is_misc;
    logic         uop_is_pop;
    logic         uop_is_branch;
    logic         uop_is_mmx;
    logic         uop_is_cmpxchg8b;
    logic         uop_is_bound;
    logic         uop_is_string;
    logic         uop_is_push;
    logic         uop_is_mov;
    logic         uop_is_cmp;
    logic         uop_is_call;
    logic         uop_is_ret;
    logic         uop_is_neg;
    logic         uop_is_sbb;
    logic         uop_is_cmov;
    logic         uop_is_movbe;
    logic         uop_is_movsx;
    logic         uop_is_movzx;
    logic         uop_is_mul;
    logic         uop_is_not;
    logic         uop_is_test;
    logic         uop_is_and;
    logic         uop_is_or;
    logic         uop_is_xor;
    logic         uop_is_sub;
    logic         uop_is_dec;
    logic         uop_is_adc;
    logic         uop_is_flag_ctrl;
    logic         uop_is_xchg;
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
    logic         mem_size_is_dword;
    logic         reg_form_sticky_exempt_opcode;
    logic         reg_form_sticky_exempt;
    logic         stack_mem_push_call;
    logic [31: 0] stack_mem_push_addr;
    logic [31: 0] pop_mem_advance_addr;
    logic [31: 0] pop_mem_base_term;
    logic [31: 0] pop_mem_index_term;
    logic [31: 0] pop_mem_disp_term;
    logic [31: 0] far_ret_disp_adjust;
    logic [31: 0] far_call_mem_addr;
    logic [31: 0] far_ret_next_addr;
    logic         far_ptr_misc_inst;
    logic         far_ind_second_beat_wait;
    logic         seg_load_valid;
    logic [ 1: 0] seg_load_op_type;
    logic [ 2: 0] seg_load_target_index;
    logic [15: 0] seg_load_selector;
    logic [31: 0] seg_load_far_offset;
    logic [15: 0] seg_load_far_selector;
    logic [31: 0] ret_next_sp;
    logic [31: 0] ret_stack_bytes;
    logic [31: 0] ret_argument_bytes;
    logic         stack_mem_source;
    logic         stack_mem_store_r;
    logic         stack_mem_stack16;
    logic [31: 0] stack_mem_next_sp;
    logic [31: 0] near_call_target_r;
    logic         stack_segment_override;
    logic         pop_mem_inst;
    logic         pop_mem_store_r;
    logic         pop_mem_stack16;
    logic [31: 0] pop_mem_next_sp;
    logic [31: 0] pop_mem_base;
    logic [31: 0] pop_mem_ea_full;
    logic [31: 0] pop_mem_ea;
    logic         far_call_inst;
    logic         far_call_op16;
    logic         far_call_stack16;
    logic [31: 0] far_call_slot_bytes;
    logic [31: 0] far_call_stack_after_cs;
    logic [31: 0] far_call_stack_after_ip;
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
    logic         uop_changed;
    logic [ 7: 0] mem_op_gen_eff;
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
    assign uop_fp = {7'b0, i_uop.uop_opcode, i_uop.uop_dest_reg,
                     i_uop.uop_src1_reg, i_uop.uop_has_imm,
                     i_uop.uop_seq[15: 0], i_uop.uop_immediate[23: 0],
                     i_uop.uop_reg_high, i_uop.uop_rm_high,
                     i_uop.uop_mem_size};
    assign uop_changed    = i_uop_valid & (uop_fp != uop_fp_r);
    assign mem_op_gen_eff = mem_op_gen_r + (uop_changed ? 8'd1 : 8'd0);
    // ALU / register Jcc after IN/OUT must not inherit sticky complete.
    // Memory JMP/CALL (FF /4) still need sticky complete so the load is not
    // re-issued forever (SeaBIOS putc: jmp *(%eax) into BIOS ROM).
    // Mem-form ADD/SUB must KEEP sticky — excluding them left mem_valid=1 with
    // mem_op_complete_r=1 so load_pending never armed (FreeDOS ADD SI,[BP+disp]).
    assign reg_form_sticky_exempt_opcode = exu_opcode_is_alu(uop_opcode) |
                                           uop_is_branch | uop_is_flag_ctrl |
                                           (uop_opcode == `UOP_SETCC) |
                                           uop_is_mmx | uop_is_cmpxchg8b |
                                           uop_is_cmov | uop_is_movbe |
                                           (uop_opcode == `UOP_EMMS) | (uop_opcode == `UOP_NOR);
    assign reg_form_sticky_exempt = reg_form_sticky_exempt_opcode & ~mem_access;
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
    assign ret_stack_bytes      = stack_slot_bytes;
    assign ret_argument_bytes   = has_imm ? {16'h0, immediate[15: 0]} : 32'd0;
    assign ret_next_sp          = src1_data + ret_stack_bytes + ret_argument_bytes;
    assign stack_mem_push_call  = (uop_is_push) || (uop_is_call);
    assign stack_mem_source     = stack_mem_push_call && mem_access;
    assign stack_mem_stack16    = !i_stack_addr_32;
    assign stack_mem_push_addr  = i_gpr_esp - stack_slot_bytes;
    assign stack_mem_next_sp    = f_stack_wrap(stack_mem_push_addr, stack_mem_stack16);
    assign pop_mem_inst         = (uop_is_pop) && mem_access;
    assign pop_mem_stack16      = !i_cr0_data[0] || mem_size_is_word;
    assign pop_mem_advance_addr = src1_data + stack_slot_bytes;
    assign pop_mem_next_sp      = f_stack_wrap(pop_mem_advance_addr, pop_mem_stack16);
    // POP [ESP] addresses its destination after the stack pointer advances.
    assign pop_mem_base = i_uop.uop_src2_reg == `index_reg_gpr_ESP ?
                          (pop_mem_stack16 ? {src1_data[31: 16], pop_mem_next_sp[15: 0]} :
                                             pop_mem_next_sp) : src2_data;
    assign pop_mem_base_term  = i_uop.uop_agu_base ? pop_mem_base : 32'd0;
    assign pop_mem_index_term = i_uop.uop_agu_index ? (src3_data << i_uop.uop_sib_scale) : 32'd0;
    assign pop_mem_disp_term  = displacement;
    assign pop_mem_ea_full    = pop_mem_base_term + pop_mem_index_term + pop_mem_disp_term;
    assign pop_mem_ea         = f_stack_wrap(pop_mem_ea_full, !i_uop.uop_addr_32);
    // Decoded uop opcode / immediate predicates shared across EXU logic.
    assign uop_is_misc         = (uop_opcode == `UOP_MISC);
    assign uop_is_pop          = (uop_opcode == `UOP_POP);
    assign uop_is_branch       = (uop_opcode == `UOP_BRANCH);
    assign uop_is_mmx          = (uop_opcode == `UOP_MMX);
    assign uop_is_cmpxchg8b    = (uop_opcode == `UOP_CMPXCHG8B);
    assign uop_is_bound        = uop_is_misc && (immediate[7: 0] == `MISC_SUB_BOUND);
    assign uop_is_string       = (uop_opcode == `UOP_STRING);
    assign uop_is_push         = (uop_opcode == `UOP_PUSH);
    assign uop_is_mov          = (uop_opcode == `UOP_MOV);
    assign uop_is_cmp          = (uop_opcode == `UOP_CMP);
    assign uop_is_call         = (uop_opcode == `UOP_CALL);
    assign uop_is_ret          = (uop_opcode == `UOP_RET);
    assign uop_is_neg          = (uop_opcode == `UOP_NEG);
    assign uop_is_sbb          = (uop_opcode == `UOP_SBB);
    assign uop_is_cmov         = (uop_opcode == `UOP_CMOV);
    assign uop_is_movbe        = (uop_opcode == `UOP_MOVBE);
    assign uop_is_movsx        = (uop_opcode == `UOP_MOVSX);
    assign uop_is_movzx        = (uop_opcode == `UOP_MOVZX);
    assign uop_is_mul          = (uop_opcode == `UOP_MUL);
    assign uop_is_not          = (uop_opcode == `UOP_NOT);
    assign uop_is_test         = (uop_opcode == `UOP_TEST);
    assign uop_is_and          = (uop_opcode == `UOP_AND);
    assign uop_is_or           = (uop_opcode == `UOP_OR);
    assign uop_is_xor          = (uop_opcode == `UOP_XOR);
    assign uop_is_sub          = (uop_opcode == `UOP_SUB);
    assign uop_is_dec          = (uop_opcode == `UOP_DEC);
    assign uop_is_adc          = (uop_opcode == `UOP_ADC);
    assign uop_is_flag_ctrl    = (uop_opcode == `UOP_FLAG_CTRL);
    assign uop_is_xchg         = (uop_opcode == `UOP_XCHG);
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
    assign mem_size_is_dword   = (i_uop.uop_mem_size == 2'b10);
    assign far_call_inst       = uop_is_misc &&
                                     (imm_sub_is_far_call);
    assign far_call_op16           = immediate[24];
    assign far_call_stack16        = !i_cr0_data[0] || far_call_op16;
    assign far_call_slot_bytes     = far_call_op16 ? 32'd2 : 32'd4;
    assign far_call_stack_after_cs = f_stack_wrap(far_call_esp_base_r - far_call_slot_bytes,
                                                  far_call_stack16);
    assign far_call_stack_after_ip = f_stack_wrap(far_call_stack_after_cs - far_call_slot_bytes,
                                                  far_call_stack16);
    assign far_jmp_ptr16 = uop_is_misc &&
                            (misc_is_far_jmp) && immediate[8];
    assign far_call_ptr16 = uop_is_misc &&
                            (misc_is_far_call) && far_call_op16;
    assign far_ptr16    = far_jmp_ptr16 || far_call_ptr16;
    assign far_ret_real = !i_cr0_data[0] && uop_is_misc &&
                          (immediate[ 7: 0] == `MISC_SUB_FAR_RET);
    assign far_ret_load_done        = far_ret_real && load_pending_r && i_mem_done;
    assign far_ret_commit           = far_ret_load_done && (far_ind_step_r != 2'd0);
    assign far_ret_slot_bytes       = stack_slot_bytes[15: 0];
    assign far_ret_selector_address = {16'h0, far_ind_addr_r[15: 0] + far_ret_slot_bytes};
    assign far_ret_disp_adjust      = has_disp ? displacement : 32'd0;
    assign far_call_mem_addr        = (far_call_step_r == 2'd0) ?
                               far_call_stack_after_cs : far_call_stack_after_ip;
    assign far_ret_next_addr = far_ret_real ? far_ret_selector_address :
                                              (far_ind_addr_r + 32'd4);
    assign far_ptr_misc_inst = (misc_is_far_jmp) |
                               (misc_is_far_call) |
                               far_ret_real;
    assign far_ind_second_beat_wait = load_pending_r & uop_is_misc &
        (((misc_is_lgdt) | (misc_is_lidt)) ?
         ~(far_ind_beat2_ok & i_mem_done) :
         (far_ptr_misc_inst & ~far_ptr16 & (far_ind_step_r == 2'd0)));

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
    logic [15: 0] trans_fsw;
    logic [15: 0] trans_fcw;
    logic [10: 0] trans_opcode;
    logic         x87_compare_flags_we;
    logic         x87_stack_fault_unmasked;
    logic         x87_store_fault_unmasked;
    logic         x87_abort_store;
    logic         x87_mem64;
    logic         x87_mem80;
    logic [47: 0] x87_mem_wdata_hi;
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
    logic [15: 0] x87_fcw_out;
    logic         x87_fcw_we;

    logic [31: 0] cpuid_eax;
    logic [31: 0] cpuid_ebx;
    logic [31: 0] cpuid_ecx;
    logic [31: 0] cpuid_edx;

    // ============================================================
    // MMX / system extension datapath signals
    // ============================================================
    logic [  7: 0] mmx_subop;
    logic [  7: 0] mmx_imm8;
    logic [  2: 0] mmx_src_idx;
    logic [ 63: 0] mmx_dest_val;
    logic [ 63: 0] mmx_src_reg_val;
    logic [ 63: 0] mmx_src_val;
    logic [ 63: 0] mmx_store_val;
    logic [ 63: 0] mmx_result;
    logic          mmx_rf_we;
    logic [ 7: 0] emms_tag_mask;
    logic [ 7: 0] ffree_tag_mask;
    logic [  2: 0] mmx_rf_waddr;
    logic [ 63: 0] mmx_rf_wdata;
    logic          aux_wb_done_r;
    logic          aux_reg_beat;
    logic          aux_mem_beat;
    logic          aux_wr_en;
    logic [ 63: 0] tsc_value;
    logic [ 31: 0] msr_eax;
    logic [ 31: 0] msr_edx;
    logic [ 31: 0] msr_sysenter_cs;
    logic [ 31: 0] msr_sysenter_esp;
    logic [ 31: 0] msr_sysenter_eip;
    assign fast_seg_allowed = i_cr0_data[0] && !i_vm && (msr_sysenter_cs[15: 2] != 14'h0000) &&
                              ((immediate[7: 0] != `MISC_SUB_SYSEXIT) || (i_cpl == 2'b00));
    logic          msr_valid;
    logic          msr_write;
    logic          msr_address_valid;
    logic          msr_access_fault;
    logic          rdtsc_access_fault;
    logic          rdpmc_access_fault;
    logic          pmc_valid;
    logic [63: 0]  pmc_data;
    logic [ 31: 0] msr_address;
    logic          wide_active_r;
    logic [  2: 0] wide_beats_r;
    logic [  2: 0] wide_beat_r;
    logic [ 31: 0] wide_base_r;
    logic [127: 0] wide_rdata_r;
    logic [127: 0] wide_wdata_r;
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
    logic         fx_commit;
    logic         fx_env_op;
    logic         fx_env_r;
    logic         fx_env_full_r;
    logic         fx_env_32_r;
    logic         fx_env_real_r;
    logic         fx_env_commit;
    logic         fx_env_save_done;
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
    logic [7: 0] fx_new_we;

    function automatic logic [1: 0] f_x87_tag(input logic [79: 0] value);
        if (value[78: 0] == 79'd0) return 2'b01;
        if (value[78: 64] != 15'd0 && value[78: 64] != 15'h7fff && value[63]) return 2'b00;
        return 2'b10;
    endfunction

    assign fx_new_we = {x87_st7_we, x87_st6_we, x87_st5_we, x87_st4_we,
                        x87_st3_we, x87_st2_we, x87_st1_we, x87_st0_we};
    assign fx_new_st[0] = x87_st0_out;
    assign fx_new_st[1] = x87_st1_out;
    assign fx_new_st[2] = x87_st2_out;
    assign fx_new_st[3] = x87_st3_out;
    assign fx_new_st[4] = x87_st4_out;
    assign fx_new_st[5] = x87_st5_out;
    assign fx_new_st[6] = x87_st6_out;
    assign fx_new_st[7] = x87_st7_out;

    always_comb begin
        fx_env_save_image = 2304'd0;
        fx_env_save_image[15: 0] = o_fpu_fcw_we ? o_fpu_fcw_wdata : i_fpu_fcw;
        fx_env_linear_ip = ({16'd0, fx_fcs_r} << 4) + fx_fip_r;
        fx_env_linear_dp = ({16'd0, fx_fds_r} << 4) + fx_fdp_r;
        if (i_uop.uop_immediate[12]) begin
            fx_env_save_image[31: 16] = 16'hffff;
            fx_env_save_image[47: 32] = o_fpu_fsw_we ? o_fpu_fsw_wdata : i_fpu_fsw;
            fx_env_save_image[63: 48] = 16'hffff;
            fx_env_save_image[79: 64] = fx_full_tags_r;
            fx_env_save_image[95: 80] = 16'hffff;
            if (!i_cr0_data[0] || i_vm) begin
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
            fx_env_save_image[31: 16] = o_fpu_fsw_we ? o_fpu_fsw_wdata : i_fpu_fsw;
            fx_env_save_image[47: 32] = fx_full_tags_r;
            if (!i_cr0_data[0] || i_vm) begin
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
                        fx_st[3'((o_fpu_fsw_we ? o_fpu_fsw_wdata[13: 11] : i_fpu_fsw[13: 11]) + 3'(k))];
                else
                    fx_env_save_image[112 + k * 80 +: 80] =
                        fx_st[3'((o_fpu_fsw_we ? o_fpu_fsw_wdata[13: 11] : i_fpu_fsw[13: 11]) + 3'(k))];
            end
        end
    end

    always_comb begin
        fx_env_fcw = fx_restore_image[15: 0];
        fx_env_fsw = fx_env_32_r ? fx_restore_image[47: 32] : fx_restore_image[31: 16];
        fx_env_tags = fx_env_32_r ? fx_restore_image[79: 64] : fx_restore_image[47: 32];
        fx_env_fip = 32'd0;
        fx_env_fdp = 32'd0;
        fx_env_fcs = 16'd0;
        fx_env_fds = 16'd0;
        fx_env_fop = 11'd0;
        if (fx_env_32_r && fx_env_real_r) begin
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

    for (genvar k = 0; k < 8; k++) begin : gen_env_restore_st
        assign fx_env_restore_st[k] = fx_restore_image[(fx_env_32_r ? 224 : 112) +
                                     80 * int'(3'(k - fx_env_fsw[13: 11])) +: 80];
    end
    logic         mmx_state_op;
    logic [127: 0] wide_rdata_final;
    logic          wide_done_now;
    logic          bound_outside;
    logic [  2: 0] wide_req_beats;
    logic [127: 0] wide_req_wdata;
    logic         table_store;
    logic [ 15: 0] ldt_selector_r;
    logic [ 15: 0] tr_selector_r;
    logic          ldt_we;
    logic [ 15: 0] ldt_wdata;
    logic          tr_sel_we;
    logic [ 15: 0] tr_sel_wdata;
    logic [ 31: 0] dr_shadow [0: 7];
    logic [ 31: 0] testreg_shadow [0: 7];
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
    logic          rdmsr_wb;
    logic          rdpmc_wb;
    logic          cmpxchg8b_wb;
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
    assign dest_reg     = i_uop.uop_dest_reg;
    assign tttn         = i_uop.uop_tttn;
    assign has_imm      = i_uop.uop_has_imm;
    assign has_disp     = i_uop.uop_has_disp;
    assign mem_access   = i_uop.uop_mem_access;
    assign is_store     = i_uop.uop_is_store;
    assign uop_opcode   = i_uop.uop_opcode;
    logic [31: 0] branch_count_dec;
    logic         branch_count_zero;
    logic         branch_count_dec_zero;
    assign branch_count_dec = i_uop.uop_addr_32 ? src1_data - 32'd1 :
                              {src1_data[31: 16], src1_data[15: 0] - 16'd1};
    assign branch_count_zero = i_uop.uop_addr_32 ?
                               (src1_data == 32'd0) : (src1_data[15: 0] == 16'd0);
    assign branch_count_dec_zero = i_uop.uop_addr_32 ?
                                   (branch_count_dec == 32'd0) : (branch_count_dec[15: 0] == 16'd0);

    logic [ 2: 0] string_kind;
    logic         string_is_str;
    assign string_kind   = i_uop.uop_immediate[ 4: 2];
    assign string_is_str = (uop_is_string);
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
            default:        f_seg_selector_word = {16'h0, i_segment_selector[`index_reg_seg__GS]};
        endcase
    endfunction
    // Shared STRING FSM stepping and pointer advance (64 KB wraparound in 16-bit mode)
    logic [31: 0] str_step;
    logic [31: 0] str_step_size;
    logic [31: 0] str_step_neg;
    logic [31: 0] str_si_n;
    logic [31: 0] str_di_n;
    logic [31: 0] str_cx_n;
    logic [31: 0] str_src1_addr;
    logic [31: 0] str_src2_addr;
    logic [31: 0] str_repeat_count;
    assign str_src1_addr    = i_uop.uop_addr_32 ? src1_data : {16'h0, src1_data[15: 0]};
    assign str_src2_addr    = i_uop.uop_addr_32 ? src2_data : {16'h0, src2_data[15: 0]};
    assign str_repeat_count = i_uop.uop_addr_32 ? src3_data : {16'h0, src3_data[15: 0]};
    assign str_step_size    = (movs_size_r == 2'b00) ? 32'd1 :
                              (movs_size_r == 2'b01) ? 32'd2 : 32'd4;
    assign str_step_neg = ~str_step_size + 32'd1;
    assign str_step     = movs_df_r ? str_step_neg : str_step_size;
    assign str_si_n     = movs_addr32_r ? (movs_si_r + str_step) :
                      {16'h0, movs_si_r[15: 0] + str_step[15: 0]};
    assign str_di_n = movs_addr32_r ? (movs_di_r + str_step) :
                      {16'h0, movs_di_r[15: 0] + str_step[15: 0]};
    assign str_cx_n = movs_cx_r - 32'd1;
    // Load element for this cycle: memory loads rotate lanes by low EA bits; for I/O loads (INS phase0) the BIU payload is already aligned low
    logic [31: 0] str_lane;
    logic         str_lane_full_width;
    logic [ 1: 0] str_lane_byte_off;
    logic [31: 0] str_lane_shift8;
    logic [31: 0] str_lane_shift16;
    logic [31: 0] str_lane_shift24;
    logic [31: 0] str_elem;
    exu_result_t string_compare_result;
    logic [31: 0] str_elem_byte;
    logic [31: 0] str_elem_word;
    assign str_lane_full_width = mem_hold_io_r || (movs_size_r == 2'b10) ||
                                 ((movs_size_r == 2'b01) &&
                                  (mem_hold_addr_r[ 1: 0] == 2'b11));
    assign str_lane_byte_off = mem_hold_addr_r[ 1: 0];
    assign str_lane_shift8   = { 8'h0, i_mem_rdata[31: 8]};
    assign str_lane_shift16  = {16'h0, i_mem_rdata[31: 16]};
    assign str_lane_shift24  = {24'h0, i_mem_rdata[31: 24]};
    assign str_lane          = str_lane_full_width ? i_mem_rdata :
                      (str_lane_byte_off == 2'b01) ? str_lane_shift8 :
                      (str_lane_byte_off == 2'b10) ? str_lane_shift16 :
                      (str_lane_byte_off == 2'b11) ? str_lane_shift24 :
                                                     i_mem_rdata;
    exu_string_compare u_string_compare (
        .i_lhs    ((movs_kind_r == `STRING_KIND_SCAS) ? movs_cmp_r : movs_data_r),
        .i_rhs    (i_mem_rdata >> {mem_hold_addr_r[1: 0], 3'b000}),
        .i_size   (movs_size_r),
        .o_result (string_compare_result)
    );

    assign str_elem_byte = {24'h0, str_lane[ 7: 0]};
    assign str_elem_word = {16'h0, str_lane[15: 0]};
    assign str_elem      = (movs_size_r == 2'b00) ? str_elem_byte :
                      (movs_size_r == 2'b01) ? str_elem_word : str_lane;

    // STRING FSM advance/finish: hold the next-element access plus retirement cleanup (called only inside always_ff)
    task automatic t_str_next (input logic [31: 0] addr,
                               input  logic         we,
                               input  logic         io,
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
    logic [31: 0] agu_addr_full;
    logic [31: 0] agu_index_term;
    assign agu_index_term = i_uop.uop_agu_index ?
                            (src2_data << i_uop.uop_sib_scale) : 32'h0;
    assign agu_addr_full = (i_uop.uop_agu_base ? src1_data : 32'h0) +
                           agu_index_term + (has_disp ? displacement : 32'h0);
    assign agu_addr = i_uop.uop_addr_32 ? agu_addr_full : {16'h0, agu_addr_full[15: 0]};
    logic bit_mem_access;
    logic [31: 0] bit_mem_index;
    logic [31: 0] bit_mem_offset;
    logic [31: 0] bit_mem_addr_full;
    logic [31: 0] bit_mem_addr;
    logic [31: 0] bit_mem_result;
    logic bit_mem_cf;
    logic [31: 0] mem_operand;
    assign bit_mem_access = mem_access && (uop_opcode == `UOP_BT || uop_opcode == `UOP_BTS ||
                                           uop_opcode == `UOP_BTR || uop_opcode == `UOP_BTC);
    assign bit_mem_index  = has_imm ? immediate : src3_data;
    assign bit_mem_offset = has_imm ? 32'd0 : mem_size_is_word ?
        {{19{bit_mem_index[15]}}, bit_mem_index[15: 4], 1'b0} :
        {{3{bit_mem_index[31]}}, bit_mem_index[31: 5], 2'b0};
    assign bit_mem_addr_full = agu_addr_full + bit_mem_offset;
    assign bit_mem_addr      = i_uop.uop_addr_32 ? bit_mem_addr_full : {16'd0, bit_mem_addr_full[15: 0]};
    logic [ 4: 0] bit_mem_i_index;
    assign bit_mem_i_index = bit_mem_index[4: 0] & (mem_size_is_word ? 5'h0f : 5'h1f);
    // Bit mem dispatch
    exu_result_t bit_mem_result_bt;
    exu_bit_bt u_bit_mem_bt (
        .i_src1_data (mem_operand),
        .i_src2_data ({27'd0, bit_mem_i_index}),
        .i_immediate (32'd0),
        .i_has_imm   (1'b0),
        .o_result    (bit_mem_result_bt)
    );
    exu_result_t bit_mem_result_bts;
    exu_bit_bts u_bit_mem_bts (
        .i_src1_data (mem_operand),
        .i_src2_data ({27'd0, bit_mem_i_index}),
        .i_immediate (32'd0),
        .i_has_imm   (1'b0),
        .o_result    (bit_mem_result_bts)
    );
    exu_result_t bit_mem_result_btr;
    exu_bit_btr u_bit_mem_btr (
        .i_src1_data (mem_operand),
        .i_src2_data ({27'd0, bit_mem_i_index}),
        .i_immediate (32'd0),
        .i_has_imm   (1'b0),
        .o_result    (bit_mem_result_btr)
    );
    exu_result_t bit_mem_result_btc;
    exu_bit_btc u_bit_mem_btc (
        .i_src1_data (mem_operand),
        .i_src2_data ({27'd0, bit_mem_i_index}),
        .i_immediate (32'd0),
        .i_has_imm   (1'b0),
        .o_result    (bit_mem_result_btc)
    );

    always_comb begin
        bit_mem_result = mem_operand;
        bit_mem_cf     = bit_mem_result_bt.cf;
        case (uop_opcode)
            `UOP_BTS: bit_mem_result = bit_mem_result_bts.result;
            `UOP_BTR: bit_mem_result = bit_mem_result_btr.result;
            `UOP_BTC: bit_mem_result = bit_mem_result_btc.result;
            default: ;
        endcase
    end

    // A cache read spanning two dwords returns the assembled operand in low bits.
    logic [31: 0] mem_operand_lane;
    logic [31: 0] load_lane_data;
    exu_result_t movzx_load_result;
    exu_result_t movsx_load_result;
    exu_result_t movbe_result;
    logic [31: 0] nop_result;
    logic [31: 0] load_address;
    logic load_valid;
    logic load_write;
    logic [31: 0] store_address;
    logic store_valid;
    logic store_write;
    logic [31: 0] store_data;
    // Functional block: Extract and align the memory operand from returned bus data according to address and operand size.
    always_comb begin
        if ((mem_size_is_word && mem_hold_addr_r[ 1: 0] == 2'b11) ||
            (mem_size_is_dword)) begin
            mem_operand_lane = i_mem_rdata;
        end else begin
            unique case (mem_hold_addr_r[ 1: 0])
                2'b00:   mem_operand_lane = i_mem_rdata;
                2'b01:   mem_operand_lane = { 8'h0, i_mem_rdata[31: 8]};
                2'b10:   mem_operand_lane = {16'h0, i_mem_rdata[31: 16]};
                default: mem_operand_lane = {24'h0, i_mem_rdata[31: 24]};
            endcase
        end
        unique case (i_uop.uop_mem_size)
            2'b00:   mem_operand = {24'h0, mem_operand_lane[ 7: 0]};
            2'b01:   mem_operand = {16'h0, mem_operand_lane[15: 0]};
            default: mem_operand = mem_operand_lane;
        endcase
    end

    assign load_lane_data = (mem_hold_io_r ||
                             (mem_hold_addr_r[1: 0] == 2'b11 && mem_size_is_word) ||
                             (mem_hold_addr_r[1: 0] != 2'b00 && mem_size_is_dword)) ?
                            i_mem_rdata : i_mem_rdata >> {mem_hold_addr_r[1: 0], 3'b000};
    exu_data_movzx u_movzx_load (
        .i_src1_data (32'd0),
        .i_src2_data (load_lane_data),
        .i_immediate (immediate),
        .i_has_imm   (has_imm),
        .o_result    (movzx_load_result)
    );
    exu_data_movsx u_movsx_load (
        .i_src1_data (32'd0),
        .i_src2_data (load_lane_data),
        .i_immediate (immediate),
        .i_has_imm   (has_imm),
        .o_result    (movsx_load_result)
    );
    exu_data_movbe u_movbe_memory (
        .i_src1_data (load_pending_r ? mem_operand : src3_data),
        .i_mem_size  (i_uop.uop_mem_size),
        .o_result    (movbe_result)
    );
    exu_lsu_load u_load (
        .i_base         (src1_data),
        .i_displacement (displacement),
        .i_pending      (load_pending_r),
        .i_complete     (mem_op_complete_eff),
        .o_address      (load_address),
        .o_valid        (load_valid),
        .o_write        (load_write)
    );
    exu_lsu_store u_store (
        .i_base         (src1_data),
        .i_displacement (displacement),
        .i_data         (src2_data),
        .o_address      (store_address),
        .o_valid        (store_valid),
        .o_write        (store_write),
        .o_data         (store_data)
    );
    exu_misc_nop u_nop (
        .o_result (nop_result)
    );

    // ============================================================
    // Unified ALU operand masking and size-aware flag computation
    // Shared by the dispatcher (register form) and memory completion path:
    // - Byte operations extract [7:0], or [15:8] for *H registers; 16-bit operations extract [15:0]
    // - CF/OF/ZF/SF/PF/AF for ADD/ADC and SUB/SBB/CMP are all computed at the operand width
    // ============================================================
    function automatic logic [31: 0] f_lane_extract (
        input  logic [31: 0] val,
        input  logic [ 1: 0] size,
        input  logic         high
    );
        unique case (size)
            2'b00:   f_lane_extract = {24'h0, high ? val[15: 8] : val[ 7: 0]};
            2'b01:   f_lane_extract = {16'h0, val[15: 0]};
            default: f_lane_extract = val;
        endcase
    endfunction

    logic         alu_mask_en;
    logic [ 1: 0] alu_size;
    logic [ 4: 0] alu_sign_index;
    logic [31: 0] alu_a;
    logic [31: 0] alu_b;
    logic         alu_ci;
    logic [32: 0] alu_sum33;
    logic [32: 0] alu_diff33;
    logic [ 4: 0] alu_low_nibble_sum;
    logic [ 4: 0] alu_low_nibble_diff;
    logic [31: 0] alu_res;
    logic         alu_cf;
    logic         alu_of;
    logic         alu_af;
    logic         alu_zf;
    logic         alu_sf;
    logic         alu_pf;
    logic         alu_is_sub;   // subtract-class operations (SUB/SBB/CMP/DEC/NEG)
    logic         alu_no_flags; // NOT
    logic [31: 0] exchange_a;
    logic [31: 0] exchange_b;
    exu_result_t exchange_add_result;
    exu_result_t exchange_cmp_result;
    logic exchange_add_equal;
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

    assign exchange_mem = mem_access && (uop_opcode == `UOP_XCHG ||
                                         uop_opcode == `UOP_XADD || uop_opcode == `UOP_CMPXCHG);
    assign exchange_mem_source = f_lane_extract(src3_data, alu_size, i_uop.uop_reg_high);

    assign exchange_issue = i_uop_valid && !load_pending_r && !mem_op_complete_eff &&
                            !mem_access && ((uop_opcode == `UOP_XADD) ||
                                            (uop_opcode == `UOP_CMPXCHG)) &&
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

    assign exchange_a = (uop_opcode == `UOP_CMPXCHG) ?
                        f_lane_extract(i_gpr_eax, alu_size, 1'b0) :
                        exchange_mem ? mem_operand :
                        f_lane_extract(src1_data, alu_size, i_uop.uop_rm_high);
    assign exchange_b = (uop_opcode == `UOP_CMPXCHG) ?
                        (exchange_mem ? mem_operand : f_lane_extract(src1_data, alu_size, i_uop.uop_rm_high)) :
                        exchange_mem ? exchange_mem_source :
                        f_lane_extract(src2_data, alu_size, i_uop.uop_reg_high);
    exu_data_xadd_lane u_exchange_add (
        .i_a          (exchange_a),
        .i_b          (exchange_b),
        .i_byte       (mem_size_is_byte),
        .i_word       (mem_size_is_word),
        .i_sign_index (alu_sign_index),
        .o_result     (exchange_add_result),
        .o_equal      (exchange_add_equal)
    );
    exu_data_cmpxchg_lane u_exchange_cmp (
        .i_a          (exchange_a),
        .i_b          (exchange_b),
        .i_byte       (mem_size_is_byte),
        .i_word       (mem_size_is_word),
        .i_sign_index (alu_sign_index),
        .o_result     (exchange_cmp_result),
        .o_equal      (exchange_equal)
    );
    assign exchange_result = (uop_opcode == `UOP_CMPXCHG) ? exchange_cmp_result.result : exchange_add_result.result;
    assign exchange_cf     = (uop_opcode == `UOP_CMPXCHG) ? exchange_cmp_result.cf : exchange_add_result.cf;
    assign exchange_pf     = (uop_opcode == `UOP_CMPXCHG) ? exchange_cmp_result.pf : exchange_add_result.pf;
    assign exchange_af     = (uop_opcode == `UOP_CMPXCHG) ? exchange_cmp_result.af : exchange_add_result.af;
    assign exchange_zf     = (uop_opcode == `UOP_CMPXCHG) ? exchange_cmp_result.zf : exchange_add_result.zf;
    assign exchange_sf     = (uop_opcode == `UOP_CMPXCHG) ? exchange_cmp_result.sf : exchange_add_result.sf;
    assign exchange_of     = (uop_opcode == `UOP_CMPXCHG) ? exchange_cmp_result.of : exchange_add_result.of;

    assign exchange_aux_wb = (exchange_issue &&
                              (((uop_opcode == `UOP_XADD) &&
                                (i_uop.uop_src1_reg != i_uop.uop_src2_reg ||
                                 i_uop.uop_rm_high != i_uop.uop_reg_high)) ||
                               ((uop_opcode == `UOP_CMPXCHG) && !exchange_equal))) ||
                             (i_uop_valid && !load_pending_r && !far_call_pending_r && !mem_access &&
                              uop_is_xchg && !mem_size_is_byte && i_uop.uop_src1_reg != 3'd0 &&
                              i_uop.uop_src1_reg != dest_reg);
    assign exchange_aux_reg = uop_is_xchg ? i_uop.uop_src1_reg :
                              (uop_opcode == `UOP_CMPXCHG) ? 3'd0 : i_uop.uop_src2_reg;
    assign exchange_aux_data = uop_is_xchg ? src2_data :
                               f_lane_extract(src1_data, alu_size, i_uop.uop_rm_high) <<
                               ((mem_size_is_byte && i_uop.uop_reg_high &&
                                 (uop_opcode == `UOP_XADD)) ? 8 : 0);

    assign alu_mask_en = exu_opcode_is_alu(uop_opcode) | (uop_is_mov) |
                         ((uop_is_misc) & (immediate[ 7: 0] == `MISC_SUB_XLAT));
    assign alu_size       = i_uop.uop_mem_size;
    assign alu_sign_index = (mem_size_is_byte) ? 5'd7 : (mem_size_is_word) ? 5'd15 : 5'd31;
    // Memory-form ALU completion cycle: a/b switch to memory operand versus register value; other cycles use register-file data
    logic         alu_done_beat;
    logic         alu_load_dir;
    logic         alu_rmw_load;
    logic [31: 0] alu_mem_val;
    logic [31: 0] alu_reg_val;
    assign alu_done_beat = load_pending_r & i_mem_done & exu_opcode_is_alu(uop_opcode) &
                           mem_access;
    assign alu_load_dir = ~has_imm & immediate[8];
    assign alu_rmw_load = load_pending_r && mem_access && !alu_rmw_store_r &&
                          ((exu_opcode_is_alu(uop_opcode) && !alu_load_dir &&
                            uop_opcode != `UOP_CMP && uop_opcode != `UOP_TEST) ||
                           (bit_mem_access && uop_opcode != `UOP_BT) || exchange_mem);
    assign alu_mem_val = f_lane_extract(mem_operand, alu_size, 1'b0);
    assign alu_reg_val = has_imm ? f_lane_extract(immediate, alu_size, 1'b0) :
                           f_lane_extract(src3_data, alu_size, i_uop.uop_reg_high);
    // Dispatcher (register-form) inputs: src1 = r/m (dest), src2/imm = register field
    assign alu_a = uop_is_neg ? 32'h0000_0000 :
                   alu_done_beat ? (alu_load_dir ? alu_reg_val : alu_mem_val) :
                   f_lane_extract(src1_data, alu_size, i_uop.uop_rm_high);
    assign alu_b = uop_is_neg ? (alu_done_beat ? alu_mem_val :
                                   f_lane_extract(src1_data, alu_size, i_uop.uop_rm_high)) :
                   alu_done_beat ? (alu_load_dir ? alu_mem_val : alu_reg_val) :
                   ((uop_is_neg) ? 32'h0 :
                    (has_imm ? f_lane_extract(immediate, alu_size, 1'b0) :
                     f_lane_extract(src2_data, alu_size, i_uop.uop_reg_high)));
    assign alu_ci     = ((uop_is_adc) || (uop_is_sbb)) && i_cf;
    assign alu_is_sub = (uop_is_sub) | (uop_is_sbb) |
                        (uop_is_cmp) | (uop_is_dec) |
                        (uop_is_neg);
    assign alu_no_flags = (uop_is_not);

    assign alu_sum33           = {1'b0, alu_a} + {1'b0, alu_b} + {32'h0, alu_ci};
    assign alu_diff33          = {1'b0, alu_a} - {1'b0, alu_b} - {32'h0, alu_ci};
    assign alu_low_nibble_sum  = {1'b0, alu_a[ 3: 0]} + {1'b0, alu_b[ 3: 0]} + {4'h0, alu_ci};
    assign alu_low_nibble_diff = {1'b0, alu_a[ 3: 0]} - {1'b0, alu_b[ 3: 0]} - {4'h0, alu_ci};

    // Functional block: Compute the ALU result and status flags for the current uop.
    always_comb begin
        alu_res = 32'd0;
        alu_cf  = 1'b0;
        alu_of  = 1'b0;
        alu_af  = 1'b0;
        alu_zf  = 1'b0;
        alu_sf  = 1'b0;
        alu_pf  = 1'b0;
        if (alu_mask_en) begin
            unique case (uop_opcode)
                `UOP_ADD, `UOP_ADC: begin
                    alu_res = alu_sum33[31: 0];
                    alu_cf  = (mem_size_is_byte) ? alu_sum33[8] :
                              (mem_size_is_word) ? alu_sum33[16] : alu_sum33[32];
                    alu_of  = ((alu_a[alu_sign_index] == alu_b[alu_sign_index]) &
                               (alu_res[alu_sign_index] != alu_a[alu_sign_index]));
                    alu_af  = alu_low_nibble_sum[4];
                end
                `UOP_SUB, `UOP_SBB, `UOP_CMP, `UOP_NEG: begin
                    alu_res = alu_diff33[31: 0];
                    alu_cf  = (mem_size_is_byte) ? alu_diff33[8] :
                              (mem_size_is_word) ? alu_diff33[16] : alu_diff33[32];
                    alu_of  = ((alu_a[alu_sign_index] != alu_b[alu_sign_index]) &
                               (alu_res[alu_sign_index] != alu_a[alu_sign_index]));
                    alu_af  = alu_low_nibble_diff[4];
                end
                `UOP_AND, `UOP_OR, `UOP_XOR, `UOP_TEST: begin
                    alu_res = (uop_is_and) ? (alu_a & alu_b) :
                              (uop_is_or)  ? (alu_a | alu_b) :
                              (uop_is_xor) ? (alu_a ^ alu_b) :
                                                         (alu_a & alu_b);
                    alu_cf = 1'b0;
                    alu_of = 1'b0;
                    alu_af = 1'b0;
                end
                `UOP_INC, `UOP_DEC: begin
                    alu_res = alu_is_sub ? (alu_a - 32'd1) : (alu_a + 32'd1);
                    alu_cf  = i_cf; // INC/DEC do not modify CF
                    alu_of  = alu_is_sub ?
                              ((alu_a[alu_sign_index] == 1'b1) &
                               (alu_res[alu_sign_index] == 1'b0)) :
                              ((alu_a[alu_sign_index] == 1'b0) &
                               (alu_res[alu_sign_index] == 1'b1));
                    alu_af  = alu_is_sub ? (alu_a[ 3: 0] == 4'h0) : (alu_a[ 3: 0] == 4'hF);
                end
                `UOP_NOT: begin
                    alu_res = ~alu_a;
                end
                `UOP_MOV: begin
                    // MOV r/m, r/imm: result = masked source operand (alu_b)
                    alu_res = alu_b;
                end
                default: alu_res = 32'd0;
            endcase
            alu_zf = ((mem_size_is_byte) ? (alu_res[ 7: 0] == 8'h0) :
                      (mem_size_is_word) ? (alu_res[15: 0] == 16'h0) :
                      (alu_res == 32'h0));
            alu_sf = alu_res[alu_sign_index];
            alu_pf = compute_pf(alu_res);
        end
    end
    // Write dispatcher results back by width/lane (*H writeback port takes [15:8])
    logic         alu_dest_high;
    logic [31: 0] alu_disp_result;
    assign alu_dest_high = (mem_size_is_byte) &
                           (mem_access && !exchange_mem ? i_uop.uop_reg_high : i_uop.uop_rm_high);
    assign alu_disp_result = ~alu_mask_en ? 32'd0 :
                             (mem_size_is_byte) ?
                             (alu_dest_high ? {16'h0, alu_res[ 7: 0], 8'h0}
                                            : {24'h0, alu_res[ 7: 0]}) :
                             (mem_size_is_word) ? {16'h0, alu_res[15: 0]} :
                             alu_res;
    // Memory completion-cycle result: place load-direction results in the dest lane; RMW uses low-aligned store data
    logic [31: 0] alu_done_result;
    assign alu_done_result = (mem_size_is_byte) ?
                             ((alu_load_dir & alu_dest_high) ?
                              {16'h0, alu_res[ 7: 0], 8'h0} : {24'h0, alu_res[ 7: 0]}) :
                             (mem_size_is_word) ? {16'h0, alu_res[15: 0]} :
                             alu_res;

    // ============================================================
    // PUSHA/POPA/ENTER stack FSM datapath
    // ============================================================
    assign pusha_size_bytes = (pusha_size_r == 2'b01) ? 32'd2 : 32'd4;
    assign pusha_cur_size   = pusha_active_r ? pusha_size_bytes :
                            ((mem_size_is_word) ? 32'd2 : 32'd4);
    assign pusha_step_count       = pusha_active_r ? {28'h0, pusha_step_r} : 32'd0;
    assign pusha_offset_bytes     = (pusha_step_count + 32'd1) * pusha_cur_size;
    assign pusha_pop_offset_bytes = pusha_step_count * pusha_cur_size;
    assign pusha_push_addr        = f_stack_wrap((pusha_active_r ? pusha_esp_base_r : i_gpr_esp) -
                                          pusha_offset_bytes,
                                          (pusha_active_r ? pusha_size_r :
                                           i_uop.uop_mem_size) == 2'b01);
    assign pusha_pop_addr = f_stack_wrap((pusha_active_r ? pusha_esp_base_r : i_gpr_esp) +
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
            4'd0:    f_pusha_data = i_gpr_eax;
            4'd1:    f_pusha_data = i_gpr_ecx;
            4'd2:    f_pusha_data = i_gpr_edx;
            4'd3:    f_pusha_data = i_gpr_ebx;
            4'd4:    f_pusha_data = pusha_esp_base_r;
            4'd5:    f_pusha_data = i_gpr_ebp;
            4'd6:    f_pusha_data = i_gpr_esi;
            default: f_pusha_data = i_gpr_edi;
        endcase
    endfunction
    assign pusha_push_data = f_pusha_data(pusha_step_r);

    logic         disp_handled;
    exu_dispatch_out_t disp_out;

    logic [63: 0] muldiv_dividend;
    logic [31: 0] muldiv_hi_r;
    logic [31: 0] muldiv_hi_wb;
    logic         muldiv_wb;

    // Byte DIV/MUL use AX only; word uses DX:AX; dword uses EDX:EAX.
    assign muldiv_dividend = (mem_size_is_byte) ?
                             {48'h0, i_gpr_eax[15: 0]} :
                             (mem_size_is_word) ?
                             {32'h0, i_gpr_edx[15: 0], i_gpr_eax[15: 0]} :
                             {i_gpr_edx, i_gpr_eax};

    logic [31: 0] mul_mem_multiplicand;
    exu_result_t mul_mem_result;
    logic [31: 0] mul_mem_high;
    logic          divide_inst;
    logic          divide_error;
    logic [31: 0]  divide_operand;
    logic          shift_high_byte;
    logic          imul_inst;
    logic          imul_accumulator;
    logic          mov_extend_inst;
    logic          muldiv_accumulator;
    logic [31: 0]  imul_left_operand;
    logic [31: 0]  imul_right_operand;
    logic [31: 0]  dispatch_src2_data;
    logic [31: 0]  dispatch_src1_data;
    logic [31: 0]  dispatch_src1_shift;
    logic [31: 0]  divide_src_lane;
    logic [31: 0]  src2_lane_ext;
    logic          muldiv_wb_reg_issue;
    logic          muldiv_wb_mem_done;

    assign mul_mem_multiplicand = f_lane_extract(i_gpr_eax, i_uop.uop_mem_size, 1'b0);
    exu_alu_mul u_mul_mem (
        .i_src1_data   (mul_mem_multiplicand),
        .i_src2_data   (mem_operand),
        .o_result      (mul_mem_result),
        .o_result_high (mul_mem_high)
    );
    assign divide_inst     = (uop_opcode == `UOP_DIV) || (uop_opcode == `UOP_IDIV);
    assign divide_src_lane = f_lane_extract(src1_data, i_uop.uop_mem_size,
                                                 i_uop.uop_rm_high);
    assign divide_operand  = mem_access ? mem_operand : divide_src_lane;
    assign shift_high_byte = exu_opcode_is_shift(uop_opcode) &&
                             (mem_size_is_byte) && i_uop.uop_rm_high;
    assign imul_inst           = (uop_opcode == `UOP_IMUL);
    assign imul_accumulator    = imul_inst && i_uop.uop_eee[5];
    assign mov_extend_inst     = (uop_is_movsx) || (uop_is_movzx);
    assign muldiv_accumulator  = (uop_is_mul) || divide_inst || imul_accumulator;
    assign muldiv_wb_reg_issue = i_uop_valid && !mem_access && !load_pending_r &&
                                 !far_call_pending_r && !mem_op_complete_eff;
    assign muldiv_wb_mem_done = load_pending_r && i_mem_done && mem_access;
    assign muldiv_wb          = muldiv_accumulator && write_gpr &&
                       (muldiv_wb_reg_issue || muldiv_wb_mem_done);
    assign src2_lane_ext = f_lane_extract(src2_data, i_uop.uop_mem_size,
                                               i_uop.uop_rm_high);
    assign imul_left_operand   = mem_access ? (has_imm ? mem_operand : src3_data) : src1_data;
    assign imul_right_operand  = mem_access ? mem_operand : src2_lane_ext;
    assign dispatch_src1_shift = shift_high_byte ? {24'h0, src1_data[15: 8]} : src1_data;
    assign dispatch_src1_data  = alu_mask_en ? alu_a :
                                uop_is_mul ? f_lane_extract(src1_data, i_uop.uop_mem_size, 1'b0) :
                                divide_inst ? divide_operand :
                                imul_inst ? imul_left_operand :
                                dispatch_src1_shift;
    assign dispatch_src2_data = alu_mask_en ? alu_b :
                                uop_is_mul ? src2_lane_ext :
                                imul_inst ? imul_right_operand :
                                mov_extend_inst ? src2_lane_ext : src2_data;

    always_comb begin
        muldiv_hi_wb = muldiv_hi_r;
        if (load_pending_r && i_mem_done && mem_access && uop_is_mul) begin
            unique case (i_uop.uop_mem_size)
                2'b00:   muldiv_hi_wb = 32'h0;
                2'b01:   muldiv_hi_wb = {16'h0, mul_mem_result.result[31: 16]};
                default: muldiv_hi_wb = mul_mem_high;
            endcase
        end
    end

    logic int_exec_i_valid;
    assign int_exec_i_valid = i_uop_valid & ~load_pending_r;
    logic [31: 0] int_exec_i_immediate;
    assign int_exec_i_immediate = alu_mask_en ? f_lane_extract(immediate, alu_size, 1'b0) : immediate;
    logic [ 1: 0] int_exec_i_mem_size;
    assign int_exec_i_mem_size = i_uop.uop_mem_size;
    logic int_exec_i_agu_base;
    assign int_exec_i_agu_base = i_uop.uop_agu_base;
    logic int_exec_i_agu_index;
    assign int_exec_i_agu_index = i_uop.uop_agu_index;
    logic [ 1: 0] int_exec_i_sib_scale;
    assign int_exec_i_sib_scale = i_uop.uop_sib_scale;
    logic int_exec_i_rep;
    assign int_exec_i_rep = i_uop.uop_rep;
    logic int_exec_i_repne;
    assign int_exec_i_repne = i_uop.uop_repne;
    // Dispatcher
    localparam int LP_INT_EXEC_NUM_ENTRIES = 51;

    exu_result_t int_exec_add_r;
    exu_result_t int_exec_sub_r;
    exu_result_t int_exec_and_r;
    exu_result_t int_exec_or_r;
    exu_result_t int_exec_xor_r;
    exu_result_t int_exec_adc_r;
    exu_result_t int_exec_sbb_r;
    exu_result_t int_exec_inc_r;
    exu_result_t int_exec_dec_r;
    exu_result_t int_exec_neg_r;
    exu_result_t int_exec_not_r;
    exu_result_t int_exec_cmp_r;
    exu_result_t int_exec_test_r;
    exu_result_t int_exec_shl_r;
    exu_result_t int_exec_shr_r;
    exu_result_t int_exec_sar_r;
    exu_result_t int_exec_rol_r;
    exu_result_t int_exec_ror_r;
    exu_result_t int_exec_rcl_r;
    exu_result_t int_exec_rcr_r;
    exu_result_t int_exec_shld_r;
    exu_result_t int_exec_shrd_r;
    exu_result_t int_exec_mov_r;
    exu_result_t int_exec_movsx_r;
    exu_result_t int_exec_movzx_r;
    exu_result_t int_exec_lea_r;
    exu_result_t int_exec_xchg_r;
    exu_result_t int_exec_call_r;
    exu_result_t int_exec_ret_r;
    exu_result_t int_exec_push_r;
    exu_result_t int_exec_pop_r;
    exu_result_t int_exec_mul_r;
    exu_result_t int_exec_imul_r;
    exu_result_t int_exec_div_r;
    exu_result_t int_exec_idiv_r;
    exu_result_t int_exec_bswap_r;
    exu_result_t int_exec_cmpxchg_r;
    exu_result_t int_exec_xadd_r;
    exu_result_t int_exec_bt_r;
    exu_result_t int_exec_bts_r;
    exu_result_t int_exec_btr_r;
    exu_result_t int_exec_btc_r;
    exu_result_t int_exec_bsf_r;
    exu_result_t int_exec_bsr_r;
    exu_result_t int_exec_setcc_r;
    exu_result_t int_exec_string_r;
    exu_result_t int_exec_flag_ctrl_r;
    exu_result_t int_exec_misc_r;
    exu_result_t int_exec_nor_r;
    exu_result_t int_exec_cmov_r;
    exu_result_t int_exec_movbe_r;

    logic [31: 0] int_exec_mul_hi_r;
    logic [31: 0] int_exec_imul_hi_r;
    logic [31: 0] int_exec_div_hi_r;
    logic [31: 0] int_exec_idiv_hi_r;
    logic [31: 0] int_exec_mul_src1_data;
    logic [31: 0] int_exec_mul_src2_data;
    logic         int_exec_handled_opcode;
    logic         int_exec_mov_mem_access;
    logic         int_exec_mov_ext_mem_access;
    logic         int_exec_branch_mem_access;
    logic         int_exec_uop_is_mov;
    logic         int_exec_uop_is_xchg;
    logic         int_exec_uop_is_cmov;
    logic         int_exec_uop_is_movbe;
    logic         int_exec_mem_size_is_word;
    logic         int_exec_movbe_mem_access;
    logic         int_exec_cmov_mem_access;

    exu_dispatch_out_t int_exec_entries [0: LP_INT_EXEC_NUM_ENTRIES - 1];
    exu_dispatch_out_t int_exec_mux_out;
    exu_dispatch_out_t int_exec_xchg_entry;
    exu_dispatch_out_t int_exec_branch_entry;
    exu_dispatch_out_t int_exec_call_entry;
    exu_dispatch_out_t int_exec_ret_entry;

    logic [ 5: 0] int_exec_select_idx;
    logic         int_exec_reg_mov_only;
    logic         int_exec_misc_simple;
    logic         int_exec_condition_met;
    logic [31: 0] int_exec_branch_target;
    logic [31: 0] int_exec_call_target;

    assign int_exec_uop_is_mov       = (uop_opcode == `UOP_MOV);
    assign int_exec_uop_is_xchg      = (uop_opcode == `UOP_XCHG);
    assign int_exec_uop_is_cmov      = (uop_opcode == `UOP_CMOV);
    assign int_exec_uop_is_movbe     = (uop_opcode == `UOP_MOVBE);
    assign int_exec_mem_size_is_word = (int_exec_i_mem_size == 2'b01);
    assign int_exec_reg_mov_only     = int_exec_uop_is_mov & ~mem_access;
    assign int_exec_misc_simple      = (uop_opcode == `UOP_MISC) &
                          exu_opcode_is_misc_simple(int_exec_i_immediate[ 7: 0]);
    assign int_exec_branch_target = has_disp ? displacement : dispatch_src1_data;
    // Near CALL: disp = direct target; !has_disp → indirect reg target in src1.
    // (Immediate always holds the return EIP from dec_to_uop.)
    assign int_exec_call_target   = has_disp ? displacement : dispatch_src1_data;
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

    // Functional block: Build a dispatch result for a memory-to-register transfer.
    function automatic exu_dispatch_out_t int_exec_pack_mem_gpr(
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

    exu_alu_add u_int_exec_add (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_add_r)
    );

    exu_alu_sub u_int_exec_sub (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_sub_r)
    );

    exu_alu_and u_int_exec_and (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_and_r)
    );

    exu_alu_or u_int_exec_or (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_or_r)
    );

    exu_alu_xor u_int_exec_xor (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_xor_r)
    );

    exu_alu_adc u_int_exec_adc (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_cf        (i_cf),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_adc_r)
    );

    exu_alu_sbb u_int_exec_sbb (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_cf        (i_cf),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_sbb_r)
    );

    exu_alu_inc u_int_exec_inc (
        .i_src1_data (dispatch_src1_data),
        .i_cf        (i_cf),
        .o_result    (int_exec_inc_r)
    );

    exu_alu_dec u_int_exec_dec (
        .i_src1_data (dispatch_src1_data),
        .i_cf        (i_cf),
        .o_result    (int_exec_dec_r)
    );

    exu_alu_neg u_int_exec_neg (
        .i_src1_data (dispatch_src1_data),
        .o_result    (int_exec_neg_r)
    );

    exu_alu_not u_int_exec_not (
        .i_src1_data (dispatch_src1_data),
        .o_result    (int_exec_not_r)
    );

    exu_alu_cmp u_int_exec_cmp (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_cmp_r)
    );

    exu_alu_test u_int_exec_test (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_test_r)
    );

    exu_shift_shl u_int_exec_shl (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_shl_r)
    );

    exu_shift_shr u_int_exec_shr (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_shr_r)
    );

    exu_shift_sar u_int_exec_sar (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_sar_r)
    );

    exu_shift_rol u_int_exec_rol (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_rol_r)
    );

    exu_shift_ror u_int_exec_ror (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_ror_r)
    );

    exu_shift_rcl u_int_exec_rcl (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_cf        (i_cf),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_rcl_r)
    );

    exu_shift_rcr u_int_exec_rcr (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_cf        (i_cf),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_rcr_r)
    );

    exu_shift_shld u_int_exec_shld (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_ecx       (i_gpr_ecx),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_shld_r)
    );

    exu_shift_shrd u_int_exec_shrd (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_ecx       (i_gpr_ecx),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_shrd_r)
    );

    exu_data_mov u_int_exec_mov (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_mov_r)
    );

    exu_data_movsx u_int_exec_movsx (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_movsx_r)
    );

    exu_data_movzx u_int_exec_movzx (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_movzx_r)
    );

    exu_data_lea u_int_exec_lea (
        .i_src1_data    (dispatch_src1_data),
        .i_src2_data    (dispatch_src2_data),
        .i_displacement (displacement),
        .i_agu_base     (int_exec_i_agu_base),
        .i_agu_index    (int_exec_i_agu_index),
        .i_sib_scale    (int_exec_i_sib_scale),
        .o_result       (int_exec_lea_r)
    );

    exu_data_xchg u_int_exec_xchg (
        .i_src1_data (dispatch_src1_data),
        .o_result    (int_exec_xchg_r)
    );

    exu_stack_call u_int_exec_call (
        .i_src1_data    (dispatch_src1_data),
        .i_src2_data    (dispatch_src2_data),
        .i_immediate    (int_exec_i_immediate),
        .i_displacement (displacement),
        .i_has_imm      (has_imm),
        .i_has_disp     (has_disp),
        .i_mem_size     (int_exec_i_mem_size),
        .o_result       (int_exec_call_r)
    );

    exu_stack_ret u_int_exec_ret (
        .i_src1_data (dispatch_src1_data),
        .o_result    (int_exec_ret_r)
    );

    exu_stack_push u_int_exec_push (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_push_r)
    );

    exu_stack_pop u_int_exec_pop (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_pop_r)
    );

    assign int_exec_mul_src1_data = int_exec_mem_size_is_word ? {16'h0, dispatch_src1_data[15: 0]} : dispatch_src1_data;
    assign int_exec_mul_src2_data = int_exec_mem_size_is_word ? {16'h0, dispatch_src2_data[15: 0]} : dispatch_src2_data;
    exu_alu_mul u_int_exec_mul (
        .i_src1_data   (int_exec_mul_src1_data),
        .i_src2_data   (int_exec_mul_src2_data),
        .o_result      (int_exec_mul_r),
        .o_result_high (int_exec_mul_hi_r)
    );

    exu_alu_imul u_int_exec_imul (
        .i_src1_data   (dispatch_src1_data),
        .i_src2_data   (dispatch_src2_data),
        .i_immediate   (int_exec_i_immediate),
        .i_has_imm     (has_imm),
        .i_mem_size    (int_exec_i_mem_size),
        .o_result      (int_exec_imul_r),
        .o_result_high (int_exec_imul_hi_r)
    );

    logic int_exec_div_error;
    logic int_exec_idiv_error;

    exu_alu_div u_int_exec_div (
        .i_src1_data    (dispatch_src1_data),
        .i_dividend     (muldiv_dividend),
        .i_mem_size     (int_exec_i_mem_size),
        .o_result       (int_exec_div_r),
        .o_result_high  (int_exec_div_hi_r),
        .o_divide_error (int_exec_div_error)
    );

    exu_alu_idiv u_int_exec_idiv (
        .i_src1_data    (dispatch_src1_data),
        .i_dividend     (muldiv_dividend),
        .i_mem_size     (int_exec_i_mem_size),
        .o_result       (int_exec_idiv_r),
        .o_result_high  (int_exec_idiv_hi_r),
        .o_divide_error (int_exec_idiv_error)
    );

    assign divide_error = ((uop_opcode == `UOP_DIV) && int_exec_div_error) ||
                            ((uop_opcode == `UOP_IDIV) && int_exec_idiv_error);

    exu_data_bswap u_int_exec_bswap (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_bswap_r)
    );

    exu_data_cmpxchg u_int_exec_cmpxchg (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_cmpxchg_r)
    );

    exu_data_xadd u_int_exec_xadd (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_xadd_r)
    );

    logic [31: 0] int_exec_bit_index;
    assign int_exec_bit_index = (has_imm ? int_exec_i_immediate : dispatch_src2_data) &
                       ((int_exec_i_mem_size == 2'b01) ? 32'h0000_000f : 32'h0000_001f);

    exu_bit_bt u_int_exec_bt (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_bit_index),
        .i_has_imm   (1'b1),
        .o_result    (int_exec_bt_r)
    );

    exu_bit_bts u_int_exec_bts (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_bit_index),
        .i_has_imm   (1'b1),
        .o_result    (int_exec_bts_r)
    );

    exu_bit_btr u_int_exec_btr (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_bit_index),
        .i_has_imm   (1'b1),
        .o_result    (int_exec_btr_r)
    );

    exu_bit_btc u_int_exec_btc (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_bit_index),
        .i_has_imm   (1'b1),
        .o_result    (int_exec_btc_r)
    );

    exu_bit_bsf u_int_exec_bsf (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_bsf_r)
    );

    exu_bit_bsr u_int_exec_bsr (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_bsr_r)
    );

    exu_data_setcc u_int_exec_setcc (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .i_tttn      (tttn),
        .i_cf        (i_cf),
        .i_pf        (i_pf),
        .i_zf        (i_zf),
        .i_sf        (i_sf),
        .i_of        (i_of),
        .o_result    (int_exec_setcc_r)
    );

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
    exu_result_t flag_exec_result_exu_flag_clc;
    exu_result_t flag_exec_result_exu_flag_stc;
    exu_result_t flag_exec_result_exu_flag_cmc;
    exu_result_t flag_exec_result_exu_flag_cld;
    exu_result_t flag_exec_result_exu_flag_std;
    exu_result_t flag_exec_result_exu_flag_cli;
    exu_result_t flag_exec_result_exu_flag_sti;

    exu_flag_clc u_flag_exec_u_exu_flag_clc (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (flag_exec_result_exu_flag_clc)
    );
    exu_flag_stc u_flag_exec_u_exu_flag_stc (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (flag_exec_result_exu_flag_stc)
    );
    exu_flag_cmc u_flag_exec_u_exu_flag_cmc (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (flag_exec_result_exu_flag_cmc)
    );
    exu_flag_cld u_flag_exec_u_exu_flag_cld (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (flag_exec_result_exu_flag_cld)
    );
    exu_flag_std u_flag_exec_u_exu_flag_std (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (flag_exec_result_exu_flag_std)
    );
    exu_flag_cli u_flag_exec_u_exu_flag_cli (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (flag_exec_result_exu_flag_cli)
    );
    exu_flag_sti u_flag_exec_u_exu_flag_sti (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .i_of     (i_of),
        .o_result (flag_exec_result_exu_flag_sti)
    );

    always_comb begin
        int_exec_flag_ctrl_r = '0;
        int_exec_flag_ctrl_r.cf = i_cf;
        int_exec_flag_ctrl_r.pf = i_pf;
        int_exec_flag_ctrl_r.af = i_af;
        int_exec_flag_ctrl_r.zf = i_zf;
        int_exec_flag_ctrl_r.sf = i_sf;
        int_exec_flag_ctrl_r.of = i_of;
        unique case (int_exec_i_immediate[7: 0])
            8'h01: int_exec_flag_ctrl_r = flag_exec_result_exu_flag_clc;
            8'h02: int_exec_flag_ctrl_r = flag_exec_result_exu_flag_stc;
            8'h03: int_exec_flag_ctrl_r = flag_exec_result_exu_flag_cmc;
            8'h04: int_exec_flag_ctrl_r = flag_exec_result_exu_flag_cld;
            8'h05: int_exec_flag_ctrl_r = flag_exec_result_exu_flag_std;
            8'h06: int_exec_flag_ctrl_r = flag_exec_result_exu_flag_cli;
            8'h07: int_exec_flag_ctrl_r = flag_exec_result_exu_flag_sti;
            default: ;
        endcase
    end

    // Misc
    exu_result_t misc_exec_result_exu_misc_bswap;
    exu_result_t misc_exec_result_exu_misc_cpuid;
    exu_result_t misc_exec_result_exu_misc_cbw;
    exu_result_t misc_exec_result_exu_misc_cwde;
    exu_result_t misc_exec_result_exu_misc_cdq;
    exu_result_t misc_exec_result_exu_misc_aaa;
    exu_result_t misc_exec_result_exu_misc_aas;
    exu_result_t misc_exec_result_exu_misc_daa;
    exu_result_t misc_exec_result_exu_misc_das;
    exu_result_t misc_exec_result_exu_misc_aam;
    exu_result_t misc_exec_result_exu_misc_aad;

    exu_misc_bswap u_misc_exec_u_exu_misc_bswap (
        .i_src1_data (dispatch_src1_data),
        .o_result    (misc_exec_result_exu_misc_bswap)
    );
    exu_misc_cpuid u_misc_exec_u_exu_misc_cpuid (
        .i_cpuid_eax (cpuid_eax),
        .o_result    (misc_exec_result_exu_misc_cpuid)
    );
    exu_misc_cbw u_misc_exec_u_exu_misc_cbw (
        .i_src1_data (dispatch_src1_data),
        .o_result    (misc_exec_result_exu_misc_cbw)
    );
    exu_misc_cwde u_misc_exec_u_exu_misc_cwde (
        .i_src1_data (dispatch_src1_data),
        .o_result    (misc_exec_result_exu_misc_cwde)
    );
    exu_misc_cdq u_misc_exec_u_exu_misc_cdq (
        .i_src1_data (dispatch_src1_data),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (misc_exec_result_exu_misc_cdq)
    );
    exu_misc_aaa u_misc_exec_u_exu_misc_aaa (
        .i_src1_data (dispatch_src1_data),
        .i_af        (i_af),
        .o_result    (misc_exec_result_exu_misc_aaa)
    );
    exu_misc_aas u_misc_exec_u_exu_misc_aas (
        .i_src1_data (dispatch_src1_data),
        .i_af        (i_af),
        .o_result    (misc_exec_result_exu_misc_aas)
    );
    exu_misc_daa u_misc_exec_u_exu_misc_daa (
        .i_src1_data (dispatch_src1_data),
        .i_af        (i_af),
        .i_cf        (i_cf),
        .o_result    (misc_exec_result_exu_misc_daa)
    );
    exu_misc_das u_misc_exec_u_exu_misc_das (
        .i_src1_data (dispatch_src1_data),
        .i_af        (i_af),
        .i_cf        (i_cf),
        .o_result    (misc_exec_result_exu_misc_das)
    );
    exu_misc_aam u_misc_exec_u_exu_misc_aam (
        .i_src1_data (dispatch_src1_data),
        .o_result    (misc_exec_result_exu_misc_aam)
    );
    exu_misc_aad u_misc_exec_u_exu_misc_aad (
        .i_src1_data (dispatch_src1_data),
        .o_result    (misc_exec_result_exu_misc_aad)
    );

    always_comb begin
        int_exec_misc_r = '0;
        unique case (int_exec_i_immediate[7: 0])
            `MISC_SUB_BSWAP: int_exec_misc_r = misc_exec_result_exu_misc_bswap;
            `MISC_SUB_CPUID: int_exec_misc_r = misc_exec_result_exu_misc_cpuid;
            `MISC_SUB_CBW: int_exec_misc_r = misc_exec_result_exu_misc_cbw;
            `MISC_SUB_CWDE: int_exec_misc_r = misc_exec_result_exu_misc_cwde;
            `MISC_SUB_CDQ: int_exec_misc_r = misc_exec_result_exu_misc_cdq;
            `MISC_SUB_AAA: int_exec_misc_r = misc_exec_result_exu_misc_aaa;
            `MISC_SUB_AAS: int_exec_misc_r = misc_exec_result_exu_misc_aas;
            `MISC_SUB_DAA: int_exec_misc_r = misc_exec_result_exu_misc_daa;
            `MISC_SUB_DAS: int_exec_misc_r = misc_exec_result_exu_misc_das;
            `MISC_SUB_AAM: int_exec_misc_r = misc_exec_result_exu_misc_aam;
            `MISC_SUB_AAD: int_exec_misc_r = misc_exec_result_exu_misc_aad;
            default: ;
        endcase
    end

    exu_alu_nor u_int_exec_nor (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (has_imm),
        .o_result    (int_exec_nor_r)
    );

    exu_data_cmov u_int_exec_cmov (
        .i_src1_data (dispatch_src1_data),
        .i_src2_data (dispatch_src2_data),
        .i_tttn      (tttn),
        .i_cf        (i_cf),
        .i_pf        (i_pf),
        .i_zf        (i_zf),
        .i_sf        (i_sf),
        .i_of        (i_of),
        .o_result    (int_exec_cmov_r)
    );

    exu_data_movbe u_int_exec_movbe (
        .i_src1_data (dispatch_src1_data),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_movbe_r)
    );

    // Functional block: Build a dispatch result for carry-rotate, updating only the flags affected by the rotation count.
    function automatic exu_dispatch_out_t int_exec_pack_carry_rotate(input exu_result_t data);
        logic [ 4: 0] masked_count;
        logic [ 4: 0] rotate_count;
        exu_dispatch_out_t dispatch;
        masked_count         = exu_select_count(has_imm, int_exec_i_immediate, dispatch_src2_data);
        rotate_count         = ((uop_opcode == `UOP_ROL) || (uop_opcode == `UOP_ROR)) ?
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

    assign int_exec_entries[ 0] = int_exec_pack_gpr_flags(int_exec_add_r);
    assign int_exec_entries[ 1] = int_exec_pack_gpr_flags(int_exec_sub_r);
    assign int_exec_entries[ 2] = int_exec_pack_gpr_flags(int_exec_and_r);
    assign int_exec_entries[ 3] = int_exec_pack_gpr_flags(int_exec_or_r);
    assign int_exec_entries[ 4] = int_exec_pack_gpr_flags(int_exec_xor_r);
    assign int_exec_entries[ 5] = int_exec_pack_gpr_flags(int_exec_adc_r);
    assign int_exec_entries[ 6] = int_exec_pack_gpr_flags(int_exec_sbb_r);
    assign int_exec_entries[ 7] = int_exec_pack_gpr_flags(int_exec_inc_r);
    assign int_exec_entries[ 8] = int_exec_pack_gpr_flags(int_exec_dec_r);
    assign int_exec_entries[ 9] = int_exec_pack_gpr_flags(int_exec_neg_r);
    assign int_exec_entries[10] = int_exec_pack_gpr_only(int_exec_not_r);
    assign int_exec_entries[11] = int_exec_pack_flags_only(int_exec_cmp_r);
    assign int_exec_entries[12] = int_exec_pack_flags_only(int_exec_test_r);
    assign int_exec_entries[13] = int_exec_pack_gpr_flags(int_exec_shl_r);
    assign int_exec_entries[14] = int_exec_pack_gpr_flags(int_exec_shr_r);
    assign int_exec_entries[15] = int_exec_pack_gpr_flags(int_exec_sar_r);
    assign int_exec_entries[16] = int_exec_pack_carry_rotate(int_exec_rol_r);
    assign int_exec_entries[17] = int_exec_pack_carry_rotate(int_exec_ror_r);
    assign int_exec_entries[18] = int_exec_pack_carry_rotate(int_exec_rcl_r);
    assign int_exec_entries[19] = int_exec_pack_carry_rotate(int_exec_rcr_r);
    assign int_exec_entries[20] = int_exec_pack_gpr_flags(int_exec_shld_r);
    assign int_exec_entries[21] = int_exec_pack_gpr_flags(int_exec_shrd_r);
    assign int_exec_entries[22] = int_exec_pack_gpr_only(int_exec_mov_r);
    assign int_exec_entries[23] = int_exec_pack_gpr_only(int_exec_movsx_r);
    assign int_exec_entries[24] = int_exec_pack_gpr_only(int_exec_movzx_r);
    assign int_exec_entries[25] = int_exec_pack_gpr_only(int_exec_lea_r);
    assign int_exec_entries[26] = int_exec_branch_entry;
    assign int_exec_entries[27] = int_exec_call_entry;
    // Defer RET ESP writeback until pop completes (same hazard as CALL): early
    // write_gpr is often blocked by sticky mem_op_complete after OUT/POP, so ESP
    // never advances; fall-through then walks into panic and low RAM.
    always_comb begin
        int_exec_ret_entry           = int_exec_pack_mem_gpr(int_exec_ret_r);
        int_exec_ret_entry.write_gpr = 1'b0;
        int_exec_ret_entry.write_ip  = 1'b0;
        int_exec_ret_entry.ip_data   = 32'd0;
    end
    assign int_exec_entries[28] = int_exec_ret_entry;
    assign int_exec_entries[29] = int_exec_pack_mem_gpr(int_exec_push_r);
    assign int_exec_entries[30] = int_exec_pack_mem_gpr(int_exec_pop_r);
    assign int_exec_entries[31] = int_exec_pack_gpr_flags(int_exec_mul_r);
    assign int_exec_entries[32] = int_exec_pack_gpr_flags(int_exec_imul_r);
    assign int_exec_entries[33] = int_exec_pack_gpr_only(int_exec_div_r);
    assign int_exec_entries[34] = int_exec_pack_gpr_only(int_exec_idiv_r);
    assign int_exec_entries[35] = int_exec_pack_gpr_only(int_exec_bswap_r);
    assign int_exec_entries[36] = int_exec_pack_gpr_flags(int_exec_cmpxchg_r);
    assign int_exec_entries[37] = int_exec_pack_gpr_flags(int_exec_xadd_r);
    assign int_exec_entries[38] = int_exec_pack_flags_only(int_exec_bt_r);
    assign int_exec_entries[39] = int_exec_pack_gpr_flags(int_exec_bts_r);
    assign int_exec_entries[40] = int_exec_pack_gpr_flags(int_exec_btr_r);
    assign int_exec_entries[41] = int_exec_pack_gpr_flags(int_exec_btc_r);
    assign int_exec_entries[42] = int_exec_pack_gpr_flags(int_exec_bsf_r);
    assign int_exec_entries[43] = int_exec_pack_gpr_flags(int_exec_bsr_r);
    assign int_exec_entries[44] = int_exec_pack_gpr_only(int_exec_setcc_r);
    assign int_exec_entries[45] = int_exec_pack_mem_gpr(int_exec_string_r);
    assign int_exec_entries[46] = int_exec_pack_flags_only(int_exec_flag_ctrl_r);
    assign int_exec_entries[47] = int_exec_pack_gpr_only(int_exec_misc_r);
    assign int_exec_entries[48] = int_exec_pack_gpr_flags(int_exec_nor_r);
    assign int_exec_entries[49] = int_exec_pack_gpr_only(int_exec_cmov_r);
    assign int_exec_entries[50] = int_exec_pack_gpr_only(int_exec_movbe_r);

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
        int_exec_call_entry           = int_exec_pack_mem_gpr(int_exec_call_r);
        int_exec_call_entry.write_gpr = 1'b0;
        int_exec_call_entry.write_ip  = 1'b0;
        int_exec_call_entry.ip_data   = int_exec_call_target;
    end

    assign int_exec_xchg_entry.data        = int_exec_xchg_r;
    assign int_exec_xchg_entry.write_gpr   = 1'b1;
    assign int_exec_xchg_entry.write_flags = 1'b0;
    assign int_exec_xchg_entry.write_ip    = 1'b0;
    assign int_exec_xchg_entry.ip_data     = 32'd0;

    // Functional block: Map the uop opcode to the selector index that chooses the execution result.
    always_comb begin
        int_exec_select_idx = 6'd63;
        unique case (uop_opcode)
            `UOP_ADD:     int_exec_select_idx = 6'd0;
            `UOP_SUB:     int_exec_select_idx = 6'd1;
            `UOP_AND:     int_exec_select_idx = 6'd2;
            `UOP_OR:      int_exec_select_idx = 6'd3;
            `UOP_XOR:     int_exec_select_idx = 6'd4;
            `UOP_ADC:     int_exec_select_idx = 6'd5;
            `UOP_SBB:     int_exec_select_idx = 6'd6;
            `UOP_INC:     int_exec_select_idx = 6'd7;
            `UOP_DEC:     int_exec_select_idx = 6'd8;
            `UOP_NEG:     int_exec_select_idx = 6'd9;
            `UOP_NOT:     int_exec_select_idx = 6'd10;
            `UOP_CMP:     int_exec_select_idx = 6'd11;
            `UOP_TEST:    int_exec_select_idx = 6'd12;
            `UOP_SHL:     int_exec_select_idx = 6'd13;
            `UOP_SHR:     int_exec_select_idx = 6'd14;
            `UOP_SAR:     int_exec_select_idx = 6'd15;
            `UOP_ROL:     int_exec_select_idx = 6'd16;
            `UOP_ROR:     int_exec_select_idx = 6'd17;
            `UOP_RCL:     int_exec_select_idx = 6'd18;
            `UOP_RCR:     int_exec_select_idx = 6'd19;
            `UOP_SHLD:    int_exec_select_idx = 6'd20;
            `UOP_SHRD:    int_exec_select_idx = 6'd21;
            `UOP_MOV:     if (int_exec_reg_mov_only) int_exec_select_idx = 6'd22;
            `UOP_MOVSX:   if (~mem_access) int_exec_select_idx = 6'd23;
            `UOP_MOVZX:   if (~mem_access) int_exec_select_idx = 6'd24;
            `UOP_LEA:     int_exec_select_idx = 6'd25;
            `UOP_BRANCH:  if (~mem_access) int_exec_select_idx = 6'd26;
            `UOP_CALL:    int_exec_select_idx = 6'd27;
            `UOP_RET:     int_exec_select_idx = 6'd28;
            `UOP_PUSH:    int_exec_select_idx = 6'd29;
            `UOP_POP:     int_exec_select_idx = 6'd30;
            `UOP_MUL:     int_exec_select_idx = 6'd31;
            `UOP_IMUL:    int_exec_select_idx = 6'd32;
            `UOP_DIV:     int_exec_select_idx = 6'd33;
            `UOP_IDIV:    int_exec_select_idx = 6'd34;
            `UOP_XADD:    int_exec_select_idx = 6'd37;
            `UOP_CMPXCHG: int_exec_select_idx = 6'd36;
            `UOP_BT:      int_exec_select_idx = 6'd38;
            `UOP_BTS:     int_exec_select_idx = 6'd39;
            `UOP_BTR:     int_exec_select_idx = 6'd40;
            `UOP_BTC:     int_exec_select_idx = 6'd41;
            `UOP_BSF:     int_exec_select_idx = 6'd42;
            `UOP_BSR:     int_exec_select_idx = 6'd43;
            `UOP_SETCC:   int_exec_select_idx = 6'd44;
            `UOP_STRING:  int_exec_select_idx = 6'd45;
            `UOP_FLAG_CTRL: int_exec_select_idx = 6'd46;
            `UOP_MISC:    if (int_exec_misc_simple) begin
                if (int_exec_i_immediate[ 7: 0] == `MISC_SUB_BSWAP) int_exec_select_idx = 6'd35;
                else int_exec_select_idx = 6'd47;
            end
            `UOP_NOR:     int_exec_select_idx = 6'd48;
            `UOP_CMOV:    int_exec_select_idx = 6'd49;
            `UOP_MOVBE:   int_exec_select_idx = 6'd50;
            `UOP_XCHG:    int_exec_select_idx = 6'd63;
            default:      int_exec_select_idx = 6'd63;
        endcase
    end

    always_comb begin
        int_exec_mux_out = '0;
        if (int_exec_select_idx < 6'(LP_INT_EXEC_NUM_ENTRIES))
            int_exec_mux_out = int_exec_entries[int_exec_select_idx];
    end

    assign disp_out = int_exec_uop_is_xchg ? int_exec_xchg_entry : int_exec_mux_out;

    // High half for MUL/IMUL/DIV/IDIV → EDX writeback in EXU.
    always_comb begin
        unique case (uop_opcode)
            `UOP_MUL: begin
                // Byte: AX only (hi unused). Word: DX = product[31:16].
                // Dword: EDX = int_exec_mul_hi_r.
                if (int_exec_i_mem_size == 2'b00)
                    muldiv_hi_r = 32'h0;
                else if (int_exec_mem_size_is_word)
                    muldiv_hi_r = {16'h0, int_exec_mul_r.result[31: 16]};
                else
                    muldiv_hi_r = int_exec_mul_hi_r;
            end
            `UOP_IMUL:   muldiv_hi_r = int_exec_imul_hi_r;
            `UOP_DIV:    muldiv_hi_r = int_exec_div_hi_r;
            `UOP_IDIV:   muldiv_hi_r = int_exec_idiv_hi_r;
            default:     muldiv_hi_r = 32'h0;
        endcase
    end

    assign int_exec_handled_opcode = exu_opcode_dispatched(uop_opcode) |
                            int_exec_misc_simple |
                            int_exec_uop_is_xchg |
                            (uop_opcode == `UOP_NOR) |
                            int_exec_uop_is_cmov |
                            int_exec_uop_is_movbe;
    assign int_exec_mov_mem_access     = int_exec_uop_is_mov & mem_access;
    assign int_exec_mov_ext_mem_access = ((uop_opcode == `UOP_MOVZX) |
                                 (uop_opcode == `UOP_MOVSX)) & mem_access;
    assign int_exec_branch_mem_access = (uop_opcode == `UOP_BRANCH) & mem_access;
    assign int_exec_movbe_mem_access  = int_exec_uop_is_movbe & mem_access;
    assign int_exec_cmov_mem_access   = int_exec_uop_is_cmov & mem_access;
    assign disp_handled               = int_exec_i_valid & int_exec_handled_opcode &
                       ~(int_exec_mov_mem_access | int_exec_mov_ext_mem_access | int_exec_branch_mem_access |
                         int_exec_movbe_mem_access | int_exec_cmov_mem_access);

    assign x87_mem64 = (uop_opcode == `UOP_X87) && mem_access && i_uop.uop_mem_size == 2'b11;
    assign x87_mem80 = x87_mem64 && ((i_uop.uop_eee == `EXE_X87_FLD80) ||
                                    (i_uop.uop_eee == `EXE_X87_FSTP80) ||
                                    (i_uop.uop_immediate[10: 8] == 3'd7 &&
                                     (i_uop.uop_immediate[5: 3] == 3'b100 ||
                                      i_uop.uop_immediate[5: 3] == 3'b110)));
    assign x87_abort_store = (uop_opcode == `UOP_X87) && mem_access && is_store && !fx_env_op &&
                             (x87_stack_fault_unmasked || x87_store_fault_unmasked);
    assign fx_env_op = uop_opcode == `UOP_X87 && mem_access && i_uop.uop_eee == `EXE_X87_ENV &&
                       (i_uop.uop_immediate[10: 8] == 3'd1 || i_uop.uop_immediate[10: 8] == 3'd5) &&
                       (i_uop.uop_immediate[5: 3] == 3'b100 || i_uop.uop_immediate[5: 3] == 3'b110);
    assign fx_op = fx_env_op || (uop_is_misc && ((immediate[7: 0] == `MISC_SUB_FXSAVE) ||
                                                (immediate[7: 0] == `MISC_SUB_FXRSTOR)));
    assign fx_restore = (fx_env_op && i_uop.uop_immediate[5: 3] == 3'b100) ||
                        (uop_is_misc && immediate[7: 0] == `MISC_SUB_FXRSTOR);
    assign fx_done          = fx_active_r && load_pending_r && i_mem_done && fx_beat_r == fx_last_beat_r;
    assign fx_commit        = fx_done && fx_restore_r && !fx_env_r;
    assign fx_env_commit    = fx_done && fx_restore_r && fx_env_r;
    assign fx_env_save_done = fx_done && !fx_restore_r && fx_env_r;
    assign mmx_state_op     = uop_is_mmx;
    assign fx_st[0]         = o_fpu_st0_we ? o_fpu_st0_wdata : i_fpu_st0;
    assign fx_st[1]         = o_fpu_st1_we ? o_fpu_st1_wdata : i_fpu_st1;
    assign fx_st[2]         = o_fpu_st2_we ? o_fpu_st2_wdata : i_fpu_st2;
    assign fx_st[3]         = o_fpu_st3_we ? o_fpu_st3_wdata : i_fpu_st3;
    assign fx_st[4]         = o_fpu_st4_we ? o_fpu_st4_wdata : i_fpu_st4;
    assign fx_st[5]         = o_fpu_st5_we ? o_fpu_st5_wdata : i_fpu_st5;
    assign fx_st[6]         = o_fpu_st6_we ? o_fpu_st6_wdata : i_fpu_st6;
    assign fx_st[7]         = o_fpu_st7_we ? o_fpu_st7_wdata : i_fpu_st7;
    for (genvar k = 0; k < 8; k++) begin : gen_fx_restore_st
        assign fx_restore_st[k] = fx_restore_image[256 + 128 * int'(3'(k - fx_restore_image[29: 27])) +: 80];
    end

    always_comb begin
        fx_save_image = 2304'd0;
        fx_save_image[15: 0] = o_fpu_fcw_we ? o_fpu_fcw_wdata : i_fpu_fcw;
        fx_save_image[31: 16] = o_fpu_fsw_we ? o_fpu_fsw_wdata : i_fpu_fsw;
        fx_save_image[39: 32] = fx_tags_r;
        fx_save_image[58: 48] = fx_fop_r;
        fx_save_image[95: 64] = fx_fip_r;
        fx_save_image[111: 96] = fx_fcs_r;
        fx_save_image[159: 128] = fx_fdp_r;
        fx_save_image[175: 160] = fx_fds_r;
        for (int k = 0; k < 8; k++) begin
            fx_save_image[256 + k * 128 +: 80] =
                fx_st[3'((o_fpu_fsw_we ? o_fpu_fsw_wdata[13: 11] : i_fpu_fsw[13: 11]) + 3'(k))];
        end
        if (fx_env_op)
            fx_save_image = fx_env_save_image;
    end
    always_comb begin
        fx_restore_image = fx_image_r;
        if (fx_done)
            fx_restore_image[fx_beat_r * 32 +: 32] = i_mem_rdata;
    end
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
                    if (x87_fsw_out[13: 11] ==
                        3'((o_fpu_fsw_we ? o_fpu_fsw_wdata[13: 11] : i_fpu_fsw[13: 11]) + 3'd1))
                        fx_tags_next[o_fpu_fsw_we ? o_fpu_fsw_wdata[13: 11] : i_fpu_fsw[13: 11]] = 1'b0;
                    if (x87_fsw_out[13: 11] ==
                        3'((o_fpu_fsw_we ? o_fpu_fsw_wdata[13: 11] : i_fpu_fsw[13: 11]) + 3'd2)) begin
                        fx_tags_next[o_fpu_fsw_we ? o_fpu_fsw_wdata[13: 11] : i_fpu_fsw[13: 11]] = 1'b0;
                        fx_tags_next[3'((o_fpu_fsw_we ? o_fpu_fsw_wdata[13: 11] : i_fpu_fsw[13: 11]) + 3'd1)] = 1'b0;
                    end
                end
            end
        end
        if (mmx_state_op && aux_wr_en)
            fx_tags_next = 8'hff;
        if (uop_opcode == `UOP_EMMS && aux_reg_beat)
            fx_tags_next = fx_tags_next & emms_tag_mask;
        if (fx_commit)
            fx_tags_next = fx_restore_image[39: 32];
        if (fx_env_commit) begin
            for (int k = 0; k < 8; k++)
                fx_tags_next[k] = fx_env_tags[k * 2 +: 2] != 2'b11;
        end
        if (fx_env_save_done && fx_env_full_r)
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
            else if (mmx_state_op && aux_wr_en)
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
    assign trans_opcode = i_uop.uop_immediate[10: 0];
    assign trans_req    = i_uop_valid && uop_opcode == `UOP_X87 && i_uop.uop_eee == `EXE_X87_FNOP &&
                       trans_opcode[10: 4] == 7'h1f &&
                       (trans_opcode[3: 0] <= 4'h3 || trans_opcode[3: 0] == 4'h9 ||
                        trans_opcode[3: 0] == 4'hb || trans_opcode[3: 0] == 4'he ||
                        trans_opcode[3: 0] == 4'hf);
    assign trans_fsw     = o_fpu_fsw_we ? o_fpu_fsw_wdata : i_fpu_fsw;
    assign trans_fcw     = o_fpu_fcw_we ? o_fpu_fcw_wdata : i_fpu_fcw;
    assign trans_phys[0] = o_fpu_st0_we ? o_fpu_st0_wdata : i_fpu_st0;
    assign trans_phys[1] = o_fpu_st1_we ? o_fpu_st1_wdata : i_fpu_st1;
    assign trans_phys[2] = o_fpu_st2_we ? o_fpu_st2_wdata : i_fpu_st2;
    assign trans_phys[3] = o_fpu_st3_we ? o_fpu_st3_wdata : i_fpu_st3;
    assign trans_phys[4] = o_fpu_st4_we ? o_fpu_st4_wdata : i_fpu_st4;
    assign trans_phys[5] = o_fpu_st5_we ? o_fpu_st5_wdata : i_fpu_st5;
    assign trans_phys[6] = o_fpu_st6_we ? o_fpu_st6_wdata : i_fpu_st6;
    assign trans_phys[7] = o_fpu_st7_we ? o_fpu_st7_wdata : i_fpu_st7;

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
    exu_x87_trans_special_t trans_result_f2xm1;
    exu_x87_trans_special_t trans_result_fyl2x;
    exu_x87_trans_special_t trans_result_fptan;
    exu_x87_trans_special_t trans_result_fpatan;
    exu_x87_trans_special_t trans_result_fyl2xp1;
    exu_x87_trans_special_t trans_result_fsincos;
    exu_x87_trans_special_t trans_result_fsin;
    exu_x87_trans_special_t trans_result_fcos;

    exu_x87_f2xm1 u_trans_f2xm1 (
        .i_a       (trans_special_a),
        .i_b       (trans_special_b),
        .i_exp     (trans_special_exp),
        .i_sig     (trans_special_sig),
        .i_round   (trans_special_round),
        .o_special (trans_result_f2xm1)
    );
    exu_x87_fyl2x u_trans_fyl2x (
        .i_a       (trans_special_a),
        .i_b       (trans_special_b),
        .i_exp     (trans_special_exp),
        .i_sig     (trans_special_sig),
        .i_round   (trans_special_round),
        .o_special (trans_result_fyl2x)
    );
    exu_x87_fptan u_trans_fptan (
        .i_a       (trans_special_a),
        .i_b       (trans_special_b),
        .i_exp     (trans_special_exp),
        .i_sig     (trans_special_sig),
        .i_round   (trans_special_round),
        .o_special (trans_result_fptan)
    );
    exu_x87_fpatan u_trans_fpatan (
        .i_a       (trans_special_a),
        .i_b       (trans_special_b),
        .i_exp     (trans_special_exp),
        .i_sig     (trans_special_sig),
        .i_round   (trans_special_round),
        .o_special (trans_result_fpatan)
    );
    exu_x87_fyl2xp1 u_trans_fyl2xp1 (
        .i_a       (trans_special_a),
        .i_b       (trans_special_b),
        .i_exp     (trans_special_exp),
        .i_sig     (trans_special_sig),
        .i_round   (trans_special_round),
        .o_special (trans_result_fyl2xp1)
    );
    exu_x87_fsincos u_trans_fsincos (
        .i_a       (trans_special_a),
        .i_b       (trans_special_b),
        .i_exp     (trans_special_exp),
        .i_sig     (trans_special_sig),
        .i_round   (trans_special_round),
        .o_special (trans_result_fsincos)
    );
    exu_x87_fsin u_trans_fsin (
        .i_a       (trans_special_a),
        .i_b       (trans_special_b),
        .i_exp     (trans_special_exp),
        .i_sig     (trans_special_sig),
        .i_round   (trans_special_round),
        .o_special (trans_result_fsin)
    );
    exu_x87_fcos u_trans_fcos (
        .i_a       (trans_special_a),
        .i_b       (trans_special_b),
        .i_exp     (trans_special_exp),
        .i_sig     (trans_special_sig),
        .i_round   (trans_special_round),
        .o_special (trans_result_fcos)
    );

    always_comb begin
        trans_special          = '0;
        trans_special.special  = 1'b1;
        trans_special.result   = 80'hffff_c000_0000_0000_0000;
        trans_special.aux      = 80'h3fff_8000_0000_0000_0000;
        trans_special.flags[0] = 1'b1;
        case (trans_special_op)
            4'h0: trans_special = trans_result_f2xm1;
            4'h1: trans_special = trans_result_fyl2x;
            4'h2: trans_special = trans_result_fptan;
            4'h3: trans_special = trans_result_fpatan;
            4'h9: trans_special = trans_result_fyl2xp1;
            4'hb: trans_special = trans_result_fsincos;
            4'he: trans_special = trans_result_fsin;
            4'hf: trans_special = trans_result_fcos;
            default: ;
        endcase
    end

    assign x87_valid = i_uop_valid & (uop_opcode == `UOP_X87) & ~fx_env_op & (~trans_req | trans_done) &
                       (mem_access ? (x87_abort_store ? (~load_pending_r & ~mem_op_complete_eff) :
                                      x87_mem64 ? wide_done_now : (load_pending_r & i_mem_done)) :
                        (~load_pending_r & (~aux_wb_done_r | uop_changed)));

    logic [ 5: 0] fpu_exec_i_x87_subop;
    assign fpu_exec_i_x87_subop = i_uop.uop_eee;
    logic [10: 0] fpu_exec_i_x87_opcode;
    assign fpu_exec_i_x87_opcode = i_uop.uop_immediate[10: 0];
    logic [ 2: 0] fpu_exec_i_sti_index;
    assign fpu_exec_i_sti_index = i_uop.uop_src2_reg;
    logic [79: 0] fpu_exec_i_mem_data;
    assign fpu_exec_i_mem_data = x87_mem64 ? wide_rdata_final[79: 0] :
                          mem_size_is_word ? {48'd0, {16{mem_operand[15]}}, mem_operand[15: 0]} :
                                             {48'd0, i_mem_rdata};
    logic fpu_exec_i_integer_mem;
    assign fpu_exec_i_integer_mem = i_uop.uop_immediate[11];
    logic [79: 0] fpu_exec_i_st0;
    assign fpu_exec_i_st0 = o_fpu_st0_we ? o_fpu_st0_wdata : i_fpu_st0;
    logic [79: 0] fpu_exec_i_st1;
    assign fpu_exec_i_st1 = o_fpu_st1_we ? o_fpu_st1_wdata : i_fpu_st1;
    logic [79: 0] fpu_exec_i_st2;
    assign fpu_exec_i_st2 = o_fpu_st2_we ? o_fpu_st2_wdata : i_fpu_st2;
    logic [79: 0] fpu_exec_i_st3;
    assign fpu_exec_i_st3 = o_fpu_st3_we ? o_fpu_st3_wdata : i_fpu_st3;
    logic [79: 0] fpu_exec_i_st4;
    assign fpu_exec_i_st4 = o_fpu_st4_we ? o_fpu_st4_wdata : i_fpu_st4;
    logic [79: 0] fpu_exec_i_st5;
    assign fpu_exec_i_st5 = o_fpu_st5_we ? o_fpu_st5_wdata : i_fpu_st5;
    logic [79: 0] fpu_exec_i_st6;
    assign fpu_exec_i_st6 = o_fpu_st6_we ? o_fpu_st6_wdata : i_fpu_st6;
    logic [79: 0] fpu_exec_i_st7;
    assign fpu_exec_i_st7 = o_fpu_st7_we ? o_fpu_st7_wdata : i_fpu_st7;
    logic [15: 0] fpu_exec_i_fcw;
    assign fpu_exec_i_fcw = o_fpu_fcw_we ? o_fpu_fcw_wdata : i_fpu_fcw;
    logic [15: 0] fpu_exec_i_fsw;
    assign fpu_exec_i_fsw = o_fpu_fsw_we ? o_fpu_fsw_wdata : i_fpu_fsw;
    // X87
    logic         fpu_exec_mem_valid;
    logic         fpu_exec_mem_we;
    logic [79: 0] fpu_exec_mem_wdata;
    logic [ 2: 0] fpu_exec_compare_flags;

    logic fpu_stack_o_stack_push;
    logic fpu_stack_o_stack_pop;
    // X87 core
    logic [79: 0] fpu_stack_st_phys [0: 7];
    logic [79: 0] fpu_stack_st_next  [0: 7];
    logic [ 7: 0] fpu_stack_st_we;
    logic [ 2: 0] fpu_stack_stack_top;
    logic [ 2: 0] fpu_stack_phys_sti;
    logic [79: 0] fpu_stack_st0_val;
    logic [79: 0] fpu_stack_sti_val;
    logic [79: 0] fpu_stack_alu_result;
    logic [79: 0] fpu_stack_ls_result;
    logic [ 5: 0] fpu_stack_alu_exceptions;
    logic         fpu_stack_alu_rounded_up;
    logic [79: 0] fpu_stack_ls_mem_data;
    logic         fpu_stack_ls_mem_we;
    logic [5: 0]  fpu_stack_store_exceptions;
    logic [5: 0]  fpu_stack_load_exceptions;
    logic         fpu_stack_store_rounded_up;
    logic         fpu_stack_result_suppressed;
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
    logic fpu_stack_trans_push;
    logic fpu_stack_trans_pop;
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
    logic [5: 0] fpu_stack_extract_exceptions;

    logic fpu_stack_op_dst_sti;
    logic fpu_stack_op_arith_pop;
    logic fpu_stack_op_load;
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
    logic fpu_stack_stack_overflow;
    logic fpu_stack_stack_fault;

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

    assign fpu_stack_st0_val = fpu_stack_st_phys[fpu_stack_stack_top];
    assign fpu_stack_sti_val = fpu_stack_st_phys[fpu_stack_phys_sti[2: 0]];

    exu_x87_mem_req_t fpu_stack_mem_req;

    // X87 mem dispatch
    exu_x87_mem_req_t fpu_mem_req_req_fld;
    exu_x87_mem_req_t fpu_mem_req_req_fld80;
    exu_x87_mem_req_t fpu_mem_req_req_fild;
    exu_x87_mem_req_t fpu_mem_req_req_fild16;
    exu_x87_mem_req_t fpu_mem_req_req_fbld;
    exu_x87_mem_req_t fpu_mem_req_req_fst;
    exu_x87_mem_req_t fpu_mem_req_req_fstp;
    exu_x87_mem_req_t fpu_mem_req_req_fstp80;
    exu_x87_mem_req_t fpu_mem_req_req_fist;
    exu_x87_mem_req_t fpu_mem_req_req_fistp;
    exu_x87_mem_req_t fpu_mem_req_req_fist16;
    exu_x87_mem_req_t fpu_mem_req_req_fistp16;
    exu_x87_mem_req_t fpu_mem_req_req_fbstp;
    exu_x87_mem_req_t fpu_mem_req_req_fldcw;
    exu_x87_mem_req_t fpu_mem_req_req_fstcw;
    exu_x87_mem_req_t fpu_mem_req_req_fstsw;
    exu_x87_mem_req_t fpu_mem_req_req_finit;
    exu_x87_mem_req_t fpu_mem_req_req_fclex;
    exu_x87_mem_req_t fpu_mem_req_req_fincstp;
    exu_x87_mem_req_t fpu_mem_req_req_fdecstp;
    exu_x87_mem_req_t fpu_mem_req_req_fld_sti;
    exu_x87_mem_req_t fpu_mem_req_req_fwait;
    exu_x87_mem_req_t fpu_mem_req_req_fnop;

    exu_x87_fld u_fpu_mem_req_fld (
        .o_req (fpu_mem_req_req_fld)
    );
    exu_x87_fld80 u_fpu_mem_req_fld80 (
        .o_req (fpu_mem_req_req_fld80)
    );
    exu_x87_fild u_fpu_mem_req_fild (
        .o_req (fpu_mem_req_req_fild)
    );
    exu_x87_fild16 u_fpu_mem_req_fild16 (
        .o_req (fpu_mem_req_req_fild16)
    );
    exu_x87_fbld u_fpu_mem_req_fbld (
        .o_req (fpu_mem_req_req_fbld)
    );
    exu_x87_fst u_fpu_mem_req_fst (
        .o_req (fpu_mem_req_req_fst)
    );
    exu_x87_fstp u_fpu_mem_req_fstp (
        .o_req (fpu_mem_req_req_fstp)
    );
    exu_x87_fstp80 u_fpu_mem_req_fstp80 (
        .o_req (fpu_mem_req_req_fstp80)
    );
    exu_x87_fist u_fpu_mem_req_fist (
        .o_req (fpu_mem_req_req_fist)
    );
    exu_x87_fistp u_fpu_mem_req_fistp (
        .o_req (fpu_mem_req_req_fistp)
    );
    exu_x87_fist16 u_fpu_mem_req_fist16 (
        .o_req (fpu_mem_req_req_fist16)
    );
    exu_x87_fistp16 u_fpu_mem_req_fistp16 (
        .o_req (fpu_mem_req_req_fistp16)
    );
    exu_x87_fbstp u_fpu_mem_req_fbstp (
        .o_req (fpu_mem_req_req_fbstp)
    );
    exu_x87_fldcw u_fpu_mem_req_fldcw (
        .o_req (fpu_mem_req_req_fldcw)
    );
    exu_x87_fstcw u_fpu_mem_req_fstcw (
        .o_req (fpu_mem_req_req_fstcw)
    );
    exu_x87_fstsw u_fpu_mem_req_fstsw (
        .o_req (fpu_mem_req_req_fstsw)
    );
    exu_x87_finit u_fpu_mem_req_finit (
        .o_req (fpu_mem_req_req_finit)
    );
    exu_x87_fclex u_fpu_mem_req_fclex (
        .o_req (fpu_mem_req_req_fclex)
    );
    exu_x87_fincstp u_fpu_mem_req_fincstp (
        .o_req (fpu_mem_req_req_fincstp)
    );
    exu_x87_fdecstp u_fpu_mem_req_fdecstp (
        .o_req (fpu_mem_req_req_fdecstp)
    );
    exu_x87_fld_sti u_fpu_mem_req_fld_sti (
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_mem_req_req_fld_sti)
    );
    exu_x87_fwait u_fpu_mem_req_fwait (
        .o_req (fpu_mem_req_req_fwait)
    );
    exu_x87_fnop u_fpu_mem_req_fnop (
        .o_req (fpu_mem_req_req_fnop)
    );

    always_comb begin
        fpu_stack_mem_req = '0;
        case (fpu_exec_i_x87_subop)
            `EXE_X87_FLD: fpu_stack_mem_req = fpu_mem_req_req_fld;
            `EXE_X87_FLD80: fpu_stack_mem_req = fpu_mem_req_req_fld80;
            `EXE_X87_FILD: fpu_stack_mem_req = fpu_mem_req_req_fild;
            `EXE_X87_FILD16: fpu_stack_mem_req = fpu_mem_req_req_fild16;
            `EXE_X87_FST: fpu_stack_mem_req = fpu_mem_req_req_fst;
            `EXE_X87_FSTP: fpu_stack_mem_req = fpu_mem_req_req_fstp;
            `EXE_X87_FSTP80: fpu_stack_mem_req = fpu_mem_req_req_fstp80;
            `EXE_X87_FIST: fpu_stack_mem_req = fpu_mem_req_req_fist;
            `EXE_X87_FISTP: fpu_stack_mem_req = fpu_mem_req_req_fistp;
            `EXE_X87_FIST16: fpu_stack_mem_req = fpu_mem_req_req_fist16;
            `EXE_X87_FISTP16: fpu_stack_mem_req = fpu_mem_req_req_fistp16;
            `EXE_X87_FLDCW: fpu_stack_mem_req = fpu_mem_req_req_fldcw;
            `EXE_X87_FSTCW: fpu_stack_mem_req = fpu_mem_req_req_fstcw;
            `EXE_X87_FSTSW: fpu_stack_mem_req = fpu_mem_req_req_fstsw;
            `EXE_X87_FINIT: fpu_stack_mem_req = fpu_mem_req_req_finit;
            `EXE_X87_FCLEX: fpu_stack_mem_req = fpu_mem_req_req_fclex;
            `EXE_X87_FINCSTP: fpu_stack_mem_req = fpu_mem_req_req_fincstp;
            `EXE_X87_FDECSTP: fpu_stack_mem_req = fpu_mem_req_req_fdecstp;
            `EXE_X87_FLD_STI: fpu_stack_mem_req = fpu_mem_req_req_fld_sti;
            `EXE_X87_FWAIT: fpu_stack_mem_req = fpu_mem_req_req_fwait;
            `EXE_X87_FNOP: begin
                if (fpu_exec_i_x87_opcode[10: 8] == 3'd7 && fpu_exec_i_x87_opcode[7: 6] != 2'b11 && fpu_exec_i_x87_opcode[5: 3] == 3'b100) fpu_stack_mem_req = fpu_mem_req_req_fbld;
                else if (fpu_exec_i_x87_opcode[10: 8] == 3'd7 && fpu_exec_i_x87_opcode[7: 6] != 2'b11 && fpu_exec_i_x87_opcode[5: 3] == 3'b110) fpu_stack_mem_req = fpu_mem_req_req_fbstp;
                else fpu_stack_mem_req = fpu_mem_req_req_fnop;
            end
            default: ;
        endcase
    end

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
    assign fpu_stack_trans_push = fpu_stack_op_trans && (fpu_exec_i_x87_opcode[3: 0] == 4'h2 || fpu_exec_i_x87_opcode[3: 0] == 4'hb) &&
                        !trans_range;
    assign fpu_stack_trans_pop = fpu_stack_op_trans && (fpu_exec_i_x87_opcode[3: 0] == 4'h1 || fpu_exec_i_x87_opcode[3: 0] == 4'h3 ||
                                    fpu_exec_i_x87_opcode[3: 0] == 4'h9);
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

    assign fpu_stack_extract_exceptions = fpu_stack_op_fxtract ? fpu_stack_fxtract_exceptions : 6'd0;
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
    assign fpu_stack_op_arith_pop    = fpu_stack_arith_req.pop;
    assign fpu_stack_op_dst_sti      = fpu_stack_arith_req.dst_sti;
    assign fpu_stack_op_load         = fpu_stack_mem_req.load;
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
    logic [79: 0] fpu_stack_constant_fld1;
    logic [79: 0] fpu_stack_constant_fldl2t;
    logic [79: 0] fpu_stack_constant_fldl2e;
    logic [79: 0] fpu_stack_constant_fldpi;
    logic [79: 0] fpu_stack_constant_fldlg2;
    logic [79: 0] fpu_stack_constant_fldln2;
    logic [79: 0] fpu_stack_constant_fldz;

    exu_x87_fld1 u_fpu_stack_fld1 (
        .o_value (fpu_stack_constant_fld1)
    );
    exu_x87_fldl2t u_fpu_stack_fldl2t (
        .i_round (fpu_exec_i_fcw[11: 10]),
        .o_value (fpu_stack_constant_fldl2t)
    );
    exu_x87_fldl2e u_fpu_stack_fldl2e (
        .i_round (fpu_exec_i_fcw[11: 10]),
        .o_value (fpu_stack_constant_fldl2e)
    );
    exu_x87_fldpi u_fpu_stack_fldpi (
        .i_round (fpu_exec_i_fcw[11: 10]),
        .o_value (fpu_stack_constant_fldpi)
    );
    exu_x87_fldlg2 u_fpu_stack_fldlg2 (
        .i_round (fpu_exec_i_fcw[11: 10]),
        .o_value (fpu_stack_constant_fldlg2)
    );
    exu_x87_fldln2 u_fpu_stack_fldln2 (
        .i_round (fpu_exec_i_fcw[11: 10]),
        .o_value (fpu_stack_constant_fldln2)
    );
    exu_x87_fldz u_fpu_stack_fldz (
        .o_value (fpu_stack_constant_fldz)
    );

    always_comb begin
        fpu_stack_constant_value = 80'd0;
        case (fpu_exec_i_x87_subop)
            `EXE_X87_FLD1: fpu_stack_constant_value = fpu_stack_constant_fld1;
            `EXE_X87_FLDL2T: fpu_stack_constant_value = fpu_stack_constant_fldl2t;
            `EXE_X87_FLDL2E: fpu_stack_constant_value = fpu_stack_constant_fldl2e;
            `EXE_X87_FLDPI: fpu_stack_constant_value = fpu_stack_constant_fldpi;
            `EXE_X87_FLDLG2: fpu_stack_constant_value = fpu_stack_constant_fldlg2;
            `EXE_X87_FLDLN2: fpu_stack_constant_value = fpu_stack_constant_fldln2;
            `EXE_X87_FLDZ: fpu_stack_constant_value = fpu_stack_constant_fldz;
            default: ;
        endcase
    end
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

    logic [79: 0] fpu_stack_exchange_st0;
    logic [79: 0] fpu_stack_exchange_sti;

    exu_x87_fxch u_fpu_stack_fxch (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_st0 (fpu_stack_exchange_st0),
        .o_sti (fpu_stack_exchange_sti)
    );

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
    assign fpu_stack_stack_overflow = fpu_stack_stack_push && fx_tags_r[3'(fpu_stack_stack_top - 3'd1)];
    assign fpu_stack_stack_fault    = fpu_stack_stack_overflow || (fpu_stack_stack_need_st0 && !fx_tags_r[fpu_stack_stack_top]) ||
                         (fpu_stack_stack_need_sti && !fx_tags_r[fpu_stack_phys_sti]) ||
                         ((fpu_stack_op_fprem || fpu_stack_op_fprem1 || fpu_stack_op_fscale || fpu_stack_trans_pop) && !fx_tags_r[3'(fpu_stack_stack_top + 3'd1)]);
    exu_x87_compare_req_t fpu_stack_compare_req;

    // X87 compare dispatch
    exu_x87_compare_req_t fpu_compare_req_req_fcom;
    exu_x87_compare_req_t fpu_compare_req_req_fcomp;
    exu_x87_compare_req_t fpu_compare_req_req_fcompp;
    exu_x87_compare_req_t fpu_compare_req_req_fucom;
    exu_x87_compare_req_t fpu_compare_req_req_fucomp;
    exu_x87_compare_req_t fpu_compare_req_req_fucompp;
    exu_x87_compare_req_t fpu_compare_req_req_fcomi;
    exu_x87_compare_req_t fpu_compare_req_req_fcomip;
    exu_x87_compare_req_t fpu_compare_req_req_fucomi;
    exu_x87_compare_req_t fpu_compare_req_req_fucomip;
    exu_x87_compare_req_t fpu_compare_req_req_ftst;

    exu_x87_fcom u_fpu_compare_req_fcom (
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_compare_req_req_fcom)
    );
    exu_x87_fcomp u_fpu_compare_req_fcomp (
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_compare_req_req_fcomp)
    );
    exu_x87_fcompp u_fpu_compare_req_fcompp (
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_compare_req_req_fcompp)
    );
    exu_x87_fucom u_fpu_compare_req_fucom (
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_compare_req_req_fucom)
    );
    exu_x87_fucomp u_fpu_compare_req_fucomp (
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_compare_req_req_fucomp)
    );
    exu_x87_fucompp u_fpu_compare_req_fucompp (
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_compare_req_req_fucompp)
    );
    exu_x87_fcomi u_fpu_compare_req_fcomi (
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_compare_req_req_fcomi)
    );
    exu_x87_fcomip u_fpu_compare_req_fcomip (
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_compare_req_req_fcomip)
    );
    exu_x87_fucomi u_fpu_compare_req_fucomi (
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_compare_req_req_fucomi)
    );
    exu_x87_fucomip u_fpu_compare_req_fucomip (
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_compare_req_req_fucomip)
    );
    exu_x87_ftst u_fpu_compare_req_ftst (
        .o_req (fpu_compare_req_req_ftst)
    );

    always_comb begin
        fpu_stack_compare_req = '0;
        case (fpu_exec_i_x87_subop)
            `EXE_X87_FCOM: fpu_stack_compare_req = fpu_compare_req_req_fcom;
            `EXE_X87_FCOMP: fpu_stack_compare_req = fpu_compare_req_req_fcomp;
            `EXE_X87_FCOMPP: fpu_stack_compare_req = fpu_compare_req_req_fcompp;
            `EXE_X87_FUCOM: fpu_stack_compare_req = fpu_compare_req_req_fucom;
            `EXE_X87_FUCOMP: fpu_stack_compare_req = fpu_compare_req_req_fucomp;
            `EXE_X87_FUCOMPP: fpu_stack_compare_req = fpu_compare_req_req_fucompp;
            `EXE_X87_FCOMI: fpu_stack_compare_req = fpu_compare_req_req_fcomi;
            `EXE_X87_FCOMIP: fpu_stack_compare_req = fpu_compare_req_req_fcomip;
            `EXE_X87_FUCOMI: fpu_stack_compare_req = fpu_compare_req_req_fucomi;
            `EXE_X87_FUCOMIP: fpu_stack_compare_req = fpu_compare_req_req_fucomip;
            `EXE_X87_FTST: fpu_stack_compare_req = fpu_compare_req_req_ftst;
            default: ;
        endcase
    end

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

    logic               [79: 0] fpu_arith_req_i_st1;
    assign fpu_arith_req_i_st1 = fpu_stack_st_phys[3'(fpu_stack_stack_top + 3'd1)];
    // X87 arith dispatch
    exu_x87_arith_req_t fpu_arith_req_req_fadd;
    exu_x87_arith_req_t fpu_arith_req_req_fadd_sti;
    exu_x87_arith_req_t fpu_arith_req_req_faddp;
    exu_x87_arith_req_t fpu_arith_req_req_fsub;
    exu_x87_arith_req_t fpu_arith_req_req_fsubr;
    exu_x87_arith_req_t fpu_arith_req_req_fsub_sti;
    exu_x87_arith_req_t fpu_arith_req_req_fsubr_sti;
    exu_x87_arith_req_t fpu_arith_req_req_fsubp;
    exu_x87_arith_req_t fpu_arith_req_req_fsubrp;
    exu_x87_arith_req_t fpu_arith_req_req_fmul;
    exu_x87_arith_req_t fpu_arith_req_req_fmul_sti;
    exu_x87_arith_req_t fpu_arith_req_req_fmulp;
    exu_x87_arith_req_t fpu_arith_req_req_fdiv;
    exu_x87_arith_req_t fpu_arith_req_req_fdivr;
    exu_x87_arith_req_t fpu_arith_req_req_fdiv_sti;
    exu_x87_arith_req_t fpu_arith_req_req_fdivr_sti;
    exu_x87_arith_req_t fpu_arith_req_req_fdivp;
    exu_x87_arith_req_t fpu_arith_req_req_fdivrp;
    exu_x87_arith_req_t fpu_arith_req_req_fsqrt;
    exu_x87_arith_req_t fpu_arith_req_req_frndint;
    exu_x87_arith_req_t fpu_arith_req_req_fprem;
    exu_x87_arith_req_t fpu_arith_req_req_fprem1;
    exu_x87_arith_req_t fpu_arith_req_req_fscale;

    exu_x87_fadd u_fpu_arith_req_fadd (
        .i_st0        (fpu_stack_st0_val),
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_arith_req_req_fadd)
    );
    exu_x87_fadd_sti u_fpu_arith_req_fadd_sti (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_fadd_sti)
    );
    exu_x87_faddp u_fpu_arith_req_faddp (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_faddp)
    );
    exu_x87_fsub u_fpu_arith_req_fsub (
        .i_st0        (fpu_stack_st0_val),
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_arith_req_req_fsub)
    );
    exu_x87_fsubr u_fpu_arith_req_fsubr (
        .i_st0        (fpu_stack_st0_val),
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_arith_req_req_fsubr)
    );
    exu_x87_fsub_sti u_fpu_arith_req_fsub_sti (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_fsub_sti)
    );
    exu_x87_fsubr_sti u_fpu_arith_req_fsubr_sti (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_fsubr_sti)
    );
    exu_x87_fsubp u_fpu_arith_req_fsubp (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_fsubp)
    );
    exu_x87_fsubrp u_fpu_arith_req_fsubrp (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_fsubrp)
    );
    exu_x87_fmul u_fpu_arith_req_fmul (
        .i_st0        (fpu_stack_st0_val),
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_arith_req_req_fmul)
    );
    exu_x87_fmul_sti u_fpu_arith_req_fmul_sti (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_fmul_sti)
    );
    exu_x87_fmulp u_fpu_arith_req_fmulp (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_fmulp)
    );
    exu_x87_fdiv u_fpu_arith_req_fdiv (
        .i_st0        (fpu_stack_st0_val),
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_arith_req_req_fdiv)
    );
    exu_x87_fdivr u_fpu_arith_req_fdivr (
        .i_st0        (fpu_stack_st0_val),
        .i_sti        (fpu_stack_sti_val),
        .i_mem        (fpu_stack_ls_result),
        .i_mem_access (mem_access),
        .o_req        (fpu_arith_req_req_fdivr)
    );
    exu_x87_fdiv_sti u_fpu_arith_req_fdiv_sti (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_fdiv_sti)
    );
    exu_x87_fdivr_sti u_fpu_arith_req_fdivr_sti (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_fdivr_sti)
    );
    exu_x87_fdivp u_fpu_arith_req_fdivp (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_fdivp)
    );
    exu_x87_fdivrp u_fpu_arith_req_fdivrp (
        .i_st0 (fpu_stack_st0_val),
        .i_sti (fpu_stack_sti_val),
        .o_req (fpu_arith_req_req_fdivrp)
    );
    exu_x87_fsqrt u_fpu_arith_req_fsqrt (
        .i_st0 (fpu_stack_st0_val),
        .o_req (fpu_arith_req_req_fsqrt)
    );
    exu_x87_frndint u_fpu_arith_req_frndint (
        .i_st0 (fpu_stack_st0_val),
        .o_req (fpu_arith_req_req_frndint)
    );
    exu_x87_fprem u_fpu_arith_req_fprem (
        .i_st0 (fpu_stack_st0_val),
        .i_st1 (fpu_arith_req_i_st1),
        .o_req (fpu_arith_req_req_fprem)
    );
    exu_x87_fprem1 u_fpu_arith_req_fprem1 (
        .i_st0 (fpu_stack_st0_val),
        .i_st1 (fpu_arith_req_i_st1),
        .o_req (fpu_arith_req_req_fprem1)
    );
    exu_x87_fscale u_fpu_arith_req_fscale (
        .i_st0 (fpu_stack_st0_val),
        .i_st1 (fpu_arith_req_i_st1),
        .o_req (fpu_arith_req_req_fscale)
    );

    always_comb begin
        fpu_stack_arith_req = '0;
        case (fpu_exec_i_x87_subop)
            `EXE_X87_FADD: fpu_stack_arith_req = fpu_arith_req_req_fadd;
            `EXE_X87_FADD_STI: fpu_stack_arith_req = fpu_arith_req_req_fadd_sti;
            `EXE_X87_FADDP: fpu_stack_arith_req = fpu_arith_req_req_faddp;
            `EXE_X87_FSUB: fpu_stack_arith_req = fpu_arith_req_req_fsub;
            `EXE_X87_FSUBR: fpu_stack_arith_req = fpu_arith_req_req_fsubr;
            `EXE_X87_FSUB_STI: fpu_stack_arith_req = fpu_arith_req_req_fsub_sti;
            `EXE_X87_FSUBR_STI: fpu_stack_arith_req = fpu_arith_req_req_fsubr_sti;
            `EXE_X87_FSUBP: fpu_stack_arith_req = fpu_arith_req_req_fsubp;
            `EXE_X87_FSUBRP: fpu_stack_arith_req = fpu_arith_req_req_fsubrp;
            `EXE_X87_FMUL: fpu_stack_arith_req = fpu_arith_req_req_fmul;
            `EXE_X87_FMUL_STI: fpu_stack_arith_req = fpu_arith_req_req_fmul_sti;
            `EXE_X87_FMULP: fpu_stack_arith_req = fpu_arith_req_req_fmulp;
            `EXE_X87_FDIV: fpu_stack_arith_req = fpu_arith_req_req_fdiv;
            `EXE_X87_FDIVR: fpu_stack_arith_req = fpu_arith_req_req_fdivr;
            `EXE_X87_FDIV_STI: fpu_stack_arith_req = fpu_arith_req_req_fdiv_sti;
            `EXE_X87_FDIVR_STI: fpu_stack_arith_req = fpu_arith_req_req_fdivr_sti;
            `EXE_X87_FDIVP: fpu_stack_arith_req = fpu_arith_req_req_fdivp;
            `EXE_X87_FDIVRP: fpu_stack_arith_req = fpu_arith_req_req_fdivrp;
            `EXE_X87_FSQRT: fpu_stack_arith_req = fpu_arith_req_req_fsqrt;
            `EXE_X87_FRNDINT: fpu_stack_arith_req = fpu_arith_req_req_frndint;
            `EXE_X87_FNOP: begin
                if (fpu_exec_i_x87_opcode == 11'h1f8) fpu_stack_arith_req = fpu_arith_req_req_fprem;
                else if (fpu_exec_i_x87_opcode == 11'h1f5) fpu_stack_arith_req = fpu_arith_req_req_fprem1;
                else if (fpu_exec_i_x87_opcode == 11'h1fd) fpu_stack_arith_req = fpu_arith_req_req_fscale;
            end
            default: ;
        endcase
    end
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

    always_comb begin
        fpu_stack_operation_exceptions = fpu_stack_alu_exceptions | fpu_stack_compare_exceptions | fpu_stack_store_exceptions | fpu_stack_load_exceptions | fpu_stack_extract_exceptions;
        if (fpu_stack_op_trans)
            fpu_stack_operation_exceptions = fpu_stack_operation_exceptions | trans_exceptions;
        if (|(fpu_stack_store_exceptions[4: 0] & ~fpu_exec_i_fcw[4: 0]))
            fpu_stack_operation_exceptions[5] = 1'b0;
    end
    assign fpu_stack_result_suppressed = |(fpu_stack_operation_exceptions & ~fpu_exec_i_fcw[5: 0] & 6'h07) ||
                               |(fpu_stack_store_exceptions & ~fpu_exec_i_fcw[5: 0] & 6'h18) ||
                               (fpu_stack_stack_fault && !fpu_exec_i_fcw[0]);

    // Functional block: x87 core FSM: update stack registers and status/control words, and raise FPU exceptions.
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
                if (fpu_exec_i_x87_opcode[3: 0] == 4'h2 || fpu_exec_i_x87_opcode[3: 0] == 4'hb ||
                    fpu_exec_i_x87_opcode[3: 0] == 4'he || fpu_exec_i_x87_opcode[3: 0] == 4'hf)
                    fpu_stack_fsw_next[10] = trans_range;
                x87_fsw_we = 1'b1;
            end
            if (fpu_stack_op_add || fpu_stack_op_sub || fpu_stack_op_mul || fpu_stack_op_div || fpu_stack_op_sqrt || fpu_stack_op_round || fpu_stack_op_fscale) begin
                fpu_stack_fsw_next[9] = fpu_stack_alu_rounded_up;
                x87_fsw_we = 1'b1;
            end
            if (fpu_stack_op_fprem || fpu_stack_op_fprem1) begin
                {fpu_stack_fsw_next[14], fpu_stack_fsw_next[10], fpu_stack_fsw_next[9], fpu_stack_fsw_next[8]} = fpu_stack_remainder_cc;
                x87_fsw_we = 1'b1;
            end
            if (fpu_stack_op_store && mem_access) begin
                fpu_stack_fsw_next[9] = fpu_stack_store_rounded_up && !fpu_stack_result_suppressed;
                x87_fsw_we = 1'b1;
            end
            o_fpu_exception = |(fpu_stack_operation_exceptions & ~fpu_exec_i_fcw[5: 0]);
            if (|fpu_stack_operation_exceptions) begin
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
            end else if (fpu_stack_op_trans && !trans_range && !fpu_stack_result_suppressed) begin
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
            end else if (fpu_stack_op_fxtract && !fpu_stack_result_suppressed) begin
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
            end else if (fpu_stack_op_fcmov && !fpu_stack_result_suppressed) begin
                if (fpu_stack_move_condition) begin
                    fpu_stack_st_next[fpu_stack_stack_top] = fpu_stack_sti_val;
                    fpu_stack_st_we[fpu_stack_stack_top] = 1'b1;
                end
            end else if (fpu_stack_op_fxch) begin
                fpu_stack_st_next[fpu_stack_stack_top]       = fpu_stack_exchange_st0;
                fpu_stack_st_next[fpu_stack_phys_sti[2: 0]]  = fpu_stack_exchange_sti;
                fpu_stack_st_we[fpu_stack_stack_top]         = 1'b1;
                fpu_stack_st_we[fpu_stack_phys_sti[2: 0]]    = 1'b1;
            end else if (fpu_stack_op_compare && !fpu_stack_result_suppressed) begin
                fpu_stack_fsw_next[9]  = 1'b0;
                if (!fpu_stack_compare_eflags) begin
                    fpu_stack_fsw_next[14] = fpu_stack_compare_unordered || fpu_stack_compare_equal;
                    fpu_stack_fsw_next[10] = fpu_stack_compare_unordered;
                    fpu_stack_fsw_next[8]  = fpu_stack_compare_unordered || (!fpu_stack_compare_equal && fpu_stack_compare_less);
                end
                x87_fsw_we     = 1'b1;
            end else if (fpu_exec_i_x87_subop == `EXE_X87_FCHS || fpu_exec_i_x87_subop == `EXE_X87_FABS) begin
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
            end else if (fpu_stack_op_load && !fpu_stack_result_suppressed) begin
                fpu_stack_st_next[3'(fpu_stack_stack_top - 3'd1)] = fpu_stack_ls_result;
                fpu_stack_st_we[3'(fpu_stack_stack_top - 3'd1)] = 1'b1;
            end else if (fpu_stack_op_store && !mem_access) begin
                fpu_stack_st_next[fpu_stack_phys_sti] = fpu_stack_st0_val;
                fpu_stack_st_we[fpu_stack_phys_sti] = 1'b1;
            end else if ((fpu_stack_op_add || fpu_stack_op_sub || fpu_stack_op_mul || fpu_stack_op_div || fpu_stack_op_sqrt || fpu_stack_op_round ||
                          fpu_stack_op_fprem || fpu_stack_op_fprem1 || fpu_stack_op_fscale) && !fpu_stack_result_suppressed) begin
                fpu_stack_st_next[fpu_stack_op_dst_sti ? fpu_stack_phys_sti : fpu_stack_stack_top] = fpu_stack_alu_result;
                fpu_stack_st_we[fpu_stack_op_dst_sti ? fpu_stack_phys_sti : fpu_stack_stack_top]   = 1'b1;
            end

            if (fpu_stack_mem_req.inc_top || fpu_stack_mem_req.dec_top) begin
                fpu_stack_top_next = fpu_stack_mem_req.inc_top ? fpu_stack_stack_top + 3'd1 : fpu_stack_stack_top - 3'd1;
                fpu_stack_fsw_next[13: 11] = fpu_stack_top_next;
                fpu_stack_fsw_next[9]      = 1'b0;
                x87_fsw_we         = 1'b1;
            end else if (fpu_stack_stack_push && !fpu_stack_result_suppressed) begin
                fpu_stack_top_next = fpu_stack_stack_top - 3'd1;
                fpu_stack_fsw_next[13: 11] = fpu_stack_top_next;
                x87_fsw_we = 1'b1;
            end else if ((fpu_exec_i_x87_subop == `EXE_X87_FCOMPP || fpu_exec_i_x87_subop == `EXE_X87_FUCOMPP) &&
                         !fpu_stack_result_suppressed) begin
                fpu_stack_top_next         = fpu_stack_stack_top + 3'd2;
                fpu_stack_fsw_next[13: 11] = fpu_stack_top_next;
                x87_fsw_we         = 1'b1;
            end else if ((fpu_stack_op_fstp || fpu_stack_op_arith_pop || fpu_stack_trans_pop || fpu_exec_i_x87_subop == `EXE_X87_FCOMP ||
                          fpu_exec_i_x87_subop == `EXE_X87_FUCOMP || fpu_exec_i_x87_subop == `EXE_X87_FCOMIP ||
                          fpu_exec_i_x87_subop == `EXE_X87_FUCOMIP) &&
                         !fpu_stack_result_suppressed) begin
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
                    if ((fpu_stack_op_fxtract || fpu_stack_trans_push) && !fpu_stack_stack_overflow) begin
                        fpu_stack_st_next[fpu_stack_stack_top] = 80'hffff_c000_0000_0000_0000;
                        fpu_stack_st_we[fpu_stack_stack_top] = 1'b1;
                    end
                end else begin
                    if (fpu_stack_op_compare && !fpu_stack_compare_eflags) begin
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
                    end else if (fpu_stack_op_trans || fpu_stack_op_add || fpu_stack_op_sub || fpu_stack_op_mul || fpu_stack_op_div || fpu_stack_op_sqrt || fpu_stack_op_round || fpu_stack_op_fcmov ||
                                 fpu_stack_op_fprem || fpu_stack_op_fprem1 || fpu_stack_op_fscale ||
                                 (fpu_stack_op_store && !mem_access) ||
                                 fpu_exec_i_x87_subop == `EXE_X87_FCHS || fpu_exec_i_x87_subop == `EXE_X87_FABS) begin
                        fpu_stack_st_next[(fpu_stack_op_dst_sti || (fpu_stack_op_store && !mem_access)) ? fpu_stack_phys_sti : fpu_stack_stack_top] =
                            80'hffff_c000_0000_0000_0000;
                        fpu_stack_st_we[(fpu_stack_op_dst_sti || (fpu_stack_op_store && !mem_access)) ? fpu_stack_phys_sti : fpu_stack_stack_top] = 1'b1;
                    end
                    if (fpu_stack_stack_pop)
                        fpu_stack_fsw_next[13: 11] = fpu_stack_stack_top + 3'd1;
                    if (fpu_exec_i_x87_subop == `EXE_X87_FCOMPP || fpu_exec_i_x87_subop == `EXE_X87_FUCOMPP)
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
    assign x87_fcw_out              = fpu_stack_fcw_next;
    assign x87_compare_flags_we     = x87_valid && fpu_stack_compare_eflags && !fpu_stack_result_suppressed;
    assign x87_stack_fault_unmasked = fpu_stack_stack_fault && !fpu_exec_i_fcw[0];
    assign x87_store_fault_unmasked = |(fpu_stack_store_exceptions & ~fpu_exec_i_fcw[5: 0] & 6'h1f);
    assign fpu_exec_compare_flags   = {fpu_stack_stack_fault || fpu_stack_compare_unordered || fpu_stack_compare_equal,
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
        if (fpu_stack_op_fstcw)
            fpu_exec_mem_wdata = {64'h0, fpu_exec_i_fcw};
        else if (fpu_stack_op_fstsw)
            fpu_exec_mem_wdata = {64'h0, fpu_exec_i_fsw};
        else
            fpu_exec_mem_wdata = fpu_stack_ls_mem_data;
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
    assign x87_mem_wdata_hi            = fpu_exec_mem_wdata[79: 32];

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

    // Functional block: Register FPU stack and control-word write strobes with their data for the writeback stage.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            o_fpu_st0_we    <= 1'b0;
            o_fpu_st1_we    <= 1'b0;
            o_fpu_st2_we    <= 1'b0;
            o_fpu_st3_we    <= 1'b0;
            o_fpu_st4_we    <= 1'b0;
            o_fpu_st5_we    <= 1'b0;
            o_fpu_st6_we    <= 1'b0;
            o_fpu_st7_we    <= 1'b0;
            o_fpu_fsw_we    <= 1'b0;
            o_fpu_fcw_we    <= 1'b0;
            o_fpu_st0_wdata <= 80'h0;
            o_fpu_st1_wdata <= 80'h0;
            o_fpu_st2_wdata <= 80'h0;
            o_fpu_st3_wdata <= 80'h0;
            o_fpu_st4_wdata <= 80'h0;
            o_fpu_st5_wdata <= 80'h0;
            o_fpu_st6_wdata <= 80'h0;
            o_fpu_st7_wdata <= 80'h0;
            o_fpu_fsw_wdata <= 16'h0;
            o_fpu_fcw_wdata <= 16'h0;
        end else begin
            o_fpu_st0_we    <= fpu_st_we_comb[0];
            o_fpu_st1_we    <= fpu_st_we_comb[1];
            o_fpu_st2_we    <= fpu_st_we_comb[2];
            o_fpu_st3_we    <= fpu_st_we_comb[3];
            o_fpu_st4_we    <= fpu_st_we_comb[4];
            o_fpu_st5_we    <= fpu_st_we_comb[5];
            o_fpu_st6_we    <= fpu_st_we_comb[6];
            o_fpu_st7_we    <= fpu_st_we_comb[7];
            o_fpu_fsw_we    <= x87_fsw_we;
            o_fpu_fcw_we    <= x87_fcw_we;
            o_fpu_st0_wdata <= fpu_st_wdata_comb[0];
            o_fpu_st1_wdata <= fpu_st_wdata_comb[1];
            o_fpu_st2_wdata <= fpu_st_wdata_comb[2];
            o_fpu_st3_wdata <= fpu_st_wdata_comb[3];
            o_fpu_st4_wdata <= fpu_st_wdata_comb[4];
            o_fpu_st5_wdata <= fpu_st_wdata_comb[5];
            o_fpu_st6_wdata <= fpu_st_wdata_comb[6];
            o_fpu_st7_wdata <= fpu_st_wdata_comb[7];
            o_fpu_fsw_wdata <= x87_fsw_out;
            o_fpu_fcw_wdata <= x87_fcw_out;
            if (mmx_state_op && aux_wr_en) begin
                o_fpu_fsw_we <= 1'b1;
                o_fpu_fsw_wdata <= {(o_fpu_fsw_we ? o_fpu_fsw_wdata[15: 14] : i_fpu_fsw[15: 14]),
                                     3'd0, (o_fpu_fsw_we ? o_fpu_fsw_wdata[10: 0] : i_fpu_fsw[10: 0])};
            end
            if (fx_commit) begin
                o_fpu_st0_we    <= 1'b1;
                o_fpu_st1_we    <= 1'b1;
                o_fpu_st2_we    <= 1'b1;
                o_fpu_st3_we    <= 1'b1;
                o_fpu_st4_we    <= 1'b1;
                o_fpu_st5_we    <= 1'b1;
                o_fpu_st6_we    <= 1'b1;
                o_fpu_st7_we    <= 1'b1;
                o_fpu_st0_wdata <= fx_restore_st[0];
                o_fpu_st1_wdata <= fx_restore_st[1];
                o_fpu_st2_wdata <= fx_restore_st[2];
                o_fpu_st3_wdata <= fx_restore_st[3];
                o_fpu_st4_wdata <= fx_restore_st[4];
                o_fpu_st5_wdata <= fx_restore_st[5];
                o_fpu_st6_wdata <= fx_restore_st[6];
                o_fpu_st7_wdata <= fx_restore_st[7];
                o_fpu_fsw_we    <= 1'b1;
                o_fpu_fcw_we    <= 1'b1;
                o_fpu_fsw_wdata <= fx_restore_image[31: 16];
                o_fpu_fcw_wdata <= fx_restore_image[15: 0];
            end
            if (fx_env_commit) begin
                o_fpu_fsw_we <= 1'b1;
                o_fpu_fcw_we <= 1'b1;
                o_fpu_fsw_wdata <= fx_env_fsw;
                o_fpu_fcw_wdata <= fx_env_fcw;
                if (fx_env_full_r) begin
                    o_fpu_st0_we <= 1'b1;
                    o_fpu_st1_we <= 1'b1;
                    o_fpu_st2_we <= 1'b1;
                    o_fpu_st3_we <= 1'b1;
                    o_fpu_st4_we <= 1'b1;
                    o_fpu_st5_we <= 1'b1;
                    o_fpu_st6_we <= 1'b1;
                    o_fpu_st7_we <= 1'b1;
                    o_fpu_st0_wdata <= fx_env_restore_st[0];
                    o_fpu_st1_wdata <= fx_env_restore_st[1];
                    o_fpu_st2_wdata <= fx_env_restore_st[2];
                    o_fpu_st3_wdata <= fx_env_restore_st[3];
                    o_fpu_st4_wdata <= fx_env_restore_st[4];
                    o_fpu_st5_wdata <= fx_env_restore_st[5];
                    o_fpu_st6_wdata <= fx_env_restore_st[6];
                    o_fpu_st7_wdata <= fx_env_restore_st[7];
                end
            end
            if (fx_env_save_done) begin
                o_fpu_fcw_we <= 1'b1;
                o_fpu_fcw_wdata <= fx_env_full_r ? 16'h037f : (i_fpu_fcw | 16'h003f);
                if (fx_env_full_r) begin
                    o_fpu_fsw_we <= 1'b1;
                    o_fpu_fsw_wdata <= 16'd0;
                end
            end
        end
    end

    exu_misc_system_effect_t misc_system_effect;

    logic                    [31: 0] system_exec_i_segment_word;
    assign system_exec_i_segment_word = f_seg_selector_word(immediate[10: 8]);
    logic                    [31: 0] system_exec_i_dr_read_data;
    assign system_exec_i_dr_read_data = dr_shadow[i_uop.uop_eee[2: 0]];
    logic                    [31: 0] system_exec_i_testreg_read_data;
    assign system_exec_i_testreg_read_data = testreg_shadow[i_uop.uop_eee[2: 0]];
    logic                    [ 2: 0] system_exec_i_eee;
    assign system_exec_i_eee = i_uop.uop_eee[2: 0];
    logic                    [31: 0] system_exec_i_fx_save_word;
    assign system_exec_i_fx_save_word = fx_save_image[31: 0];
    // Misc system dispatch
    exu_misc_system_effect_t system_exec_effect_invd;
    exu_misc_system_effect_t system_exec_effect_wbinvd;
    exu_misc_system_effect_t system_exec_effect_invlpg;
    exu_misc_system_effect_t system_exec_effect_lgdt;
    exu_misc_system_effect_t system_exec_effect_lidt;
    exu_misc_system_effect_t system_exec_effect_sgdt;
    exu_misc_system_effect_t system_exec_effect_sidt;
    exu_misc_system_effect_t system_exec_effect_lmsw;
    exu_misc_system_effect_t system_exec_effect_clts;
    exu_misc_system_effect_t system_exec_effect_smsw;
    exu_misc_system_effect_t system_exec_effect_leave;
    exu_misc_system_effect_t system_exec_effect_mov_cr;
    exu_misc_system_effect_t system_exec_effect_mov_from_cr;
    exu_misc_system_effect_t system_exec_effect_in;
    exu_misc_system_effect_t system_exec_effect_out;
    exu_misc_system_effect_t system_exec_effect_int;
    exu_misc_system_effect_t system_exec_effect_iret;
    exu_misc_system_effect_t system_exec_effect_mov_seg;
    exu_misc_system_effect_t system_exec_effect_store_seg;
    exu_misc_system_effect_t system_exec_effect_push_seg;
    exu_misc_system_effect_t system_exec_effect_pop_seg;
    exu_misc_system_effect_t system_exec_effect_xlat;
    exu_misc_system_effect_t system_exec_effect_enter;
    exu_misc_system_effect_t system_exec_effect_far_jmp;
    exu_misc_system_effect_t system_exec_effect_far_call;
    exu_misc_system_effect_t system_exec_effect_far_ret;
    exu_misc_system_effect_t system_exec_effect_lds;
    exu_misc_system_effect_t system_exec_effect_les;
    exu_misc_system_effect_t system_exec_effect_lfs;
    exu_misc_system_effect_t system_exec_effect_lgs;
    exu_misc_system_effect_t system_exec_effect_lss;
    exu_misc_system_effect_t system_exec_effect_lldt;
    exu_misc_system_effect_t system_exec_effect_ltr;
    exu_misc_system_effect_t system_exec_effect_arpl;
    exu_misc_system_effect_t system_exec_effect_verr;
    exu_misc_system_effect_t system_exec_effect_verw;
    exu_misc_system_effect_t system_exec_effect_lar;
    exu_misc_system_effect_t system_exec_effect_lsl;
    exu_misc_system_effect_t system_exec_effect_bound;
    exu_misc_system_effect_t system_exec_effect_rdtsc;
    exu_misc_system_effect_t system_exec_effect_rdmsr;
    exu_misc_system_effect_t system_exec_effect_wrmsr;
    exu_misc_system_effect_t system_exec_effect_rdpmc;
    exu_misc_system_effect_t system_exec_effect_sldt;
    exu_misc_system_effect_t system_exec_effect_str;
    exu_misc_system_effect_t system_exec_effect_mov_dr;
    exu_misc_system_effect_t system_exec_effect_mov_from_dr;
    exu_misc_system_effect_t system_exec_effect_mov_tr;
    exu_misc_system_effect_t system_exec_effect_mov_from_tr;
    exu_misc_system_effect_t system_exec_effect_sysenter;
    exu_misc_system_effect_t system_exec_effect_sysexit;
    exu_misc_system_effect_t system_exec_effect_fxsave;
    exu_misc_system_effect_t system_exec_effect_fxrstor;
    exu_misc_system_effect_t system_exec_effect_ud;

    exu_sys_invd u_system_exec_invd (
        .i_zf     (i_zf),
        .o_effect (system_exec_effect_invd)
    );
    exu_sys_wbinvd u_system_exec_wbinvd (
        .i_zf     (i_zf),
        .o_effect (system_exec_effect_wbinvd)
    );
    exu_sys_invlpg u_system_exec_invlpg (
        .i_agu_addr (agu_addr),
        .i_zf       (i_zf),
        .o_effect   (system_exec_effect_invlpg)
    );
    exu_sys_lgdt u_system_exec_lgdt (
        .i_agu_addr            (agu_addr),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_misc_load_pending_r (misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lgdt)
    );
    exu_sys_lidt u_system_exec_lidt (
        .i_agu_addr            (agu_addr),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_misc_load_pending_r (misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lidt)
    );
    exu_sys_sgdt u_system_exec_sgdt (
        .i_agu_addr   (agu_addr),
        .i_gdtr_base  (i_gdtr_base),
        .i_gdtr_limit (i_gdtr_limit),
        .i_zf         (i_zf),
        .o_effect     (system_exec_effect_sgdt)
    );
    exu_sys_sidt u_system_exec_sidt (
        .i_agu_addr   (agu_addr),
        .i_idtr_base  (i_idtr_base),
        .i_idtr_limit (i_idtr_limit),
        .i_zf         (i_zf),
        .o_effect     (system_exec_effect_sidt)
    );
    exu_sys_lmsw u_system_exec_lmsw (
        .i_cr0_data  (i_cr0_data),
        .i_src2_data (src2_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_lmsw)
    );
    exu_sys_clts u_system_exec_clts (
        .i_cr0_data (i_cr0_data),
        .i_zf       (i_zf),
        .o_effect   (system_exec_effect_clts)
    );
    exu_sys_smsw u_system_exec_smsw (
        .i_cr0_data (i_cr0_data),
        .i_zf       (i_zf),
        .o_effect   (system_exec_effect_smsw)
    );
    exu_sys_leave u_system_exec_leave (
        .i_gpr_ebp             (i_gpr_ebp),
        .i_load_pending_r      (load_pending_r),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_mem_size_is_word    (mem_size_is_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_leave)
    );
    exu_sys_mov_cr u_system_exec_mov_cr (
        .i_dest_reg  (dest_reg),
        .i_src2_data (src2_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_mov_cr)
    );
    exu_sys_mov_from_cr u_system_exec_mov_from_cr (
        .i_cr0_data (i_cr0_data),
        .i_cr2_data (i_cr2_data),
        .i_cr3_data (i_cr3_data),
        .i_cr4_data (i_cr4_data),
        .i_eee      (system_exec_i_eee),
        .i_zf       (i_zf),
        .o_effect   (system_exec_effect_mov_from_cr)
    );
    exu_sys_in u_system_exec_in (
        .i_immediate           (immediate),
        .i_load_pending_r      (load_pending_r),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_src1_data           (src1_data),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_in)
    );
    exu_sys_out u_system_exec_out (
        .i_immediate           (immediate),
        .i_load_pending_r      (load_pending_r),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_src1_data           (src1_data),
        .i_src2_data           (src2_data),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_out)
    );
    exu_sys_int u_system_exec_int (
        .i_displacement (displacement),
        .i_has_disp     (has_disp),
        .i_eip          (i_eip),
        .i_of           (i_of),
        .i_immediate    (immediate),
        .i_zf           (i_zf),
        .o_effect       (system_exec_effect_int)
    );
    exu_sys_iret u_system_exec_iret (
        .i_zf     (i_zf),
        .o_effect (system_exec_effect_iret)
    );
    exu_sys_mov_seg u_system_exec_mov_seg (
        .i_agu_addr            (agu_addr),
        .i_immediate           (immediate),
        .i_mem_access          (mem_access),
        .i_misc_load_pending_r (misc_load_pending_r),
        .i_src2_data           (src2_data),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_mov_seg)
    );
    exu_sys_store_seg u_system_exec_store_seg (
        .i_agu_addr            (agu_addr),
        .i_load_pending_r      (load_pending_r),
        .i_mem_access          (mem_access),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_segment_word        (system_exec_i_segment_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_store_seg)
    );
    exu_sys_push_seg u_system_exec_push_seg (
        .i_gpr_esp             (i_gpr_esp),
        .i_load_pending_r      (load_pending_r),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_mem_size_is_word    (mem_size_is_word),
        .i_segment_word        (system_exec_i_segment_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_push_seg)
    );
    exu_sys_pop_seg u_system_exec_pop_seg (
        .i_gpr_esp             (i_gpr_esp),
        .i_load_pending_r      (load_pending_r),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_pop_seg)
    );
    exu_sys_xlat u_system_exec_xlat (
        .i_gpr_eax             (i_gpr_eax),
        .i_gpr_ebx             (i_gpr_ebx),
        .i_load_pending_r      (load_pending_r),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_xlat)
    );
    exu_sys_enter u_system_exec_enter (
        .i_enter_active_r      (enter_active_r),
        .i_gpr_ebp             (i_gpr_ebp),
        .i_gpr_esp             (i_gpr_esp),
        .i_load_pending_r      (load_pending_r),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_mem_size_is_word    (mem_size_is_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_enter)
    );
    exu_sys_far_jmp u_system_exec_far_jmp (
        .i_agu_addr            (agu_addr),
        .i_displacement        (displacement),
        .i_cr0_data            (i_cr0_data),
        .i_immediate           (immediate),
        .i_mem_access          (mem_access),
        .i_misc_load_pending_r (misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_far_jmp)
    );
    exu_sys_far_call u_system_exec_far_call (
        .i_agu_addr            (agu_addr),
        .i_far_call_pending_r  (far_call_pending_r),
        .i_mem_access          (mem_access),
        .i_misc_load_pending_r (misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_far_call)
    );
    exu_sys_far_ret u_system_exec_far_ret (
        .i_far_ret_disp_adjust (far_ret_disp_adjust),
        .i_far_ret_real        (far_ret_real),
        .i_gpr_esp             (i_gpr_esp),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_far_ret)
    );
    exu_sys_lds u_system_exec_lds (
        .i_agu_addr            (agu_addr),
        .i_misc_load_pending_r (misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lds)
    );
    exu_sys_les u_system_exec_les (
        .i_agu_addr            (agu_addr),
        .i_misc_load_pending_r (misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_les)
    );
    exu_sys_lfs u_system_exec_lfs (
        .i_agu_addr            (agu_addr),
        .i_misc_load_pending_r (misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lfs)
    );
    exu_sys_lgs u_system_exec_lgs (
        .i_agu_addr            (agu_addr),
        .i_misc_load_pending_r (misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lgs)
    );
    exu_sys_lss u_system_exec_lss (
        .i_agu_addr            (agu_addr),
        .i_misc_load_pending_r (misc_load_pending_r),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_lss)
    );
    exu_sys_lldt u_system_exec_lldt (
        .i_src1_data (src1_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_lldt)
    );
    exu_sys_ltr u_system_exec_ltr (
        .i_src1_data (src1_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_ltr)
    );
    exu_sys_arpl u_system_exec_arpl (
        .i_src1_data (src1_data),
        .i_src2_data (src2_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_arpl)
    );
    exu_sys_verr u_system_exec_verr (
        .i_desc_verr_ok (desc_verr_ok),
        .i_zf           (i_zf),
        .o_effect       (system_exec_effect_verr)
    );
    exu_sys_verw u_system_exec_verw (
        .i_desc_verw_ok (desc_verw_ok),
        .i_zf           (i_zf),
        .o_effect       (system_exec_effect_verw)
    );
    exu_sys_lar u_system_exec_lar (
        .i_desc_lar_result (desc_lar_result),
        .i_desc_match      (desc_match),
        .i_zf              (i_zf),
        .o_effect          (system_exec_effect_lar)
    );
    exu_sys_lsl u_system_exec_lsl (
        .i_desc_lsl_result (desc_lsl_result),
        .i_desc_match      (desc_match),
        .i_zf              (i_zf),
        .o_effect          (system_exec_effect_lsl)
    );
    exu_sys_bound u_system_exec_bound (
        .i_agu_addr            (agu_addr),
        .i_load_pending_r      (load_pending_r),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_bound)
    );
    exu_sys_rdtsc u_system_exec_rdtsc (
        .i_rdtsc_access_fault (rdtsc_access_fault),
        .i_tsc_value          (tsc_value),
        .i_zf                 (i_zf),
        .o_effect             (system_exec_effect_rdtsc)
    );
    exu_sys_rdmsr u_system_exec_rdmsr (
        .i_msr_access_fault (msr_access_fault),
        .i_msr_eax          (msr_eax),
        .i_zf               (i_zf),
        .o_effect           (system_exec_effect_rdmsr)
    );
    exu_sys_wrmsr u_system_exec_wrmsr (
        .i_msr_access_fault (msr_access_fault),
        .i_zf               (i_zf),
        .o_effect           (system_exec_effect_wrmsr)
    );
    exu_sys_rdpmc u_system_exec_rdpmc (
        .i_pmc_data           (pmc_data),
        .i_rdpmc_access_fault (rdpmc_access_fault),
        .i_zf                 (i_zf),
        .o_effect             (system_exec_effect_rdpmc)
    );
    exu_sys_sldt u_system_exec_sldt (
        .i_ldt_selector_r (ldt_selector_r),
        .i_zf             (i_zf),
        .o_effect         (system_exec_effect_sldt)
    );
    exu_sys_str u_system_exec_str (
        .i_tr_selector_r (tr_selector_r),
        .i_zf            (i_zf),
        .o_effect        (system_exec_effect_str)
    );
    exu_sys_mov_dr u_system_exec_mov_dr (
        .i_dest_reg  (dest_reg),
        .i_src2_data (src2_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_mov_dr)
    );
    exu_sys_mov_from_dr u_system_exec_mov_from_dr (
        .i_dr_read_data (system_exec_i_dr_read_data),
        .i_zf           (i_zf),
        .o_effect       (system_exec_effect_mov_from_dr)
    );
    exu_sys_mov_tr u_system_exec_mov_tr (
        .i_dest_reg  (dest_reg),
        .i_src2_data (src2_data),
        .i_zf        (i_zf),
        .o_effect    (system_exec_effect_mov_tr)
    );
    exu_sys_mov_from_tr u_system_exec_mov_from_tr (
        .i_testreg_read_data (system_exec_i_testreg_read_data),
        .i_zf                (i_zf),
        .o_effect            (system_exec_effect_mov_from_tr)
    );
    exu_sys_sysenter u_system_exec_sysenter (
        .i_fast_seg_allowed (fast_seg_allowed),
        .i_msr_sysenter_eip (msr_sysenter_eip),
        .i_msr_sysenter_esp (msr_sysenter_esp),
        .i_zf               (i_zf),
        .o_effect           (system_exec_effect_sysenter)
    );
    exu_sys_sysexit u_system_exec_sysexit (
        .i_fast_seg_allowed (fast_seg_allowed),
        .i_src1_data        (src1_data),
        .i_src2_data        (src2_data),
        .i_zf               (i_zf),
        .o_effect           (system_exec_effect_sysexit)
    );
    exu_sys_fxsave u_system_exec_fxsave (
        .i_agu_addr            (agu_addr),
        .i_fx_restore          (fx_restore),
        .i_load_pending_r      (load_pending_r),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_fx_save_word        (system_exec_i_fx_save_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_fxsave)
    );
    exu_sys_fxrstor u_system_exec_fxrstor (
        .i_agu_addr            (agu_addr),
        .i_fx_restore          (fx_restore),
        .i_load_pending_r      (load_pending_r),
        .i_mem_op_complete_eff (mem_op_complete_eff),
        .i_fx_save_word        (system_exec_i_fx_save_word),
        .i_zf                  (i_zf),
        .o_effect              (system_exec_effect_fxrstor)
    );
    exu_sys_ud u_system_exec_ud (
        .i_zf     (i_zf),
        .o_effect (system_exec_effect_ud)
    );

    always_comb begin
        misc_system_effect        = '0;
        misc_system_effect.new_zf = i_zf;
        case (immediate[7: 0])
            `MISC_SUB_INVD: misc_system_effect = system_exec_effect_invd;
            `MISC_SUB_WBINVD: misc_system_effect = system_exec_effect_wbinvd;
            `MISC_SUB_INVLPG: misc_system_effect = system_exec_effect_invlpg;
            `MISC_SUB_LGDT: misc_system_effect = system_exec_effect_lgdt;
            `MISC_SUB_LIDT: misc_system_effect = system_exec_effect_lidt;
            `MISC_SUB_SGDT: misc_system_effect = system_exec_effect_sgdt;
            `MISC_SUB_SIDT: misc_system_effect = system_exec_effect_sidt;
            `MISC_SUB_LMSW: misc_system_effect = system_exec_effect_lmsw;
            `MISC_SUB_CLTS: misc_system_effect = system_exec_effect_clts;
            `MISC_SUB_SMSW: misc_system_effect = system_exec_effect_smsw;
            `MISC_SUB_LEAVE: misc_system_effect = system_exec_effect_leave;
            `MISC_SUB_MOV_CR: misc_system_effect = system_exec_effect_mov_cr;
            `MISC_SUB_MOV_FROM_CR: misc_system_effect = system_exec_effect_mov_from_cr;
            `MISC_SUB_IN: misc_system_effect = system_exec_effect_in;
            `MISC_SUB_OUT: misc_system_effect = system_exec_effect_out;
            `MISC_SUB_INT: misc_system_effect = system_exec_effect_int;
            `MISC_SUB_IRET: misc_system_effect = system_exec_effect_iret;
            `MISC_SUB_MOV_SEG: misc_system_effect = system_exec_effect_mov_seg;
            `MISC_SUB_STORE_SEG: misc_system_effect = system_exec_effect_store_seg;
            `MISC_SUB_PUSH_SEG: misc_system_effect = system_exec_effect_push_seg;
            `MISC_SUB_POP_SEG: misc_system_effect = system_exec_effect_pop_seg;
            `MISC_SUB_XLAT: misc_system_effect = system_exec_effect_xlat;
            `MISC_SUB_ENTER: misc_system_effect = system_exec_effect_enter;
            `MISC_SUB_FAR_JMP: misc_system_effect = system_exec_effect_far_jmp;
            `MISC_SUB_FAR_CALL: misc_system_effect = system_exec_effect_far_call;
            `MISC_SUB_FAR_RET: misc_system_effect = system_exec_effect_far_ret;
            `MISC_SUB_LDS: misc_system_effect = system_exec_effect_lds;
            `MISC_SUB_LES: misc_system_effect = system_exec_effect_les;
            `MISC_SUB_LFS: misc_system_effect = system_exec_effect_lfs;
            `MISC_SUB_LGS: misc_system_effect = system_exec_effect_lgs;
            `MISC_SUB_LSS: misc_system_effect = system_exec_effect_lss;
            `MISC_SUB_LLDT: misc_system_effect = system_exec_effect_lldt;
            `MISC_SUB_LTR: misc_system_effect = system_exec_effect_ltr;
            `MISC_SUB_ARPL: misc_system_effect = system_exec_effect_arpl;
            `MISC_SUB_VERR: misc_system_effect = system_exec_effect_verr;
            `MISC_SUB_VERW: misc_system_effect = system_exec_effect_verw;
            `MISC_SUB_LAR: misc_system_effect = system_exec_effect_lar;
            `MISC_SUB_LSL: misc_system_effect = system_exec_effect_lsl;
            `MISC_SUB_BOUND: misc_system_effect = system_exec_effect_bound;
            `MISC_SUB_RDTSC: misc_system_effect = system_exec_effect_rdtsc;
            `MISC_SUB_RDMSR: misc_system_effect = system_exec_effect_rdmsr;
            `MISC_SUB_WRMSR: misc_system_effect = system_exec_effect_wrmsr;
            `MISC_SUB_RDPMC: misc_system_effect = system_exec_effect_rdpmc;
            `MISC_SUB_SLDT: misc_system_effect = system_exec_effect_sldt;
            `MISC_SUB_STR: misc_system_effect = system_exec_effect_str;
            `MISC_SUB_MOV_DR: misc_system_effect = system_exec_effect_mov_dr;
            `MISC_SUB_MOV_FROM_DR: misc_system_effect = system_exec_effect_mov_from_dr;
            `MISC_SUB_MOV_TR: misc_system_effect = system_exec_effect_mov_tr;
            `MISC_SUB_MOV_FROM_TR: misc_system_effect = system_exec_effect_mov_from_tr;
            `MISC_SUB_SYSENTER: misc_system_effect = system_exec_effect_sysenter;
            `MISC_SUB_SYSEXIT: misc_system_effect = system_exec_effect_sysexit;
            `MISC_SUB_FXSAVE: misc_system_effect = system_exec_effect_fxsave;
            `MISC_SUB_FXRSTOR: misc_system_effect = system_exec_effect_fxrstor;
            `MISC_SUB_UD: misc_system_effect = system_exec_effect_ud;
            default: ;
        endcase
    end

    exu_string_req_t string_req;

    logic            [ 2: 0] string_req_i_kind;
    assign string_req_i_kind = (load_pending_r && movs_active_r) ? movs_kind_r : string_kind;
    logic string_req_i_hold;
    assign string_req_i_hold = load_pending_r && movs_active_r;
    logic string_req_i_suppress;
    assign string_req_i_suppress = (i_uop.uop_rep || i_uop.uop_repne) && (str_repeat_count == 32'd0) && !movs_active_r;
    logic            [ 1: 0] string_req_i_size;
    assign string_req_i_size = i_uop.uop_mem_size;
    // String dispatch
    exu_string_req_t string_req_req_movs;
    exu_string_req_t string_req_req_stos;
    exu_string_req_t string_req_req_lods;
    exu_string_req_t string_req_req_cmps;
    exu_string_req_t string_req_req_scas;
    exu_string_req_t string_req_req_ins;
    exu_string_req_t string_req_req_outs;

    exu_string_movs u_string_req_movs (
        .i_hold     (string_req_i_hold),
        .i_phase    (movs_store_phase_r),
        .i_suppress (string_req_i_suppress),
        .i_done     (i_mem_done),
        .i_src_addr (str_src1_addr),
        .i_si       (movs_si_r),
        .i_di       (movs_di_r),
        .i_data     (movs_data_r),
        .o_req      (string_req_req_movs)
    );
    exu_string_stos u_string_req_stos (
        .i_hold     (string_req_i_hold),
        .i_suppress (string_req_i_suppress),
        .i_done     (i_mem_done),
        .i_src_addr (str_src1_addr),
        .i_di       (movs_di_r),
        .i_data     (movs_data_r),
        .i_src2     (src2_data),
        .i_size     (string_req_i_size),
        .o_req      (string_req_req_stos)
    );
    exu_string_lods u_string_req_lods (
        .i_hold     (string_req_i_hold),
        .i_suppress (string_req_i_suppress),
        .i_done     (i_mem_done),
        .i_src_addr (str_src1_addr),
        .i_si       (movs_si_r),
        .o_req      (string_req_req_lods)
    );
    exu_string_cmps u_string_req_cmps (
        .i_hold     (string_req_i_hold),
        .i_phase    (movs_store_phase_r),
        .i_suppress (string_req_i_suppress),
        .i_done     (i_mem_done),
        .i_src_addr (str_src1_addr),
        .i_si       (movs_si_r),
        .i_di       (movs_di_r),
        .o_req      (string_req_req_cmps)
    );
    exu_string_scas u_string_req_scas (
        .i_hold     (string_req_i_hold),
        .i_suppress (string_req_i_suppress),
        .i_done     (i_mem_done),
        .i_src_addr (str_src1_addr),
        .i_di       (movs_di_r),
        .o_req      (string_req_req_scas)
    );
    exu_string_ins u_string_req_ins (
        .i_hold     (string_req_i_hold),
        .i_phase    (movs_store_phase_r),
        .i_suppress (string_req_i_suppress),
        .i_done     (i_mem_done),
        .i_di       (movs_di_r),
        .i_port     (movs_port_r),
        .i_data     (movs_data_r),
        .i_src1     (src1_data),
        .o_req      (string_req_req_ins)
    );
    exu_string_outs u_string_req_outs (
        .i_hold     (string_req_i_hold),
        .i_phase    (movs_store_phase_r),
        .i_suppress (string_req_i_suppress),
        .i_done     (i_mem_done),
        .i_src_addr (str_src1_addr),
        .i_si       (movs_si_r),
        .i_port     (movs_port_r),
        .i_data     (movs_data_r),
        .o_req      (string_req_req_outs)
    );

    always_comb begin
        case (string_req_i_kind)
            `STRING_KIND_MOVS: string_req = string_req_req_movs;
            `STRING_KIND_STOS: string_req = string_req_req_stos;
            `STRING_KIND_LODS: string_req = string_req_req_lods;
            `STRING_KIND_CMPS: string_req = string_req_req_cmps;
            `STRING_KIND_SCAS: string_req = string_req_req_scas;
            `STRING_KIND_INS: string_req = string_req_req_ins;
            default: string_req = string_req_req_outs;
        endcase
    end

    logic branch_count_valid;
    logic branch_count_taken;
    logic branch_count_we;
    logic [31: 0] branch_count_value;

    logic [ 2: 0] branch_count_i_kind;
    assign branch_count_i_kind = immediate[2: 0];
    // Branch count dispatch
    logic branch_count_taken_cxz;
    logic branch_count_we_cxz;
    logic [31: 0] branch_count_count_cxz;
    logic branch_count_taken_loop;
    logic branch_count_we_loop;
    logic [31: 0] branch_count_count_loop;
    logic branch_count_taken_loope;
    logic branch_count_we_loope;
    logic [31: 0] branch_count_count_loope;
    logic branch_count_taken_loopne;
    logic branch_count_we_loopne;
    logic [31: 0] branch_count_count_loopne;

    exu_branch_cxz u_branch_count_cxz (
        .i_count_zero (branch_count_zero),
        .i_dec_zero   (branch_count_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (branch_count_dec),
        .o_taken      (branch_count_taken_cxz),
        .o_count_we   (branch_count_we_cxz),
        .o_count      (branch_count_count_cxz)
    );
    exu_branch_loop u_branch_count_loop (
        .i_count_zero (branch_count_zero),
        .i_dec_zero   (branch_count_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (branch_count_dec),
        .o_taken      (branch_count_taken_loop),
        .o_count_we   (branch_count_we_loop),
        .o_count      (branch_count_count_loop)
    );
    exu_branch_loope u_branch_count_loope (
        .i_count_zero (branch_count_zero),
        .i_dec_zero   (branch_count_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (branch_count_dec),
        .o_taken      (branch_count_taken_loope),
        .o_count_we   (branch_count_we_loope),
        .o_count      (branch_count_count_loope)
    );
    exu_branch_loopne u_branch_count_loopne (
        .i_count_zero (branch_count_zero),
        .i_dec_zero   (branch_count_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (branch_count_dec),
        .o_taken      (branch_count_taken_loopne),
        .o_count_we   (branch_count_we_loopne),
        .o_count      (branch_count_count_loopne)
    );

    always_comb begin
        branch_count_valid    = 1'b1;
        branch_count_taken    = 1'b0;
        branch_count_we = 1'b0;
        branch_count_value    = 32'd0;
        case (branch_count_i_kind)
            `UOP_BRANCH_CXZ: begin
                branch_count_taken    = branch_count_taken_cxz;
                branch_count_we = branch_count_we_cxz;
                branch_count_value    = branch_count_count_cxz;
            end
            `UOP_BRANCH_LOOP: begin
                branch_count_taken    = branch_count_taken_loop;
                branch_count_we = branch_count_we_loop;
                branch_count_value    = branch_count_count_loop;
            end
            `UOP_BRANCH_LOOPE: begin
                branch_count_taken    = branch_count_taken_loope;
                branch_count_we = branch_count_we_loope;
                branch_count_value    = branch_count_count_loope;
            end
            `UOP_BRANCH_LOOPNE: begin
                branch_count_taken    = branch_count_taken_loopne;
                branch_count_we = branch_count_we_loopne;
                branch_count_value    = branch_count_count_loopne;
            end
            default: branch_count_valid = 1'b0;
        endcase
    end

    logic [31: 0] lahf_result;
    exu_result_t sahf_result;

    exu_flag_lahf u_lahf (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .o_result (lahf_result)
    );
    exu_flag_sahf u_sahf (
        .i_src    (src1_data),
        .i_of     (i_of),
        .o_result (sahf_result)
    );

    logic movd_rf_we;
    logic movq_rf_we;
    logic [63: 0] movd_rf_data;
    logic [63: 0] movq_rf_data;
    logic [31: 0] movd_gpr_data;
    logic [31: 0] movq_gpr_data;

    exu_mmx_movd u_movd (
        .i_store      (is_store),
        .i_mem_access (mem_access),
        .i_mem_data   (wide_rdata_final),
        .i_reg_data   (f_mm_read(i_uop.uop_src1_reg)),
        .i_gpr_data   (src1_data),
        .i_store_data (mmx_store_val),
        .o_rf_we      (movd_rf_we),
        .o_rf_data    (movd_rf_data),
        .o_gpr_data   (movd_gpr_data)
    );
    exu_mmx_movq u_movq (
        .i_store      (is_store),
        .i_mem_access (mem_access),
        .i_mem_data   (wide_rdata_final),
        .i_reg_data   (f_mm_read(i_uop.uop_src1_reg)),
        .i_gpr_data   (src1_data),
        .i_store_data (mmx_store_val),
        .o_rf_we      (movq_rf_we),
        .o_rf_data    (movq_rf_data),
        .o_gpr_data   (movq_gpr_data)
    );

    exu_mmx_emms u_emms (
        .o_tag_mask (emms_tag_mask)
    );
    exu_x87_ffree u_ffree (
        .i_top      (o_fpu_fsw_we ? o_fpu_fsw_wdata[13: 11] : i_fpu_fsw[13: 11]),
        .i_index    (i_uop.uop_src2_reg),
        .o_tag_mask (ffree_tag_mask)
    );

    // Functional block: Main execute combinational block: decode the uop, compute its result, and drive memory, register, and flag outputs.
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

        if (i_uop_valid && ~load_pending_r && ~mem_op_complete_eff) begin
            // Memory-form ALU/MUL/DIV: load operand first; finish on i_mem_done.
            if (mem_access && ~is_store &&
                (stack_mem_source |
                 exu_opcode_is_alu(uop_opcode) | bit_mem_access | exchange_mem |
                 muldiv_accumulator | imul_inst |
                 (uop_is_cmov) |
                 (uop_is_movbe))) begin
                mem_address      = bit_mem_access ? bit_mem_addr : agu_addr;
                mem_valid        = 1'b1;
                mem_write_enable = 1'b0;
            end else if (disp_handled) begin
                tmp_result       = alu_mask_en ? alu_disp_result :
                                   shift_high_byte ? {16'h0, disp_out.data.result[ 7: 0], 8'h0} :
                                   disp_out.data.result;
                if (uop_opcode == `UOP_SETCC && alu_dest_high)
                    tmp_result = {16'h0, disp_out.data.result[7: 0], 8'h0};
                if (uop_is_xchg && mem_size_is_word)
                    tmp_result = {src2_data[31: 16], src1_data[15: 0]};
                new_cf           = disp_out.data.cf;
                new_pf           = disp_out.data.pf;
                new_af           = disp_out.data.af;
                new_zf           = disp_out.data.zf;
                new_sf           = disp_out.data.sf;
                new_of           = disp_out.data.of;
                write_gpr        = disp_out.write_gpr;
                write_flags      = disp_out.write_flags;
                if (uop_is_flag_ctrl && immediate[7: 0] == 8'h08) begin
                    tmp_result  = lahf_result;
                    write_gpr   = 1'b1;
                    write_flags = 1'b0;
                end else if (uop_is_flag_ctrl && immediate[7: 0] == 8'h09) begin
                    new_cf = sahf_result.cf;
                    new_pf = sahf_result.pf;
                    new_af = sahf_result.af;
                    new_zf = sahf_result.zf;
                    new_sf = sahf_result.sf;
                    new_of = i_of;
                    write_flags = 1'b1;
                end
                if (uop_is_misc && immediate[7: 0] >= `MISC_SUB_AAA &&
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
                    if (exu_opcode_is_shift(uop_opcode)) begin
                        if (exu_select_count(has_imm, immediate, src2_data) == 5'd0) begin
                            write_flags = 1'b0;
                        end else if ((uop_opcode == `UOP_ROL) || (uop_opcode == `UOP_ROR) ||
                                     (uop_opcode == `UOP_RCL) || (uop_opcode == `UOP_RCR)) begin
                            new_pf = i_pf;
                            new_af = i_af;
                            new_zf = i_zf;
                            new_sf = i_sf;
                            flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                            new_zf, new_sf, new_of);
                        end else begin
                            new_zf = mem_size_is_byte ? (disp_out.data.result[7: 0] == 8'h00) :
                                     mem_size_is_word ? (disp_out.data.result[15: 0] == 16'h0000) :
                                                        (disp_out.data.result == 32'h0000_0000);
                            new_sf = disp_out.data.result[alu_sign_index];
                            new_pf = compute_pf(disp_out.data.result);
                            new_af = i_af;
                            flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                            new_zf, new_sf, new_of);
                        end
                    end else if ((uop_opcode == `UOP_BT) || (uop_opcode == `UOP_BTS) ||
                                 (uop_opcode == `UOP_BTR) || (uop_opcode == `UOP_BTC)) begin
                        new_pf = i_pf;
                        new_af = i_af;
                        new_zf = i_zf;
                        new_sf = i_sf;
                        new_of = i_of;
                        flags_data = pack_eflags_status(eflags_base, new_cf, i_pf, i_af,
                                                        i_zf, i_sf, i_of);
                    end else if ((uop_opcode == `UOP_BSF) || (uop_opcode == `UOP_BSR)) begin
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
                if ((uop_opcode == `UOP_XADD) || (uop_opcode == `UOP_CMPXCHG)) begin
                    tmp_result = (uop_opcode == `UOP_XADD) ? exchange_result :
                                 f_lane_extract(src2_data, alu_size, i_uop.uop_reg_high);
                    if (mem_size_is_byte && i_uop.uop_rm_high)
                        tmp_result = {16'h0000, tmp_result[7: 0], 8'h00};
                    write_gpr = exchange_issue && ((uop_opcode == `UOP_XADD) || exchange_equal);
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
                if (uop_is_mul) begin
                    new_cf = mem_size_is_byte ? (disp_out.data.result[15: 8] != 8'h00) :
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
                if (uop_opcode == `UOP_SETCC && mem_access) begin
                    mem_address      = agu_addr;
                    mem_valid        = 1'b1;
                    mem_write_enable = 1'b1;
                    mem_write_data   = {24'd0, disp_out.data.result[7: 0]};
                    write_gpr        = 1'b0;
                end
                // Unified ALU flag override: the dispatcher computes at full width; correct here for the operand width
                if (exu_opcode_is_alu(uop_opcode) & ~alu_no_flags) begin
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
                if ((uop_is_push) &&
                    (tag_is_pusha)) begin
                    mem_address      = pusha_push_addr;
                    mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                    mem_write_enable = 1'b1;
                    mem_write_data   = pusha_active_r ? pusha_push_data : i_gpr_eax;
                end
                // PUSHF: push EFLAGS (status + IF/DF/IOPL; TF/NT currently 0)
                if ((uop_is_push) &&
                    (i_uop.uop_immediate[ 7: 0] == `UOP_TAG_PUSHF)) begin
                    mem_write_data = pack_eflags_status(eflags_base, i_cf, i_pf, i_af,
                                                        i_zf, i_sf, i_of);
                end
                // POPA (UOP_TAG_POPA): the FSM takes over the 8-cycle pop sequence. The first beat issues using current uop values,
                // emitting the first load ([ESP]=DI); subsequent beats advance via the FSM through mem_hold.
                if ((uop_is_pop) &&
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
                if (uop_is_ret)
                    mem_address = f_stack_wrap(src1_data, !i_stack_addr_32);
                // POP: mem data → dest on done; do not write new_esp to dest on issue
                if (uop_is_pop) begin
                    write_gpr = 1'b0;
                    if (pop_mem_inst)
                        mem_address = f_stack_wrap(src1_data, pop_mem_stack16);
                end
                // A2/A3 moffs store (UOP_MOV + is_store): the dispatcher MOV entry
                // had no mem field (mem_valid=0), so stores never issued (hit during SeaBIOS protected-mode
                // IVT initialization). Address = moffs disp, data = acc (src3 defaults to EAX).
                if ((uop_is_mov) & is_store & mem_access) begin
                    mem_address      = agu_addr;
                    mem_valid        = 1'b1;
                    mem_write_enable = 1'b1;
                    mem_write_data   = src3_data;
                end
                if (uop_is_branch && has_imm && branch_count_valid) begin
                    write_ip = branch_count_taken;
                    if (branch_count_we) begin
                        tmp_result = branch_count_value;
                        write_gpr  = 1'b1;
                    end
                end
                // FF /4 mem JMP: dispatcher branch_entry has mem_valid=0 and would
                // early-write IP to the AGU displacement (often 0). Load the
                // target dword and redirect only on mem_done.
                if ((uop_is_branch) && mem_access) begin
                    write_ip         = 1'b0;
                    ip_data          = 32'd0;
                    mem_address      = agu_addr;
                    mem_valid        = ~mem_op_complete_eff;
                    mem_write_enable = 1'b0;
                end
            end else begin
            case (uop_opcode)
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
                                               f_lane_extract(src3_data, i_uop.uop_mem_size,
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
                    mem_address      = load_address;
                    mem_valid        = load_valid;
                    mem_write_enable = load_write;
                end
                `UOP_STORE: begin
                    mem_address      = store_address;
                    mem_write_data   = store_data;
                    mem_valid        = store_valid;
                    mem_write_enable = store_write;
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
                        tmp_result = {16'h0, (o_fpu_fsw_we ? o_fpu_fsw_wdata : i_fpu_fsw)};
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
                    end else if (is_store && (mmx_subop == `MMX_OP_MOVD)) begin
                        tmp_result = movd_gpr_data;
                        write_gpr  = ~aux_wb_done_r;
                    end
                end
                `UOP_EMMS: begin
                    tmp_result = 32'd0;
                end
                `UOP_MOVBE: begin
                    if (mem_access && is_store) begin
                        mem_address      = agu_addr;
                        mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                        mem_write_enable = 1'b1;
                        mem_write_data   = movbe_result.result;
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

            if (disp_handled && divide_inst && !mem_access) begin
                exc_de_valid = divide_error;
                write_gpr    = !divide_error;
            end

            flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af, new_zf, new_sf, new_of);
            if (uop_is_misc && immediate[7: 0] == `MISC_SUB_SYSENTER && fast_seg_allowed)
                flags_data[9] = 1'b0;
            if (uop_is_flag_ctrl && write_flags) begin
                unique case (immediate[ 7: 0])
                    8'h04, 8'h05: flags_data[10] = disp_out.data.result[10];
                    8'h06, 8'h07: flags_data[ 9] = disp_out.data.result[ 9];
                    default: ;
                endcase
            end
        end

        if (load_pending_r & i_mem_done) begin
            if ((uop_is_cmov) && !wide_active_r) begin
                tmp_result = compute_condition(tttn, i_of, i_cf, i_zf, i_sf, i_pf) ?
                             mem_operand : src2_data;
                write_gpr  = 1'b1;
            end else if ((uop_is_movbe) && !wide_active_r) begin
                tmp_result = movbe_result.result;
                write_gpr  = 1'b1;
            end else if (wide_done_now && (uop_is_cmpxchg8b) && ~cmpxchg8b_store_r) begin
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
            end else if (uop_is_branch) begin
                write_ip = 1'b1;
                ip_data  = mem_operand;
            end else if (exchange_mem && !alu_rmw_store_r) begin
                tmp_result = uop_opcode == `UOP_XADD ? exchange_result :
                             uop_opcode == `UOP_CMPXCHG && !exchange_equal ? mem_operand :
                             exchange_mem_source;
            end else if (exchange_mem && alu_rmw_store_r) begin
                tmp_result = mem_size_is_byte && i_uop.uop_rm_high ?
                             {16'd0, exchange_mem_old_r[7: 0], 8'd0} : exchange_mem_old_r;
                write_gpr = uop_opcode != `UOP_CMPXCHG || !exchange_mem_equal_r;
                write_flags = uop_opcode != `UOP_XCHG;
                flags_data = exchange_mem_flags_r;
            end else if (bit_mem_access && !alu_rmw_store_r) begin
                tmp_result = bit_mem_result;
                write_flags = 1'b1;
                flags_data = pack_eflags_status(eflags_base, bit_mem_cf, i_pf, i_af, i_zf, i_sf, i_of);
            end else if (exu_opcode_is_alu(uop_opcode) & mem_access & ~alu_rmw_store_r) begin
                // Memory-form ALU completion cycle: alu_a/alu_b are switched to memory operand / register value,
                // flags and result are computed at operand width (including *H lanes); the RMW direction then arms the store beat.
                tmp_result = alu_done_result;
                write_gpr  = alu_load_dir & ~((uop_is_cmp) |
                                               (uop_is_test));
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
            end else if ((uop_is_mul) & mem_access) begin
                tmp_result = mul_mem_result.result;
                write_gpr   = 1'b1;
                write_flags = 1'b1;
                if (mem_size_is_byte)
                    new_cf = (tmp_result[15: 8] != 8'h0);
                else
                    new_cf = (muldiv_hi_wb != 32'h0);
                new_of     = new_cf;
                flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af, new_zf, new_sf, new_of);
            end else if (imul_inst && mem_access) begin
                tmp_result  = disp_out.data.result;
                write_gpr   = 1'b1;
                write_flags = 1'b1;
                flags_data  = pack_eflags_status(eflags_base, disp_out.data.cf, i_pf, i_af,
                                                 i_zf, i_sf, disp_out.data.of);
            end else if (divide_inst && mem_access) begin
                exc_de_valid = divide_error;
                tmp_result   = disp_out.data.result;
                write_gpr    = !divide_error;
            end else if ((uop_is_string) &
                         (string_kind == `STRING_KIND_LODS)) begin
                // LODS: completion cycle writes the [DS:ESI] element into AL/AX/EAX (pointer committed at finish).
                tmp_result = str_elem;
                write_gpr  = 1'b1;
            end else if ((uop_is_string) & movs_active_r &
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
                if ((uop_is_call) && stack_mem_store_r) begin
                    write_ip = 1'b1;
                    ip_data  = near_call_target_r;
                end
            end else if (pop_mem_inst) begin
                tmp_result = pop_mem_next_sp;
                write_gpr  = pop_mem_store_r;
            end else if ((uop_is_pop) &
                         (tag_is_popf)) begin
                // POPF: pop value into EFLAGS (bit 1 is always 1; privileged-bit masking to be completed in batch 3)
                write_gpr   = 1'b0;
                write_flags = 1'b1;
                if (mem_size_is_word)
                    flags_data = {16'h0, mem_operand[15: 0]} | 32'h0000_0002;
                else
                    flags_data = mem_operand | 32'h0000_0002;
            end else if (~((uop_is_push) | (uop_is_call) |
                  (uop_is_ret) |
                  (uop_opcode == `UOP_STORE) |
                  (uop_is_branch) |
                  (uop_is_string) |
                  (uop_opcode == `UOP_X87) |
                  ((uop_opcode == `UOP_SETCC) & mem_access) |
                  // Memory-form ALU already wrote back at completion (load direction); the RMW store beat must not
                  // write the GPR again (otherwise the store beat writes memory data into the destination register)
                  (exu_opcode_is_alu(uop_opcode) & mem_access) |
                  // POPF: popped value goes to EFLAGS rather than a GPR (handled by a dedicated branch)
                  ((uop_is_pop) &
                   (tag_is_popf)) |
                  ((uop_is_mov) & is_store) |
                  ((uop_is_misc) &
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
                    if (uop_is_movzx) begin
                        tmp_result = movzx_load_result.result;
                    end else if (uop_is_movsx) begin
                        tmp_result = movsx_load_result.result;
                    end else begin
                        // *H lane of a byte load (mov ah/ch/dh/bh,[mem]): writeback places the byte into
                        // [15:8] per uop_reg_high; otherwise always writing [7:0] once pushed AH into AL
                        // (the INT13 stub's 36 8A 47/67 01 pattern). Word/dword accesses have no lane concept.
                        unique case (i_uop.uop_mem_size)
                            2'b00:   tmp_result = i_uop.uop_reg_high ?
                                                  {16'h0, lane_data[ 7: 0], 8'h0} :
                                                  {24'h0, lane_data[ 7: 0]};
                            2'b01:   tmp_result = {16'h0, lane_data[15: 0]};
                            default: tmp_result = lane_data;
                        endcase
                    end
                end
                write_gpr  = 1'b1;
            end
            // CALL: commit ESP and redirect only after return address is stored.
            if ((uop_is_call) && !stack_mem_source) begin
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
            if ((uop_is_misc) && (misc_is_mov_seg)) begin
                seg_load_valid        = 1'b1;
                seg_load_op_type      = 2'b00;
                seg_load_target_index = immediate[10: 8];
                seg_load_selector     = mem_operand[15: 0];
                mov_seg_real_enable   = 1'b1;
                mov_seg_real_index    = immediate[10: 8];
                mov_seg_real_selector = mem_operand[15: 0];
            end else if ((uop_is_misc) && (misc_is_pop_seg)) begin
                mov_seg_real_enable   = 1'b1;
                mov_seg_real_index    = immediate[10: 8];
                mov_seg_real_selector = mem_operand[15: 0];
                tmp_result = (mem_size_is_word) ?
                             {16'h0, 16'(i_gpr_esp + 32'd2)} :
                             (i_gpr_esp + 32'd4);
                write_gpr  = 1'b1;
            end else if ((uop_is_misc) && (misc_is_push_seg)) begin
                tmp_result = (mem_size_is_word) ?
                             {16'h0, 16'(i_gpr_esp - 32'd2)} :
                             (i_gpr_esp - 32'd4);
                write_gpr  = 1'b1;
            end else if ((uop_is_misc) &&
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
                    default:       mov_seg_real_index = `sreg_index_SS;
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
            end else if ((uop_is_misc) &&
                         ((misc_is_far_jmp) ||
                          (misc_is_far_call))) begin
                if ((far_ind_step_r == 2'd0) && ~far_ptr16) begin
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
        end else if (mem_op_complete_eff & (uop_is_pop)) begin
            // Sticky POP retirement: dest write used latched mem rdata path via
            // load_pending&done; ESP adjust is enabled separately below.
            write_gpr = 1'b0;
        end else if (load_pending_r &
                     (exu_opcode_is_alu(uop_opcode) || bit_mem_access || exchange_mem)) begin
            // Hold mem request until MMU+memory complete (one-cycle pulse is not enough).
            // Drop valid on the done beat so the cache cannot re-issue from IDLE.
            // ALU RMW store beat: write enable via hold.
            mem_address      = mem_hold_addr_r;
            mem_valid        = ~i_mem_done;
            mem_write_enable = alu_rmw_store_r;
            mem_write_data   = alu_rmw_data_r;
        end else if (load_pending_r &
                     (((uop_is_mov) & ~is_store) |
                      (uop_is_movzx) |
                      (uop_is_movsx) |
                      (uop_is_branch))) begin
            mem_address      = (uop_is_branch) ? mem_hold_addr_r : agu_addr;
            mem_valid        = ~i_mem_done;
            mem_write_enable = 1'b0;
        end else if (load_pending_r & (uop_is_string)) begin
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
        end else if (load_pending_r & (uop_is_mov) & is_store) begin
            mem_address      = agu_addr;
            mem_valid        = ~i_mem_done;
            mem_write_enable = 1'b1;
            mem_write_data   = has_imm ? immediate :
                               f_lane_extract(src3_data, i_uop.uop_mem_size, i_uop.uop_reg_high);
        end else if (load_pending_r & (uop_is_misc) &
                     ((misc_is_lgdt) |
                      (misc_is_lidt))) begin
            // step0: original addr; step1+: addr+4 for base[31:16]
            mem_address      = (far_ind_step_r == 2'd0) ?
                               far_ind_addr_r :
                               (far_ind_addr_r + 32'd4);
            mem_valid        = ~i_mem_done;
            mem_write_enable = 1'b0;
        end else if (load_pending_r & (uop_is_misc) &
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
        end else if (load_pending_r & (uop_is_misc) &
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
                gdtr_base  = {far_ind_hi_r[15: 0], far_ind_offset_r[31: 16]};
            end else if (misc_is_lidt) begin
                idtr_we    = 1'b1;
                idtr_limit = far_ind_offset_r[15: 0];
                idtr_base  = {far_ind_hi_r[15: 0], far_ind_offset_r[31: 16]};
            end
        end

        if (far_call_pending_r) begin
            mem_address      = far_call_mem_addr;
            mem_valid        = !i_mem_done;
            mem_write_enable = 1'b1;
            mem_write_data   = (far_call_step_r == 2'd0) ? {16'h0, i_cs_selector} :
                               i_uop.uop_next_eip;
            if (far_call_step_r == 2'd1 && i_mem_done) begin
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
            3'd0:    f_mm_read = o_fpu_st0_we ? o_fpu_st0_wdata[63: 0] : i_fpu_st0[63: 0];
            3'd1:    f_mm_read = o_fpu_st1_we ? o_fpu_st1_wdata[63: 0] : i_fpu_st1[63: 0];
            3'd2:    f_mm_read = o_fpu_st2_we ? o_fpu_st2_wdata[63: 0] : i_fpu_st2[63: 0];
            3'd3:    f_mm_read = o_fpu_st3_we ? o_fpu_st3_wdata[63: 0] : i_fpu_st3[63: 0];
            3'd4:    f_mm_read = o_fpu_st4_we ? o_fpu_st4_wdata[63: 0] : i_fpu_st4[63: 0];
            3'd5:    f_mm_read = o_fpu_st5_we ? o_fpu_st5_wdata[63: 0] : i_fpu_st5[63: 0];
            3'd6:    f_mm_read = o_fpu_st6_we ? o_fpu_st6_wdata[63: 0] : i_fpu_st6[63: 0];
            default: f_mm_read = o_fpu_st7_we ? o_fpu_st7_wdata[63: 0] : i_fpu_st7[63: 0];
        endcase
    endfunction

    function automatic logic [2: 0] f_wide_beats(input logic [7: 0] subop);
        return (subop == `MMX_OP_MOVD) ? 3'd1 : 3'd2;
    endfunction

    assign mmx_subop   = i_uop.uop_immediate[ 7: 0];
    assign mmx_imm8    = i_uop.uop_immediate[15: 8];
    assign mmx_src_idx = ((uop_is_mmx) && is_store) ?
                         i_uop.uop_src3_reg : i_uop.uop_src1_reg;
    assign mmx_dest_val    = f_mm_read(i_uop.uop_dest_reg);
    assign mmx_src_reg_val = f_mm_read(mmx_src_idx);
    assign mmx_src_val     = (mem_access && !is_store && (uop_is_mmx)) ?
                             wide_rdata_final[63: 0] : mmx_src_reg_val;
    assign mmx_store_val  = f_mm_read(i_uop.uop_src3_reg);
    assign wide_req_beats = f_wide_beats(mmx_subop);
    assign table_store    = uop_is_misc && ((immediate[7: 0] == `MISC_SUB_SGDT) ||
                                         (immediate[7: 0] == `MISC_SUB_SIDT));
    assign wide_req_wdata = table_store ?
                             ((immediate[7: 0] == `MISC_SUB_SGDT) ?
                              {80'h0, i_gdtr_base, i_gdtr_limit} :
                              {80'h0, i_idtr_base, i_idtr_limit}) :
                             x87_mem64 ? {48'd0, x87_mem_wdata_hi, x87_result.mem_write_data} :
                             (uop_is_mmx) ? {64'h0, mmx_store_val} :
                             128'h0;
    assign wide_rdata_final = wide_rdata_r |
                              ((load_pending_r & i_mem_done & wide_active_r) ?
                               ({96'h0, i_mem_rdata} << (wide_beat_r * 32)) : 128'h0);
    assign wide_done_now = load_pending_r & i_mem_done & wide_active_r &
                           (wide_beat_r + 3'd1 == wide_beats_r);
    exu_bound_check u_bound_check (
        .i_word    (mem_size_is_word),
        .i_value   (src3_data),
        .i_lower   (wide_rdata_r[31: 0]),
        .i_upper   (mem_operand),
        .o_outside (bound_outside)
    );
    assign aux_reg_beat = i_uop_valid & ~load_pending_r & ~mem_op_complete_eff &
                           (~aux_wb_done_r | uop_changed) & ~mem_access;
    assign aux_mem_beat = wide_done_now;
    assign aux_wr_en    = aux_reg_beat | aux_mem_beat;

    // Mmx
    logic [63: 0] mmx_exec_result_paddb;
    logic [63: 0] mmx_exec_result_paddw;
    logic [63: 0] mmx_exec_result_paddd;
    logic [63: 0] mmx_exec_result_psubb;
    logic [63: 0] mmx_exec_result_psubw;
    logic [63: 0] mmx_exec_result_psubd;
    logic [63: 0] mmx_exec_result_paddsb;
    logic [63: 0] mmx_exec_result_paddsw;
    logic [63: 0] mmx_exec_result_paddusb;
    logic [63: 0] mmx_exec_result_paddusw;
    logic [63: 0] mmx_exec_result_psubsb;
    logic [63: 0] mmx_exec_result_psubsw;
    logic [63: 0] mmx_exec_result_psubusb;
    logic [63: 0] mmx_exec_result_psubusw;
    logic [63: 0] mmx_exec_result_pmullw;
    logic [63: 0] mmx_exec_result_pmulhw;
    logic [63: 0] mmx_exec_result_pmaddwd;
    logic [63: 0] mmx_exec_result_pcmpeqb;
    logic [63: 0] mmx_exec_result_pcmpeqw;
    logic [63: 0] mmx_exec_result_pcmpeqd;
    logic [63: 0] mmx_exec_result_pcmpgtb;
    logic [63: 0] mmx_exec_result_pcmpgtw;
    logic [63: 0] mmx_exec_result_pcmpgtd;
    logic [63: 0] mmx_exec_result_pand;
    logic [63: 0] mmx_exec_result_pandn;
    logic [63: 0] mmx_exec_result_por;
    logic [63: 0] mmx_exec_result_pxor;
    logic [63: 0] mmx_exec_result_psllw;
    logic [63: 0] mmx_exec_result_psllw_imm;
    logic [63: 0] mmx_exec_result_pslld;
    logic [63: 0] mmx_exec_result_pslld_imm;
    logic [63: 0] mmx_exec_result_psllq;
    logic [63: 0] mmx_exec_result_psllq_imm;
    logic [63: 0] mmx_exec_result_psrlw;
    logic [63: 0] mmx_exec_result_psrlw_imm;
    logic [63: 0] mmx_exec_result_psrld;
    logic [63: 0] mmx_exec_result_psrld_imm;
    logic [63: 0] mmx_exec_result_psrlq;
    logic [63: 0] mmx_exec_result_psrlq_imm;
    logic [63: 0] mmx_exec_result_psraw;
    logic [63: 0] mmx_exec_result_psraw_imm;
    logic [63: 0] mmx_exec_result_psrad;
    logic [63: 0] mmx_exec_result_psrad_imm;
    logic [63: 0] mmx_exec_result_packsswb;
    logic [63: 0] mmx_exec_result_packssdw;
    logic [63: 0] mmx_exec_result_packuswb;
    logic [63: 0] mmx_exec_result_punpcklbw;
    logic [63: 0] mmx_exec_result_punpcklwd;
    logic [63: 0] mmx_exec_result_punpckldq;
    logic [63: 0] mmx_exec_result_punpckhbw;
    logic [63: 0] mmx_exec_result_punpckhwd;
    logic [63: 0] mmx_exec_result_punpckhdq;

    exu_mmx_paddb u_mmx_exec_paddb (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_paddb)
    );
    exu_mmx_paddw u_mmx_exec_paddw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_paddw)
    );
    exu_mmx_paddd u_mmx_exec_paddd (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_paddd)
    );
    exu_mmx_psubb u_mmx_exec_psubb (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psubb)
    );
    exu_mmx_psubw u_mmx_exec_psubw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psubw)
    );
    exu_mmx_psubd u_mmx_exec_psubd (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psubd)
    );
    exu_mmx_paddsb u_mmx_exec_paddsb (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_paddsb)
    );
    exu_mmx_paddsw u_mmx_exec_paddsw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_paddsw)
    );
    exu_mmx_paddusb u_mmx_exec_paddusb (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_paddusb)
    );
    exu_mmx_paddusw u_mmx_exec_paddusw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_paddusw)
    );
    exu_mmx_psubsb u_mmx_exec_psubsb (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psubsb)
    );
    exu_mmx_psubsw u_mmx_exec_psubsw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psubsw)
    );
    exu_mmx_psubusb u_mmx_exec_psubusb (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psubusb)
    );
    exu_mmx_psubusw u_mmx_exec_psubusw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psubusw)
    );
    exu_mmx_pmullw u_mmx_exec_pmullw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pmullw)
    );
    exu_mmx_pmulhw u_mmx_exec_pmulhw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pmulhw)
    );
    exu_mmx_pmaddwd u_mmx_exec_pmaddwd (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pmaddwd)
    );
    exu_mmx_pcmpeqb u_mmx_exec_pcmpeqb (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pcmpeqb)
    );
    exu_mmx_pcmpeqw u_mmx_exec_pcmpeqw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pcmpeqw)
    );
    exu_mmx_pcmpeqd u_mmx_exec_pcmpeqd (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pcmpeqd)
    );
    exu_mmx_pcmpgtb u_mmx_exec_pcmpgtb (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pcmpgtb)
    );
    exu_mmx_pcmpgtw u_mmx_exec_pcmpgtw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pcmpgtw)
    );
    exu_mmx_pcmpgtd u_mmx_exec_pcmpgtd (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pcmpgtd)
    );
    exu_mmx_pand u_mmx_exec_pand (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pand)
    );
    exu_mmx_pandn u_mmx_exec_pandn (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pandn)
    );
    exu_mmx_por u_mmx_exec_por (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_por)
    );
    exu_mmx_pxor u_mmx_exec_pxor (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pxor)
    );
    exu_mmx_psllw u_mmx_exec_psllw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psllw)
    );
    exu_mmx_psllw_imm u_mmx_exec_psllw_imm (
        .i_src1   (mmx_dest_val),
        .i_imm8   (mmx_imm8),
        .o_result (mmx_exec_result_psllw_imm)
    );
    exu_mmx_pslld u_mmx_exec_pslld (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_pslld)
    );
    exu_mmx_pslld_imm u_mmx_exec_pslld_imm (
        .i_src1   (mmx_dest_val),
        .i_imm8   (mmx_imm8),
        .o_result (mmx_exec_result_pslld_imm)
    );
    exu_mmx_psllq u_mmx_exec_psllq (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psllq)
    );
    exu_mmx_psllq_imm u_mmx_exec_psllq_imm (
        .i_src1   (mmx_dest_val),
        .i_imm8   (mmx_imm8),
        .o_result (mmx_exec_result_psllq_imm)
    );
    exu_mmx_psrlw u_mmx_exec_psrlw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psrlw)
    );
    exu_mmx_psrlw_imm u_mmx_exec_psrlw_imm (
        .i_src1   (mmx_dest_val),
        .i_imm8   (mmx_imm8),
        .o_result (mmx_exec_result_psrlw_imm)
    );
    exu_mmx_psrld u_mmx_exec_psrld (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psrld)
    );
    exu_mmx_psrld_imm u_mmx_exec_psrld_imm (
        .i_src1   (mmx_dest_val),
        .i_imm8   (mmx_imm8),
        .o_result (mmx_exec_result_psrld_imm)
    );
    exu_mmx_psrlq u_mmx_exec_psrlq (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psrlq)
    );
    exu_mmx_psrlq_imm u_mmx_exec_psrlq_imm (
        .i_src1   (mmx_dest_val),
        .i_imm8   (mmx_imm8),
        .o_result (mmx_exec_result_psrlq_imm)
    );
    exu_mmx_psraw u_mmx_exec_psraw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psraw)
    );
    exu_mmx_psraw_imm u_mmx_exec_psraw_imm (
        .i_src1   (mmx_dest_val),
        .i_imm8   (mmx_imm8),
        .o_result (mmx_exec_result_psraw_imm)
    );
    exu_mmx_psrad u_mmx_exec_psrad (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_psrad)
    );
    exu_mmx_psrad_imm u_mmx_exec_psrad_imm (
        .i_src1   (mmx_dest_val),
        .i_imm8   (mmx_imm8),
        .o_result (mmx_exec_result_psrad_imm)
    );
    exu_mmx_packsswb u_mmx_exec_packsswb (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_packsswb)
    );
    exu_mmx_packssdw u_mmx_exec_packssdw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_packssdw)
    );
    exu_mmx_packuswb u_mmx_exec_packuswb (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_packuswb)
    );
    exu_mmx_punpcklbw u_mmx_exec_punpcklbw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_punpcklbw)
    );
    exu_mmx_punpcklwd u_mmx_exec_punpcklwd (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_punpcklwd)
    );
    exu_mmx_punpckldq u_mmx_exec_punpckldq (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_punpckldq)
    );
    exu_mmx_punpckhbw u_mmx_exec_punpckhbw (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_punpckhbw)
    );
    exu_mmx_punpckhwd u_mmx_exec_punpckhwd (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_punpckhwd)
    );
    exu_mmx_punpckhdq u_mmx_exec_punpckhdq (
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .o_result (mmx_exec_result_punpckhdq)
    );

    always_comb begin
        mmx_result = 64'd0;
        unique case (mmx_subop)
            `MMX_OP_PADDB: mmx_result = mmx_exec_result_paddb;
            `MMX_OP_PADDW: mmx_result = mmx_exec_result_paddw;
            `MMX_OP_PADDD: mmx_result = mmx_exec_result_paddd;
            `MMX_OP_PSUBB: mmx_result = mmx_exec_result_psubb;
            `MMX_OP_PSUBW: mmx_result = mmx_exec_result_psubw;
            `MMX_OP_PSUBD: mmx_result = mmx_exec_result_psubd;
            `MMX_OP_PADDSB: mmx_result = mmx_exec_result_paddsb;
            `MMX_OP_PADDSW: mmx_result = mmx_exec_result_paddsw;
            `MMX_OP_PADDUSB: mmx_result = mmx_exec_result_paddusb;
            `MMX_OP_PADDUSW: mmx_result = mmx_exec_result_paddusw;
            `MMX_OP_PSUBSB: mmx_result = mmx_exec_result_psubsb;
            `MMX_OP_PSUBSW: mmx_result = mmx_exec_result_psubsw;
            `MMX_OP_PSUBUSB: mmx_result = mmx_exec_result_psubusb;
            `MMX_OP_PSUBUSW: mmx_result = mmx_exec_result_psubusw;
            `MMX_OP_PMULLW: mmx_result = mmx_exec_result_pmullw;
            `MMX_OP_PMULHW: mmx_result = mmx_exec_result_pmulhw;
            `MMX_OP_PMADDWD: mmx_result = mmx_exec_result_pmaddwd;
            `MMX_OP_PCMPEQB: mmx_result = mmx_exec_result_pcmpeqb;
            `MMX_OP_PCMPEQW: mmx_result = mmx_exec_result_pcmpeqw;
            `MMX_OP_PCMPEQD: mmx_result = mmx_exec_result_pcmpeqd;
            `MMX_OP_PCMPGTB: mmx_result = mmx_exec_result_pcmpgtb;
            `MMX_OP_PCMPGTW: mmx_result = mmx_exec_result_pcmpgtw;
            `MMX_OP_PCMPGTD: mmx_result = mmx_exec_result_pcmpgtd;
            `MMX_OP_PAND: mmx_result = mmx_exec_result_pand;
            `MMX_OP_PANDN: mmx_result = mmx_exec_result_pandn;
            `MMX_OP_POR: mmx_result = mmx_exec_result_por;
            `MMX_OP_PXOR: mmx_result = mmx_exec_result_pxor;
            `MMX_OP_PSLLW: mmx_result = mmx_exec_result_psllw;
            `MMX_OP_PSLLW_IMM: mmx_result = mmx_exec_result_psllw_imm;
            `MMX_OP_PSLLD: mmx_result = mmx_exec_result_pslld;
            `MMX_OP_PSLLD_IMM: mmx_result = mmx_exec_result_pslld_imm;
            `MMX_OP_PSLLQ: mmx_result = mmx_exec_result_psllq;
            `MMX_OP_PSLLQ_IMM: mmx_result = mmx_exec_result_psllq_imm;
            `MMX_OP_PSRLW: mmx_result = mmx_exec_result_psrlw;
            `MMX_OP_PSRLW_IMM: mmx_result = mmx_exec_result_psrlw_imm;
            `MMX_OP_PSRLD: mmx_result = mmx_exec_result_psrld;
            `MMX_OP_PSRLD_IMM: mmx_result = mmx_exec_result_psrld_imm;
            `MMX_OP_PSRLQ: mmx_result = mmx_exec_result_psrlq;
            `MMX_OP_PSRLQ_IMM: mmx_result = mmx_exec_result_psrlq_imm;
            `MMX_OP_PSRAW: mmx_result = mmx_exec_result_psraw;
            `MMX_OP_PSRAW_IMM: mmx_result = mmx_exec_result_psraw_imm;
            `MMX_OP_PSRAD: mmx_result = mmx_exec_result_psrad;
            `MMX_OP_PSRAD_IMM: mmx_result = mmx_exec_result_psrad_imm;
            `MMX_OP_PACKSSWB: mmx_result = mmx_exec_result_packsswb;
            `MMX_OP_PACKSSDW: mmx_result = mmx_exec_result_packssdw;
            `MMX_OP_PACKUSWB: mmx_result = mmx_exec_result_packuswb;
            `MMX_OP_PUNPCKLBW: mmx_result = mmx_exec_result_punpcklbw;
            `MMX_OP_PUNPCKLWD: mmx_result = mmx_exec_result_punpcklwd;
            `MMX_OP_PUNPCKLDQ: mmx_result = mmx_exec_result_punpckldq;
            `MMX_OP_PUNPCKHBW: mmx_result = mmx_exec_result_punpckhbw;
            `MMX_OP_PUNPCKHWD: mmx_result = mmx_exec_result_punpckhwd;
            `MMX_OP_PUNPCKHDQ: mmx_result = mmx_exec_result_punpckhdq;
            default: mmx_result = 64'd0;
        endcase
    end

    exu_rdtsc u_rdtsc (
        .i_enable     (1'b1),
        .i_write      (msr_valid && msr_write && (msr_address == 32'h0000_0010)),
        .i_write_data ({i_gpr_edx, src1_data}),
        .o_tsc        (tsc_value),
        .clk          (clk),
        .rst_n        (rst_n)
    );

    assign rdpmc_access_fault = !pmc_valid ||
                                (!i_cr4_data[8] && (i_vm || (i_cr0_data[0] && (i_cpl != 2'b00))));
    assign msr_access_fault   = !msr_address_valid || i_vm || (i_cr0_data[0] && (i_cpl != 2'b00));
    assign rdtsc_access_fault = i_cr4_data[2] && (i_vm || (i_cr0_data[0] && (i_cpl != 2'b00)));
    assign msr_valid          = uop_issue_ok & !msr_access_fault & (uop_is_misc) &
                         ((imm_sub_is_rdmsr) |
                          (imm_sub_is_wrmsr));
    assign msr_write   = (imm_sub_is_wrmsr);
    assign msr_address = src2_data;

    exu_msr u_msr (
        .i_valid         (msr_valid),
        .i_write         (msr_write),
        .i_address       (msr_address),
        .i_eax           (src1_data),
        .i_edx           (i_gpr_edx),
        .i_tsc           (tsc_value),
        .i_pmc_user      (i_vm || (i_cr0_data[0] && (i_cpl != 2'b00))),
        .o_pmc_valid     (pmc_valid),
        .o_pmc_data      (pmc_data),
        .o_address_valid (msr_address_valid),
        .o_eax           (msr_eax),
        .o_edx           (msr_edx),
        .o_sysenter_cs   (msr_sysenter_cs),
        .o_sysenter_esp  (msr_sysenter_esp),
        .o_sysenter_eip  (msr_sysenter_eip),
        .clk             (clk),
        .rst_n           (rst_n)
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
    always_comb begin
        mmx_rf_we    = 1'b0;
        mmx_rf_waddr = i_uop.uop_dest_reg;
        mmx_rf_wdata = 64'd0;
        if (aux_wr_en && uop_is_mmx) begin
            if (mmx_subop == `MMX_OP_MOVD) begin
                mmx_rf_we    = movd_rf_we;
                mmx_rf_wdata = movd_rf_data;
            end else if (mmx_subop == `MMX_OP_MOVQ) begin
                mmx_rf_we    = movq_rf_we;
                mmx_rf_wdata = movq_rf_data;
            end else begin
                mmx_rf_we    = 1'b1;
                mmx_rf_wdata = mmx_result;
            end
        end
    end

    assign rdtsc_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                      (uop_is_misc) & !rdtsc_access_fault & (immediate[7: 0] == `MISC_SUB_RDTSC);
    assign rdpmc_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                      (uop_is_misc) & !rdpmc_access_fault & (immediate[7: 0] == `MISC_SUB_RDPMC);
    assign rdmsr_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                      (uop_is_misc) & !msr_access_fault & (imm_sub_is_rdmsr);
    assign cmpxchg8b_wb = wide_done_now & (uop_is_cmpxchg8b) &
                          ~cmpxchg8b_store_r & ~cmpxchg8b_eq;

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
            wide_rdata_r            <= 128'h0;
            wide_wdata_r            <= 128'h0;
            cmpxchg8b_store_r       <= 1'b0;
            aux_wb_done_r           <= 1'b0;
            ldt_selector_r          <= 16'h0;
            tr_selector_r           <= 16'h0;
            for (int i = 0; i < 8; i++) begin
                dr_shadow[i]        <= 32'h0;
                testreg_shadow[i]   <= 32'h0;
            end
        end else begin
            if (ldt_we)
                ldt_selector_r <= ldt_wdata;
            if (tr_sel_we)
                tr_selector_r <= tr_sel_wdata;
            if (dr_we)
                dr_shadow[dr_widx] <= dr_wdata;
            if (testreg_we)
                testreg_shadow[testreg_widx] <= testreg_wdata;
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
            if (aux_wr_en && uop_is_mmx)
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
                (((uop_is_push) &
                  (tag_is_pusha)) |
                 ((uop_is_pop) &
                  (tag_is_popa))) &
                ~pusha_active_r) begin
                pusha_active_r   <= 1'b1;
                pusha_is_popa_r  <= (uop_is_pop);
                pusha_step_r     <= 4'd0;
                pusha_esp_base_r <= i_gpr_esp;
                pusha_size_r     <= i_uop.uop_mem_size;
            end
            // Protected-mode segment loads: wait for SLU before retiring (avoids re-issue).
            if (i_uop_valid & i_wrb_ready & i_cr0_data[0] & ~load_pending_r &
                ~far_call_pending_r & ~seg_load_pending_r & ~seg_load_complete_r &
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
                end else if (((uop_is_mmx) || table_store || uop_is_bound || x87_mem64 ||
                     (uop_is_cmpxchg8b)) && mem_access) begin
                    wide_active_r <= 1'b1;
                    wide_beats_r  <= x87_mem80 ? 3'd3 :
                                     (uop_is_cmpxchg8b || table_store || uop_is_bound || x87_mem64) ? 3'd2 : wide_req_beats;
                    wide_beat_r   <= 3'd0;
                    wide_base_r   <= mem_address;
                    wide_rdata_r  <= 128'h0;
                    wide_wdata_r  <= (uop_is_cmpxchg8b) ? 128'h0 : wide_req_wdata;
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
                        movs_data_r <= f_lane_extract(src2_data, i_uop.uop_mem_size, 1'b0);
                    end
                    if (string_kind == `STRING_KIND_SCAS) begin
                        movs_cmp_r <= f_lane_extract(src2_data, i_uop.uop_mem_size, 1'b0);
                    end
                end
                if (uop_is_ret) begin
                    ret_pending_r <= 1'b1;
                end
                if (uop_is_misc) begin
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
                    wide_rdata_r[wide_beat_r * 32 +: 32] <= uop_is_bound ? mem_operand : i_mem_rdata;
                    if (wide_beat_r + 3'd1 < wide_beats_r) begin
                        wide_beat_r      <= wide_beat_r + 3'd1;
                        mem_hold_addr_r  <= uop_is_bound ?
                                            wide_base_r + (mem_size_is_word ? 32'd2 : 32'd4) :
                                            wide_base_r + {27'h0, wide_beat_r + 3'd1, 2'b00};
                        load_pending_r   <= 1'b1;
                        mem_hold_valid_r <= 1'b1;
                        mem_op_complete_r <= 1'b0;
                    end else if ((uop_is_cmpxchg8b) && !cmpxchg8b_store_r) begin
                        cmpxchg8b_store_r  <= 1'b1;
                        wide_beat_r        <= 3'd0;
                        wide_beats_r       <= 3'd2;
                        wide_wdata_r       <= {64'h0, cmpxchg8b_store_data};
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
                end else if ((uop_is_push) &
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
                end else if ((uop_is_pop) &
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
                end else if ((uop_is_misc) &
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
                        mem_hold_wdata_r   <= (uop_is_call) ? immediate : mem_operand;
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
                if ((uop_is_cmp) ||
                    ((uop_is_misc) &&
                     ((misc_is_in) ||
                      (misc_is_out)))) begin
                    // Sticky complete prevents IN/OUT from re-asserting mem_valid
                    // (decode path uses ~load_pending) and double-issuing IO.
                    mem_op_complete_r     <= 1'b1;
                    mem_op_complete_gen_r <= mem_op_gen_eff;
                end
                // Multi-beat continuation only applies to the active UOP_MISC that
                // started the pending sequence — never to PUSH/POP/etc.
                if ((uop_is_misc) &&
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
    logic mem_needs_wait;
    logic multi_beat_mid;
    assign mem_needs_wait = mem_valid ||
                            (far_call_inst && !mem_access && !mem_op_complete_eff &&
                             !far_call_pending_r);
    // Keep multi-beat uops in EXU until the final data beat retires.
    // LGDT/LIDT: retire on beat2 done (far_ind_beat2_ok).
    // Far-ind JMP/CALL: retire only after selector beat (step!=0 + done).
    // MOVS REP: keep uop until all elements finish.
    assign multi_beat_mid =
        (movs_active_r & ~movs_finish_r) |
        (fx_active_r & ~fx_done) |
        (wide_active_r & load_pending_r & ~wide_done_now) |
        (wide_done_now & uop_is_cmpxchg8b & ~cmpxchg8b_store_r) |
        alu_rmw_load |
        (pusha_active_r) |
        (enter_active_r) |
        (far_call_inst && load_pending_r) |
        (stack_mem_source && load_pending_r && !stack_mem_store_r) |
        (pop_mem_inst && load_pending_r && !pop_mem_store_r) |
        (far_call_pending_r && far_call_step_r == 2'd0) |
        far_ind_second_beat_wait;

    // Allow ready on the mem_done beat even while load_pending is still set,
    // otherwise IN/OUT never handshake and re-issue forever after each done pulse.
    // Block ready on multi-beat mid so the uop (and CS override) stays in EXU.
    assign o_stage_ready = i_wrb_ready & ~far_call_pending_r & ~multi_beat_mid & (~trans_req | trans_done) &
                                 (~seg_load_pending_r | i_slu_ready) &
                                 (~load_pending_r | i_mem_done) &
                                 ~(mem_needs_wait & ~load_pending_r);
    assign o_multicycle_stall = (load_pending_r & ~i_mem_done) | far_call_pending_r | (trans_req & ~trans_done) |
                                 multi_beat_mid |
                                 (seg_load_pending_r & ~i_slu_ready) |
                                 (mem_needs_wait & ~load_pending_r);
    assign o_stage_valid = ((i_uop_valid & mem_op_complete_eff) |
                                 (movs_finish_r) |
                                 ((load_pending_r | far_call_pending_r) & i_mem_done &
                                  ~multi_beat_mid) |
                                 (seg_load_pending_r & i_slu_ready) |
                                 (i_uop_valid & seg_load_complete_r) |
                                 (i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                                  ~seg_load_pending_r & ~seg_load_complete_r & ~mem_needs_wait &
                                  ~movs_active_r &
                                  ~(i_cr0_data[0] & seg_load_valid))) & (~trans_req | trans_done);

    // Functional block: Drive GPR write enables for the active destination register and its sub-register forms.
    always_comb begin
        logic [ 2: 0] active_dest;
        active_dest = (far_call_pending_r & i_mem_done) ? 3'd4 :
                      (load_pending_r & i_mem_done &
                       (uop_is_string) &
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
              (~exu_opcode_is_alu(uop_opcode) | (uop_is_cmp) |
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
            (uop_is_mov) & ~mem_access & has_imm &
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
                    3'd0: o_wrb_gpr_enable_AH = 1'b1;
                    3'd1: o_wrb_gpr_enable_CH = 1'b1;
                    3'd2: o_wrb_gpr_enable_DH = 1'b1;
                    3'd3: o_wrb_gpr_enable_BH = 1'b1;
                    default: ;
                endcase
            end else begin
                unique case (active_dest)
                    3'd0: o_wrb_gpr_enable_AL = 1'b1;
                    3'd1: o_wrb_gpr_enable_CL = 1'b1;
                    3'd2: o_wrb_gpr_enable_DL = 1'b1;
                    3'd3: o_wrb_gpr_enable_BL = 1'b1;
                    default: ;
                endcase
            end
        end
        // Narrow byte and 16-bit writeback for ALU/MOV: write only the *L/*H or AX lane of the destination register,
        // preventing a full-width result from clobbering the upper parent register (ADD AL,1 once wrote a 32-bit sum into EAX).
        // dest lane: register form = r/m (rm_high); memory load direction = eee (reg_high).
        if (write_gpr &&
            (((alu_mask_en || exu_opcode_is_shift(uop_opcode) ||
               (uop_opcode == `UOP_SETCC) || (uop_opcode == `UOP_BTS) ||
               (uop_opcode == `UOP_BTR) || (uop_opcode == `UOP_BTC) ||
               (uop_opcode == `UOP_XADD) || (uop_opcode == `UOP_CMPXCHG) || (uop_opcode == `UOP_XCHG) ||
               (uop_is_flag_ctrl && immediate[7: 0] == 8'h08) ||
               (uop_is_misc && immediate[7: 0] >= `MISC_SUB_AAA &&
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
            if (mem_size_is_byte && !mov_extend_inst) begin
                if (alu_dest_high || shift_high_byte) begin
                    unique case (active_dest)
                        3'd0: o_wrb_gpr_enable_AH = 1'b1;
                        3'd1: o_wrb_gpr_enable_CH = 1'b1;
                        3'd2: o_wrb_gpr_enable_DH = 1'b1;
                        3'd3: o_wrb_gpr_enable_BH = 1'b1;
                        default: ;
                    endcase
                end else begin
                    unique case (active_dest)
                        3'd0: o_wrb_gpr_enable_AL = 1'b1;
                        3'd1: o_wrb_gpr_enable_CL = 1'b1;
                        3'd2: o_wrb_gpr_enable_DL = 1'b1;
                        3'd3: o_wrb_gpr_enable_BL = 1'b1;
                        default: ;
                    endcase
                end
            end else begin
                unique case (active_dest)
                    3'd0: o_wrb_gpr_enable_AX = 1'b1;
                    3'd1: o_wrb_gpr_enable_CX = 1'b1;
                    3'd2: o_wrb_gpr_enable_DX = 1'b1;
                    3'd3: o_wrb_gpr_enable_BX = 1'b1;
                    3'd4: o_wrb_gpr_enable_SP = 1'b1;
                    3'd5: o_wrb_gpr_enable_BP = 1'b1;
                    3'd6: o_wrb_gpr_enable_SI = 1'b1;
                    3'd7: o_wrb_gpr_enable_DI = 1'b1;
                    default: ;
                endcase
            end
        end
        // LODSB/LODSW: only touch AL or AX; do not clear AH via full EAX enable.
        if (load_pending_r & i_mem_done & (uop_is_string) &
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
            (uop_is_misc) & (imm_sub_is_leave)) begin
            o_wrb_gpr_enable_ESP = 1'b1;
            o_wrb_gpr_enable_SP  = 1'b1;
        end
        // POP/RET: update ESP only on the mem_done cycle (not while
        // mem_op_complete is sticky — RF may already hold ESP+4 and src1 may
        // have been refreshed, which would add 4 again).
        if (load_pending_r & i_mem_done &
            ((uop_is_pop) | (uop_is_ret) |
             ((uop_is_misc) &
              ((misc_is_pop_seg) |
               (misc_is_push_seg))))) begin
            o_wrb_gpr_enable_ESP = (uop_is_ret) ? i_stack_addr_32 :
                                   pop_mem_inst ? (pop_mem_store_r && !pop_mem_stack16) : 1'b1;
            o_wrb_gpr_enable_SP  = !pop_mem_inst || pop_mem_store_r;
        end
        if (load_pending_r && i_mem_done && stack_mem_source && stack_mem_store_r) begin
            o_wrb_gpr_enable_ESP = !stack_mem_stack16;
            o_wrb_gpr_enable_SP  = stack_mem_stack16;
        end
        // POPA: write the destination register at each step (step 3 corresponds to the original ESP slot and is skipped); commit final ESP separately
        if (load_pending_r & i_mem_done & pusha_active_r & pusha_is_popa_r) begin
            o_wrb_gpr_enable_EAX = 1'b0;
            o_wrb_gpr_enable_AX  = 1'b0;
            o_wrb_gpr_enable_AL  = 1'b0;
            o_wrb_gpr_enable_AH  = 1'b0;
            o_wrb_gpr_enable_ESP = 1'b0;
            o_wrb_gpr_enable_SP  = 1'b0;
            if (pusha_step_r != 4'd3) begin
                if (mem_size_is_word) begin
                    unique case (pusha_step_r)
                        4'd0: o_wrb_gpr_enable_DI = 1'b1;
                        4'd1: o_wrb_gpr_enable_SI = 1'b1;
                        4'd2: o_wrb_gpr_enable_BP = 1'b1;
                        4'd4: o_wrb_gpr_enable_BX = 1'b1;
                        4'd5: o_wrb_gpr_enable_DX = 1'b1;
                        4'd6: o_wrb_gpr_enable_CX = 1'b1;
                        4'd7: o_wrb_gpr_enable_AX = 1'b1;
                        default: ;
                    endcase
                end else begin
                    unique case (pusha_step_r)
                        4'd0: o_wrb_gpr_enable_EDI = 1'b1;
                        4'd1: o_wrb_gpr_enable_ESI = 1'b1;
                        4'd2: o_wrb_gpr_enable_EBP = 1'b1;
                        4'd4: o_wrb_gpr_enable_EBX = 1'b1;
                        4'd5: o_wrb_gpr_enable_EDX = 1'b1;
                        4'd6: o_wrb_gpr_enable_ECX = 1'b1;
                        4'd7: o_wrb_gpr_enable_EAX = 1'b1;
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
            (uop_is_misc) & (imm_sub_is_enter) &
            (enter_step_r == enter_level_r) & ~enter_load_phase_r) begin
            o_wrb_gpr_enable_ESP = 1'b1;
            o_wrb_gpr_enable_SP  = 1'b1;
            o_wrb_gpr_enable_EBP = 1'b1;
            o_wrb_gpr_enable_BP  = 1'b1;
        end
        // RDTSC/RDMSR/CMPXCHG8B: write EAX/EDX (or EAX only) together
        if (rdtsc_wb | rdmsr_wb | rdpmc_wb | cmpxchg8b_wb) begin
            o_wrb_gpr_enable_EAX = 1'b1;
            o_wrb_gpr_enable_AX  = 1'b1;
            o_wrb_gpr_enable_AL  = 1'b1;
            o_wrb_gpr_enable_AH  = 1'b1;
            if (rdtsc_wb | rdmsr_wb | rdpmc_wb | cmpxchg8b_wb) begin
                o_wrb_gpr_enable_EDX = 1'b1;
                o_wrb_gpr_enable_DX  = 1'b1;
                o_wrb_gpr_enable_DL  = 1'b1;
                o_wrb_gpr_enable_DH  = 1'b1;
            end
        end
        // CPUID: write EAX/EBX/ECX/EDX together
        if (i_uop_valid & ~load_pending_r & ~far_call_pending_r &
            (uop_is_misc) & (imm_sub_is_cpuid)) begin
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
        if (write_gpr && i_uop_valid && !load_pending_r && (uop_is_misc)) begin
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
        if (write_gpr && uop_opcode == `UOP_X87 && i_uop.uop_eee == `EXE_X87_FSTSW && !mem_access) begin
            o_wrb_gpr_enable_EAX = 1'b0;
            o_wrb_gpr_enable_AX  = 1'b1;
            o_wrb_gpr_enable_AL  = 1'b0;
            o_wrb_gpr_enable_AH  = 1'b0;
        end
        if (far_ret_commit)
            o_wrb_gpr_enable_SP = 1'b1;
        if (far_call_pending_r && far_call_step_r == 2'd1 && i_mem_done)
            o_wrb_gpr_enable_ESP = !far_call_stack16;
        // Accumulator multiply and divide write both halves of the result.
        if (muldiv_wb && !exc_de_valid) begin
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

    logic [31: 0] xchg_acc_data;
    assign xchg_acc_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                           (uop_is_xchg) & (dest_reg != 3'd0) &
                           (i_uop.uop_src1_reg == 3'd0);
    assign xchg_acc_data = (mem_size_is_word) ?
                           {src1_data[31: 16], src2_data[15: 0]} : src2_data;

    logic         cpuid_wb;
    assign cpuid_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                      (uop_is_misc) & (imm_sub_is_cpuid);

    assign o_wrb_gpr_data_EAX = (exchange_aux_wb && exchange_aux_reg == 3'd0) ? exchange_aux_data :
                                cpuid_wb ? cpuid_eax :
                                rdtsc_wb ? tsc_value[31: 0] :
                                rdmsr_wb ? msr_eax :
                                rdpmc_wb ? pmc_data[31: 0] :
                                cmpxchg8b_wb ? wide_rdata_final[31: 0] :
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
                                (uop_is_misc && imm_sub_is_leave) ?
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
                                 (uop_is_misc) &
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
                                 ((uop_is_pop) |
                                  ((uop_is_misc) &
                                   ((misc_is_pop_seg) |
                                    (misc_is_push_seg))))) ?
                                ((uop_is_misc) &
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
                                 (uop_is_misc) &
                                 (imm_sub_is_enter) &
                                 (enter_step_r == enter_level_r) &
                                 ~enter_load_phase_r) ?
                                ((enter_step_r == 6'd0) ? mem_hold_addr_r :
                                                         enter_frame_r) :
                                tmp_result;
    assign far_ret_sp16 = i_gpr_esp[15: 0] + far_ret_slot_bytes + far_ret_slot_bytes +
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
    assign seg_load_reg_issue = uop_issue_ok & ~seg_load_pending_r;
    assign seg_load_mem_done  = load_pending_r & i_mem_done;
    assign seg_load_far_done  = far_call_pending_r & i_mem_done & (far_call_step_r == 2'd1);
    assign o_seg_load_valid   = seg_load_valid & ~seg_load_complete_r &
                                    (seg_load_reg_issue | seg_load_mem_done | seg_load_far_done);
    assign o_seg_load_op_type      = seg_load_op_type;
    assign o_seg_load_target_index = seg_load_target_index;
    assign o_seg_load_selector     = seg_load_selector;
    assign o_seg_load_far_offset   = seg_load_far_offset;
    assign o_seg_load_far_selector = seg_load_far_selector;
    assign wrb_data_valid          = (i_uop_valid && ~load_pending_r) |
                                     (load_pending_r & i_mem_done);
    assign o_exc_ud_valid          = exc_ud_valid & uop_issue_ok;
    assign o_exc_de_valid          = exc_de_valid && !far_call_pending_r && wrb_data_valid;
    assign o_exc_gp_valid          = exc_gp_valid & uop_issue_ok;
    assign o_exc_br_valid          = wide_done_now & uop_is_bound & bound_outside;
    assign o_far_ret_new_esp_valid = far_ret_new_esp_valid & uop_issue_ok;
    assign o_far_ret_new_esp       = far_ret_new_esp;

    assign o_wrb_flags_enable = wrb_data_valid && write_flags;
    assign o_wrb_flags_data   = flags_data;

    assign o_wrb_ip_enable  = wrb_data_valid && write_ip;
    assign o_wrb_ip_data    = ip_data;
    assign o_fast_seg_valid = wrb_data_valid && fast_seg_allowed && (i_uop.uop_opcode == `UOP_MISC) &&
                              ((immediate[7: 0] == `MISC_SUB_SYSENTER) ||
                               (immediate[7: 0] == `MISC_SUB_SYSEXIT));
    assign o_fast_seg_exit = (immediate[7: 0] == `MISC_SUB_SYSEXIT);
    assign o_fast_seg_base = {msr_sysenter_cs[15: 2], 2'b00};

    // While load_pending: non-IO keeps request for LSU→mem_start handshake; IO was a
    // one-cycle pulse (holding it high re-fires lsu_memory_stage forever).
    // Drop valid on mem_done / mem_op_complete so lsu_access_memory cannot re-enter
    // S_WAIT from S_IDLE while EXU still has load_pending set.
    assign mem_valid_hold = (mem_hold_io_r & ~str_io_hold) ? 1'b0 :
                            (mem_hold_valid_r & ~i_mem_done);
    assign mem_valid_issue = (i_uop_valid | far_call_pending_r) && mem_valid;
    assign o_mem_valid     = mem_op_complete_eff ? 1'b0 :
                             load_pending_r ? mem_valid_hold : mem_valid_issue;
    assign o_mem_write_enable = load_pending_r ? mem_hold_we_r :
                                (i_uop_valid && mem_write_enable);
    assign mem_size_far_call = far_call_op16 ? 2'b01 : 2'b10;
    assign o_mem_size        =
                               (fx_active_r && fx_env_r && !fx_env_32_r && fx_beat_r == fx_last_beat_r) ? 2'b01 :
                               (fx_op || fx_active_r) ? 2'b10 :
                               (x87_mem64 && !wide_active_r) ? 2'b10 :
                               (wide_active_r && uop_is_bound) ? i_uop.uop_mem_size :
                               wide_active_r ? (((table_store && wide_beat_r == 3'd1) ||
                                                 (x87_mem80 && wide_beat_r == 3'd2)) ? 2'b01 : 2'b10) :
                               table_store ? 2'b10 :
                               far_call_pending_r ? mem_size_far_call :
                               (movs_active_r | movs_finish_r) ? movs_size_r :
                               i_uop.uop_mem_size;
    assign o_mem_address       = load_pending_r ? mem_hold_addr_r : mem_address;
    assign mem_write_data_hold = fx_active_r ? fx_image_r[fx_beat_r * 32 +: 32] :
                                 wide_active_r ?
                                 wide_wdata_r[wide_beat_r * 32 +: 32] : mem_hold_wdata_r;
    assign o_mem_write_data = load_pending_r ? mem_write_data_hold : mem_write_data;
    assign o_data_io_access = load_pending_r ? mem_hold_io_r : data_io_access;
    // STRING segment selection: phase0 loads of MOVS/CMPS/LODS/OUTS use DS;
    // MOVS store, CMPS second load, and STOS/SCAS/INS use the uop segment (ES).
    logic str_ds_phase;
    // I/O requests in FSM hold phases (INS loop phase0 read, OUTS phase1 write):
    // use the same multi-cycle handshake as memory accesses until done (MISC IN/OUT remain single-pulse at issue)
    assign str_ins_phase0  = (movs_kind_r == `STRING_KIND_INS) & ~movs_store_phase_r;
    assign str_outs_phase1 = (movs_kind_r == `STRING_KIND_OUTS) & movs_store_phase_r;
    assign str_io_hold     = movs_active_r & mem_hold_io_r &
                         (str_ins_phase0 | str_outs_phase1);
    assign str_ds_phase = movs_active_r ?
                          (f_str_kind_uses_ds(movs_kind_r) & ~movs_store_phase_r) :
                          (string_is_str & f_str_kind_uses_ds(string_kind));
    assign stack_segment_override = far_call_pending_r ||
                                    (stack_mem_source && stack_mem_store_r) ||
                                    (pop_mem_inst && !pop_mem_store_r);
    assign str_ds_force    = str_ds_phase && (load_pending_r || mem_valid);
    assign o_lsu_seg_force = stack_segment_override || str_ds_force;
    assign o_lsu_seg_index = stack_segment_override ? `index_reg_seg__SS : `index_reg_seg__DS;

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
