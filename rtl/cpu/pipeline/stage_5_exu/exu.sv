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

module exu (
    // =========================
    // Pipeline handshake
    // =========================
    input  logic                i_uop_valid,
    input  micro_op_t           i_uop,
    output logic o_stage_ready,
    output logic o_stage_valid,
    output logic o_multicycle_stall,
    input  logic i_wrb_ready,

    input  logic         i_mem_done,
    input  logic [31: 0] i_mem_rdata,
    input  logic [31: 0] i_gdtr_base,
    input  logic [15: 0] i_gdtr_limit,
    input  logic [31: 0] i_idtr_base,
    input  logic [15: 0] i_idtr_limit,

    // =========================
    // Operand data from reg_read
    // =========================
    input  logic [31: 0]        i_src1_data,
    input  logic [31: 0]        i_src2_data,
    input  logic [31: 0]        i_src3_data,
    input  logic [31: 0]        i_gpr_eax,
    input  logic [31: 0]        i_gpr_ebx,
    input  logic [31: 0]        i_gpr_edx,
    input  logic [31: 0]        i_gpr_esp,
    input  logic                i_stack_addr_32,
    input  logic [31: 0]        i_gpr_ebp,
    input  logic [31: 0]        i_gpr_ecx,
    input  logic [31: 0]        i_gpr_esi,
    input  logic [31: 0]        i_gpr_edi,
    input  logic [31: 0]        i_cr0_data,
    input  logic [ 1: 0]        i_cpl,
    input  logic                i_vm,
    input  logic [31: 0]        i_cr2_data,
    input  logic [31: 0]        i_cr3_data,
    input  logic [31: 0]        i_cr4_data,
    input  logic [31: 0]        i_eip,
    input  logic [15: 0]        i_cs_selector,
    input  logic [ 5: 0][15: 0] i_segment_selector,
    input  logic                i_slu_ready,

    // =========================
    // Flag inputs from reg_read
    // =========================
    input  logic         i_cf,
    input  logic         i_pf,
    input  logic         i_af,
    input  logic         i_zf,
    input  logic         i_sf,
    input  logic         i_of,
    input  logic         i_if_flag,
    input  logic         i_df,
    input  logic [ 1: 0] i_iopl,

    // =========================
    // Write-back outputs to cpu_core
    // =========================
    output logic         o_wrb_gpr_enable_EAX,
    output logic         o_wrb_gpr_enable_AX,
    output logic         o_wrb_gpr_enable_AL,
    output logic         o_wrb_gpr_enable_AH,
    output logic         o_wrb_gpr_enable_EBX,
    output logic         o_wrb_gpr_enable_BX,
    output logic         o_wrb_gpr_enable_BL,
    output logic         o_wrb_gpr_enable_BH,
    output logic         o_wrb_gpr_enable_ECX,
    output logic         o_wrb_gpr_enable_CX,
    output logic         o_wrb_gpr_enable_CL,
    output logic         o_wrb_gpr_enable_CH,
    output logic         o_wrb_gpr_enable_EDX,
    output logic         o_wrb_gpr_enable_DX,
    output logic         o_wrb_gpr_enable_DL,
    output logic         o_wrb_gpr_enable_DH,
    output logic         o_wrb_gpr_enable_ESP,
    output logic         o_wrb_gpr_enable_SP,
    output logic         o_wrb_gpr_enable_EBP,
    output logic         o_wrb_gpr_enable_BP,
    output logic         o_wrb_gpr_enable_ESI,
    output logic         o_wrb_gpr_enable_SI,
    output logic         o_wrb_gpr_enable_EDI,
    output logic         o_wrb_gpr_enable_DI,
    output logic [31: 0] o_wrb_gpr_data_EAX,
    output logic [15: 0] o_wrb_gpr_data_AX,
    output logic [ 7: 0] o_wrb_gpr_data_AL,
    output logic [ 7: 0] o_wrb_gpr_data_AH,
    output logic [31: 0] o_wrb_gpr_data_EBX,
    output logic [15: 0] o_wrb_gpr_data_BX,
    output logic [ 7: 0] o_wrb_gpr_data_BL,
    output logic [ 7: 0] o_wrb_gpr_data_BH,
    output logic [31: 0] o_wrb_gpr_data_ECX,
    output logic [15: 0] o_wrb_gpr_data_CX,
    output logic [ 7: 0] o_wrb_gpr_data_CL,
    output logic [ 7: 0] o_wrb_gpr_data_CH,
    output logic [31: 0] o_wrb_gpr_data_EDX,
    output logic [15: 0] o_wrb_gpr_data_DX,
    output logic [ 7: 0] o_wrb_gpr_data_DL,
    output logic [ 7: 0] o_wrb_gpr_data_DH,
    output logic [31: 0] o_wrb_gpr_data_ESP,
    output logic [15: 0] o_wrb_gpr_data_SP,
    output logic [31: 0] o_wrb_gpr_data_EBP,
    output logic [15: 0] o_wrb_gpr_data_BP,
    output logic [31: 0] o_wrb_gpr_data_ESI,
    output logic [15: 0] o_wrb_gpr_data_SI,
    output logic [31: 0] o_wrb_gpr_data_EDI,
    output logic [15: 0] o_wrb_gpr_data_DI,
    output logic         o_wrb_seg_enable_es,
    output logic         o_wrb_seg_enable_cs,
    output logic         o_wrb_seg_enable_ss,
    output logic         o_wrb_seg_enable_ds,
    output logic         o_wrb_seg_enable_fs,
    output logic         o_wrb_seg_enable_gs,
    output logic [15: 0] o_wrb_seg_selector,
    output logic [63: 0] o_wrb_seg_descriptor,

    output logic         o_seg_load_valid,
    output logic [ 1: 0] o_seg_load_op_type,
    output logic [ 2: 0] o_seg_load_target_index,
    output logic [15: 0] o_seg_load_selector,
    output logic [31: 0] o_seg_load_far_offset,
    output logic [15: 0] o_seg_load_far_selector,
    output logic         o_fast_seg_valid,
    output logic         o_fast_seg_exit,
    output logic [15: 0] o_fast_seg_base,

    output logic o_exc_ud_valid,
    output logic o_exc_de_valid,
    output logic o_exc_gp_valid,
    output logic o_exc_br_valid,

    output logic         o_far_ret_new_esp_valid,
    output logic [31: 0] o_far_ret_new_esp,
    output logic         o_wrb_flags_enable,
    output logic [31: 0] o_wrb_flags_data,
    output logic         o_wrb_ip_enable,
    output logic [31: 0] o_wrb_ip_data,

    output logic         o_gdtr_write_enable,
    output logic [15: 0] o_gdtr_write_limit,
    output logic [31: 0] o_gdtr_write_base,
    output logic         o_idtr_write_enable,
    output logic [15: 0] o_idtr_write_limit,
    output logic [31: 0] o_idtr_write_base,
    output logic         o_cr_write_enable,
    output logic [ 2: 0] o_cr_write_index,
    output logic [31: 0] o_cr_write_data,
    output logic         o_invlpg_cmd,
    output logic [31: 0] o_invlpg_linear,
    output logic         o_data_io_access,

    output logic         o_mem_valid,
    output logic         o_mem_write_enable,
    output logic [ 1: 0] o_mem_size,
    output logic [31: 0] o_mem_address,
    output logic [31: 0] o_mem_write_data,
    // MOVS load phase forces DS while uop_seg_index stays ES for the store.
    output logic         o_lsu_seg_force,
    output logic [ 2: 0] o_lsu_seg_index,

    input  logic [79: 0] i_fpu_st0,
    input  logic [79: 0] i_fpu_st1,
    input  logic [79: 0] i_fpu_st2,
    input  logic [79: 0] i_fpu_st3,
    input  logic [79: 0] i_fpu_st4,
    input  logic [79: 0] i_fpu_st5,
    input  logic [79: 0] i_fpu_st6,
    input  logic [79: 0] i_fpu_st7,
    input  logic [15: 0] i_fpu_fcw,
    input  logic [15: 0] i_fpu_fsw,
    output logic         o_fpu_st0_we,
    output logic [79: 0] o_fpu_st0_wdata,
    output logic         o_fpu_st1_we,
    output logic [79: 0] o_fpu_st1_wdata,
    output logic         o_fpu_st2_we,
    output logic [79: 0] o_fpu_st2_wdata,
    output logic         o_fpu_st3_we,
    output logic [79: 0] o_fpu_st3_wdata,
    output logic         o_fpu_st4_we,
    output logic [79: 0] o_fpu_st4_wdata,
    output logic         o_fpu_st5_we,
    output logic [79: 0] o_fpu_st5_wdata,
    output logic         o_fpu_st6_we,
    output logic [79: 0] o_fpu_st6_wdata,
    output logic         o_fpu_st7_we,
    output logic [79: 0] o_fpu_st7_wdata,
    output logic         o_fpu_fsw_we,
    output logic [15: 0] o_fpu_fsw_wdata,
    output logic         o_fpu_fcw_we,
    output logic [15: 0] o_fpu_fcw_wdata,
    output logic         o_fpu_exception,

    output logic         o_software_int_valid,
    output logic [ 7: 0] o_software_int_vector,
    output logic [31: 0] o_software_int_eip,
    output logic         o_iret_valid,

    // =========================
    // Clock and tmp_reset
    // =========================
    input  logic clk,
    input  logic rst_n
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
    assign reg_form_sticky_exempt        = reg_form_sticky_exempt_opcode & ~mem_access;
    assign mem_op_complete_eff = mem_op_complete_r &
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
    assign stack_slot_bytes   = exu_stack_slot_bytes(i_uop.uop_mem_size);
    assign ret_stack_bytes    = stack_slot_bytes;
    assign ret_argument_bytes = has_imm ? {16'h0, immediate[15: 0]} : 32'd0;
    assign ret_next_sp        = src1_data + ret_stack_bytes + ret_argument_bytes;
    assign stack_mem_push_call = (uop_is_push) || (uop_is_call);
    assign stack_mem_source    = stack_mem_push_call && mem_access;
    assign stack_mem_stack16   = !i_stack_addr_32;
    assign stack_mem_push_addr = i_gpr_esp - stack_slot_bytes;
    assign stack_mem_next_sp   = f_stack_wrap(stack_mem_push_addr, stack_mem_stack16);
    assign pop_mem_inst    = (uop_is_pop) && mem_access;
    assign pop_mem_stack16 = !i_cr0_data[0] || mem_size_is_word;
    assign pop_mem_advance_addr = src1_data + stack_slot_bytes;
    assign pop_mem_next_sp = f_stack_wrap(pop_mem_advance_addr, pop_mem_stack16);
    // POP [ESP] addresses its destination after the stack pointer advances.
    assign pop_mem_base = i_uop.uop_src2_reg == `index_reg_gpr_ESP ?
                          (pop_mem_stack16 ? {src1_data[31: 16], pop_mem_next_sp[15: 0]} :
                                             pop_mem_next_sp) : src2_data;
    assign pop_mem_base_term  = i_uop.uop_agu_base ? pop_mem_base : 32'd0;
    assign pop_mem_index_term = i_uop.uop_agu_index ? (src3_data << i_uop.uop_sib_scale) : 32'd0;
    assign pop_mem_disp_term  = displacement;
    assign pop_mem_ea_full    = pop_mem_base_term + pop_mem_index_term + pop_mem_disp_term;
    assign pop_mem_ea              = f_stack_wrap(pop_mem_ea_full, !i_uop.uop_addr_32);
    // Decoded uop opcode / immediate predicates shared across EXU logic.
    assign uop_is_misc = (uop_opcode == `UOP_MISC);
    assign uop_is_pop = (uop_opcode == `UOP_POP);
    assign uop_is_branch = (uop_opcode == `UOP_BRANCH);
    assign uop_is_mmx = (uop_opcode == `UOP_MMX);
    assign uop_is_cmpxchg8b = (uop_opcode == `UOP_CMPXCHG8B);
    assign uop_is_bound = uop_is_misc && (immediate[7: 0] == `MISC_SUB_BOUND);
    assign uop_is_string = (uop_opcode == `UOP_STRING);
    assign uop_is_push = (uop_opcode == `UOP_PUSH);
    assign uop_is_mov = (uop_opcode == `UOP_MOV);
    assign uop_is_cmp = (uop_opcode == `UOP_CMP);
    assign uop_is_call = (uop_opcode == `UOP_CALL);
    assign uop_is_ret = (uop_opcode == `UOP_RET);
    assign uop_is_neg = (uop_opcode == `UOP_NEG);
    assign uop_is_sbb = (uop_opcode == `UOP_SBB);
    assign uop_is_cmov = (uop_opcode == `UOP_CMOV);
    assign uop_is_movbe = (uop_opcode == `UOP_MOVBE);
    assign uop_is_movsx = (uop_opcode == `UOP_MOVSX);
    assign uop_is_movzx = (uop_opcode == `UOP_MOVZX);
    assign uop_is_mul = (uop_opcode == `UOP_MUL);
    assign uop_is_not = (uop_opcode == `UOP_NOT);
    assign uop_is_test = (uop_opcode == `UOP_TEST);
    assign uop_is_and = (uop_opcode == `UOP_AND);
    assign uop_is_or = (uop_opcode == `UOP_OR);
    assign uop_is_xor = (uop_opcode == `UOP_XOR);
    assign uop_is_sub = (uop_opcode == `UOP_SUB);
    assign uop_is_dec = (uop_opcode == `UOP_DEC);
    assign uop_is_adc = (uop_opcode == `UOP_ADC);
    assign uop_is_flag_ctrl = (uop_opcode == `UOP_FLAG_CTRL);
    assign uop_is_xchg = (uop_opcode == `UOP_XCHG);
    assign misc_is_lgdt = (misc_subcode_r == `MISC_SUB_LGDT);
    assign misc_is_lidt = (misc_subcode_r == `MISC_SUB_LIDT);
    assign misc_is_push_seg = (misc_subcode_r == `MISC_SUB_PUSH_SEG);
    assign misc_is_far_jmp = (misc_subcode_r == `MISC_SUB_FAR_JMP);
    assign misc_is_far_call = (misc_subcode_r == `MISC_SUB_FAR_CALL);
    assign misc_is_pop_seg = (misc_subcode_r == `MISC_SUB_POP_SEG);
    assign misc_is_out = (misc_subcode_r == `MISC_SUB_OUT);
    assign misc_is_mov_seg = (misc_subcode_r == `MISC_SUB_MOV_SEG);
    assign misc_is_lds = (misc_subcode_r == `MISC_SUB_LDS);
    assign misc_is_les = (misc_subcode_r == `MISC_SUB_LES);
    assign misc_is_lfs = (misc_subcode_r == `MISC_SUB_LFS);
    assign misc_is_lgs = (misc_subcode_r == `MISC_SUB_LGS);
    assign misc_is_lss = (misc_subcode_r == `MISC_SUB_LSS);
    assign misc_is_in = (misc_subcode_r == `MISC_SUB_IN);
    assign imm_sub_is_enter = (immediate[ 7: 0] == `MISC_SUB_ENTER);
    assign tag_is_pusha = (immediate[ 7: 0] == `UOP_TAG_PUSHA);
    assign tag_is_popa = (immediate[ 7: 0] == `UOP_TAG_POPA);
    assign imm_sub_is_far_call = (immediate[ 7: 0] == `MISC_SUB_FAR_CALL);
    assign tag_is_popf = (immediate[ 7: 0] == `UOP_TAG_POPF);
    assign imm_sub_is_rdmsr = (immediate[ 7: 0] == `MISC_SUB_RDMSR);
    assign imm_sub_is_wrmsr = (immediate[ 7: 0] == `MISC_SUB_WRMSR);
    assign imm_sub_is_leave = (immediate[ 7: 0] == `MISC_SUB_LEAVE);
    assign imm_sub_is_cpuid = (immediate[ 7: 0] == `MISC_SUB_CPUID);
    assign mem_size_is_byte  = (i_uop.uop_mem_size == 2'b00);
    assign mem_size_is_word  = (i_uop.uop_mem_size == 2'b01);
    assign mem_size_is_dword = (i_uop.uop_mem_size == 2'b10);
    assign far_call_inst           = uop_is_misc &&
                                     (imm_sub_is_far_call);
    assign far_call_op16           = immediate[24];
    assign far_call_stack16        = !i_cr0_data[0] || far_call_op16;
    assign far_call_slot_bytes     = far_call_op16 ? 32'd2 : 32'd4;
    assign far_call_stack_after_cs = f_stack_wrap(far_call_esp_base_r - far_call_slot_bytes,
                                                  far_call_stack16);
    assign far_call_stack_after_ip = f_stack_wrap(far_call_stack_after_cs - far_call_slot_bytes,
                                                  far_call_stack16);
    assign far_jmp_ptr16  = uop_is_misc &&
                            (misc_is_far_jmp) && immediate[8];
    assign far_call_ptr16 = uop_is_misc &&
                            (misc_is_far_call) && far_call_op16;
    assign far_ptr16      = far_jmp_ptr16 || far_call_ptr16;
    assign far_ret_real = !i_cr0_data[0] && uop_is_misc &&
                          (immediate[ 7: 0] == `MISC_SUB_FAR_RET);
    assign far_ret_load_done = far_ret_real && load_pending_r && i_mem_done;
    assign far_ret_commit    = far_ret_load_done && (far_ind_step_r != 2'd0);
    assign far_ret_slot_bytes       = stack_slot_bytes[15: 0];
    assign far_ret_selector_address = {16'h0, far_ind_addr_r[15: 0] + far_ret_slot_bytes};
    assign far_ret_disp_adjust = has_disp ? displacement : 32'd0;
    assign far_call_mem_addr = (far_call_step_r == 2'd0) ?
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
    logic          cmpxchg8b_eq;    logic          cmpxchg8b_store_r;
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
    assign string_kind    = i_uop.uop_immediate[ 4: 2];
    assign string_is_str  = (uop_is_string);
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
    assign str_step_neg     = ~str_step_size + 32'd1;
    assign str_step         = movs_df_r ? str_step_neg : str_step_size;
    assign str_si_n = movs_addr32_r ? (movs_si_r + str_step) :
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
    logic [31: 0] str_elem_byte;
    logic [31: 0] str_elem_word;
    assign str_lane_full_width = mem_hold_io_r || (movs_size_r == 2'b10) ||
                                 ((movs_size_r == 2'b01) &&
                                  (mem_hold_addr_r[ 1: 0] == 2'b11));
    assign str_lane_byte_off = mem_hold_addr_r[ 1: 0];
    assign str_lane_shift8   = { 8'h0, i_mem_rdata[31: 8]};
    assign str_lane_shift16  = {16'h0, i_mem_rdata[31: 16]};
    assign str_lane_shift24  = {24'h0, i_mem_rdata[31: 24]};
    assign str_lane = str_lane_full_width ? i_mem_rdata :
                      (str_lane_byte_off == 2'b01) ? str_lane_shift8 :
                      (str_lane_byte_off == 2'b10) ? str_lane_shift16 :
                      (str_lane_byte_off == 2'b11) ? str_lane_shift24 :
                                                     i_mem_rdata;
    assign str_elem_byte = {24'h0, str_lane[ 7: 0]};
    assign str_elem_word = {16'h0, str_lane[15: 0]};
    assign str_elem = (movs_size_r == 2'b00) ? str_elem_byte :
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
    assign agu_addr      = i_uop.uop_addr_32 ? agu_addr_full : {16'h0, agu_addr_full[15: 0]};
    logic bit_mem_access;
    logic [31: 0] bit_mem_index;
    logic [31: 0] bit_mem_offset;
    logic [31: 0] bit_mem_addr_full;
    logic [31: 0] bit_mem_addr;
    logic [31: 0] bit_mem_mask;
    logic [31: 0] bit_mem_result;
    logic bit_mem_cf;
    logic [31: 0] mem_operand;
    assign bit_mem_access = mem_access && (uop_opcode == `UOP_BT || uop_opcode == `UOP_BTS ||
                                           uop_opcode == `UOP_BTR || uop_opcode == `UOP_BTC);
    assign bit_mem_index = has_imm ? immediate : src3_data;
    assign bit_mem_offset = has_imm ? 32'd0 : mem_size_is_word ?
        {{19{bit_mem_index[15]}}, bit_mem_index[15: 4], 1'b0} :
        {{3{bit_mem_index[31]}}, bit_mem_index[31: 5], 2'b0};
    assign bit_mem_addr_full = agu_addr_full + bit_mem_offset;
    assign bit_mem_addr = i_uop.uop_addr_32 ? bit_mem_addr_full : {16'd0, bit_mem_addr_full[15: 0]};
    assign bit_mem_mask = 32'd1 << (bit_mem_index[4: 0] & (mem_size_is_word ? 5'h0f : 5'h1f));
    assign bit_mem_cf = |(mem_operand & bit_mem_mask);
    assign bit_mem_result = uop_opcode == `UOP_BTS ? mem_operand | bit_mem_mask :
                            uop_opcode == `UOP_BTR ? mem_operand & ~bit_mem_mask :
                            uop_opcode == `UOP_BTC ? mem_operand ^ bit_mem_mask : mem_operand;

    // A cache read spanning two dwords returns the assembled operand in low bits.
    logic [31: 0] mem_operand_lane;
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
    logic [32: 0] exchange_sum;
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
    assign exchange_equal = (exchange_a == exchange_b);
    assign exchange_sum = (uop_opcode == `UOP_CMPXCHG) ?
                          ({1'b0, exchange_a} - {1'b0, exchange_b}) :
                          ({1'b0, exchange_a} + {1'b0, exchange_b});
    assign exchange_result = exchange_sum[31: 0];
    assign exchange_cf = (uop_opcode == `UOP_CMPXCHG) ?
                         (exchange_a < exchange_b) :
                         (mem_size_is_byte ? exchange_sum[8] :
                          mem_size_is_word ? exchange_sum[16] : exchange_sum[32]);
    assign exchange_of = ((uop_opcode == `UOP_CMPXCHG) ?
                          (exchange_a[alu_sign_index] != exchange_b[alu_sign_index]) :
                          (exchange_a[alu_sign_index] == exchange_b[alu_sign_index])) &&
                         (exchange_result[alu_sign_index] != exchange_a[alu_sign_index]);
    assign exchange_af = (exchange_a[4] ^ exchange_b[4] ^ exchange_result[4]);
    assign exchange_zf = mem_size_is_byte ? (exchange_result[7: 0] == 8'h00) :
                         mem_size_is_word ? (exchange_result[15: 0] == 16'h0000) :
                                            (exchange_result == 32'h0000_0000);
    assign exchange_sf = exchange_result[alu_sign_index];
    assign exchange_pf = compute_pf(exchange_result);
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
    assign alu_size     = i_uop.uop_mem_size;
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
    assign alu_mem_val  = f_lane_extract(mem_operand, alu_size, 1'b0);
    assign alu_reg_val  = has_imm ? f_lane_extract(immediate, alu_size, 1'b0) :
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
    assign pusha_cur_size = pusha_active_r ? pusha_size_bytes :
                            ((mem_size_is_word) ? 32'd2 : 32'd4);
    assign pusha_step_count = pusha_active_r ? {28'h0, pusha_step_r} : 32'd0;
    assign pusha_offset_bytes = (pusha_step_count + 32'd1) * pusha_cur_size;
    assign pusha_pop_offset_bytes = pusha_step_count * pusha_cur_size;
    assign pusha_push_addr = f_stack_wrap((pusha_active_r ? pusha_esp_base_r : i_gpr_esp) -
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
    logic [63: 0] mul_mem_product;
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
    assign mul_mem_product      = {32'h0, mul_mem_multiplicand} * {32'h0, mem_operand};
    assign divide_inst          = (uop_opcode == `UOP_DIV) || (uop_opcode == `UOP_IDIV);
    assign divide_src_lane      = f_lane_extract(src1_data, i_uop.uop_mem_size,
                                                 i_uop.uop_rm_high);
    assign divide_operand       = mem_access ? mem_operand : divide_src_lane;
    assign shift_high_byte = exu_opcode_is_shift(uop_opcode) &&
                             (mem_size_is_byte) && i_uop.uop_rm_high;
    assign imul_inst          = (uop_opcode == `UOP_IMUL);
    assign imul_accumulator   = imul_inst && i_uop.uop_eee[5];
    assign mov_extend_inst    = (uop_is_movsx) || (uop_is_movzx);
    assign muldiv_accumulator = (uop_is_mul) || divide_inst || imul_accumulator;
    assign muldiv_wb_reg_issue = i_uop_valid && !mem_access && !load_pending_r &&
                                 !far_call_pending_r && !mem_op_complete_eff;
    assign muldiv_wb_mem_done  = load_pending_r && i_mem_done && mem_access;
    assign muldiv_wb = muldiv_accumulator && write_gpr &&
                       (muldiv_wb_reg_issue || muldiv_wb_mem_done);
    assign src2_lane_ext      = f_lane_extract(src2_data, i_uop.uop_mem_size,
                                               i_uop.uop_rm_high);
    assign imul_left_operand  = mem_access ? (has_imm ? mem_operand : src3_data) : src1_data;
    assign imul_right_operand = mem_access ? mem_operand : src2_lane_ext;
    assign dispatch_src1_shift = shift_high_byte ? {24'h0, src1_data[15: 8]} : src1_data;
    assign dispatch_src1_data = alu_mask_en ? alu_a :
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
                2'b01:   muldiv_hi_wb = {16'h0, mul_mem_product[31: 16]};
                default: muldiv_hi_wb = mul_mem_product[63: 32];
            endcase
        end
    end

    exu_dispatcher u_dispatcher (
        .i_valid        (i_uop_valid & ~load_pending_r),
        .i_uop_opcode   (uop_opcode),
        .i_src1_data    (dispatch_src1_data),
        .i_src2_data    (dispatch_src2_data),
        .i_immediate    (alu_mask_en ? f_lane_extract(immediate, alu_size, 1'b0) : immediate),
        .i_displacement (displacement),
        .i_ecx          (i_gpr_ecx),
        .i_cf           (i_cf),
        .i_has_imm      (has_imm),
        .i_has_disp     (has_disp),
        .i_mem_access   (mem_access),
        .i_is_store     (is_store),
        .i_mem_size     (i_uop.uop_mem_size),
        .i_agu_base     (i_uop.uop_agu_base),
        .i_agu_index    (i_uop.uop_agu_index),
        .i_sib_scale    (i_uop.uop_sib_scale),
        .i_tttn         (tttn),
        .i_pf           (i_pf),
        .i_af           (i_af),
        .i_zf           (i_zf),
        .i_sf           (i_sf),
        .i_of           (i_of),
        .i_df           (i_df),
        .i_rep          (i_uop.uop_rep),
        .i_repne        (i_uop.uop_repne),
        .i_dividend     (muldiv_dividend),
        .i_cpuid_eax    (cpuid_eax),
        .o_handled      (disp_handled),
        .o_dispatch     (disp_out),
        .o_result_high  (muldiv_hi_r),
        .o_divide_error  (divide_error)
    );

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
    assign fx_done = fx_active_r && load_pending_r && i_mem_done && fx_beat_r == fx_last_beat_r;
    assign fx_commit = fx_done && fx_restore_r && !fx_env_r;
    assign fx_env_commit = fx_done && fx_restore_r && fx_env_r;
    assign fx_env_save_done = fx_done && !fx_restore_r && fx_env_r;
    assign mmx_state_op = uop_is_mmx;
    assign fx_st[0] = o_fpu_st0_we ? o_fpu_st0_wdata : i_fpu_st0;
    assign fx_st[1] = o_fpu_st1_we ? o_fpu_st1_wdata : i_fpu_st1;
    assign fx_st[2] = o_fpu_st2_we ? o_fpu_st2_wdata : i_fpu_st2;
    assign fx_st[3] = o_fpu_st3_we ? o_fpu_st3_wdata : i_fpu_st3;
    assign fx_st[4] = o_fpu_st4_we ? o_fpu_st4_wdata : i_fpu_st4;
    assign fx_st[5] = o_fpu_st5_we ? o_fpu_st5_wdata : i_fpu_st5;
    assign fx_st[6] = o_fpu_st6_we ? o_fpu_st6_wdata : i_fpu_st6;
    assign fx_st[7] = o_fpu_st7_we ? o_fpu_st7_wdata : i_fpu_st7;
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
                    fx_tags_next[3'((o_fpu_fsw_we ? o_fpu_fsw_wdata[13: 11] : i_fpu_fsw[13: 11]) +
                                   i_uop.uop_src2_reg)] = 1'b0;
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
            fx_tags_next = 8'd0;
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
    assign x87_valid = i_uop_valid & (uop_opcode == `UOP_X87) & ~fx_env_op &
                       (mem_access ? (x87_abort_store ? (~load_pending_r & ~mem_op_complete_eff) :
                                      x87_mem64 ? wide_done_now : (load_pending_r & i_mem_done)) :
                        (~load_pending_r & (~aux_wb_done_r | uop_changed)));

    exu_x87 u_x87 (
        .i_valid         (x87_valid),
        .i_x87_subop     (i_uop.uop_eee),
        .i_x87_opcode    (i_uop.uop_immediate[10: 0]),
        .i_sti_index     (i_uop.uop_src2_reg),
        .i_cf            (i_cf),
        .i_pf            (i_pf),
        .i_zf            (i_zf),
        .i_mem_data      (x87_mem64 ? wide_rdata_final[79: 0] :
                          mem_size_is_word ? {48'd0, {16{mem_operand[15]}}, mem_operand[15: 0]} :
                                             {48'd0, i_mem_rdata}),
        .i_mem_access    (mem_access),
        .i_mem64         (x87_mem64),
        .i_integer_mem   (i_uop.uop_immediate[11]),
        .i_tags          (fx_tags_r),
        .i_st0           (o_fpu_st0_we ? o_fpu_st0_wdata : i_fpu_st0),
        .i_st1           (o_fpu_st1_we ? o_fpu_st1_wdata : i_fpu_st1),
        .i_st2           (o_fpu_st2_we ? o_fpu_st2_wdata : i_fpu_st2),
        .i_st3           (o_fpu_st3_we ? o_fpu_st3_wdata : i_fpu_st3),
        .i_st4           (o_fpu_st4_we ? o_fpu_st4_wdata : i_fpu_st4),
        .i_st5           (o_fpu_st5_we ? o_fpu_st5_wdata : i_fpu_st5),
        .i_st6           (o_fpu_st6_we ? o_fpu_st6_wdata : i_fpu_st6),
        .i_st7           (o_fpu_st7_we ? o_fpu_st7_wdata : i_fpu_st7),
        .i_fcw           (o_fpu_fcw_we ? o_fpu_fcw_wdata : i_fpu_fcw),
        .i_fsw           (o_fpu_fsw_we ? o_fpu_fsw_wdata : i_fpu_fsw),
        .o_st0           (x87_st0_out),
        .o_st1           (x87_st1_out),
        .o_st2           (x87_st2_out),
        .o_st3           (x87_st3_out),
        .o_st4           (x87_st4_out),
        .o_st5           (x87_st5_out),
        .o_st6           (x87_st6_out),
        .o_st7           (x87_st7_out),
        .o_st0_we        (x87_st0_we),
        .o_st1_we        (x87_st1_we),
        .o_st2_we        (x87_st2_we),
        .o_st3_we        (x87_st3_we),
        .o_st4_we        (x87_st4_we),
        .o_st5_we        (x87_st5_we),
        .o_st6_we        (x87_st6_we),
        .o_st7_we        (x87_st7_we),
        .o_fsw           (x87_fsw_out),
        .o_fsw_we        (x87_fsw_we),
        .o_fcw           (x87_fcw_out),
        .o_fcw_we        (x87_fcw_we),
        .o_fpu_exception (o_fpu_exception),
        .o_stack_fault_unmasked (x87_stack_fault_unmasked),
        .o_store_fault_unmasked (x87_store_fault_unmasked),
        .o_compare_flags_we (x87_compare_flags_we),
        .o_mem_wdata_hi  (x87_mem_wdata_hi),
        .o_result        (x87_result),
        .clk             (clk),
        .rst_n           (rst_n)
    );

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
                    tmp_result  = {16'h0, i_sf, i_zf, 1'b0, i_af, 1'b0, i_pf, 1'b1, i_cf, 8'h0};
                    write_gpr   = 1'b1;
                    write_flags = 1'b0;
                end else if (uop_is_flag_ctrl && immediate[7: 0] == 8'h09) begin
                    new_cf = src1_data[8];
                    new_pf = src1_data[10];
                    new_af = src1_data[12];
                    new_zf = src1_data[14];
                    new_sf = src1_data[15];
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
                    write_gpr   = 1'b0;
                    write_flags = 1'b0;
                    write_ip    = 1'b0;
                    begin
                        if ((i_uop.uop_rep | i_uop.uop_repne) &
                            (str_repeat_count == 32'd0) & ~movs_active_r) begin
                            mem_valid        = 1'b0;
                            mem_write_enable = 1'b0;
                        end else if (string_kind == `STRING_KIND_STOS) begin
                            // STOS: store [ES:EDI] <- EAX (extracted by width)
                            mem_address      = str_src1_addr;
                            mem_valid        = 1'b1;
                            mem_write_enable = 1'b1;
                            mem_write_data   = f_lane_extract(src2_data, i_uop.uop_mem_size, 1'b0);
                        end else if (string_kind == `STRING_KIND_INS) begin
                            // INS: I/O read from port DX
                            data_io_access   = 1'b1;
                            mem_address      = {16'h0, src1_data[15: 0]};
                            mem_valid        = 1'b1;
                            mem_write_enable = 1'b0;
                            mem_write_data   = 32'd0;
                        end else begin
                            // MOVS/LODS/CMPS/OUTS: load [DS:SI];SCAS: load [ES:DI]
                            mem_address      = str_src1_addr;
                            mem_valid        = 1'b1;
                            mem_write_enable = 1'b0;
                            mem_write_data   = 32'd0;
                        end
                    end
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
                if (uop_is_branch && has_imm) begin
                    unique case (immediate[ 2: 0])
                        `UOP_BRANCH_CXZ: write_ip = branch_count_zero;
                        `UOP_BRANCH_LOOP, `UOP_BRANCH_LOOPE, `UOP_BRANCH_LOOPNE: begin
                            tmp_result = branch_count_dec;
                            write_gpr  = 1'b1;
                            write_ip   = !branch_count_dec_zero &&
                                         (immediate[ 2: 0] == `UOP_BRANCH_LOOP ||
                                          (immediate[ 2: 0] == `UOP_BRANCH_LOOPE && i_zf) ||
                                          (immediate[ 2: 0] == `UOP_BRANCH_LOOPNE && !i_zf));
                        end
                        default: ;
                    endcase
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
                    mem_address      = src1_data + displacement;
                    mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                    mem_write_enable = 1'b0;
                end
                `UOP_STORE: begin
                    mem_address      = src1_data + displacement;
                    mem_write_data   = src2_data;
                    mem_valid        = 1'b1;
                    mem_write_enable = 1'b1;
                end
                `UOP_MISC: begin
                    unique case (immediate[ 7: 0])
                        `MISC_SUB_INVD: begin
                            // No on-chip cache: INVD is an architectural no-op.
                        end
                        `MISC_SUB_WBINVD: begin
                            // No on-chip cache: WBINVD is an architectural no-op.
                        end
                        `MISC_SUB_INVLPG: begin
                            // 0F 01 /7 (mod!=11): invalidate the TLB entry for
                            // the operand's linear page. agu_addr carries the
                            // full base+index+disp effective address.
                            invlpg_cmd    = 1'b1;
                            invlpg_linear = agu_addr;
                        end
                        `MISC_SUB_LGDT: begin
                            if (~misc_load_pending_r & ~mem_op_complete_eff) begin
                                mem_address      = agu_addr;
                                mem_valid        = 1'b1;
                                mem_write_enable = 1'b0;
                            end
                        end
                        `MISC_SUB_LIDT: begin
                            if (~misc_load_pending_r & ~mem_op_complete_eff) begin
                                mem_address      = agu_addr;
                                mem_valid        = 1'b1;
                                mem_write_enable = 1'b0;
                            end
                        end
                        `MISC_SUB_SGDT: begin
                            mem_address      = agu_addr;
                            mem_valid        = 1'b1;
                            mem_write_enable = 1'b1;
                            mem_write_data   = {i_gdtr_base[15: 0], i_gdtr_limit};
                        end
                        `MISC_SUB_SIDT: begin
                            mem_address      = agu_addr;
                            mem_valid        = 1'b1;
                            mem_write_enable = 1'b1;
                            mem_write_data   = {i_idtr_base[15: 0], i_idtr_limit};
                        end
                        `MISC_SUB_LMSW: begin
                            cr_we    = 1'b1;
                            cr_index = 3'd0;
                            cr_data  = (i_cr0_data & 32'hffff_fff0) |
                                       {28'h0, src2_data[3: 0]} | {31'h0, i_cr0_data[0]};
                        end
                        `MISC_SUB_CLTS: begin
                            cr_we    = 1'b1;
                            cr_index = 3'd0;
                            cr_data  = i_cr0_data & ~32'h0000_0008;
                        end
                        `MISC_SUB_SMSW: begin
                            tmp_result = {16'h0, i_cr0_data[15: 0]};
                            write_gpr  = 1'b1;
                        end
                        `MISC_SUB_LEAVE: begin
                            // ESP := EBP; POP EBP (pop 2 bytes in 16-bit mode, 4 bytes in 32-bit mode)
                            tmp_result       = i_gpr_ebp +
                                               ((mem_size_is_word) ? 32'd2 : 32'd4);
                            write_gpr        = 1'b0;
                            mem_address      = i_gpr_ebp;
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b0;
                        end
                        `MISC_SUB_MOV_CR: begin
                            cr_we    = 1'b1;
                            cr_index = dest_reg;
                            cr_data  = src2_data;
                        end
                        `MISC_SUB_MOV_FROM_CR: begin
                            unique case (i_uop.uop_eee[2: 0])
                                3'd0: tmp_result = i_cr0_data;
                                3'd2: tmp_result = i_cr2_data;
                                3'd3: tmp_result = i_cr3_data;
                                3'd4: tmp_result = i_cr4_data;
                                default: tmp_result = 32'h0;
                            endcase
                            write_gpr  = 1'b1;
                        end
                        `MISC_SUB_IN: begin
                            data_io_access   = 1'b1;
                            // [31]=DX port via src1; else imm8 port in [15:8]
                            mem_address      = immediate[31] ?
                                               {16'h0, src1_data[15: 0]} :
                                               {24'h0, immediate[15: 8]};
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b0;
                        end
                        `MISC_SUB_OUT: begin
                            data_io_access = 1'b1;
                            mem_address    = immediate[31] ?
                                               {16'h0, src1_data[15: 0]} :
                                               {24'h0, immediate[15: 8]};
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b1;
                            mem_write_data   = src2_data;
                        end
                        `MISC_SUB_INT: begin
                            software_int_valid  = !immediate[31] || i_of;
                            software_int_vector = immediate[15: 8];
                            // Return EIP from decode (insn_eip+len); fall back to i_eip
                            software_int_eip    = has_disp ? displacement : i_eip;
                        end
                        `MISC_SUB_IRET: begin
                            iret_valid = 1'b1;
                        end
                        `MISC_SUB_MOV_SEG: begin
                            seg_load_target_index = immediate[10: 8];
                            if (mem_access) begin
                                if (~misc_load_pending_r) begin
                                    mem_address      = agu_addr;
                                    mem_valid        = 1'b1;
                                    mem_write_enable = 1'b0;
                                end
                            end else begin
                                seg_load_valid        = 1'b1;
                                seg_load_op_type      = 2'b00;
                                seg_load_selector     = src2_data[15: 0];
                                mov_seg_real_enable   = 1'b1;
                                mov_seg_real_index    = immediate[10: 8];
                                mov_seg_real_selector = src2_data[15: 0];
                            end
                        end
                        `MISC_SUB_STORE_SEG: begin
                            // 8C: store Sreg selector to r/m
                            mem_write_data = f_seg_selector_word(immediate[10: 8]);
                            if (mem_access) begin
                                mem_address      = agu_addr;
                                mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                                mem_write_enable = 1'b1;
                            end else begin
                                tmp_result = mem_write_data;
                                write_gpr  = 1'b1;
                            end
                        end
                        `MISC_SUB_PUSH_SEG: begin
                            // 06/0E/16/1E: PUSH Sreg (16-bit stack in real mode)
                            mem_write_data = f_seg_selector_word(immediate[10: 8]);
                            mem_address      = (mem_size_is_word) ?
                                               {16'h0, 16'(i_gpr_esp - 32'd2)} :
                                               (i_gpr_esp - 32'd4);
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b1;
                            tmp_result       = mem_address;
                            write_gpr        = 1'b0; // ESP on mem_done
                        end
                        `MISC_SUB_POP_SEG: begin
                            // 07/17/1F: POP Sreg — same issue gating as UOP_POP
                            mem_address      = i_gpr_esp;
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b0;
                        end
                        `MISC_SUB_XLAT: begin
                            // D7: AL := [DS:BX+AL]
                            mem_address      = i_gpr_ebx + {24'h0, i_gpr_eax[ 7: 0]};
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b0;
                        end
                        `MISC_SUB_ENTER: begin
                            // C8 first beat: push EBP; subsequent beats advance via the always_ff FSM
                            if (~enter_active_r) begin
                                mem_address      = (mem_size_is_word) ?
                                                   {16'h0, 16'(i_gpr_esp - 32'd2)} :
                                                   (i_gpr_esp - 32'd4);
                                mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                                mem_write_enable = 1'b1;
                                mem_write_data   = i_gpr_ebp;
                            end
                        end
                        `MISC_SUB_FAR_JMP: begin
                            seg_load_op_type = 2'b01;
                            if (mem_access) begin
                                if (~misc_load_pending_r) begin
                                    mem_address      = agu_addr;
                                    mem_valid        = 1'b1;
                                    mem_write_enable = 1'b0;
                                end
                            end else begin
                                seg_load_valid        = 1'b1;
                                seg_load_far_offset   = displacement;
                                seg_load_far_selector = immediate[23: 8];
                                // Real-mode far JMP writes CS:EIP here. After PE=1 the
                                // segment_load_unit owns CS+EIP (descriptor load).
                                if (~i_cr0_data[0]) begin
                                    mov_seg_real_enable   = 1'b1;
                                    mov_seg_real_index    = `sreg_index_CS;
                                    mov_seg_real_selector = immediate[23: 8];
                                    write_ip              = 1'b1;
                                    ip_data               = displacement;
                                end
                            end
                        end
                        `MISC_SUB_FAR_CALL: begin
                            if (mem_access && !misc_load_pending_r && !far_call_pending_r) begin
                                mem_address = agu_addr;
                                mem_valid   = 1'b1;
                            end
                        end
                        `MISC_SUB_FAR_RET: begin
                            if (far_ret_real) begin
                                mem_address = {16'h0, i_gpr_esp[15: 0]};
                                mem_valid   = 1'b1;
                            end else begin
                                seg_load_valid        = 1'b1;
                                seg_load_op_type      = 2'b11;
                                seg_load_far_offset   = i_gpr_esp;
                                far_ret_new_esp       = i_gpr_esp + far_ret_disp_adjust + 32'd8;
                                far_ret_new_esp_valid = 1'b1;
                            end
                        end
                        // LDS/LES/LFS/LGS/LSS: load far pointer (16:16 in 16-bit opsize).
                        `MISC_SUB_LDS, `MISC_SUB_LES, `MISC_SUB_LFS,
                        `MISC_SUB_LGS, `MISC_SUB_LSS: begin
                            if (~misc_load_pending_r) begin
                                mem_address      = agu_addr;
                                mem_valid        = 1'b1;
                                mem_write_enable = 1'b0;
                            end
                        end
                        // Descriptor-table instructions (LLDT/LTR/ARPL/
                        // VERR/VERW/LAR/LSL) and BOUND need the descriptor
                        // fetch path (Phase 1 task-switch work). Until then
                        // they must trap loudly (#UD) per the unimplemented
                        // -opcode policy — the previous silent no-op skipped
                        // flag/dest writes invisibly. LLDT/LTR/ARPL are #UD
                        // in real mode on real 486s; LAR/LSL/VERR/VERW/BOUND
                        // get proper real-mode semantics with the descriptor
                        // fetch infrastructure.
                        `MISC_SUB_LLDT: begin
                            ldt_we    = 1'b1;
                            ldt_wdata = src1_data[15: 0];
                        end
                        `MISC_SUB_LTR: begin
                            tr_sel_we    = 1'b1;
                            tr_sel_wdata = src1_data[15: 0];
                        end
                        `MISC_SUB_ARPL: begin
                            if (src1_data[1: 0] < src2_data[1: 0]) begin
                                tmp_result = {src1_data[31: 16], src1_data[15: 2], src2_data[1: 0]};
                                new_zf     = 1'b1;
                            end else begin
                                tmp_result = src1_data;
                                new_zf     = 1'b0;
                            end
                            write_gpr   = 1'b1;
                            write_flags = 1'b1;
                            flags_data  = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                             new_zf, new_sf, new_of);
                        end
                        `MISC_SUB_VERR: begin
                            write_flags = 1'b1;
                            new_zf      = desc_verr_ok;
                            flags_data  = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                             new_zf, new_sf, new_of);
                        end
                        `MISC_SUB_VERW: begin
                            write_flags = 1'b1;
                            new_zf      = desc_verw_ok;
                            flags_data  = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                             new_zf, new_sf, new_of);
                        end
                        `MISC_SUB_LAR: begin
                            tmp_result  = desc_match ? desc_lar_result : 32'd0;
                            write_gpr   = 1'b1;
                            write_flags = 1'b1;
                            new_zf      = desc_match;
                            flags_data  = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                             new_zf, new_sf, new_of);
                        end
                        `MISC_SUB_LSL: begin
                            tmp_result  = desc_match ? desc_lsl_result : 32'd0;
                            write_gpr   = 1'b1;
                            write_flags = 1'b1;
                            new_zf      = desc_match;
                            flags_data  = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                             new_zf, new_sf, new_of);
                        end
                        `MISC_SUB_BOUND: begin
                            mem_address      = agu_addr;
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b0;
                        end
                        `MISC_SUB_RDTSC: begin
                            tmp_result    = tsc_value[31: 0];
                            write_gpr     = !rdtsc_access_fault;
                            exc_gp_valid  = rdtsc_access_fault;
                        end
                        `MISC_SUB_RDMSR: begin
                            tmp_result    = msr_eax;
                            write_gpr     = !msr_access_fault;
                            exc_gp_valid  = msr_access_fault;
                        end
                        `MISC_SUB_WRMSR: begin
                            exc_gp_valid = msr_access_fault;
                        end
                        `MISC_SUB_RDPMC: begin
                            tmp_result   = pmc_data[31: 0];
                            write_gpr    = !rdpmc_access_fault;
                            exc_gp_valid = rdpmc_access_fault;
                        end
                        `MISC_SUB_SLDT: begin
                            tmp_result = {16'h0, ldt_selector_r};
                            write_gpr  = 1'b1;
                        end
                        `MISC_SUB_STR: begin
                            tmp_result = {16'h0, tr_selector_r};
                            write_gpr  = 1'b1;
                        end
                        `MISC_SUB_MOV_DR: begin
                            dr_we    = 1'b1;
                            dr_widx  = dest_reg;
                            dr_wdata = src2_data;
                        end
                        `MISC_SUB_MOV_FROM_DR: begin
                            tmp_result = dr_shadow[i_uop.uop_eee[2: 0]];
                            write_gpr  = 1'b1;
                        end
                        `MISC_SUB_MOV_TR: begin
                            testreg_we    = 1'b1;
                            testreg_widx  = dest_reg;
                            testreg_wdata = src2_data;
                        end
                        `MISC_SUB_MOV_FROM_TR: begin
                            tmp_result = testreg_shadow[i_uop.uop_eee[2: 0]];
                            write_gpr  = 1'b1;
                        end
                        `MISC_SUB_SYSENTER: begin
                            if (fast_seg_allowed) begin
                                tmp_result  = msr_sysenter_esp;
                                write_gpr   = 1'b1;
                                write_ip    = 1'b1;
                                ip_data     = msr_sysenter_eip;
                                write_flags = 1'b1;
                            end else begin
                                exc_gp_valid = 1'b1;
                                write_gpr    = 1'b0;
                                write_ip     = 1'b0;
                            end
                        end
                        `MISC_SUB_SYSEXIT: begin
                            if (fast_seg_allowed) begin
                                tmp_result = src2_data;
                                write_gpr  = 1'b1;
                                write_ip   = 1'b1;
                                ip_data    = src1_data;
                            end else begin
                                exc_gp_valid = 1'b1;
                                write_gpr    = 1'b0;
                                write_ip     = 1'b0;
                            end
                        end
                        `MISC_SUB_FXSAVE, `MISC_SUB_FXRSTOR: begin
                            if (agu_addr[3: 0] != 4'd0) begin
                                exc_gp_valid = 1'b1;
                            end else begin
                                mem_address      = agu_addr;
                                mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                                mem_write_enable = !fx_restore;
                                mem_write_data   = fx_save_image[31: 0];
                            end
                        end
                        `MISC_SUB_UD: begin
                            exc_ud_valid = 1'b1;
                        end
                        default: ;
                    endcase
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
                        tmp_result = mmx_store_val[31: 0];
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
                        mem_write_data   = (mem_size_is_word) ?
                                           {16'h0, src3_data[7: 0], src3_data[15: 8]} :
                                           {src3_data[7: 0], src3_data[15: 8],
                                            src3_data[23: 16], src3_data[31: 24]};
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
                    tmp_result = 32'd0;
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
                tmp_result = (mem_size_is_word) ?
                             {16'h0, mem_operand[ 7: 0], mem_operand[15: 8]} :
                             {mem_operand[ 7: 0], mem_operand[15: 8],
                              mem_operand[23: 16], mem_operand[31: 24]};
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
                if (mem_size_is_byte)
                    // Byte MUL: AX := AL * r/m8 (hi in AH).
                    tmp_result = {16'h0, i_gpr_eax[ 7: 0]} * mem_operand;
                else if (mem_size_is_word)
                    // Word MUL: DX:AX product; AX writeback takes [15:0].
                    tmp_result = ({16'h0, i_gpr_eax[15: 0]} * mem_operand);
                else
                    tmp_result = i_gpr_eax * mem_operand;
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
                begin
                    logic [31: 0] scmp_a;
                    logic [31: 0] scmp_b;
                    logic [31: 0] scmp_aw;
                    logic [31: 0] scmp_bw;
                    logic [31: 0] scmp_res;
                    logic         scmp_cf;
                    logic         scmp_of;
                    logic         scmp_af;
                    logic         scmp_zf;
                    logic         scmp_sf;
                    logic [ 4: 0] scmp_nib;
                    logic [ 4: 0] scmp_sign;
                    scmp_a = (movs_kind_r == `STRING_KIND_SCAS) ? movs_cmp_r :
                             movs_data_r;
                    unique case (mem_hold_addr_r[ 1: 0])
                        2'b00:   scmp_b = i_mem_rdata;
                        2'b01:   scmp_b = { 8'h0, i_mem_rdata[31: 8]};
                        2'b10:   scmp_b = {16'h0, i_mem_rdata[31: 16]};
                        default: scmp_b = {24'h0, i_mem_rdata[31: 24]};
                    endcase
                    unique case (movs_size_r)
                        2'b00: begin
                            scmp_aw   = {24'h0, scmp_a[ 7: 0]};
                            scmp_bw   = {24'h0, scmp_b[ 7: 0]};
                            scmp_sign = 5'd7;
                        end
                        2'b01: begin
                            scmp_aw   = {16'h0, scmp_a[15: 0]};
                            scmp_bw   = {16'h0, scmp_b[15: 0]};
                            scmp_sign = 5'd15;
                        end
                        default: begin
                            scmp_aw   = scmp_a;
                            scmp_bw   = scmp_b;
                            scmp_sign = 5'd31;
                        end
                    endcase
                    scmp_res    = scmp_aw - scmp_bw;
                    // After zero-extension, a 32-bit unsigned compare is equivalent to a width-correct compare
                    scmp_cf = (scmp_aw < scmp_bw);
                    scmp_of = ((scmp_aw[scmp_sign] != scmp_bw[scmp_sign]) &
                                   (scmp_res[scmp_sign] != scmp_aw[scmp_sign]));
                    scmp_nib    = {1'b0, scmp_aw[ 3: 0]} - {1'b0, scmp_bw[ 3: 0]};
                    scmp_af     = scmp_nib[4];
                    scmp_zf     = (scmp_res == 32'h0);
                    scmp_sf     = scmp_res[scmp_sign];
                    write_flags = 1'b1;
                    new_cf      = scmp_cf;
                    new_pf      = compute_pf(scmp_res);
                    new_af      = scmp_af;
                    new_zf      = scmp_zf;
                    new_sf      = scmp_sf;
                    new_of      = scmp_of;
                    flags_data  = pack_eflags_status(eflags_base, scmp_cf, new_pf, scmp_af,
                                                     scmp_zf, scmp_sf, scmp_of);
                end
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
                        if (immediate[0])
                            tmp_result = {16'h0, lane_data[15: 0]};
                        else
                            tmp_result = {24'h0, lane_data[ 7: 0]};
                    end else if (uop_is_movsx) begin
                        if (immediate[0])
                            tmp_result = {{16{lane_data[15]}}, lane_data[15: 0]};
                        else
                            tmp_result = {{24{lane_data[7]}}, lane_data[ 7: 0]};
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
                mem_valid = ~i_mem_done;
                unique case (movs_kind_r)
                    `STRING_KIND_MOVS: begin
                        mem_address      = movs_store_phase_r ? movs_di_r : movs_si_r;
                        mem_write_enable = movs_store_phase_r;
                        mem_write_data   = movs_data_r;
                    end
                    `STRING_KIND_STOS: begin
                        mem_address      = movs_di_r;
                        mem_write_enable = 1'b1;
                        mem_write_data   = movs_data_r;
                    end
                    `STRING_KIND_LODS: begin
                        mem_address      = movs_si_r;
                        mem_write_enable = 1'b0;
                        mem_write_data   = 32'd0;
                    end
                    `STRING_KIND_CMPS: begin
                        mem_address      = movs_store_phase_r ? movs_di_r : movs_si_r;
                        mem_write_enable = 1'b0;
                        mem_write_data   = 32'd0;
                    end
                    `STRING_KIND_SCAS: begin
                        mem_address      = movs_di_r;
                        mem_write_enable = 1'b0;
                        mem_write_data   = 32'd0;
                    end
                    `STRING_KIND_INS: begin
                        mem_address      = movs_store_phase_r ?
                                           movs_di_r : {16'h0, movs_port_r};
                        mem_write_enable = movs_store_phase_r;
                        mem_write_data   = movs_data_r;
                    end
                    default: begin
                        // OUTS: p0 load [DS:SI],p1 IO writeport DX
                        mem_address      = movs_store_phase_r ?
                                           {16'h0, movs_port_r} : movs_si_r;
                        mem_write_enable = movs_store_phase_r;
                        mem_write_data   = movs_data_r;
                    end
                endcase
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
    assign mmx_store_val   = f_mm_read(i_uop.uop_src3_reg);
    assign wide_req_beats  = f_wide_beats(mmx_subop);
    assign table_store = uop_is_misc && ((immediate[7: 0] == `MISC_SUB_SGDT) ||
                                         (immediate[7: 0] == `MISC_SUB_SIDT));
    assign wide_req_wdata  = table_store ?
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
    assign bound_outside = mem_size_is_word ?
                           (($signed(src3_data[15: 0]) < $signed(wide_rdata_r[15: 0])) ||
                            ($signed(src3_data[15: 0]) > $signed(mem_operand[15: 0]))) :
                           (($signed(src3_data) < $signed(wide_rdata_r[31: 0])) ||
                            ($signed(src3_data) > $signed(mem_operand)));
    assign aux_reg_beat  = i_uop_valid & ~load_pending_r & ~mem_op_complete_eff &
                           (~aux_wb_done_r | uop_changed) & ~mem_access;
    assign aux_mem_beat  = wide_done_now;
    assign aux_wr_en     = aux_reg_beat | aux_mem_beat;

    exu_mmx u_mmx (
        .i_subop  (mmx_subop),
        .i_src1   (mmx_dest_val),
        .i_src2   (mmx_src_val),
        .i_imm8   (mmx_imm8),
        .o_result (mmx_result)
    );


    exu_rdtsc u_rdtsc (
        .i_enable     (1'b1),
        .i_write      (msr_valid && msr_write && (msr_address == 32'h0000_0010)),
        .i_write_data ({i_gpr_edx, src1_data}),
        .o_tsc    (tsc_value),
        .clk      (clk),
        .rst_n    (rst_n)
    );

    assign rdpmc_access_fault = !pmc_valid ||
                                (!i_cr4_data[8] && (i_vm || (i_cr0_data[0] && (i_cpl != 2'b00))));
    assign msr_access_fault  = !msr_address_valid || i_vm || (i_cr0_data[0] && (i_cpl != 2'b00));
    assign rdtsc_access_fault = i_cr4_data[2] && (i_vm || (i_cr0_data[0] && (i_cpl != 2'b00)));
    assign msr_valid   = uop_issue_ok & !msr_access_fault & (uop_is_misc) &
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

    assign cmpxchg8b_eq  = ({i_gpr_edx, i_gpr_eax} == wide_rdata_final[63: 0]);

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

    // Functional block: Drive MMX register-file writeback from execution results and wide-load data.
    always_comb begin
        mmx_rf_we    = 1'b0;
        mmx_rf_waddr = i_uop.uop_dest_reg;
        mmx_rf_wdata = 64'd0;
        if (aux_wr_en) begin
            if (uop_is_mmx) begin
                if ((mmx_subop == `MMX_OP_MOVQ) || (mmx_subop == `MMX_OP_MOVD)) begin
                    if (!is_store) begin
                        mmx_rf_we = 1'b1;
                        if (mem_access)
                            mmx_rf_wdata = (mmx_subop == `MMX_OP_MOVD) ?
                                           {32'h0, wide_rdata_final[31: 0]} :
                                           wide_rdata_final[63: 0];
                        else if (mmx_subop == `MMX_OP_MOVD)
                            mmx_rf_wdata = {32'h0, src1_data[31: 0]};
                        else
                            mmx_rf_wdata = f_mm_read(i_uop.uop_src1_reg);
                    end else if (!mem_access && (mmx_subop == `MMX_OP_MOVQ)) begin
                        mmx_rf_we    = 1'b1;
                        mmx_rf_wdata = f_mm_read(i_uop.uop_src3_reg);
                    end
                end else begin
                    mmx_rf_we    = 1'b1;
                    mmx_rf_wdata = mmx_result;
                end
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
                        wide_wdata_r       <= cmpxchg8b_eq ? {64'h0, i_gpr_ecx, i_gpr_ebx} :
                                                             {64'h0, wide_rdata_final[63: 0]};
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
    assign o_stage_ready       = i_wrb_ready & ~far_call_pending_r & ~multi_beat_mid &
                                 (~seg_load_pending_r | i_slu_ready) &
                                 (~load_pending_r | i_mem_done) &
                                 ~(mem_needs_wait & ~load_pending_r);
    assign o_multicycle_stall  = (load_pending_r & ~i_mem_done) | far_call_pending_r |
                                 multi_beat_mid |
                                 (seg_load_pending_r & ~i_slu_ready) |
                                 (mem_needs_wait & ~load_pending_r);
    assign o_stage_valid       = (i_uop_valid & mem_op_complete_eff) |
                                 (movs_finish_r) |
                                 ((load_pending_r | far_call_pending_r) & i_mem_done &
                                  ~multi_beat_mid) |
                                 (seg_load_pending_r & i_slu_ready) |
                                 (i_uop_valid & seg_load_complete_r) |
                                 (i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                                  ~seg_load_pending_r & ~seg_load_complete_r & ~mem_needs_wait &
                                  ~movs_active_r &
                                  ~(i_cr0_data[0] & seg_load_valid));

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
    assign xchg_acc_wb   = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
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
    assign o_wrb_gpr_data_DI  = o_wrb_gpr_data_EDI[15: 0];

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
    assign uop_issue_ok = i_uop_valid & ~load_pending_r & ~far_call_pending_r;
    assign seg_load_reg_issue = uop_issue_ok & ~seg_load_pending_r;
    assign seg_load_mem_done = load_pending_r & i_mem_done;
    assign seg_load_far_done = far_call_pending_r & i_mem_done & (far_call_step_r == 2'd1);
    assign o_seg_load_valid       = seg_load_valid & ~seg_load_complete_r &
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

    assign o_wrb_ip_enable = wrb_data_valid && write_ip;
    assign o_wrb_ip_data   = ip_data;
    assign o_fast_seg_valid = wrb_data_valid && fast_seg_allowed && (i_uop.uop_opcode == `UOP_MISC) &&
                              ((immediate[7: 0] == `MISC_SUB_SYSENTER) ||
                               (immediate[7: 0] == `MISC_SUB_SYSEXIT));
    assign o_fast_seg_exit  = (immediate[7: 0] == `MISC_SUB_SYSEXIT);
    assign o_fast_seg_base  = {msr_sysenter_cs[15: 2], 2'b00};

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
    assign o_mem_address    = load_pending_r ? mem_hold_addr_r : mem_address;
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
    assign str_io_hold = movs_active_r & mem_hold_io_r &
                         (str_ins_phase0 | str_outs_phase1);
    assign str_ds_phase = movs_active_r ?
                          (f_str_kind_uses_ds(movs_kind_r) & ~movs_store_phase_r) :
                          (string_is_str & f_str_kind_uses_ds(string_kind));
    assign stack_segment_override = far_call_pending_r ||
                                    (stack_mem_source && stack_mem_store_r) ||
                                    (pop_mem_inst && !pop_mem_store_r);
    assign str_ds_force = str_ds_phase && (load_pending_r || mem_valid);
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
