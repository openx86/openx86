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
//  File        : dec_to_uop.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Convert decoded macro-instruction to micro-op
// ----------------------------------------------------------------------------
//  Module Overview:
//  Translates a decoded macro-instruction into micro-ops, including opcode,
//  operands, immediates and memory access attributes.
// ============================================================================

`include "openx86_defs.h.sv"

module dec_to_uop (
    // =========================
    // Decoded macro-instruction inputs from dec
    // =========================
    input  logic         i_opcode_aaa,
    input  logic         i_opcode_aad,
    input  logic         i_opcode_aam,
    input  logic         i_opcode_aas,
    input  logic         i_opcode_adc_reg_to_reg_mem,
    input  logic         i_opcode_adc_reg_mem_to_reg,
    input  logic         i_opcode_adc_imm_to_reg_mem,
    input  logic         i_opcode_adc_imm_to_acc,
    input  logic         i_opcode_add_reg_to_reg_mem,
    input  logic         i_opcode_add_reg_mem_to_reg,
    input  logic         i_opcode_add_imm_to_reg_mem,
    input  logic         i_opcode_add_imm_to_acc,
    input  logic         i_opcode_and_reg_to_reg_mem,
    input  logic         i_opcode_and_reg_mem_to_reg,
    input  logic         i_opcode_and_imm_to_reg_mem,
    input  logic         i_opcode_and_imm_to_acc,
    input  logic         i_opcode_arpl,
    input  logic         i_opcode_bound,
    input  logic         i_opcode_bsf,
    input  logic         i_opcode_bsr,
    input  logic         i_opcode_bswap,
    input  logic         i_opcode_bt_imm,
    input  logic         i_opcode_bt_reg,
    input  logic         i_opcode_btc_imm,
    input  logic         i_opcode_btc_reg,
    input  logic         i_opcode_btr_imm,
    input  logic         i_opcode_btr_reg,
    input  logic         i_opcode_bts_imm,
    input  logic         i_opcode_bts_reg,
    input  logic         i_opcode_call_near_direct,
    input  logic         i_opcode_call_near_indirect,
    input  logic         i_opcode_call_far_direct,
    input  logic         i_opcode_call_far_indirect,
    input  logic         i_opcode_cbw,
    input  logic         i_opcode_cdq,
    input  logic         i_opcode_clc,
    input  logic         i_opcode_cld,
    input  logic         i_opcode_cli,
    input  logic         i_opcode_clts,
    input  logic         i_opcode_cmc,
    input  logic         i_opcode_cmp_mem_reg,
    input  logic         i_opcode_cmp_reg_mem,
    input  logic         i_opcode_cmp_imm_reg_mem,
    input  logic         i_opcode_cmp_imm_acc,
    input  logic         i_opcode_cmps,
    input  logic         i_opcode_cmpxchg,
    input  logic         i_opcode_cpuid,
    input  logic         i_opcode_cwd,
    input  logic         i_opcode_cwde,
    input  logic         i_opcode_daa,
    input  logic         i_opcode_das,
    input  logic         i_opcode_dec_reg_mem,
    input  logic         i_opcode_dec_reg,
    input  logic         i_opcode_div,
    input  logic         i_opcode_hlt,
    input  logic         i_opcode_idiv,
    input  logic         i_opcode_imul_acc,
    input  logic         i_opcode_imul_reg,
    input  logic         i_opcode_imul_imm,
    input  logic         i_opcode_in_fixed,
    input  logic         i_opcode_in_var,
    input  logic         i_opcode_inc_reg_mem,
    input  logic         i_opcode_inc_reg,
    input  logic         i_opcode_ins,
    input  logic         i_opcode_str_w,
    input  logic         i_opcode_int_n,
    input  logic         i_opcode_int_3,
    input  logic         i_opcode_int_4,
    input  logic         i_opcode_invd,
    input  logic         i_opcode_invlpg,
    input  logic         i_opcode_invpcid,
    input  logic         i_opcode_iret,
    input  logic         i_opcode_jcc_short,
    input  logic         i_opcode_jcc_near,
    input  logic         i_opcode_jcxz,
    input  logic         i_opcode_jmp_short,
    input  logic         i_opcode_jmp_near_direct,
    input  logic         i_opcode_jmp_near_indirect,
    input  logic         i_opcode_jmp_far_direct,
    input  logic         i_opcode_jmp_far_indirect,
    input  logic         i_opcode_lahf,
    input  logic         i_opcode_lar,
    input  logic         i_opcode_lds,
    input  logic         i_opcode_lea,
    input  logic         i_opcode_leave,
    input  logic         i_opcode_enter,
    input  logic         i_opcode_les,
    input  logic         i_opcode_lfs,
    input  logic         i_opcode_lgdt,
    input  logic         i_opcode_lgs,
    input  logic         i_opcode_lidt,
    input  logic         i_opcode_lldt,
    input  logic         i_opcode_lmsw,
    input  logic         i_opcode_lods,
    input  logic         i_opcode_loop,
    input  logic         i_opcode_loopz,
    input  logic         i_opcode_loopnz,
    input  logic         i_opcode_lsl,
    input  logic         i_opcode_lss,
    input  logic         i_opcode_ltr,
    input  logic         i_opcode_mov_reg_to_reg_mem,
    input  logic         i_opcode_mov_reg_mem_to_reg,
    input  logic         i_opcode_mov_imm_to_reg_mem,
    input  logic         i_opcode_mov_imm_to_reg,
    input  logic         i_opcode_mov_mem_to_acc,
    input  logic         i_opcode_mov_acc_to_mem,
    input  logic         i_opcode_mov_cr_from_reg,
    input  logic         i_opcode_mov_reg_from_cr,
    input  logic         i_opcode_mov_dr_from_reg,
    input  logic         i_opcode_mov_reg_from_dr,
    input  logic         i_opcode_mov_tr_from_reg,
    input  logic         i_opcode_mov_reg_from_tr,
    input  logic         i_opcode_mov_reg_mem_to_sreg,
    input  logic         i_opcode_mov_sreg_to_reg_mem,
    input  logic         i_opcode_movbe_mem_reg,
    input  logic         i_opcode_movbe_reg_mem,
    input  logic         i_opcode_movs,
    input  logic         i_opcode_movsx,
    input  logic         i_opcode_movzx,
    input  logic         i_opcode_mul,
    input  logic         i_opcode_neg,
    input  logic         i_opcode_nop,
    input  logic         i_opcode_nop_multibyte,
    input  logic         i_opcode_not,
    input  logic         i_opcode_or_reg_to_reg_mem,
    input  logic         i_opcode_or_reg_mem_to_reg,
    input  logic         i_opcode_or_imm_to_reg_mem,
    input  logic         i_opcode_or_imm_to_acc,
    input  logic         i_opcode_out_fixed,
    input  logic         i_opcode_out_var,
    input  logic         i_opcode_outs,
    input  logic         i_opcode_pop_reg_mem,
    input  logic         i_opcode_pop_reg,
    input  logic         i_opcode_pop_sreg_2,
    input  logic         i_opcode_pop_sreg_3,
    input  logic         i_opcode_popa,
    input  logic         i_opcode_popf,
    input  logic         i_opcode_push_reg_mem,
    input  logic         i_opcode_push_reg,
    input  logic         i_opcode_push_sreg_2,
    input  logic         i_opcode_push_sreg_3,
    input  logic         i_opcode_push_imm,
    input  logic         i_opcode_pusha,
    input  logic         i_opcode_pushf,
    input  logic         i_opcode_rcl_1,
    input  logic         i_opcode_rcl_cl,
    input  logic         i_opcode_rcl_imm,
    input  logic         i_opcode_rcr_1,
    input  logic         i_opcode_rcr_cl,
    input  logic         i_opcode_rcr_imm,
    input  logic         i_opcode_rdmsr,
    input  logic         i_opcode_rdpmc,
    input  logic         i_opcode_rdtsc,
    input  logic         i_opcode_rdtscp,
    input  logic         i_opcode_ret_near,
    input  logic         i_opcode_ret_near_imm,
    input  logic         i_opcode_ret_far,
    input  logic         i_opcode_ret_far_imm,
    input  logic         i_opcode_rol_1,
    input  logic         i_opcode_rol_cl,
    input  logic         i_opcode_rol_imm,
    input  logic         i_opcode_ror_1,
    input  logic         i_opcode_ror_cl,
    input  logic         i_opcode_ror_imm,
    input  logic         i_opcode_rsm,
    input  logic         i_opcode_sahf,
    input  logic         i_opcode_sar_1,
    input  logic         i_opcode_sar_cl,
    input  logic         i_opcode_sar_imm,
    input  logic         i_opcode_sbb_reg_to_reg_mem,
    input  logic         i_opcode_sbb_reg_mem_to_reg,
    input  logic         i_opcode_sbb_imm_to_reg_mem,
    input  logic         i_opcode_sbb_imm_to_acc,
    input  logic         i_opcode_scas,
    input  logic         i_opcode_setcc,
    input  logic         i_opcode_sgdt,
    input  logic         i_opcode_shl_1,
    input  logic         i_opcode_shl_cl,
    input  logic         i_opcode_shl_imm,
    input  logic         i_opcode_shld_imm,
    input  logic         i_opcode_shld_cl,
    input  logic         i_opcode_shr_1,
    input  logic         i_opcode_shr_cl,
    input  logic         i_opcode_shr_imm,
    input  logic         i_opcode_shrd_imm,
    input  logic         i_opcode_shrd_cl,
    input  logic         i_opcode_sidt,
    input  logic         i_opcode_sldt,
    input  logic         i_opcode_smsw,
    input  logic         i_opcode_stc,
    input  logic         i_opcode_std,
    input  logic         i_opcode_sti,
    input  logic         i_opcode_stos,
    input  logic         i_opcode_str,
    input  logic         i_opcode_sub_reg_to_reg_mem,
    input  logic         i_opcode_sub_reg_mem_to_reg,
    input  logic         i_opcode_sub_imm_to_reg_mem,
    input  logic         i_opcode_sub_imm_to_acc,
    input  logic         i_opcode_test_reg_mem,
    input  logic         i_opcode_test_imm_reg_mem,
    input  logic         i_opcode_test_imm_acc,
    input  logic         i_opcode_ud0,
    input  logic         i_opcode_ud1,
    input  logic         i_opcode_ud2,
    input  logic         i_opcode_verr,
    input  logic         i_opcode_verw,
    input  logic         i_opcode_wait,
    input  logic         i_opcode_wbinvd,
    input  logic         i_opcode_wrmsr,
    input  logic         i_opcode_xadd,
    input  logic         i_opcode_xchg_reg_mem,
    input  logic         i_opcode_xchg_acc,
    input  logic         i_opcode_xlat,
    input  logic         i_opcode_xor_reg_to_reg_mem,
    input  logic         i_opcode_xor_reg_mem_to_reg,
    input  logic         i_opcode_xor_imm_to_reg_mem,
    input  logic         i_opcode_xor_imm_to_acc,
    input  logic         i_opcode_x87_esc,
    input  logic [ 5: 0] i_x87_exe_subop,
    input  logic [ 2: 0] i_x87_sti,
    input  logic         i_x87_mem_access,
    input  logic         i_x87_is_store,
    input  logic         i_opcode_mmx_any,
    input  logic         i_opcode_mmx_emms,
    input  logic         i_opcode_sse_any,
    input  logic [ 5: 0] i_mmx_subop,
    input  logic [ 7: 0] i_sse_subop,
    input  logic         i_mmx_mem_store,
    input  logic         i_sse_mem_store,
    input  logic         i_opcode_x86_CMOVcc_conditional_move,
    input  logic         i_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes,
    input  logic         i_opcode_x86_SYSENTER_fast_system_call,
    input  logic         i_opcode_x86_SYSEXIT_fast_system_return,
    input  logic         i_opcode_x86_FXSAVE_save_FPU_SSE_state,
    input  logic         i_opcode_x86_FXRSTOR_restore_FPU_SSE_state,
    input  logic [ 3: 0] i_tttn,
    input  logic [ 2: 0] i_eee,

    input  logic [31: 0] i_insn_eip,
    input  logic [ 3: 0] i_insn_len,
    input  logic [31: 0] i_dec_displacement,
    input  logic [31: 0] i_dec_immediate,
    input  logic         i_dec_base_reg_is_present,
    input  logic [ 2: 0] i_dec_base_reg_index,
    input  logic         i_dec_index_reg_is_present,
    input  logic [ 2: 0] i_dec_index_reg_index,
    input  logic [ 2: 0] i_dec_segment_reg_index,
    input  logic [ 2: 0] i_dec_target_sreg_index,
    input  logic [ 1: 0] i_dec_sib_scale_factor,
    input  logic [ 1: 0] i_dec_modrm_mod,
    input  logic [ 2: 0] i_gpr_bit_width,
    input  logic         i_dec_rep,
    input  logic         i_dec_repne,
    input  logic         i_dec_opsz_32,
    input  logic         i_dec_addrsz_32,

    // =========================
    // Stage handshake
    // =========================
    input  logic                i_stage2_valid,

    // =========================
    // Micro-op output
    // =========================
    output micro_op_t           o_uop
);

    // ============================================================
    // Micro-op conversion signals
    // ============================================================
    micro_op_t uop_next;
    logic [31: 0] branch_rel;
    logic [31: 0] branch_target_abs;
    // Relative control transfers: target = next_eip + sign_extended(rel).
    // OperandSize=16: EIP ← (EIP + Dest) AND 0000FFFFH (SDM near JMP/Jcc/CALL).
    logic [31: 0] branch_target_raw;
    assign branch_rel =
        (i_opcode_jmp_short || i_opcode_jcc_short ||
         i_opcode_loop || i_opcode_loopz || i_opcode_loopnz || i_opcode_jcxz) ?
        {{24{i_dec_displacement[7]}}, i_dec_displacement[ 7: 0]} :
        i_dec_opsz_32 ? i_dec_displacement : {{16{i_dec_displacement[15]}}, i_dec_displacement[15: 0]};
    assign branch_target_raw = i_insn_eip + {28'h0, i_insn_len} + branch_rel;
    assign branch_target_abs = i_dec_opsz_32 ? branch_target_raw
                                             : {16'h0, branch_target_raw[15: 0]};

    function automatic logic [ 1: 0] f_mem_size_enc (
        input logic [ 2: 0] bw
    );
        unique case (bw)
            `bit_width_gpr__8: f_mem_size_enc = 2'b00;
            `bit_width_gpr_16: f_mem_size_enc = 2'b01;
            default:           f_mem_size_enc = 2'b10;
        endcase
    endfunction

    // 字节操作中 4-7 是 AH/CH/DH/BH；回父 GPR（EAX/ECX/EDX/EBX）
    function automatic logic [ 2: 0] f_gpr_parent (
        input  logic [ 2: 0] idx,
        input  logic         is_byte
    );
        f_gpr_parent = (is_byte & idx[2]) ? {1'b0, idx[ 1: 0]} : idx;
    endfunction

    // 内存形式 ALU：src1=AGU base、src2=AGU index、src3=寄存器值操作数；
    // immediate[8]=1 → r := r op r/m（load 方向），=0 → r/m := r/m op r（RMW store 方向）
    function automatic micro_op_t f_alu_mem_form (
        input micro_op_t    u,
        input  logic [ 2: 0] base_idx,
        input  logic         base_present,
        input  logic [ 2: 0] index_idx,
        input  logic         index_present,
        input  logic [ 1: 0] sib_scale,
        input  logic [ 2: 0] reg_parent,
        input  logic         reg_high,
        input  logic [31: 0] displacement,
        input  logic         load_dir
    );
        f_alu_mem_form                  = u;
        f_alu_mem_form.uop_src1_reg     = base_present ? base_idx : 3'b0;
        f_alu_mem_form.uop_agu_base     = base_present;
        f_alu_mem_form.uop_src2_reg     = index_present ? index_idx : 3'b0;
        f_alu_mem_form.uop_agu_index    = index_present;
        f_alu_mem_form.uop_sib_scale    = index_present ? sib_scale : 2'b0;
        f_alu_mem_form.uop_src3_reg     = reg_parent;
        f_alu_mem_form.uop_reg_high     = reg_high;
        f_alu_mem_form.uop_mem_access   = 1'b1;
        f_alu_mem_form.uop_has_disp     = 1'b1;
        f_alu_mem_form.uop_displacement = displacement;
        f_alu_mem_form.uop_immediate    = {23'h0, load_dir, 8'h0};
        f_alu_mem_form.uop_dest_reg     = load_dir ? reg_parent : 3'b0;
        f_alu_mem_form.uop_rm_high      = 1'b0;
    endfunction

    // 默认微码（NOP）
    micro_op_t uop_default;
    logic      dec_is_byte_op;
    assign dec_is_byte_op = (i_gpr_bit_width == `bit_width_gpr__8);
    assign uop_default    = '{
        uop_opcode:      `UOP_NOP,
        uop_seq:         16'h0000,
        uop_next_eip:    32'h0000_0000,
        uop_dest_reg:    3'b0,
        uop_src1_reg:    3'b0,
        uop_src2_reg:    3'b0,
        uop_src3_reg:    3'b0,
        uop_rm_high:     1'b0,
        uop_reg_high:    1'b0,
        uop_immediate:   32'd0,
        uop_displacement: 32'd0,
        uop_tttn:        4'b0,
        uop_eee:         6'b0,
        uop_seg_index:   `index_reg_seg__DS,
        uop_sib_scale:   2'b0,
        uop_has_imm:     1'b0,
        uop_has_disp:    1'b0,
        uop_agu_base:    1'b0,
        uop_agu_index:   1'b0,
        uop_mem_access:  1'b0,
        uop_is_store:    1'b0,
        uop_mem_size:    2'b10,
        uop_addr_32:     1'b0,
        uop_rep:         1'b0,
        uop_repne:       1'b0,
        uop_valid:       1'b0
    };

    // Macro-instruction to micro-op conversion logic
    always_comb begin
        uop_next = uop_default;
        // tag 默认 = 指令地址低 16 位；uop 在队列入口以 push_tag_r
        //（每接受一次推入递增的动态实例计数）覆盖之——EXU 指纹据此区分
        // 背靠背同编码 uop，跨迭代 sticky 吞写由此解决（BDA 清零循环根因）。
        uop_next.uop_seq = i_insn_eip[15: 0];

        if (i_stage2_valid) begin
            uop_next.uop_valid     = 1'b1;
            uop_next.uop_next_eip  = i_insn_eip + {28'h0, i_insn_len};
            uop_next.uop_tttn      = i_tttn;
            uop_next.uop_eee       = {3'b0, i_eee};
            uop_next.uop_seg_index = i_dec_segment_reg_index;
            uop_next.uop_sib_scale = i_dec_sib_scale_factor;
            uop_next.uop_mem_size  = f_mem_size_enc(i_gpr_bit_width);
            uop_next.uop_addr_32   = i_dec_addrsz_32;
            uop_next.uop_rep       = i_dec_rep;
            uop_next.uop_repne     = i_dec_repne;

            // Data transfer instructions: MOV, MOVSX, MOVZX, XCHG, LEA
            if (i_opcode_mov_reg_mem_to_sreg) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {21'h0, i_dec_target_sreg_index, `MISC_SUB_MOV_SEG};
                uop_next.uop_mem_size  = 2'b01;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_src2_reg = i_dec_base_reg_index;
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_index;
                    uop_next.uop_src2_reg     = i_dec_index_reg_index;
                end
            end else if (i_opcode_mov_sreg_to_reg_mem) begin
                // 8C: r/m <- Sreg (FreeDOS boot: MOV [BP+disp], DS)
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {21'h0, i_dec_target_sreg_index, `MISC_SUB_STORE_SEG};
                uop_next.uop_mem_size  = 2'b01;
                if (i_dec_modrm_mod != 2'b11) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_is_store     = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present | i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index :
                                               (i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0);
                    uop_next.uop_agu_index = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg  = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                end else begin
                    uop_next.uop_dest_reg = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                end
            end else if (i_opcode_mov_reg_to_reg_mem || i_opcode_mov_reg_mem_to_reg) begin
                // 88/89: r/m <- r ; 8A/8B: r <- r/m. ModRM.reg is i_eee.
                // Mem 形式：src1/src2 供 AGU，reg-store 数据走 src3。
                uop_next.uop_opcode = `UOP_MOV;
                if (i_dec_modrm_mod != 2'b11) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_is_store     = i_opcode_mov_reg_to_reg_mem;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                    if (i_opcode_mov_reg_to_reg_mem) begin
                        uop_next.uop_src3_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                        uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                    end else begin
                        uop_next.uop_dest_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                        // 8A mem 形式：rm 是内存不是寄存器，rm_high 必须保持 0。
                        // 误设 eee[2] 曾使 alu_a 抽取 base 寄存器高字节喂 AGU
                        //（mov ah,ss:[bx+1] 的 load 地址变 bx[15:8]+disp = 零 RAM，
                        // INT13 stub read_one 的 LBA 抽取形态）。写回 lane 走
                        // reg_high（下一行，alu_dest_high 在 mem_access 时取它）。
                        uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                    end
                end else if (i_opcode_mov_reg_to_reg_mem) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src2_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                    uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                end else begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_src2_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_eee[2];
                    // 8A/8B dest=ModRM.reg（eee）：mem 形式的写回通道走 reg_high，
                    // 此前错用 base_reg_index[2]（rm 寄存器）→ 8A 读 [bx+1] 写进
                    // AL 而非 AH（INT13 stub 的 mov al,ss:[bx+1] 是第一个受害者）
                    uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                end
            end else if (i_opcode_mov_imm_to_reg_mem || i_opcode_mov_imm_to_reg) begin
                // C6/C7: r/m <- imm ; B0+r / B8+r: reg <- imm
                uop_next.uop_opcode    = `UOP_MOV;
                uop_next.uop_has_imm   = 1'b1;
                uop_next.uop_immediate = i_dec_immediate;
                if (i_opcode_mov_imm_to_reg_mem && (i_dec_modrm_mod != 2'b11)) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_is_store     = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present | i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index :
                                               (i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0);
                    uop_next.uop_agu_index = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg  = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                end else if (i_opcode_mov_imm_to_reg &&
                             (i_gpr_bit_width == `bit_width_gpr__8) &&
                             i_dec_base_reg_is_present &&
                             i_dec_base_reg_index[2]) begin
                    // B4–B7: MOV AH/CH/DH/BH, Ib — dest is EAX/ECX/EDX/EBX 高字节
                    uop_next.uop_dest_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_rm_high  = 1'b1;
                end else begin
                    uop_next.uop_dest_reg = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                end
            end else if (i_opcode_mov_mem_to_acc || i_opcode_mov_acc_to_mem) begin
                uop_next.uop_opcode     = `UOP_MOV;
                uop_next.uop_mem_access = 1'b1;
                uop_next.uop_is_store   = i_opcode_mov_acc_to_mem;
                uop_next.uop_dest_reg   = 3'b0; // EAX
                // A0-A3 moffs：无 ModRM，moffs 即位移（stale modrm_mod 曾使
                // has_disp=0 → 地址丢位移，store 落 [0]，SeaBIOS PM IVT 初始化踩中）
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
            end else if (i_opcode_movsx || i_opcode_movzx) begin
                // Source width and destination width are independent for MOVSX/MOVZX.
                uop_next.uop_opcode    = i_opcode_movsx ? `UOP_MOVSX : `UOP_MOVZX;
                uop_next.uop_immediate = {30'd0, i_dec_opsz_32, !dec_is_byte_op};
                uop_next.uop_mem_size  = dec_is_byte_op ? 2'b00 : 2'b01;
                uop_next.uop_dest_reg  = i_eee;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_src2_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op && i_dec_base_reg_index[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_index;
                    uop_next.uop_src2_reg     = i_dec_index_reg_index;
                end
            end else if (i_opcode_xchg_reg_mem || i_opcode_xchg_acc) begin
                // 86/87 XCHG r/m,r  or  90+rw XCHG r,acc
                // FreeDOS CHS uses XCHG CL,CH (same GPR byte swap) — map to
                // ROL r16,8 so a single WB swaps the bytes.
                if (i_opcode_xchg_reg_mem &&
                    (i_dec_modrm_mod == 2'b11) &&
                    (i_gpr_bit_width == `bit_width_gpr__8) &&
                    i_eee[2] &&
                    (i_eee[ 1: 0] == i_dec_base_reg_index[ 1: 0])) begin
                    uop_next.uop_opcode    = `UOP_ROL;
                    uop_next.uop_dest_reg  = {1'b0, i_eee[ 1: 0]};
                    uop_next.uop_src1_reg  = {1'b0, i_eee[ 1: 0]};
                    uop_next.uop_has_imm   = 1'b1;
                    uop_next.uop_immediate = 32'd8;
                    uop_next.uop_mem_size  = 2'b01;
                end else if (i_opcode_xchg_acc) begin
                    // 90+rw: r ↔ AX/EAX. Opcode[2:0] is r (via base_reg);
                    // i_eee is 0 without ModRM. EXU writes dest:=src1 and
                    // EAX:=src2 (dual WB).
                    uop_next.uop_opcode   = `UOP_XCHG;
                    uop_next.uop_dest_reg = i_dec_base_reg_is_present ?
                                           i_dec_base_reg_index : 3'b0;
                    uop_next.uop_src1_reg = `index_reg_gpr_EAX;
                    uop_next.uop_src2_reg = i_dec_base_reg_is_present ?
                                           i_dec_base_reg_index : 3'b0;
                    uop_next.uop_mem_size = i_dec_opsz_32 ? 2'b10 : 2'b01;
                end else begin
                    uop_next.uop_opcode   = `UOP_XCHG;
                    uop_next.uop_dest_reg = i_dec_base_reg_is_present ?
                                           i_dec_base_reg_index : 3'b0;
                    uop_next.uop_src1_reg = i_eee;
                    uop_next.uop_src2_reg = i_dec_base_reg_is_present ?
                                           i_dec_base_reg_index : 3'b0;
                    uop_next.uop_mem_size = (i_gpr_bit_width == `bit_width_gpr__8) ?
                                           2'b00 : (i_dec_opsz_32 ? 2'b10 : 2'b01);
                end
            end else if (i_opcode_lea) begin
                // 8D: LEA r, m — ModRM.reg = i_eee is dest; r/m forms the EA.
                uop_next.uop_opcode   = `UOP_LEA;
                uop_next.uop_dest_reg = i_eee;
                uop_next.uop_src1_reg = i_dec_base_reg_is_present ?
                                        i_dec_base_reg_index : 3'b0;
                uop_next.uop_agu_base  = i_dec_base_reg_is_present;
                uop_next.uop_agu_index = i_dec_index_reg_is_present;
                uop_next.uop_src2_reg  = i_dec_index_reg_is_present ?
                                        i_dec_index_reg_index : 3'b0;
                uop_next.uop_sib_scale = i_dec_index_reg_is_present ?
                                        i_dec_sib_scale_factor : 2'b0;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
            end

            // Arithmetic instructions: ADD, ADC, SUB, SBB, INC, DEC, NEG, CMP
            // 内存形式统一经 f_alu_mem_form：src1/src2 供 AGU，src3 携带寄存器值，
            // immediate[8] 标记 load 方向；mod=11 走 EXU dispatcher（带字节通道掩码）。
            else if (i_opcode_add_reg_to_reg_mem || i_opcode_add_reg_mem_to_reg) begin
                uop_next.uop_opcode = `UOP_ADD;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src2_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                    uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                end else begin
                    uop_next = f_alu_mem_form(uop_next,
                                              i_dec_base_reg_index, i_dec_base_reg_is_present,
                                              i_dec_index_reg_index, i_dec_index_reg_is_present,
                                              i_dec_sib_scale_factor,
                                              f_gpr_parent(i_eee, dec_is_byte_op),
                                              dec_is_byte_op & i_eee[2],
                                              i_dec_displacement,
                                              i_opcode_add_reg_mem_to_reg);
                end
            end else if (i_opcode_add_imm_to_reg_mem || i_opcode_add_imm_to_acc) begin
                // 81/83 /0, 05: r/m := r/m + imm (RMW)
                uop_next.uop_opcode    = `UOP_ADD;
                uop_next.uop_has_imm   = 1'b1;
                uop_next.uop_immediate = i_dec_immediate;
                if (i_opcode_add_imm_to_acc) begin
                    uop_next.uop_dest_reg = 3'd0;
                    uop_next.uop_src1_reg = 3'd0;
                end else if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                end
            end else if (i_opcode_adc_reg_to_reg_mem || i_opcode_adc_reg_mem_to_reg) begin
                uop_next.uop_opcode = `UOP_ADC;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src2_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                    uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                end else begin
                    uop_next = f_alu_mem_form(uop_next,
                                              i_dec_base_reg_index, i_dec_base_reg_is_present,
                                              i_dec_index_reg_index, i_dec_index_reg_is_present,
                                              i_dec_sib_scale_factor,
                                              f_gpr_parent(i_eee, dec_is_byte_op),
                                              dec_is_byte_op & i_eee[2],
                                              i_dec_displacement,
                                              i_opcode_adc_reg_mem_to_reg);
                end
            end else if (i_opcode_adc_imm_to_reg_mem || i_opcode_adc_imm_to_acc) begin
                uop_next.uop_opcode    = `UOP_ADC;
                uop_next.uop_has_imm   = 1'b1;
                uop_next.uop_immediate = i_dec_immediate;
                if (i_opcode_adc_imm_to_acc) begin
                    uop_next.uop_dest_reg = 3'd0;
                    uop_next.uop_src1_reg = 3'd0;
                end else if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                end
            end else if (i_opcode_sub_reg_to_reg_mem || i_opcode_sub_reg_mem_to_reg) begin
                uop_next.uop_opcode = `UOP_SUB;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src2_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                    uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                end else begin
                    uop_next = f_alu_mem_form(uop_next,
                                              i_dec_base_reg_index, i_dec_base_reg_is_present,
                                              i_dec_index_reg_index, i_dec_index_reg_is_present,
                                              i_dec_sib_scale_factor,
                                              f_gpr_parent(i_eee, dec_is_byte_op),
                                              dec_is_byte_op & i_eee[2],
                                              i_dec_displacement,
                                              i_opcode_sub_reg_mem_to_reg);
                end
            end else if (i_opcode_sub_imm_to_reg_mem || i_opcode_sub_imm_to_acc) begin
                // 80/81/83 /5, 2D: r/m := r/m - imm (RMW)
                uop_next.uop_opcode    = `UOP_SUB;
                uop_next.uop_has_imm   = 1'b1;
                uop_next.uop_immediate = i_dec_immediate;
                if (i_opcode_sub_imm_to_acc) begin
                    uop_next.uop_dest_reg = 3'd0;
                    uop_next.uop_src1_reg = 3'd0;
                end else if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                end
            end else if (i_opcode_sbb_reg_to_reg_mem || i_opcode_sbb_reg_mem_to_reg) begin
                uop_next.uop_opcode = `UOP_SBB;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src2_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                    uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                end else begin
                    uop_next = f_alu_mem_form(uop_next,
                                              i_dec_base_reg_index, i_dec_base_reg_is_present,
                                              i_dec_index_reg_index, i_dec_index_reg_is_present,
                                              i_dec_sib_scale_factor,
                                              f_gpr_parent(i_eee, dec_is_byte_op),
                                              dec_is_byte_op & i_eee[2],
                                              i_dec_displacement,
                                              i_opcode_sbb_reg_mem_to_reg);
                end
            end else if (i_opcode_sbb_imm_to_reg_mem || i_opcode_sbb_imm_to_acc) begin
                uop_next.uop_opcode    = `UOP_SBB;
                uop_next.uop_has_imm   = 1'b1;
                uop_next.uop_immediate = i_dec_immediate;
                if (i_opcode_sbb_imm_to_acc) begin
                    uop_next.uop_dest_reg = 3'd0;
                    uop_next.uop_src1_reg = 3'd0;
                end else if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                end
            end else if (i_opcode_inc_reg_mem || i_opcode_inc_reg) begin
                // FE/FF /0: INC r/m — mem 形式 RMW
                uop_next.uop_opcode   = `UOP_INC;
                uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                if (i_opcode_inc_reg_mem && (i_dec_modrm_mod != 2'b11)) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                    uop_next.uop_dest_reg     = 3'b0;
                    uop_next.uop_rm_high      = 1'b0;
                end
            end else if (i_opcode_dec_reg_mem || i_opcode_dec_reg) begin
                // FE/FF /1: DEC r/m — mem 形式 RMW
                uop_next.uop_opcode   = `UOP_DEC;
                uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                if (i_opcode_dec_reg_mem && (i_dec_modrm_mod != 2'b11)) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                    uop_next.uop_dest_reg     = 3'b0;
                    uop_next.uop_rm_high      = 1'b0;
                end
            end else if (i_opcode_neg) begin
                // F6/F7 /3: NEG r/m — mem 形式 RMW
                uop_next.uop_opcode   = `UOP_NEG;
                uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                if (i_dec_modrm_mod != 2'b11) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                    uop_next.uop_dest_reg     = 3'b0;
                    uop_next.uop_rm_high      = 1'b0;
                end
            end else if (i_opcode_cmp_mem_reg || i_opcode_cmp_reg_mem) begin
                uop_next.uop_opcode = `UOP_CMP;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src2_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                    uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                end else begin
                    // CMP r/m,r or CMP r,r/m — load r/m then compare in EXU
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                    // EXU CMP mem: imm[8]=1 → CMP r,r/m (eee-mem); else mem-eee
                    uop_next.uop_src3_reg  = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_reg_high  = dec_is_byte_op & i_eee[2];
                    uop_next.uop_immediate = {23'h0, i_opcode_cmp_reg_mem, 8'h0};
                end
            end else if (i_opcode_cmp_imm_acc) begin
                // CMP AL/AX/EAX, imm — always accumulator; never treat as mem.
                uop_next.uop_opcode     = `UOP_CMP;
                uop_next.uop_src1_reg   = `index_reg_gpr_EAX;
                uop_next.uop_has_imm    = 1'b1;
                uop_next.uop_immediate  = i_dec_immediate;
                uop_next.uop_mem_access = 1'b0;
            end else if (i_opcode_cmp_imm_reg_mem) begin
                uop_next.uop_opcode = `UOP_CMP;
                // Byte AH/CH/DH/BH (mod=11, rm[2]=1): parent GPR is EAX..EBX and
                // eee[0] selects [15:8]. Raw rm=4 would wrongly read ESP.
                if ((i_gpr_bit_width == `bit_width_gpr__8) &&
                    (i_dec_modrm_mod == 2'b11) &&
                    i_dec_base_reg_is_present &&
                    i_dec_base_reg_index[2]) begin
                    uop_next.uop_dest_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_src1_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_eee      = {5'b0, 1'b1};
                    // EXU 的 ALU 通道提取认 rm_high（eee[0] 是 MISC 路径语义）；
                    // 漏设会读 AL 而非 AH（cmp ah,2 算成 0-2 → CF/SF/OF 污染 →
                    // 后续 0F 84 JE 判定错——SeaBIOS INT13 stub dispatch 踩中）
                    uop_next.uop_rm_high  = 1'b1;
                end else begin
                    uop_next.uop_dest_reg = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    // AGU base: stage_4 reads uop_src1_reg; disp-only must not use EAX
                    // (src1_reg=0). uop_agu_base gates src1 in EXU address calc.
                    uop_next.uop_src1_reg = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    // Clear eee so GRP1 /reg (e.g. /7=CMP) does not look like *H.
                    uop_next.uop_eee      = 6'b0;
                end
                uop_next.uop_agu_base     = i_dec_base_reg_is_present & (i_dec_modrm_mod != 2'b11);
                uop_next.uop_agu_index    = i_dec_index_reg_is_present & (i_dec_modrm_mod != 2'b11);
                uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                uop_next.uop_sib_scale    = i_dec_sib_scale_factor;
                uop_next.uop_has_imm      = 1'b1;
                uop_next.uop_immediate    = i_dec_immediate;
                uop_next.uop_mem_access   = (i_dec_modrm_mod != 2'b11);
                uop_next.uop_has_disp     = uop_next.uop_mem_access;
                uop_next.uop_displacement = i_dec_displacement;
            end

            // Logic instructions: AND, OR, XOR, NOT, TEST
            else if (i_opcode_and_reg_to_reg_mem || i_opcode_and_reg_mem_to_reg) begin
                uop_next.uop_opcode = `UOP_AND;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src2_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                    uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                end else begin
                    uop_next = f_alu_mem_form(uop_next,
                                              i_dec_base_reg_index, i_dec_base_reg_is_present,
                                              i_dec_index_reg_index, i_dec_index_reg_is_present,
                                              i_dec_sib_scale_factor,
                                              f_gpr_parent(i_eee, dec_is_byte_op),
                                              dec_is_byte_op & i_eee[2],
                                              i_dec_displacement,
                                              i_opcode_and_reg_mem_to_reg);
                end
            end else if (i_opcode_and_imm_to_reg_mem || i_opcode_and_imm_to_acc) begin
                uop_next.uop_opcode    = `UOP_AND;
                uop_next.uop_has_imm   = 1'b1;
                uop_next.uop_immediate = i_dec_immediate;
                if (i_opcode_and_imm_to_acc) begin
                    uop_next.uop_dest_reg = 3'd0;
                    uop_next.uop_src1_reg = 3'd0;
                end else if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                end
            end else if (i_opcode_or_reg_to_reg_mem || i_opcode_or_reg_mem_to_reg) begin
                uop_next.uop_opcode = `UOP_OR;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src2_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                    uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                end else begin
                    uop_next = f_alu_mem_form(uop_next,
                                              i_dec_base_reg_index, i_dec_base_reg_is_present,
                                              i_dec_index_reg_index, i_dec_index_reg_is_present,
                                              i_dec_sib_scale_factor,
                                              f_gpr_parent(i_eee, dec_is_byte_op),
                                              dec_is_byte_op & i_eee[2],
                                              i_dec_displacement,
                                              i_opcode_or_reg_mem_to_reg);
                end
            end else if (i_opcode_or_imm_to_reg_mem || i_opcode_or_imm_to_acc) begin
                uop_next.uop_opcode    = `UOP_OR;
                uop_next.uop_has_imm   = 1'b1;
                uop_next.uop_immediate = i_dec_immediate;
                if (i_opcode_or_imm_to_acc) begin
                    uop_next.uop_dest_reg = 3'd0;
                    uop_next.uop_src1_reg = 3'd0;
                end else if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                end
            end else if (i_opcode_xor_reg_to_reg_mem || i_opcode_xor_reg_mem_to_reg) begin
                uop_next.uop_opcode = `UOP_XOR;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src2_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                    uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                end else begin
                    uop_next = f_alu_mem_form(uop_next,
                                              i_dec_base_reg_index, i_dec_base_reg_is_present,
                                              i_dec_index_reg_index, i_dec_index_reg_is_present,
                                              i_dec_sib_scale_factor,
                                              f_gpr_parent(i_eee, dec_is_byte_op),
                                              dec_is_byte_op & i_eee[2],
                                              i_dec_displacement,
                                              i_opcode_xor_reg_mem_to_reg);
                end
            end else if (i_opcode_xor_imm_to_reg_mem || i_opcode_xor_imm_to_acc) begin
                uop_next.uop_opcode    = `UOP_XOR;
                uop_next.uop_has_imm   = 1'b1;
                uop_next.uop_immediate = i_dec_immediate;
                if (i_opcode_xor_imm_to_acc) begin
                    uop_next.uop_dest_reg = 3'd0;
                    uop_next.uop_src1_reg = 3'd0;
                end else if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                end
            end else if (i_opcode_not) begin
                // F6/F7 /2: NOT r/m — mem 形式 RMW（无标志位）
                uop_next.uop_opcode   = `UOP_NOT;
                uop_next.uop_dest_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                if (i_dec_modrm_mod != 2'b11) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                    uop_next.uop_dest_reg     = 3'b0;
                    uop_next.uop_rm_high      = 1'b0;
                end
            end else if (i_opcode_test_reg_mem) begin
                // 84/85: TEST r/m, r — mem 形式先 load 再比较
                uop_next.uop_opcode = `UOP_TEST;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_src2_reg = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                    uop_next.uop_reg_high = dec_is_byte_op & i_eee[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                    uop_next.uop_src3_reg     = f_gpr_parent(i_eee, dec_is_byte_op);
                    uop_next.uop_reg_high     = dec_is_byte_op & i_eee[2];
                end
            end else if (i_opcode_test_imm_reg_mem || i_opcode_test_imm_acc) begin
                uop_next.uop_opcode    = `UOP_TEST;
                uop_next.uop_has_imm   = 1'b1;
                uop_next.uop_immediate = i_dec_immediate;
                if (i_opcode_test_imm_acc) begin
                    uop_next.uop_src1_reg = `index_reg_gpr_EAX;
                    uop_next.uop_rm_high  = 1'b0;
                end else if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op & i_dec_base_reg_index[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale    = i_dec_index_reg_is_present ? i_dec_sib_scale_factor : 2'b0;
                end
            end

            // Shift/rotate RMW: src1 must be r/m (dest). Count is imm/1 or CL
            // in src2 — previously src1 defaulted to EAX, so SHR EDX,4 shifted
            // EAX forever and SeaBIOS %x digit-count loop spun at jz.
            else if (i_opcode_shl_1 || i_opcode_shl_cl || i_opcode_shl_imm) begin
                uop_next.uop_opcode    = `UOP_SHL;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_has_imm   = (i_opcode_shl_imm) | (i_opcode_shl_1);
                uop_next.uop_immediate = i_opcode_shl_1 ? 32'd1 : i_dec_immediate;
                if (i_opcode_shl_cl)
                    uop_next.uop_src2_reg = `index_reg_gpr_ECX;
                if ((i_gpr_bit_width == `bit_width_gpr__8) &&
                    (i_dec_modrm_mod == 2'b11) &&
                    i_dec_base_reg_is_present &&
                    i_dec_base_reg_index[2]) begin
                    uop_next.uop_dest_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_src1_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_rm_high  = 1'b1;
                end
            end else if (i_opcode_shr_1 || i_opcode_shr_cl || i_opcode_shr_imm) begin
                uop_next.uop_opcode    = `UOP_SHR;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_has_imm   = (i_opcode_shr_imm) | (i_opcode_shr_1);
                uop_next.uop_immediate = i_opcode_shr_1 ? 32'd1 : i_dec_immediate;
                if (i_opcode_shr_cl)
                    uop_next.uop_src2_reg = `index_reg_gpr_ECX;
                if ((i_gpr_bit_width == `bit_width_gpr__8) &&
                    (i_dec_modrm_mod == 2'b11) &&
                    i_dec_base_reg_is_present &&
                    i_dec_base_reg_index[2]) begin
                    uop_next.uop_dest_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_src1_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_rm_high  = 1'b1;
                end
            end else if (i_opcode_sar_1 || i_opcode_sar_cl || i_opcode_sar_imm) begin
                uop_next.uop_opcode    = `UOP_SAR;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_has_imm   = (i_opcode_sar_imm) | (i_opcode_sar_1);
                uop_next.uop_immediate = i_opcode_sar_1 ? 32'd1 : i_dec_immediate;
                if (i_opcode_sar_cl)
                    uop_next.uop_src2_reg = `index_reg_gpr_ECX;
                if ((i_gpr_bit_width == `bit_width_gpr__8) &&
                    (i_dec_modrm_mod == 2'b11) &&
                    i_dec_base_reg_is_present &&
                    i_dec_base_reg_index[2]) begin
                    uop_next.uop_dest_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_src1_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_rm_high  = 1'b1;
                end
            end else if (i_opcode_rol_1 || i_opcode_rol_cl || i_opcode_rol_imm) begin
                uop_next.uop_opcode    = `UOP_ROL;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_has_imm   = (i_opcode_rol_imm) | (i_opcode_rol_1);
                uop_next.uop_immediate = i_opcode_rol_1 ? 32'd1 : i_dec_immediate;
                if (i_opcode_rol_cl)
                    uop_next.uop_src2_reg = `index_reg_gpr_ECX;
                if ((i_gpr_bit_width == `bit_width_gpr__8) &&
                    (i_dec_modrm_mod == 2'b11) &&
                    i_dec_base_reg_is_present &&
                    i_dec_base_reg_index[2]) begin
                    uop_next.uop_dest_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_src1_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_rm_high  = 1'b1;
                end
            end else if (i_opcode_ror_1 || i_opcode_ror_cl || i_opcode_ror_imm) begin
                uop_next.uop_opcode    = `UOP_ROR;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_has_imm   = (i_opcode_ror_imm) | (i_opcode_ror_1);
                uop_next.uop_immediate = i_opcode_ror_1 ? 32'd1 : i_dec_immediate;
                if (i_opcode_ror_cl)
                    uop_next.uop_src2_reg = `index_reg_gpr_ECX;
                if ((i_gpr_bit_width == `bit_width_gpr__8) &&
                    (i_dec_modrm_mod == 2'b11) &&
                    i_dec_base_reg_is_present &&
                    i_dec_base_reg_index[2]) begin
                    uop_next.uop_dest_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_src1_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_rm_high  = 1'b1;
                end
            end else if (i_opcode_rcl_1 || i_opcode_rcl_cl || i_opcode_rcl_imm) begin
                uop_next.uop_opcode    = `UOP_RCL;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_has_imm   = (i_opcode_rcl_imm) | (i_opcode_rcl_1);
                uop_next.uop_immediate = i_opcode_rcl_1 ? 32'd1 : i_dec_immediate;
                if (i_opcode_rcl_cl)
                    uop_next.uop_src2_reg = `index_reg_gpr_ECX;
                if ((i_gpr_bit_width == `bit_width_gpr__8) &&
                    (i_dec_modrm_mod == 2'b11) &&
                    i_dec_base_reg_is_present &&
                    i_dec_base_reg_index[2]) begin
                    uop_next.uop_dest_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_src1_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_rm_high  = 1'b1;
                end
            end else if (i_opcode_rcr_1 || i_opcode_rcr_cl || i_opcode_rcr_imm) begin
                uop_next.uop_opcode    = `UOP_RCR;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_has_imm   = (i_opcode_rcr_imm) | (i_opcode_rcr_1);
                uop_next.uop_immediate = i_opcode_rcr_1 ? 32'd1 : i_dec_immediate;
                if (i_opcode_rcr_cl)
                    uop_next.uop_src2_reg = `index_reg_gpr_ECX;
                if ((i_gpr_bit_width == `bit_width_gpr__8) &&
                    (i_dec_modrm_mod == 2'b11) &&
                    i_dec_base_reg_is_present &&
                    i_dec_base_reg_index[2]) begin
                    uop_next.uop_dest_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_src1_reg = {1'b0, i_dec_base_reg_index[ 1: 0]};
                    uop_next.uop_rm_high  = 1'b1;
                end
            end else if (i_opcode_shld_imm || i_opcode_shld_cl) begin
                // SHLD r/m, r, imm/CL — dest/src1 = r/m, src2 = r (eee)
                uop_next.uop_opcode    = `UOP_SHLD;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src2_reg  = i_eee;
                uop_next.uop_has_imm   = (i_opcode_shld_imm);
                uop_next.uop_immediate = i_dec_immediate;
            end else if (i_opcode_shrd_imm || i_opcode_shrd_cl) begin
                uop_next.uop_opcode    = `UOP_SHRD;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src2_reg  = i_eee;
                uop_next.uop_has_imm   = (i_opcode_shrd_imm);
                uop_next.uop_immediate = i_dec_immediate;
            end

            // Multiply/Divide instructions: MUL, IMUL, DIV, IDIV
            else if (i_opcode_mul) begin
                // MUL r/m: AL/AX/EAX * r/m → AX / DX:AX / EDX:EAX
                // Mem form: AGU base/index in src1/src2 (EAX is read in EXU).
                uop_next.uop_opcode   = `UOP_MUL;
                uop_next.uop_dest_reg = `index_reg_gpr_EAX;
                uop_next.uop_mem_size = f_mem_size_enc(i_gpr_bit_width);
                if (i_dec_modrm_mod != 2'b11) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ?
                                               i_dec_base_reg_index : 3'b0;
                    uop_next.uop_src2_reg     = i_dec_index_reg_is_present ?
                                               i_dec_index_reg_index : 3'b0;
                end else begin
                    uop_next.uop_src1_reg = `index_reg_gpr_EAX;
                    uop_next.uop_src2_reg = i_dec_base_reg_is_present ?
                                           i_dec_base_reg_index : 3'b0;
                end
            end else if (i_opcode_imul_acc || i_opcode_imul_reg || i_opcode_imul_imm) begin
                uop_next.uop_opcode    = `UOP_IMUL;
                uop_next.uop_dest_reg  = i_opcode_imul_acc ? `index_reg_gpr_EAX : i_eee;
                uop_next.uop_eee[5]    = i_opcode_imul_acc;
                uop_next.uop_has_imm   = i_opcode_imul_imm;
                uop_next.uop_immediate = i_dec_immediate;
                uop_next.uop_mem_size  = i_opcode_imul_acc ? f_mem_size_enc(i_gpr_bit_width) :
                                         (i_dec_opsz_32 ? 2'b10 : 2'b01);
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_src1_reg = i_opcode_imul_imm ? i_dec_base_reg_index :
                                            uop_next.uop_dest_reg;
                    uop_next.uop_src2_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = i_opcode_imul_acc && dec_is_byte_op && i_dec_base_reg_index[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_index;
                    uop_next.uop_src2_reg     = i_dec_index_reg_index;
                    uop_next.uop_src3_reg     = uop_next.uop_dest_reg;
                end
            end else if (i_opcode_div || i_opcode_idiv) begin
                uop_next.uop_opcode   = i_opcode_idiv ? `UOP_IDIV : `UOP_DIV;
                uop_next.uop_dest_reg = `index_reg_gpr_EAX;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_src1_reg = f_gpr_parent(i_dec_base_reg_index, dec_is_byte_op);
                    uop_next.uop_rm_high  = dec_is_byte_op && i_dec_base_reg_index[2];
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_index;
                    uop_next.uop_src2_reg     = i_dec_index_reg_index;
                    uop_next.uop_sib_scale    = i_dec_sib_scale_factor;
                end
            end

            // Stack instructions: PUSH, POP
            // exu_stack_push: src1/imm = value, src2 = ESP, dest = ESP (new ESP)
            // exu_stack_pop:  src1 = ESP (addr), dest = GPR; ESP:=ESP+4 written in EXU
            else if (i_opcode_push_reg || i_opcode_push_reg_mem || i_opcode_push_imm) begin
                uop_next.uop_opcode    = `UOP_PUSH;
                uop_next.uop_src1_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src2_reg  = `index_reg_gpr_ESP;
                uop_next.uop_dest_reg  = `index_reg_gpr_ESP;
                uop_next.uop_has_imm   = i_opcode_push_imm;
                uop_next.uop_immediate = i_dec_immediate;
                // Stack slot follows operand size (0x66 → dword in real mode)
                uop_next.uop_mem_size = i_dec_opsz_32 ? 2'b10 : 2'b01;
                if (i_opcode_push_reg_mem && (i_dec_modrm_mod != 2'b11)) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_index;
                    uop_next.uop_src2_reg     = i_dec_index_reg_index;
                    uop_next.uop_sib_scale    = i_dec_sib_scale_factor;
                end
            end else if (i_opcode_pushf) begin
                uop_next.uop_opcode    = `UOP_PUSH;
                uop_next.uop_src2_reg  = `index_reg_gpr_ESP;
                uop_next.uop_dest_reg  = `index_reg_gpr_ESP;
                uop_next.uop_immediate = {24'h0, `UOP_TAG_PUSHF};
                uop_next.uop_mem_size  = i_dec_opsz_32 ? 2'b10 : 2'b01;
            end else if (i_opcode_pusha) begin
                uop_next.uop_opcode    = `UOP_PUSH;
                uop_next.uop_src2_reg  = `index_reg_gpr_ESP;
                uop_next.uop_dest_reg  = `index_reg_gpr_ESP;
                uop_next.uop_immediate = {24'h0, `UOP_TAG_PUSHA};
                uop_next.uop_mem_size  = i_dec_opsz_32 ? 2'b10 : 2'b01;
            end else if (i_opcode_pop_reg || i_opcode_pop_reg_mem) begin
                uop_next.uop_opcode   = `UOP_POP;
                uop_next.uop_src1_reg = `index_reg_gpr_ESP;
                uop_next.uop_mem_size = i_dec_opsz_32 ? 2'b10 : 2'b01;
                if (i_opcode_pop_reg_mem && i_dec_modrm_mod != 2'b11) begin
                    uop_next.uop_dest_reg     = `index_reg_gpr_ESP;
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_base_reg_index;
                    uop_next.uop_src3_reg     = i_dec_index_reg_index;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_has_disp     = 1'b1;
                end else begin
                    uop_next.uop_dest_reg = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                end
            end else if (i_opcode_popf) begin
                uop_next.uop_opcode    = `UOP_POP;
                uop_next.uop_src1_reg  = `index_reg_gpr_ESP;
                uop_next.uop_immediate = {24'h0, `UOP_TAG_POPF};
                uop_next.uop_mem_size  = i_dec_opsz_32 ? 2'b10 : 2'b01;
            end else if (i_opcode_popa) begin
                uop_next.uop_opcode    = `UOP_POP;
                uop_next.uop_src1_reg  = `index_reg_gpr_ESP;
                uop_next.uop_immediate = {24'h0, `UOP_TAG_POPA};
                uop_next.uop_mem_size  = i_dec_opsz_32 ? 2'b10 : 2'b01;
            end

            // Control flow instructions: JMP, CALL, RET, LOOP, Jcc
            else if (i_opcode_jmp_far_direct) begin
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {8'h0, i_dec_immediate[15: 0], `MISC_SUB_FAR_JMP};
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_has_disp     = 1'b1;
            end else if (i_opcode_jmp_far_indirect) begin
                uop_next.uop_opcode = `UOP_MISC;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_immediate = {24'h0, `MISC_SUB_UD};
                end else begin
                    uop_next.uop_immediate    = {23'h0, ~i_dec_opsz_32, `MISC_SUB_FAR_JMP};
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_mem_size     = 2'b10;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_index;
                    uop_next.uop_src2_reg     = i_dec_index_reg_index;
                end
            end else if (i_opcode_call_far_direct || i_opcode_call_far_indirect) begin
                uop_next.uop_opcode   = `UOP_MISC;
                uop_next.uop_mem_size = 2'b10;
                if (i_opcode_call_far_indirect && i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_immediate = {24'h0, `MISC_SUB_UD};
                end else begin
                    uop_next.uop_immediate    = {7'h0, ~i_dec_opsz_32,
                                                 i_dec_immediate[15: 0], `MISC_SUB_FAR_CALL};
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_has_disp     = 1'b1;
                    if (i_opcode_call_far_indirect) begin
                        uop_next.uop_mem_access = 1'b1;
                        uop_next.uop_agu_base   = i_dec_base_reg_is_present;
                        uop_next.uop_agu_index  = i_dec_index_reg_is_present;
                        uop_next.uop_src1_reg   = i_dec_base_reg_index;
                        uop_next.uop_src2_reg   = i_dec_index_reg_index;
                    end
                end
            end else if (i_opcode_ret_far || i_opcode_ret_far_imm) begin
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {24'h0, `MISC_SUB_FAR_RET};
                uop_next.uop_has_disp     = i_opcode_ret_far_imm;
                uop_next.uop_displacement = {16'h0, i_dec_immediate[15: 0]};
                uop_next.uop_mem_size     = i_dec_opsz_32 ? 2'b10 : 2'b01;
            end else if (i_opcode_jmp_short || i_opcode_jmp_near_direct) begin
                uop_next.uop_opcode       = `UOP_BRANCH;
                uop_next.uop_tttn         = 4'h0;
                uop_next.uop_has_imm      = 1'b1;
                uop_next.uop_immediate    = {29'h0, `UOP_BRANCH_ALWAYS};
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = branch_target_abs;
            end else if (i_opcode_jmp_near_indirect) begin
                // FF /4: the near target follows operand size in both forms.
                uop_next.uop_opcode    = `UOP_BRANCH;
                uop_next.uop_tttn      = 4'h0;
                uop_next.uop_has_imm   = 1'b1;
                uop_next.uop_immediate = {29'h0, `UOP_BRANCH_ALWAYS};
                uop_next.uop_mem_size  = i_dec_opsz_32 ? 2'b10 : 2'b01;
                if (i_dec_modrm_mod == 2'b11) begin
                    uop_next.uop_src1_reg = i_dec_base_reg_is_present ?
                                           i_dec_base_reg_index : 3'b0;
                end else begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ?
                                                 i_dec_base_reg_index : 3'b0;
                    uop_next.uop_agu_index = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg  = i_dec_index_reg_is_present ?
                                                 i_dec_index_reg_index : 3'b0;
                    uop_next.uop_sib_scale      = i_dec_index_reg_is_present ?
                                                 i_dec_sib_scale_factor : 2'b0;
                end
            end else if (i_opcode_call_near_direct || i_opcode_call_near_indirect) begin
                // exu_stack_call: imm = return EIP, src2 = ESP, dest = ESP
                // Direct: disp = absolute target. Indirect reg (FF /2 mod=11):
                // target in src1 (has_disp=0). Mem-indirect: load later.
                uop_next.uop_opcode    = `UOP_CALL;
                uop_next.uop_src2_reg  = `index_reg_gpr_ESP;
                uop_next.uop_dest_reg  = `index_reg_gpr_ESP;
                uop_next.uop_has_imm   = 1'b1;
                uop_next.uop_immediate = i_dec_opsz_32 ?
                    (i_insn_eip + {28'h0, i_insn_len}) :
                    {16'h0, i_insn_eip[15: 0] + {12'h0, i_insn_len}};
                uop_next.uop_mem_size = i_dec_opsz_32 ? 2'b10 : 2'b01;
                if (i_opcode_call_near_direct) begin
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = branch_target_abs;
                end else if (i_dec_modrm_mod == 2'b11) begin
                    // FF /2 r32 (SeaBIOS irqentry_arg: calll *%ecx)
                    uop_next.uop_has_disp = 1'b0;
                    uop_next.uop_src1_reg = i_dec_base_reg_is_present ?
                                           i_dec_base_reg_index : 3'b0;
                end else begin
                    // FF /2 reads the target through the operand segment before the SS push.
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_index;
                    uop_next.uop_src2_reg     = i_dec_index_reg_index;
                    uop_next.uop_sib_scale    = i_dec_sib_scale_factor;
                end
            end else if (i_opcode_ret_near || i_opcode_ret_near_imm) begin
                // exu_stack_ret: src1 = ESP (pop addr), dest = ESP (new ESP)
                uop_next.uop_opcode       = `UOP_RET;
                uop_next.uop_src1_reg     = `index_reg_gpr_ESP;
                uop_next.uop_dest_reg     = `index_reg_gpr_ESP;
                uop_next.uop_has_imm      = i_opcode_ret_near_imm;
                uop_next.uop_immediate    = i_dec_immediate;
                uop_next.uop_has_disp     = i_opcode_ret_near_imm;
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_mem_size     = i_dec_opsz_32 ? 2'b10 : 2'b01;
            end else if (i_opcode_loop || i_opcode_loopz || i_opcode_loopnz || i_opcode_jcxz) begin
                uop_next.uop_opcode       = `UOP_BRANCH;
                uop_next.uop_src1_reg     = `index_reg_gpr_ECX;
                uop_next.uop_dest_reg     = `index_reg_gpr_ECX;
                uop_next.uop_has_imm      = 1'b1;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = branch_target_abs;
                uop_next.uop_immediate    = {29'h0, i_opcode_jcxz ? `UOP_BRANCH_CXZ :
                                                   i_opcode_loopz ? `UOP_BRANCH_LOOPE :
                                                   i_opcode_loopnz ? `UOP_BRANCH_LOOPNE :
                                                                     `UOP_BRANCH_LOOP};
            end else if (i_opcode_jcc_short || i_opcode_jcc_near) begin
                uop_next.uop_opcode       = `UOP_BRANCH;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = branch_target_abs;
            end

            // String instructions: MOVS, CMPS, SCAS, LODS, STOS, INS, OUTS
            else if (i_opcode_movs || i_opcode_cmps || i_opcode_scas ||
                     i_opcode_lods || i_opcode_stos || i_opcode_ins || i_opcode_outs) begin
                uop_next.uop_opcode     = `UOP_STRING;
                uop_next.uop_mem_access = 1'b1;
                // mem store only for STOS/MOVS；OUTS 的目标是端口（FSM 走 IO 通路）
                uop_next.uop_is_store   = i_opcode_stos | i_opcode_movs;
                // Width 按串操作 W 位：W=0 → byte；W=1 → 66 前缀 ? dword : word
                //（串操作无 ModRM，i_gpr_bit_width 不可靠）
                uop_next.uop_mem_size = i_opcode_str_w ?
                                        (i_dec_opsz_32 ? 2'b10 : 2'b01) : 2'b00;
                // REP 计数经 REG 站读 ECX（src3），避免 i_gpr_ecx 旁路读 RAW 冒险
                uop_next.uop_src3_reg    = `index_reg_gpr_ECX;
                // Kind in imm[4:2]; insn EIP in displacement for REP restart.
                uop_next.uop_has_imm      = 1'b1;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_insn_eip;
                if (i_opcode_lods) begin
                    uop_next.uop_src1_reg  = `index_reg_gpr_ESI;
                    uop_next.uop_dest_reg  = `index_reg_gpr_ESI;
                    uop_next.uop_seg_index = `index_reg_seg__DS;
                    uop_next.uop_src2_reg  = `index_reg_gpr_EAX;
                    uop_next.uop_immediate = {27'h0, `STRING_KIND_LODS, uop_next.uop_mem_size};
                end else if (i_opcode_movs) begin
                    // src1=ESI (DS), src2=EDI (ES dest pointer)
                    uop_next.uop_src1_reg  = `index_reg_gpr_ESI;
                    uop_next.uop_src2_reg  = `index_reg_gpr_EDI;
                    uop_next.uop_dest_reg  = `index_reg_gpr_EDI;
                    uop_next.uop_seg_index = `index_reg_seg__ES;
                    uop_next.uop_immediate = {27'h0, `STRING_KIND_MOVS, uop_next.uop_mem_size};
                end else if (i_opcode_cmps) begin
                    // CMPS: [DS:ESI] − [ES:EDI]，双指针
                    uop_next.uop_src1_reg  = `index_reg_gpr_ESI;
                    uop_next.uop_src2_reg  = `index_reg_gpr_EDI;
                    uop_next.uop_dest_reg  = `index_reg_gpr_EDI;
                    uop_next.uop_seg_index = `index_reg_seg__ES;
                    uop_next.uop_is_store  = 1'b0;
                    uop_next.uop_immediate = {27'h0, `STRING_KIND_CMPS, uop_next.uop_mem_size};
                end else if (i_opcode_scas) begin
                    // SCAS: EAX − [ES:EDI]
                    uop_next.uop_src1_reg  = `index_reg_gpr_EDI;
                    uop_next.uop_src2_reg  = `index_reg_gpr_EAX;
                    uop_next.uop_dest_reg  = `index_reg_gpr_EDI;
                    uop_next.uop_seg_index = `index_reg_seg__ES;
                    uop_next.uop_immediate = {27'h0, `STRING_KIND_SCAS, uop_next.uop_mem_size};
                end else if (i_opcode_stos) begin
                    // STOS: EAX → ES:EDI
                    uop_next.uop_src1_reg  = `index_reg_gpr_EDI;
                    uop_next.uop_src2_reg  = `index_reg_gpr_EAX;
                    uop_next.uop_dest_reg  = `index_reg_gpr_EDI;
                    uop_next.uop_seg_index = `index_reg_seg__ES;
                    uop_next.uop_immediate = {27'h0, `STRING_KIND_STOS, uop_next.uop_mem_size};
                end else if (i_opcode_ins) begin
                    // INS: 端口 DX（src1，IO 通路约定）→ ES:EDI（src2 指针）
                    uop_next.uop_src1_reg  = `index_reg_gpr_EDX;
                    uop_next.uop_src2_reg  = `index_reg_gpr_EDI;
                    uop_next.uop_dest_reg  = `index_reg_gpr_EDI;
                    uop_next.uop_seg_index = `index_reg_seg__ES;
                    uop_next.uop_immediate = {27'h0, `STRING_KIND_INS, uop_next.uop_mem_size};
                end else begin
                    // OUTS: DS:ESI（src1 指针）→ 端口 DX（src2，IO 通路约定）
                    uop_next.uop_src1_reg  = `index_reg_gpr_ESI;
                    uop_next.uop_src2_reg  = `index_reg_gpr_EDX;
                    uop_next.uop_dest_reg  = `index_reg_gpr_ESI;
                    uop_next.uop_seg_index = `index_reg_seg__DS;
                    uop_next.uop_immediate = {27'h0, `STRING_KIND_OUTS, uop_next.uop_mem_size};
                end
            end

            // Bit manipulation instructions: BT, BTS, BTR, BTC, BSF, BSR
            else if (i_opcode_bt_imm || i_opcode_bt_reg) begin
                uop_next.uop_opcode    = `UOP_BT;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_has_imm   = i_opcode_bt_imm;
                uop_next.uop_immediate = i_dec_immediate;
            end else if (i_opcode_bts_imm || i_opcode_bts_reg) begin
                uop_next.uop_opcode    = `UOP_BTS;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_has_imm   = i_opcode_bts_imm;
                uop_next.uop_immediate = i_dec_immediate;
            end else if (i_opcode_btr_imm || i_opcode_btr_reg) begin
                uop_next.uop_opcode    = `UOP_BTR;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_has_imm   = i_opcode_btr_imm;
                uop_next.uop_immediate = i_dec_immediate;
            end else if (i_opcode_btc_imm || i_opcode_btc_reg) begin
                uop_next.uop_opcode    = `UOP_BTC;
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_has_imm   = i_opcode_btc_imm;
                uop_next.uop_immediate = i_dec_immediate;
            end else if (i_opcode_bsf) begin
                uop_next.uop_opcode   = `UOP_BSF;
                uop_next.uop_dest_reg = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
            end else if (i_opcode_bsr) begin
                uop_next.uop_opcode   = `UOP_BSR;
                uop_next.uop_dest_reg = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
            end

            // Flag control instructions: CLC, STC, CMC, CLD, STD, CLI, STI, LAHF, SAHF
            else if (i_opcode_clc) begin
                uop_next.uop_opcode    = `UOP_FLAG_CTRL;
                uop_next.uop_immediate = {24'h0, 8'h01};
            end else if (i_opcode_stc) begin
                uop_next.uop_opcode    = `UOP_FLAG_CTRL;
                uop_next.uop_immediate = {24'h0, 8'h02};
            end else if (i_opcode_cmc) begin
                uop_next.uop_opcode    = `UOP_FLAG_CTRL;
                uop_next.uop_immediate = {24'h0, 8'h03};
            end else if (i_opcode_cld || i_opcode_std || i_opcode_cli || i_opcode_sti ||
                     i_opcode_lahf || i_opcode_sahf) begin
                uop_next.uop_opcode    = `UOP_FLAG_CTRL;
                uop_next.uop_immediate = {24'h0,
                    i_opcode_cld ? 8'h04 :
                    i_opcode_std ? 8'h05 :
                    i_opcode_cli ? 8'h06 :
                    i_opcode_sti ? 8'h07 :
                    i_opcode_lahf ? 8'h08 : 8'h09};
            end

            // Other instructions: NOP, BSWAP, XADD, CMPXCHG, SETcc, XLAT, CBW, CWDE, CDQ
            else if (i_opcode_nop || i_opcode_nop_multibyte) begin
                uop_next.uop_opcode = `UOP_NOP;
            end             else if (i_opcode_bswap) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_BSWAP};
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
            end else if (i_opcode_xadd) begin
                uop_next.uop_opcode   = `UOP_XADD;
                uop_next.uop_dest_reg = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
            end else if (i_opcode_cmpxchg) begin
                uop_next.uop_opcode   = `UOP_CMPXCHG;
                uop_next.uop_dest_reg = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_src1_reg = i_dec_index_reg_is_present ? i_dec_index_reg_index : 3'b0;
            end else if (i_opcode_setcc) begin
                uop_next.uop_opcode   = `UOP_SETCC;
                uop_next.uop_dest_reg = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
            end else if (i_opcode_xlat) begin
                // D7: AL := [DS:BX+AL] — 永远字节宽
                uop_next.uop_opcode     = `UOP_MISC;
                uop_next.uop_immediate  = {24'h0, `MISC_SUB_XLAT};
                uop_next.uop_mem_access = 1'b1;
                uop_next.uop_mem_size   = 2'b00;
            end else if (i_opcode_cbw) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_CBW};
                uop_next.uop_dest_reg  = 3'd0; // EAX/AX
                uop_next.uop_src1_reg  = 3'd0;
            end else if (i_opcode_cwde) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_CWDE};
                uop_next.uop_dest_reg  = 3'd0;
                uop_next.uop_src1_reg  = 3'd0;
            end else if (i_opcode_cdq || i_opcode_cwd) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_CDQ};
                uop_next.uop_dest_reg  = 3'd2; // EDX
                uop_next.uop_src1_reg  = 3'd0; // EAX
            end


            // MOVBE: byte-swapped load/store
            else if (i_opcode_movbe_mem_reg) begin
                uop_next.uop_opcode     = `UOP_MOVBE;
                uop_next.uop_dest_reg   = i_eee;
                uop_next.uop_mem_access = 1'b1;
                uop_next.uop_is_store   = 1'b0;
                uop_next.uop_has_disp   = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_agu_base   = i_dec_base_reg_is_present;
                uop_next.uop_agu_index  = i_dec_index_reg_is_present;
                uop_next.uop_src1_reg   = i_dec_base_reg_index;
                uop_next.uop_src2_reg   = i_dec_index_reg_index;
                uop_next.uop_sib_scale  = i_dec_sib_scale_factor;
            end else if (i_opcode_movbe_reg_mem) begin
                uop_next.uop_opcode     = `UOP_MOVBE;
                uop_next.uop_mem_access = 1'b1;
                uop_next.uop_is_store   = 1'b1;
                uop_next.uop_has_disp   = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_agu_base   = i_dec_base_reg_is_present;
                uop_next.uop_agu_index  = i_dec_index_reg_is_present;
                uop_next.uop_src1_reg   = i_dec_base_reg_index;
                uop_next.uop_src2_reg   = i_dec_index_reg_index;
                uop_next.uop_src3_reg   = i_eee;
                uop_next.uop_sib_scale  = i_dec_sib_scale_factor;
            end
            // CMOVcc: conditional move (register or memory source)
            else if (i_opcode_x86_CMOVcc_conditional_move) begin
                uop_next.uop_opcode   = `UOP_CMOV;
                uop_next.uop_dest_reg = i_eee;
                uop_next.uop_src2_reg = i_eee;
                if (i_dec_modrm_mod != 2'b11) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_is_store     = 1'b0;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_index;
                    uop_next.uop_sib_scale    = i_dec_sib_scale_factor;
                end else begin
                    uop_next.uop_src1_reg = i_dec_base_reg_index;
                end
            end
            // CMPXCHG8B m64
            else if (i_opcode_x86_CMPXCHG8B_compare_and_exchange_8_bytes) begin
                uop_next.uop_opcode       = `UOP_CMPXCHG8B;
                uop_next.uop_mem_access   = 1'b1;
                uop_next.uop_is_store     = 1'b0;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                uop_next.uop_src1_reg     = i_dec_base_reg_index;
                uop_next.uop_src2_reg     = i_dec_index_reg_index;
                uop_next.uop_sib_scale    = i_dec_sib_scale_factor;
            end
            // P6 fast system call / return and FXSAVE/FXRSTOR
            else if (i_opcode_x86_SYSENTER_fast_system_call) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_SYSENTER};
                uop_next.uop_dest_reg  = 3'd4; // ESP writeback
            end else if (i_opcode_x86_SYSEXIT_fast_system_return) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_SYSEXIT};
                uop_next.uop_dest_reg  = 3'd4; // ESP := ECX
                uop_next.uop_src1_reg  = 3'd2; // EDX target EIP
                uop_next.uop_src2_reg  = 3'd1; // ECX target ESP
            end else if (i_opcode_x86_FXSAVE_save_FPU_SSE_state) begin
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {24'h0, `MISC_SUB_FXSAVE};
                uop_next.uop_mem_access   = 1'b1;
                uop_next.uop_is_store     = 1'b1;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                uop_next.uop_src1_reg     = i_dec_base_reg_index;
                uop_next.uop_src2_reg     = i_dec_index_reg_index;
                uop_next.uop_sib_scale    = i_dec_sib_scale_factor;
            end else if (i_opcode_x86_FXRSTOR_restore_FPU_SSE_state) begin
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {24'h0, `MISC_SUB_FXRSTOR};
                uop_next.uop_mem_access   = 1'b1;
                uop_next.uop_is_store     = 1'b0;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                uop_next.uop_src1_reg     = i_dec_base_reg_index;
                uop_next.uop_src2_reg     = i_dec_index_reg_index;
                uop_next.uop_sib_scale    = i_dec_sib_scale_factor;
            end
            // MMX instructions
            else if (i_opcode_mmx_emms) begin
                uop_next.uop_opcode    = `UOP_EMMS;
                uop_next.uop_immediate = {24'h0, `MMX_OP_EMMS};
            end else if (i_opcode_mmx_any) begin
                uop_next.uop_opcode    = `UOP_MMX;
                uop_next.uop_immediate = {16'h0, i_dec_immediate[7: 0], 2'b0, i_mmx_subop};
                uop_next.uop_is_store  = i_mmx_mem_store;
                if (i_mmx_mem_store) begin
                    // Store direction: ModRM.reg is the MM source, r/m is the
                    // MM/GPR destination (register form) or the memory EA.
                    uop_next.uop_src3_reg = i_eee;
                    uop_next.uop_dest_reg = (i_dec_modrm_mod == 2'b11) ?
                                            i_dec_base_reg_index : 3'b0;
                    uop_next.uop_src1_reg = i_dec_base_reg_index;
                end else begin
                    uop_next.uop_dest_reg = i_eee;
                    uop_next.uop_src1_reg = i_dec_base_reg_index;
                end
                if (i_dec_modrm_mod != 2'b11) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src1_reg     = i_dec_base_reg_index;
                    uop_next.uop_src2_reg     = i_dec_index_reg_index;
                    uop_next.uop_sib_scale    = i_dec_sib_scale_factor;
                end
            end
            // SSE1 / integer SSE instructions
            else if (i_opcode_sse_any) begin
                uop_next.uop_opcode    = `UOP_SSE;
                uop_next.uop_immediate = {16'h0, i_dec_immediate[7: 0], i_sse_subop};
                uop_next.uop_dest_reg  = i_eee;
                uop_next.uop_src1_reg  = i_dec_base_reg_index;
                uop_next.uop_src2_reg  = i_dec_base_reg_index;
                uop_next.uop_is_store  = i_sse_mem_store;
                if (i_sse_subop == `SSE_OP_MASKMOVQ) begin
                    uop_next.uop_mem_access = 1'b1;
                    uop_next.uop_is_store   = 1'b1;
                    uop_next.uop_agu_base   = 1'b1;
                    uop_next.uop_src1_reg   = 3'd7;
                end else if ((i_dec_modrm_mod != 2'b11) &&
                             (i_sse_subop != `SSE_OP_SFENCE)) begin
                    uop_next.uop_mem_access   = 1'b1;
                    uop_next.uop_has_disp     = 1'b1;
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                    uop_next.uop_agu_index    = i_dec_index_reg_is_present;
                    uop_next.uop_src2_reg     = i_dec_index_reg_index;
                    uop_next.uop_sib_scale    = i_dec_sib_scale_factor;
                end
            end

            // x87 instructions
            else if (i_opcode_x87_esc) begin
                uop_next.uop_opcode     = `UOP_X87;
                uop_next.uop_eee        = i_x87_exe_subop;
                uop_next.uop_src2_reg   = i_x87_sti;
                uop_next.uop_mem_access = i_x87_mem_access;
                uop_next.uop_is_store   = i_x87_is_store;
                if (i_x87_mem_access) begin
                    uop_next.uop_has_disp     = (i_dec_modrm_mod != 2'b11);
                    uop_next.uop_displacement = i_dec_displacement;
                    uop_next.uop_src1_reg     = i_dec_base_reg_is_present ?
                                            i_dec_base_reg_index : 3'b0;
                end
            end


            // CPUID
            else if (i_opcode_cpuid) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_CPUID};
                uop_next.uop_src1_reg  = 3'd0; // EAX
                uop_next.uop_src2_reg  = 3'd1; // ECX
            end

            // BCD adjust
            else if (i_opcode_aaa) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_AAA};
            end else if (i_opcode_aas) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_AAS};
            end else if (i_opcode_daa) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_DAA};
            end else if (i_opcode_das) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_DAS};
            end else if (i_opcode_aad) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_AAD};
            end else if (i_opcode_aam) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_AAM};
            end

            // System instructions (HLT, INT, IRET, etc.)
            else if (i_opcode_hlt) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_HLT};
            end else if (i_opcode_invd) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_INVD};
            end else if (i_opcode_invlpg) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_INVLPG};
            end else if (i_opcode_wbinvd) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_WBINVD};
            end else if (i_opcode_int_n) begin
                // Soft INT pushes next EIP (not RF EIP — RF only updates on branches).
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {16'h0, i_dec_immediate[ 7: 0], `MISC_SUB_INT};
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_insn_eip + {28'h0, i_insn_len};
            end else if (i_opcode_int_3) begin
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {16'h0, 8'h03, `MISC_SUB_INT};
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_insn_eip + {28'h0, i_insn_len};
            end else if (i_opcode_int_4) begin
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {16'h0, 8'h04, `MISC_SUB_INT};
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_insn_eip + {28'h0, i_insn_len};
            end else if (i_opcode_iret) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_IRET};
            end else if (i_opcode_rdtsc) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_RDTSC};
            end else if (i_opcode_rdmsr) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_RDMSR};
                uop_next.uop_src2_reg  = 3'd1; // ECX MSR address
            end else if (i_opcode_wrmsr) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_WRMSR};
                uop_next.uop_src2_reg  = 3'd1; // ECX MSR address
            end else if (i_opcode_invpcid || i_opcode_rdtscp ||
                     i_opcode_rdpmc || i_opcode_rsm) begin
                // Post-486 / unimplemented system → #UD
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_UD};
            end else if (i_opcode_wait) begin
                // WAIT: treat as NOP when no pending FPU exception (486DX subset)
                uop_next.uop_opcode = `UOP_NOP;
            end

            // Segment/Privilege instructions
            else if (i_opcode_lgdt) begin
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {24'h0, `MISC_SUB_LGDT};
                uop_next.uop_mem_access   = 1'b1;
                uop_next.uop_has_disp     = (i_dec_modrm_mod != 2'b11);
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_agu_base     = i_dec_base_reg_is_present;
            end else if (i_opcode_lidt) begin
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {24'h0, `MISC_SUB_LIDT};
                uop_next.uop_mem_access   = 1'b1;
                uop_next.uop_has_disp     = (i_dec_modrm_mod != 2'b11);
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_agu_base     = i_dec_base_reg_is_present;
            end else if (i_opcode_sgdt) begin
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {24'h0, `MISC_SUB_SGDT};
                uop_next.uop_mem_access   = 1'b1;
                uop_next.uop_is_store     = 1'b1;
                uop_next.uop_has_disp     = (i_dec_modrm_mod != 2'b11);
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_agu_base     = i_dec_base_reg_is_present;
            end else if (i_opcode_sidt) begin
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {24'h0, `MISC_SUB_SIDT};
                uop_next.uop_mem_access   = 1'b1;
                uop_next.uop_is_store     = 1'b1;
                uop_next.uop_has_disp     = (i_dec_modrm_mod != 2'b11);
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_src1_reg     = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
                uop_next.uop_agu_base     = i_dec_base_reg_is_present;
            end else if (i_opcode_lmsw || i_opcode_mov_cr_from_reg) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, i_opcode_lmsw ? `MISC_SUB_LMSW : `MISC_SUB_MOV_CR};
                // MOV CRn,r32: eee selects CRn; r/m (base) is the GPR source.
                // LMSW always targets CR0; source is r/m.
                uop_next.uop_dest_reg = i_opcode_lmsw ? 3'd0 : i_eee;
                uop_next.uop_src2_reg = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
            end else if (i_opcode_mov_reg_from_cr) begin
                // MOV r32,CRn — SeaBIOS PE entry reads CR0 into ECX.
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_MOV_FROM_CR};
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
            end else if (i_opcode_clts) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_CLTS};
            end else if (i_opcode_smsw) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_SMSW};
                uop_next.uop_dest_reg  = i_dec_base_reg_is_present ? i_dec_base_reg_index : 3'b0;
            end else if (i_opcode_lldt) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_LLDT};
                uop_next.uop_src1_reg  = i_dec_base_reg_index;
            end else if (i_opcode_ltr) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_LTR};
                uop_next.uop_src1_reg  = i_dec_base_reg_index;
            end else if (i_opcode_lar) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_LAR};
                uop_next.uop_dest_reg  = i_eee;
                uop_next.uop_src1_reg  = i_dec_base_reg_index;
            end else if (i_opcode_lsl) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_LSL};
                uop_next.uop_dest_reg  = i_eee;
                uop_next.uop_src1_reg  = i_dec_base_reg_index;
            end else if (i_opcode_verr) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_VERR};
                uop_next.uop_src1_reg  = i_dec_base_reg_index;
            end else if (i_opcode_verw) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_VERW};
                uop_next.uop_src1_reg  = i_dec_base_reg_index;
            end else if (i_opcode_arpl) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_ARPL};
                uop_next.uop_dest_reg  = i_dec_base_reg_index;
                uop_next.uop_src2_reg  = i_eee;
            end else if (i_opcode_bound) begin
                uop_next.uop_opcode     = `UOP_MISC;
                uop_next.uop_immediate  = {24'h0, `MISC_SUB_BOUND};
                uop_next.uop_mem_access = 1'b1;
            end else if (i_opcode_leave) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_LEAVE};
                uop_next.uop_dest_reg  = 3'd5; // EBP receives POP; ESP via special enable
            end else if (i_opcode_enter) begin
                // C8: displacement=alloc（iw/id），immediate[15:8]=level
                uop_next.uop_opcode       = `UOP_MISC;
                uop_next.uop_immediate    = {16'h0, i_dec_immediate[ 7: 0], `MISC_SUB_ENTER};
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
                uop_next.uop_mem_size     = i_dec_opsz_32 ? 2'b10 : 2'b01;
            end else if (i_opcode_lds) begin
                uop_next.uop_opcode     = `UOP_MISC;
                uop_next.uop_immediate  = {24'h0, `MISC_SUB_LDS};
                uop_next.uop_mem_access = 1'b1;
                uop_next.uop_mem_size   = 2'b10; // offset:selector dword in 16-bit opsize
                uop_next.uop_dest_reg   = i_eee;
                uop_next.uop_src3_reg   = i_eee;
                uop_next.uop_src1_reg   = i_dec_base_reg_is_present ?
                                        i_dec_base_reg_index : 3'b0;
                uop_next.uop_agu_base  = i_dec_base_reg_is_present;
                uop_next.uop_agu_index = i_dec_index_reg_is_present;
                uop_next.uop_src2_reg  = i_dec_index_reg_is_present ?
                                        i_dec_index_reg_index : 3'b0;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
            end else if (i_opcode_les) begin
                uop_next.uop_opcode     = `UOP_MISC;
                uop_next.uop_immediate  = {24'h0, `MISC_SUB_LES};
                uop_next.uop_mem_access = 1'b1;
                uop_next.uop_mem_size   = 2'b10;
                uop_next.uop_dest_reg   = i_eee;
                uop_next.uop_src3_reg   = i_eee;
                uop_next.uop_src1_reg   = i_dec_base_reg_is_present ?
                                        i_dec_base_reg_index : 3'b0;
                uop_next.uop_agu_base  = i_dec_base_reg_is_present;
                uop_next.uop_agu_index = i_dec_index_reg_is_present;
                uop_next.uop_src2_reg  = i_dec_index_reg_is_present ?
                                        i_dec_index_reg_index : 3'b0;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
            end else if (i_opcode_lfs) begin
                uop_next.uop_opcode     = `UOP_MISC;
                uop_next.uop_immediate  = {24'h0, `MISC_SUB_LFS};
                uop_next.uop_mem_access = 1'b1;
                uop_next.uop_mem_size   = 2'b10;
                uop_next.uop_dest_reg   = i_eee;
                uop_next.uop_src3_reg   = i_eee;
                uop_next.uop_src1_reg   = i_dec_base_reg_is_present ?
                                        i_dec_base_reg_index : 3'b0;
                uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
            end else if (i_opcode_lgs) begin
                uop_next.uop_opcode     = `UOP_MISC;
                uop_next.uop_immediate  = {24'h0, `MISC_SUB_LGS};
                uop_next.uop_mem_access = 1'b1;
                uop_next.uop_mem_size   = 2'b10;
                uop_next.uop_dest_reg   = i_eee;
                uop_next.uop_src3_reg   = i_eee;
                uop_next.uop_src1_reg   = i_dec_base_reg_is_present ?
                                        i_dec_base_reg_index : 3'b0;
                uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
            end else if (i_opcode_lss) begin
                uop_next.uop_opcode     = `UOP_MISC;
                uop_next.uop_immediate  = {24'h0, `MISC_SUB_LSS};
                uop_next.uop_mem_access = 1'b1;
                uop_next.uop_mem_size   = 2'b10;
                uop_next.uop_dest_reg   = i_eee;
                uop_next.uop_src3_reg   = i_eee;
                uop_next.uop_src1_reg   = i_dec_base_reg_is_present ?
                                        i_dec_base_reg_index : 3'b0;
                uop_next.uop_agu_base     = i_dec_base_reg_is_present;
                uop_next.uop_has_disp     = 1'b1;
                uop_next.uop_displacement = i_dec_displacement;
            end else if (i_opcode_push_sreg_2 || i_opcode_push_sreg_3) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {21'h0, i_dec_target_sreg_index, `MISC_SUB_PUSH_SEG};
                uop_next.uop_src2_reg  = `index_reg_gpr_ESP;
                uop_next.uop_dest_reg  = `index_reg_gpr_ESP;
                uop_next.uop_seg_index = `index_reg_seg__SS;
                // Real-mode / 16-bit opsize: PUSH Sreg is always a 16-bit stack slot
                uop_next.uop_mem_size = (~i_dec_opsz_32) ? 2'b01 : 2'b10;
            end else if (i_opcode_pop_sreg_2 || i_opcode_pop_sreg_3) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {21'h0, i_dec_target_sreg_index, `MISC_SUB_POP_SEG};
                uop_next.uop_src1_reg  = `index_reg_gpr_ESP;
                uop_next.uop_dest_reg  = `index_reg_gpr_ESP;
                uop_next.uop_seg_index = `index_reg_seg__SS;
                uop_next.uop_mem_size  = (~i_dec_opsz_32) ? 2'b01 : 2'b10;
            end else if (i_opcode_str) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_STR};
                uop_next.uop_dest_reg  = i_dec_base_reg_index;
            end else if (i_opcode_sldt) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_SLDT};
                uop_next.uop_dest_reg  = i_dec_base_reg_index;
            end else if (i_opcode_mov_dr_from_reg) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_MOV_DR};
                uop_next.uop_dest_reg  = i_eee;
                uop_next.uop_src2_reg  = i_dec_base_reg_index;
            end else if (i_opcode_mov_reg_from_dr) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_MOV_FROM_DR};
                uop_next.uop_dest_reg  = i_dec_base_reg_index;
                uop_next.uop_eee       = {3'b0, i_eee};
            end else if (i_opcode_mov_tr_from_reg) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_MOV_TR};
                uop_next.uop_dest_reg  = i_eee;
                uop_next.uop_src2_reg  = i_dec_base_reg_index;
            end else if (i_opcode_mov_reg_from_tr) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_MOV_FROM_TR};
                uop_next.uop_dest_reg  = i_dec_base_reg_index;
                uop_next.uop_eee       = {3'b0, i_eee};
            end

            // I/O instructions (IN, OUT).
            // immediate[7:0]  = MISC_SUB_*; immediate[23:8] = port (imm8 zero-ext
            // or DX placeholder); immediate[31] = 1 → port is DX (src1).
            else if (i_opcode_in_fixed || i_opcode_in_var) begin
                uop_next.uop_opcode = `UOP_MISC;
                if (i_opcode_in_fixed)
                    uop_next.uop_immediate = {8'h0, 8'h0, i_dec_immediate[ 7: 0], `MISC_SUB_IN};
                else begin
                    uop_next.uop_immediate = {8'h80, 16'h0, `MISC_SUB_IN};
                    uop_next.uop_src1_reg  = 3'd2; // EDX holds DX port
                end
                uop_next.uop_dest_reg = 3'd0; // AL/AX/EAX
                // Width must follow opsize (66 prefix → inw), not default dword.
                if (i_gpr_bit_width == `bit_width_gpr__8)
                    uop_next.uop_mem_size = 2'b00;
                else if (~i_dec_opsz_32)
                    uop_next.uop_mem_size = 2'b01;
                else
                    uop_next.uop_mem_size = 2'b10;
            end else if (i_opcode_out_fixed || i_opcode_out_var) begin
                uop_next.uop_opcode = `UOP_MISC;
                if (i_opcode_out_fixed)
                    uop_next.uop_immediate = {8'h0, 8'h0, i_dec_immediate[ 7: 0], `MISC_SUB_OUT};
                else begin
                    uop_next.uop_immediate = {8'h80, 16'h0, `MISC_SUB_OUT};
                    uop_next.uop_src1_reg  = 3'd2; // EDX holds DX port
                end
                uop_next.uop_src2_reg = 3'd0; // AL/AX/EAX data
                if (i_gpr_bit_width == `bit_width_gpr__8)
                    uop_next.uop_mem_size = 2'b00;
                else if (~i_dec_opsz_32)
                    uop_next.uop_mem_size = 2'b01;
                else
                    uop_next.uop_mem_size = 2'b10;
            end

            // Explicit undefined opcodes
            else if (i_opcode_ud0 || i_opcode_ud1 || i_opcode_ud2) begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_UD};
            end

            // Unmapped decode → architectural #UD (never silent NOP)
            else begin
                uop_next.uop_opcode    = `UOP_MISC;
                uop_next.uop_immediate = {24'h0, `MISC_SUB_UD};
            end
        end
    end

    // ============================================================
    // Output assignment
    // ============================================================
    assign o_uop = uop_next;

endmodule
