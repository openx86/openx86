// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : exu_int_dispatch.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Dispatch integer execution units and select their results
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_int_dispatch (
    input  logic                      i_alu_mask_en,
    input  logic              [1: 0]  i_alu_size,
    input  logic              [31: 0] i_cpuid_eax,
    input  logic              [31: 0] i_dispatch_src1_data,
    input  logic              [31: 0] i_dispatch_src2_data,
    input  logic              [31: 0] i_displacement,
    input  logic                      i_has_disp,
    input  logic                      i_has_imm,
    input  logic                      i_af,
    input  logic                      i_cf,
    input  logic                      i_df,
    input  logic              [31: 0] i_gpr_ecx,
    input  logic                      i_of,
    input  logic                      i_pf,
    input  logic                      i_sf,
    input  micro_op_t                 i_uop,
    input  logic                      i_uop_valid,
    input  logic                      i_zf,
    input  logic              [31: 0] i_immediate,
    input  logic                      i_is_store,
    input  logic                      i_load_pending_r,
    input  logic                      i_mem_access,
    input  logic              [63: 0] i_muldiv_dividend,
    input  logic              [3: 0]  i_tttn,
    input  logic              [5: 0]  i_uop_opcode,
    output logic                      o_disp_handled,
    output exu_dispatch_out_t         o_disp_out,
    output logic                      o_divide_error,
    output logic              [31: 0] o_muldiv_hi_r
);

    logic int_exec_i_valid;
    assign int_exec_i_valid = i_uop_valid & ~i_load_pending_r;
    logic [31: 0] int_exec_i_immediate;
    assign int_exec_i_immediate = i_alu_mask_en ? exu_lane_extract(i_immediate, i_alu_size, 1'b0) : i_immediate;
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

    assign int_exec_uop_is_mov       = (i_uop_opcode == `UOP_MOV);
    assign int_exec_uop_is_xchg      = (i_uop_opcode == `UOP_XCHG);
    assign int_exec_uop_is_cmov      = (i_uop_opcode == `UOP_CMOV);
    assign int_exec_uop_is_movbe     = (i_uop_opcode == `UOP_MOVBE);
    assign int_exec_mem_size_is_word = (int_exec_i_mem_size == 2'b01);
    assign int_exec_reg_mov_only     = int_exec_uop_is_mov & ~i_mem_access;
    assign int_exec_misc_simple      = (i_uop_opcode == `UOP_MISC) &
                          exu_opcode_is_misc_simple(int_exec_i_immediate[ 7: 0]);
    assign int_exec_branch_target = i_has_disp ? i_displacement : i_dispatch_src1_data;
    // Near CALL: disp = direct target; !has_disp → indirect reg target in src1.
    // (Immediate always holds the return EIP from dec_to_uop.)
    assign int_exec_call_target   = i_has_disp ? i_displacement : i_dispatch_src1_data;
    assign int_exec_condition_met = (i_has_imm & (int_exec_i_immediate[ 2: 0] == `UOP_BRANCH_ALWAYS)) |
                           compute_condition(i_tttn, i_of, i_cf, i_zf, i_sf, i_pf);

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

    exu_alu_add u_int_exec_add (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_add_r)
    );

    exu_alu_sub u_int_exec_sub (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_sub_r)
    );

    exu_alu_and u_int_exec_and (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_and_r)
    );

    exu_alu_or u_int_exec_or (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_or_r)
    );

    exu_alu_xor u_int_exec_xor (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_xor_r)
    );

    exu_alu_adc u_int_exec_adc (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_cf        (i_cf),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_adc_r)
    );

    exu_alu_sbb u_int_exec_sbb (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_cf        (i_cf),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_sbb_r)
    );

    exu_alu_inc u_int_exec_inc (
        .i_src1_data (i_dispatch_src1_data),
        .i_cf        (i_cf),
        .o_result    (int_exec_inc_r)
    );

    exu_alu_dec u_int_exec_dec (
        .i_src1_data (i_dispatch_src1_data),
        .i_cf        (i_cf),
        .o_result    (int_exec_dec_r)
    );

    exu_alu_neg u_int_exec_neg (
        .i_src1_data (i_dispatch_src1_data),
        .o_result    (int_exec_neg_r)
    );

    exu_alu_not u_int_exec_not (
        .i_src1_data (i_dispatch_src1_data),
        .o_result    (int_exec_not_r)
    );

    exu_alu_cmp u_int_exec_cmp (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_cmp_r)
    );

    exu_alu_test u_int_exec_test (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_test_r)
    );

    exu_shift_shl u_int_exec_shl (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_shl_r)
    );

    exu_shift_shr u_int_exec_shr (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_shr_r)
    );

    exu_shift_sar u_int_exec_sar (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_sar_r)
    );

    exu_shift_rol u_int_exec_rol (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_rol_r)
    );

    exu_shift_ror u_int_exec_ror (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_ror_r)
    );

    exu_shift_rcl u_int_exec_rcl (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_cf        (i_cf),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_rcl_r)
    );

    exu_shift_rcr u_int_exec_rcr (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_cf        (i_cf),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_rcr_r)
    );

    exu_shift_shld u_int_exec_shld (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_ecx       (i_gpr_ecx),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_shld_r)
    );

    exu_shift_shrd u_int_exec_shrd (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_ecx       (i_gpr_ecx),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_shrd_r)
    );

    exu_data_mov u_int_exec_mov (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_mov_r)
    );

    exu_data_movsx u_int_exec_movsx (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_movsx_r)
    );

    exu_data_movzx u_int_exec_movzx (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_movzx_r)
    );

    exu_data_lea u_int_exec_lea (
        .i_src1_data    (i_dispatch_src1_data),
        .i_src2_data    (i_dispatch_src2_data),
        .i_displacement (i_displacement),
        .i_agu_base     (int_exec_i_agu_base),
        .i_agu_index    (int_exec_i_agu_index),
        .i_sib_scale    (int_exec_i_sib_scale),
        .o_result       (int_exec_lea_r)
    );

    exu_data_xchg u_int_exec_xchg (
        .i_src1_data (i_dispatch_src1_data),
        .o_result    (int_exec_xchg_r)
    );

    exu_stack_call u_int_exec_call (
        .i_src1_data    (i_dispatch_src1_data),
        .i_src2_data    (i_dispatch_src2_data),
        .i_immediate    (int_exec_i_immediate),
        .i_displacement (i_displacement),
        .i_has_imm      (i_has_imm),
        .i_has_disp     (i_has_disp),
        .i_mem_size     (int_exec_i_mem_size),
        .o_result       (int_exec_call_r)
    );

    exu_stack_ret u_int_exec_ret (
        .i_src1_data (i_dispatch_src1_data),
        .o_result    (int_exec_ret_r)
    );

    exu_stack_push u_int_exec_push (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_push_r)
    );

    exu_stack_pop u_int_exec_pop (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_pop_r)
    );

    assign int_exec_mul_src1_data = int_exec_mem_size_is_word ? {16'h0, i_dispatch_src1_data[15: 0]} : i_dispatch_src1_data;
    assign int_exec_mul_src2_data = int_exec_mem_size_is_word ? {16'h0, i_dispatch_src2_data[15: 0]} : i_dispatch_src2_data;
    exu_alu_mul u_int_exec_mul (
        .i_src1_data   (int_exec_mul_src1_data),
        .i_src2_data   (int_exec_mul_src2_data),
        .o_result      (int_exec_mul_r),
        .o_result_high (int_exec_mul_hi_r)
    );

    exu_alu_imul u_int_exec_imul (
        .i_src1_data   (i_dispatch_src1_data),
        .i_src2_data   (i_dispatch_src2_data),
        .i_immediate   (int_exec_i_immediate),
        .i_has_imm     (i_has_imm),
        .i_mem_size    (int_exec_i_mem_size),
        .o_result      (int_exec_imul_r),
        .o_result_high (int_exec_imul_hi_r)
    );

    logic int_exec_div_error;
    logic int_exec_idiv_error;

    exu_alu_div u_int_exec_div (
        .i_src1_data    (i_dispatch_src1_data),
        .i_dividend     (i_muldiv_dividend),
        .i_mem_size     (int_exec_i_mem_size),
        .o_result       (int_exec_div_r),
        .o_result_high  (int_exec_div_hi_r),
        .o_divide_error (int_exec_div_error)
    );

    exu_alu_idiv u_int_exec_idiv (
        .i_src1_data    (i_dispatch_src1_data),
        .i_dividend     (i_muldiv_dividend),
        .i_mem_size     (int_exec_i_mem_size),
        .o_result       (int_exec_idiv_r),
        .o_result_high  (int_exec_idiv_hi_r),
        .o_divide_error (int_exec_idiv_error)
    );

    assign o_divide_error = ((i_uop_opcode == `UOP_DIV) && int_exec_div_error) ||
                            ((i_uop_opcode == `UOP_IDIV) && int_exec_idiv_error);

    exu_data_bswap u_int_exec_bswap (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_bswap_r)
    );

    exu_data_cmpxchg u_int_exec_cmpxchg (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_cmpxchg_r)
    );

    exu_data_xadd u_int_exec_xadd (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_xadd_r)
    );

    logic [31: 0] int_exec_bit_index;
    assign int_exec_bit_index = (i_has_imm ? int_exec_i_immediate : i_dispatch_src2_data) &
                       ((int_exec_i_mem_size == 2'b01) ? 32'h0000_000f : 32'h0000_001f);

    exu_bit_bt u_int_exec_bt (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_bit_index),
        .i_has_imm   (1'b1),
        .o_result    (int_exec_bt_r)
    );

    exu_bit_bts u_int_exec_bts (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_bit_index),
        .i_has_imm   (1'b1),
        .o_result    (int_exec_bts_r)
    );

    exu_bit_btr u_int_exec_btr (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_bit_index),
        .i_has_imm   (1'b1),
        .o_result    (int_exec_btr_r)
    );

    exu_bit_btc u_int_exec_btc (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_bit_index),
        .i_has_imm   (1'b1),
        .o_result    (int_exec_btc_r)
    );

    exu_bit_bsf u_int_exec_bsf (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_bsf_r)
    );

    exu_bit_bsr u_int_exec_bsr (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_bsr_r)
    );

    exu_data_setcc u_int_exec_setcc (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .i_tttn      (i_tttn),
        .i_cf        (i_cf),
        .i_pf        (i_pf),
        .i_zf        (i_zf),
        .i_sf        (i_sf),
        .i_of        (i_of),
        .o_result    (int_exec_setcc_r)
    );

    exu_string u_int_exec_string (
        .i_src1_data   (i_dispatch_src1_data),
        .i_src2_data   (i_dispatch_src2_data),
        .i_ecx         (i_gpr_ecx),
        .i_mem_size    (int_exec_i_mem_size),
        .i_is_store    (i_is_store),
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
        .i_src1_data (i_dispatch_src1_data),
        .o_result    (misc_exec_result_exu_misc_bswap)
    );
    exu_misc_cpuid u_misc_exec_u_exu_misc_cpuid (
        .i_cpuid_eax (i_cpuid_eax),
        .o_result    (misc_exec_result_exu_misc_cpuid)
    );
    exu_misc_cbw u_misc_exec_u_exu_misc_cbw (
        .i_src1_data (i_dispatch_src1_data),
        .o_result    (misc_exec_result_exu_misc_cbw)
    );
    exu_misc_cwde u_misc_exec_u_exu_misc_cwde (
        .i_src1_data (i_dispatch_src1_data),
        .o_result    (misc_exec_result_exu_misc_cwde)
    );
    exu_misc_cdq u_misc_exec_u_exu_misc_cdq (
        .i_src1_data (i_dispatch_src1_data),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (misc_exec_result_exu_misc_cdq)
    );
    exu_misc_aaa u_misc_exec_u_exu_misc_aaa (
        .i_src1_data (i_dispatch_src1_data),
        .i_af        (i_af),
        .o_result    (misc_exec_result_exu_misc_aaa)
    );
    exu_misc_aas u_misc_exec_u_exu_misc_aas (
        .i_src1_data (i_dispatch_src1_data),
        .i_af        (i_af),
        .o_result    (misc_exec_result_exu_misc_aas)
    );
    exu_misc_daa u_misc_exec_u_exu_misc_daa (
        .i_src1_data (i_dispatch_src1_data),
        .i_af        (i_af),
        .i_cf        (i_cf),
        .o_result    (misc_exec_result_exu_misc_daa)
    );
    exu_misc_das u_misc_exec_u_exu_misc_das (
        .i_src1_data (i_dispatch_src1_data),
        .i_af        (i_af),
        .i_cf        (i_cf),
        .o_result    (misc_exec_result_exu_misc_das)
    );
    exu_misc_aam u_misc_exec_u_exu_misc_aam (
        .i_src1_data (i_dispatch_src1_data),
        .o_result    (misc_exec_result_exu_misc_aam)
    );
    exu_misc_aad u_misc_exec_u_exu_misc_aad (
        .i_src1_data (i_dispatch_src1_data),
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
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_immediate (int_exec_i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (int_exec_nor_r)
    );

    exu_data_cmov u_int_exec_cmov (
        .i_src1_data (i_dispatch_src1_data),
        .i_src2_data (i_dispatch_src2_data),
        .i_tttn      (i_tttn),
        .i_cf        (i_cf),
        .i_pf        (i_pf),
        .i_zf        (i_zf),
        .i_sf        (i_sf),
        .i_of        (i_of),
        .o_result    (int_exec_cmov_r)
    );

    exu_data_movbe u_int_exec_movbe (
        .i_src1_data (i_dispatch_src1_data),
        .i_mem_size  (int_exec_i_mem_size),
        .o_result    (int_exec_movbe_r)
    );

    // Functional block: Build a dispatch result for carry-rotate, updating only the flags affected by the rotation count.
    function automatic exu_dispatch_out_t int_exec_pack_carry_rotate(input exu_result_t data);
        logic [ 4: 0] masked_count;
        logic [ 4: 0] rotate_count;
        exu_dispatch_out_t dispatch;
        masked_count         = exu_select_count(i_has_imm, int_exec_i_immediate, i_dispatch_src2_data);
        rotate_count         = ((i_uop_opcode == `UOP_ROL) || (i_uop_opcode == `UOP_ROR)) ?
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
        int_exec_ret_entry           = int_exec_pack_gpr_only(int_exec_ret_r);
        int_exec_ret_entry.write_gpr = 1'b0;
        int_exec_ret_entry.write_ip  = 1'b0;
        int_exec_ret_entry.ip_data   = 32'd0;
    end
    assign int_exec_entries[28] = int_exec_ret_entry;
    assign int_exec_entries[29] = int_exec_pack_gpr_only(int_exec_push_r);
    assign int_exec_entries[30] = int_exec_pack_gpr_only(int_exec_pop_r);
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
    assign int_exec_entries[45] = int_exec_pack_gpr_only(int_exec_string_r);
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
        int_exec_call_entry           = int_exec_pack_gpr_only(int_exec_call_r);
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
        unique case (i_uop_opcode)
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
            `UOP_MOVSX:   if (~i_mem_access) int_exec_select_idx = 6'd23;
            `UOP_MOVZX:   if (~i_mem_access) int_exec_select_idx = 6'd24;
            `UOP_LEA:     int_exec_select_idx = 6'd25;
            `UOP_BRANCH:  if (~i_mem_access) int_exec_select_idx = 6'd26;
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

    assign o_disp_out = int_exec_uop_is_xchg ? int_exec_xchg_entry : int_exec_mux_out;

    // High half for MUL/IMUL/DIV/IDIV → EDX writeback in EXU.
    always_comb begin
        unique case (i_uop_opcode)
            `UOP_MUL: begin
                // Byte: AX only (hi unused). Word: DX = product[31:16].
                // Dword: EDX = int_exec_mul_hi_r.
                if (int_exec_i_mem_size == 2'b00)
                    o_muldiv_hi_r = 32'h0;
                else if (int_exec_mem_size_is_word)
                    o_muldiv_hi_r = {16'h0, int_exec_mul_r.result[31: 16]};
                else
                    o_muldiv_hi_r = int_exec_mul_hi_r;
            end
            `UOP_IMUL:   o_muldiv_hi_r = int_exec_imul_hi_r;
            `UOP_DIV:    o_muldiv_hi_r = int_exec_div_hi_r;
            `UOP_IDIV:   o_muldiv_hi_r = int_exec_idiv_hi_r;
            default:     o_muldiv_hi_r = 32'h0;
        endcase
    end

    assign int_exec_handled_opcode = exu_opcode_dispatched(i_uop_opcode) |
                            int_exec_misc_simple |
                            int_exec_uop_is_xchg |
                            (i_uop_opcode == `UOP_NOR) |
                            int_exec_uop_is_cmov |
                            int_exec_uop_is_movbe;
    assign int_exec_mov_mem_access     = int_exec_uop_is_mov & i_mem_access;
    assign int_exec_mov_ext_mem_access = ((i_uop_opcode == `UOP_MOVZX) |
                                 (i_uop_opcode == `UOP_MOVSX)) & i_mem_access;
    assign int_exec_branch_mem_access = (i_uop_opcode == `UOP_BRANCH) & i_mem_access;
    assign int_exec_movbe_mem_access  = int_exec_uop_is_movbe & i_mem_access;
    assign int_exec_cmov_mem_access   = int_exec_uop_is_cmov & i_mem_access;
    assign o_disp_handled               = int_exec_i_valid & int_exec_handled_opcode &
                       ~(int_exec_mov_mem_access | int_exec_mov_ext_mem_access | int_exec_branch_mem_access |
                         int_exec_movbe_mem_access | int_exec_cmov_mem_access);

endmodule
