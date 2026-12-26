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
//  File        : exu_dispatcher.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Execution unit dispatcher - routes uops to exu_* sub-units
// ----------------------------------------------------------------------------
//  Module Overview:
//  Execution unit dispatcher routing micro-ops to the parallel exu_*
//  sub-units and collecting their results.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_dispatcher (
    input  logic         i_valid,
    input  logic [ 5: 0] i_uop_opcode,
    input  logic [31: 0] i_src1_data,
    input  logic [31: 0] i_src2_data,
    input  logic [31: 0] i_immediate,
    input  logic [31: 0] i_displacement,
    input  logic [31: 0] i_ecx,
    input  logic         i_cf,
    input  logic         i_has_imm,
    input  logic         i_has_disp,
    input  logic         i_mem_access,
    input  logic         i_is_store,
    input  logic [ 1: 0] i_mem_size,
    input  logic         i_agu_base,
    input  logic         i_agu_index,
    input  logic [ 1: 0] i_sib_scale,
    input  logic [ 3: 0] i_tttn,
    input  logic         i_pf,
    input  logic         i_af,
    input  logic         i_zf,
    input  logic         i_sf,
    input  logic         i_of,
    input  logic         i_df,
    input  logic         i_rep,
    input  logic         i_repne,
    input  logic [63: 0] i_dividend,
    input  logic [31: 0] i_cpuid_eax,
    output logic         o_handled,
    output exu_dispatch_out_t o_dispatch,
    output logic [31: 0] o_result_high,
    output logic         o_divide_error
);

    localparam int LP_NUM_ENTRIES = 51;

    exu_result_t add_r;
    exu_result_t sub_r;
    exu_result_t and_r;
    exu_result_t or_r;
    exu_result_t xor_r;
    exu_result_t adc_r;
    exu_result_t sbb_r;
    exu_result_t inc_r;
    exu_result_t dec_r;
    exu_result_t neg_r;
    exu_result_t not_r;
    exu_result_t cmp_r;
    exu_result_t test_r;
    exu_result_t shl_r;
    exu_result_t shr_r;
    exu_result_t sar_r;
    exu_result_t rol_r;
    exu_result_t ror_r;
    exu_result_t rcl_r;
    exu_result_t rcr_r;
    exu_result_t shld_r;
    exu_result_t shrd_r;
    exu_result_t mov_r;
    exu_result_t movsx_r;
    exu_result_t movzx_r;
    exu_result_t lea_r;
    exu_result_t xchg_r;
    exu_result_t call_r;
    exu_result_t ret_r;
    exu_result_t push_r;
    exu_result_t pop_r;
    exu_result_t mul_r;
    exu_result_t imul_r;
    exu_result_t div_r;
    exu_result_t idiv_r;
    exu_result_t bswap_r;
    exu_result_t cmpxchg_r;
    exu_result_t xadd_r;
    exu_result_t bt_r;
    exu_result_t bts_r;
    exu_result_t btr_r;
    exu_result_t btc_r;
    exu_result_t bsf_r;
    exu_result_t bsr_r;
    exu_result_t setcc_r;
    exu_result_t string_r;
    exu_result_t flag_ctrl_r;
    exu_result_t misc_r;
    exu_result_t nor_r;
    exu_result_t cmov_r;
    exu_result_t movbe_r;

    logic [31: 0] mul_hi_r;
    logic [31: 0] imul_hi_r;
    logic [31: 0] div_hi_r;
    logic [31: 0] idiv_hi_r;
    logic [31: 0] mul_src1_data;
    logic [31: 0] mul_src2_data;
    logic         handled_opcode;
    logic         mov_mem_access;
    logic         mov_ext_mem_access;
    logic         branch_mem_access;
    logic         uop_is_mov;
    logic         uop_is_xchg;
    logic         uop_is_cmov;
    logic         uop_is_movbe;
    logic         mem_size_is_word;
    logic         movbe_mem_access;
    logic         cmov_mem_access;

    exu_dispatch_out_t entries [0: LP_NUM_ENTRIES - 1];
    exu_dispatch_out_t mux_out;
    exu_dispatch_out_t xchg_entry;
    exu_dispatch_out_t branch_entry;
    exu_dispatch_out_t call_entry;
    exu_dispatch_out_t ret_entry;

    logic [ 5: 0] select_idx;
    logic         reg_mov_only;
    logic         misc_simple;
    logic         condition_met;
    logic [31: 0] branch_target;
    logic [31: 0] call_target;

    assign uop_is_mov      = (i_uop_opcode == `UOP_MOV);
    assign uop_is_xchg     = (i_uop_opcode == `UOP_XCHG);
    assign uop_is_cmov     = (i_uop_opcode == `UOP_CMOV);
    assign uop_is_movbe    = (i_uop_opcode == `UOP_MOVBE);
    assign mem_size_is_word = (i_mem_size == 2'b01);
    assign reg_mov_only = uop_is_mov & ~i_mem_access;
    assign misc_simple  = (i_uop_opcode == `UOP_MISC) &
                          exu_opcode_is_misc_simple(i_immediate[ 7: 0]);
    assign branch_target = i_has_disp ? i_displacement : i_src1_data;
    // Near CALL: disp = direct target; !has_disp → indirect reg target in src1.
    // (Immediate always holds the return EIP from dec_to_uop.)
    assign call_target   = i_has_disp ? i_displacement : i_src1_data;
    assign condition_met = (i_has_imm & (i_immediate[ 2: 0] == `UOP_BRANCH_ALWAYS)) |
                           compute_condition(i_tttn, i_of, i_cf, i_zf, i_sf, i_pf);

    // Functional block: Build a dispatch result that writes both the GPR and the flags.
    function automatic exu_dispatch_out_t pack_gpr_flags(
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
    function automatic exu_dispatch_out_t pack_gpr_only(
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
    function automatic exu_dispatch_out_t pack_flags_only(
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
    function automatic exu_dispatch_out_t pack_mem_gpr(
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

    exu_alu_add u_add (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (add_r)
    );

    exu_alu_sub u_sub (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (sub_r)
    );

    exu_alu_and u_and (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (and_r)
    );

    exu_alu_or u_or (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (or_r)
    );

    exu_alu_xor u_xor (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (xor_r)
    );

    exu_alu_adc u_adc (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_cf        (i_cf),
        .i_has_imm   (i_has_imm),
        .o_result    (adc_r)
    );

    exu_alu_sbb u_sbb (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_cf        (i_cf),
        .i_has_imm   (i_has_imm),
        .o_result    (sbb_r)
    );

    exu_alu_inc u_inc (
        .i_src1_data (i_src1_data),
        .i_cf        (i_cf),
        .o_result    (inc_r)
    );

    exu_alu_dec u_dec (
        .i_src1_data (i_src1_data),
        .i_cf        (i_cf),
        .o_result    (dec_r)
    );

    exu_alu_neg u_neg (
        .i_src1_data (i_src1_data),
        .o_result    (neg_r)
    );

    exu_alu_not u_not (
        .i_src1_data (i_src1_data),
        .o_result    (not_r)
    );

    exu_alu_cmp u_cmp (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (cmp_r)
    );

    exu_alu_test u_test (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (test_r)
    );

    exu_shift_shl u_shl (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (shl_r)
    );

    exu_shift_shr u_shr (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (shr_r)
    );

    exu_shift_sar u_sar (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (sar_r)
    );

    exu_shift_rol u_rol (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (rol_r)
    );

    exu_shift_ror u_ror (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (ror_r)
    );

    exu_shift_rcl u_rcl (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_cf        (i_cf),
        .i_mem_size  (i_mem_size),
        .o_result    (rcl_r)
    );

    exu_shift_rcr u_rcr (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_cf        (i_cf),
        .i_mem_size  (i_mem_size),
        .o_result    (rcr_r)
    );

    exu_shift_shld u_shld (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_ecx       (i_ecx),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (shld_r)
    );

    exu_shift_shrd u_shrd (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_ecx       (i_ecx),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (shrd_r)
    );

    exu_data_mov u_mov (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (mov_r)
    );

    exu_data_movsx u_movsx (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (movsx_r)
    );

    exu_data_movzx u_movzx (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (movzx_r)
    );

    exu_data_lea u_lea (
        .i_src1_data    (i_src1_data),
        .i_src2_data    (i_src2_data),
        .i_displacement (i_displacement),
        .i_agu_base     (i_agu_base),
        .i_agu_index    (i_agu_index),
        .i_sib_scale    (i_sib_scale),
        .o_result       (lea_r)
    );

    exu_data_xchg u_xchg (
        .i_src1_data (i_src1_data),
        .o_result    (xchg_r)
    );

    exu_stack_call u_call (
        .i_src1_data    (i_src1_data),
        .i_src2_data    (i_src2_data),
        .i_immediate    (i_immediate),
        .i_displacement (i_displacement),
        .i_has_imm      (i_has_imm),
        .i_has_disp     (i_has_disp),
        .i_mem_size     (i_mem_size),
        .o_result       (call_r)
    );

    exu_stack_ret u_ret (
        .i_src1_data (i_src1_data),
        .o_result    (ret_r)
    );

    exu_stack_push u_push (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (push_r)
    );

    exu_stack_pop u_pop (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (pop_r)
    );

    assign mul_src1_data = mem_size_is_word ? {16'h0, i_src1_data[15: 0]} : i_src1_data;
    assign mul_src2_data = mem_size_is_word ? {16'h0, i_src2_data[15: 0]} : i_src2_data;
    exu_alu_mul u_mul (
        .i_src1_data   (mul_src1_data),
        .i_src2_data   (mul_src2_data),
        .o_result      (mul_r),
        .o_result_high (mul_hi_r)
    );

    exu_alu_imul u_imul (
        .i_src1_data   (i_src1_data),
        .i_src2_data   (i_src2_data),
        .i_immediate   (i_immediate),
        .i_has_imm     (i_has_imm),
        .i_mem_size    (i_mem_size),
        .o_result      (imul_r),
        .o_result_high (imul_hi_r)
    );

    logic div_error;
    logic idiv_error;

    exu_alu_div u_div (
        .i_src1_data    (i_src1_data),
        .i_dividend     (i_dividend),
        .i_mem_size     (i_mem_size),
        .o_result       (div_r),
        .o_result_high  (div_hi_r),
        .o_divide_error (div_error)
    );

    exu_alu_idiv u_idiv (
        .i_src1_data    (i_src1_data),
        .i_dividend     (i_dividend),
        .i_mem_size     (i_mem_size),
        .o_result       (idiv_r),
        .o_result_high  (idiv_hi_r),
        .o_divide_error (idiv_error)
    );

    assign o_divide_error = ((i_uop_opcode == `UOP_DIV) && div_error) ||
                            ((i_uop_opcode == `UOP_IDIV) && idiv_error);

    exu_data_bswap u_bswap (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (bswap_r)
    );

    exu_data_cmpxchg u_cmpxchg (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (cmpxchg_r)
    );

    exu_data_xadd u_xadd (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (xadd_r)
    );

    logic [31: 0] bit_index;
    assign bit_index = (i_has_imm ? i_immediate : i_src2_data) &
                       ((i_mem_size == 2'b01) ? 32'h0000_000f : 32'h0000_001f);

    exu_bit_bt u_bt (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (bit_index),
        .i_has_imm   (1'b1),
        .o_result    (bt_r)
    );

    exu_bit_bts u_bts (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (bit_index),
        .i_has_imm   (1'b1),
        .o_result    (bts_r)
    );

    exu_bit_btr u_btr (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (bit_index),
        .i_has_imm   (1'b1),
        .o_result    (btr_r)
    );

    exu_bit_btc u_btc (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (bit_index),
        .i_has_imm   (1'b1),
        .o_result    (btc_r)
    );

    exu_bit_bsf u_bsf (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (bsf_r)
    );

    exu_bit_bsr u_bsr (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (bsr_r)
    );

    exu_data_setcc u_setcc (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_tttn      (i_tttn),
        .i_cf        (i_cf),
        .i_pf        (i_pf),
        .i_zf        (i_zf),
        .i_sf        (i_sf),
        .i_of        (i_of),
        .o_result    (setcc_r)
    );

    exu_string u_string (
        .i_src1_data   (i_src1_data),
        .i_src2_data   (i_src2_data),
        .i_ecx         (i_ecx),
        .i_mem_size    (i_mem_size),
        .i_is_store    (i_is_store),
        .i_df          (i_df),
        .i_rep         (i_rep),
        .i_repne       (i_repne),
        .i_zf          (i_zf),
        .o_result      (string_r),
        .o_rep_restart (),
        .o_ecx_next    ()
    );

    exu_flag_ctrl u_flag_ctrl (
        .i_cf        (i_cf),
        .i_pf        (i_pf),
        .i_af        (i_af),
        .i_zf        (i_zf),
        .i_sf        (i_sf),
        .i_of        (i_of),
        .i_immediate (i_immediate),
        .o_result    (flag_ctrl_r)
    );

    exu_misc u_misc (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_af        (i_af),
        .i_cf        (i_cf),
        .i_mem_size  (i_mem_size),
        .i_cpuid_eax (i_cpuid_eax),
        .o_result    (misc_r)
    );

    exu_alu_nor u_nor (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (nor_r)
    );

    exu_data_cmov u_cmov (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_tttn      (i_tttn),
        .i_cf        (i_cf),
        .i_pf        (i_pf),
        .i_zf        (i_zf),
        .i_sf        (i_sf),
        .i_of        (i_of),
        .o_result    (cmov_r)
    );

    exu_data_movbe u_movbe (
        .i_src1_data (i_src1_data),
        .i_mem_size  (i_mem_size),
        .o_result    (movbe_r)
    );

    // Functional block: Build a dispatch result for carry-rotate, updating only the flags affected by the rotation count.
    function automatic exu_dispatch_out_t pack_carry_rotate(input exu_result_t data);
        logic [ 4: 0] masked_count;
        logic [ 4: 0] rotate_count;
        exu_dispatch_out_t dispatch;
        masked_count         = exu_select_count(i_has_imm, i_immediate, i_src2_data);
        rotate_count         = ((i_uop_opcode == `UOP_ROL) || (i_uop_opcode == `UOP_ROR)) ?
                               masked_count : carry_rotate_count(masked_count, i_mem_size);
        dispatch             = pack_gpr_flags(data);
        dispatch.write_flags = (rotate_count != 5'd0);
        dispatch.data.pf     = i_pf;
        dispatch.data.af     = i_af;
        dispatch.data.zf     = i_zf;
        dispatch.data.sf     = i_sf;
        dispatch.data.of     = (rotate_count == 5'd1) ? data.of : i_of;
        return dispatch;
    endfunction

    assign entries[ 0] = pack_gpr_flags(add_r);
    assign entries[ 1] = pack_gpr_flags(sub_r);
    assign entries[ 2] = pack_gpr_flags(and_r);
    assign entries[ 3] = pack_gpr_flags(or_r);
    assign entries[ 4] = pack_gpr_flags(xor_r);
    assign entries[ 5] = pack_gpr_flags(adc_r);
    assign entries[ 6] = pack_gpr_flags(sbb_r);
    assign entries[ 7] = pack_gpr_flags(inc_r);
    assign entries[ 8] = pack_gpr_flags(dec_r);
    assign entries[ 9] = pack_gpr_flags(neg_r);
    assign entries[10] = pack_gpr_only(not_r);
    assign entries[11] = pack_flags_only(cmp_r);
    assign entries[12] = pack_flags_only(test_r);
    assign entries[13] = pack_gpr_flags(shl_r);
    assign entries[14] = pack_gpr_flags(shr_r);
    assign entries[15] = pack_gpr_flags(sar_r);
    assign entries[16] = pack_carry_rotate(rol_r);
    assign entries[17] = pack_carry_rotate(ror_r);
    assign entries[18] = pack_carry_rotate(rcl_r);
    assign entries[19] = pack_carry_rotate(rcr_r);
    assign entries[20] = pack_gpr_flags(shld_r);
    assign entries[21] = pack_gpr_flags(shrd_r);
    assign entries[22] = pack_gpr_only(mov_r);
    assign entries[23] = pack_gpr_only(movsx_r);
    assign entries[24] = pack_gpr_only(movzx_r);
    assign entries[25] = pack_gpr_only(lea_r);
    assign entries[26] = branch_entry;
    assign entries[27] = call_entry;
    // Defer RET ESP writeback until pop completes (same hazard as CALL): early
    // write_gpr is often blocked by sticky mem_op_complete after OUT/POP, so ESP
    // never advances; fall-through then walks into panic and low RAM.
    always_comb begin
        ret_entry           = pack_mem_gpr(ret_r);
        ret_entry.write_gpr = 1'b0;
        ret_entry.write_ip  = 1'b0;
        ret_entry.ip_data   = 32'd0;
    end
    assign entries[28] = ret_entry;
    assign entries[29] = pack_mem_gpr(push_r);
    assign entries[30] = pack_mem_gpr(pop_r);
    assign entries[31] = pack_gpr_flags(mul_r);
    assign entries[32] = pack_gpr_flags(imul_r);
    assign entries[33] = pack_gpr_only(div_r);
    assign entries[34] = pack_gpr_only(idiv_r);
    assign entries[35] = pack_gpr_only(bswap_r);
    assign entries[36] = pack_gpr_flags(cmpxchg_r);
    assign entries[37] = pack_gpr_flags(xadd_r);
    assign entries[38] = pack_flags_only(bt_r);
    assign entries[39] = pack_gpr_flags(bts_r);
    assign entries[40] = pack_gpr_flags(btr_r);
    assign entries[41] = pack_gpr_flags(btc_r);
    assign entries[42] = pack_gpr_flags(bsf_r);
    assign entries[43] = pack_gpr_flags(bsr_r);
    assign entries[44] = pack_gpr_only(setcc_r);
    assign entries[45] = pack_mem_gpr(string_r);
    assign entries[46] = pack_flags_only(flag_ctrl_r);
    assign entries[47] = pack_gpr_only(misc_r);
    assign entries[48] = pack_gpr_flags(nor_r);
    assign entries[49] = pack_gpr_only(cmov_r);
    assign entries[50] = pack_gpr_only(movbe_r);

    assign branch_entry.data.result           = branch_target;
    assign branch_entry.data.cf               = 1'b0;
    assign branch_entry.data.pf               = 1'b0;
    assign branch_entry.data.af               = 1'b0;
    assign branch_entry.data.zf               = 1'b0;
    assign branch_entry.data.sf               = 1'b0;
    assign branch_entry.data.of               = 1'b0;
    assign branch_entry.data.mem_valid        = 1'b0;
    assign branch_entry.data.mem_write_enable = 1'b0;
    assign branch_entry.data.mem_address      = 32'd0;
    assign branch_entry.data.mem_write_data   = 32'd0;
    assign branch_entry.write_gpr             = 1'b0;
    assign branch_entry.write_flags           = 1'b0;
    assign branch_entry.write_ip              = condition_met;
    assign branch_entry.ip_data               = branch_target;

    // Single driver for call_entry (avoid whole-struct + field assign conflict
    // that left write_ip stuck at 0 in Verilator).
    // Defer ESP and IP writeback until store completes — issuing write_ip early
    // redirects before the return address is pushed; write_gpr early lets a
    // re-issue push again with ESP already decremented (clobbering the arg).
    always_comb begin
        call_entry           = pack_mem_gpr(call_r);
        call_entry.write_gpr = 1'b0;
        call_entry.write_ip  = 1'b0;
        call_entry.ip_data   = call_target;
    end

    assign xchg_entry.data        = xchg_r;
    assign xchg_entry.write_gpr   = 1'b1;
    assign xchg_entry.write_flags = 1'b0;
    assign xchg_entry.write_ip    = 1'b0;
    assign xchg_entry.ip_data     = 32'd0;

    // Functional block: Map the uop opcode to the selector index that chooses the execution result.
    always_comb begin
        select_idx = 6'd63;
        unique case (i_uop_opcode)
            `UOP_ADD:     select_idx = 6'd0;
            `UOP_SUB:     select_idx = 6'd1;
            `UOP_AND:     select_idx = 6'd2;
            `UOP_OR:      select_idx = 6'd3;
            `UOP_XOR:     select_idx = 6'd4;
            `UOP_ADC:     select_idx = 6'd5;
            `UOP_SBB:     select_idx = 6'd6;
            `UOP_INC:     select_idx = 6'd7;
            `UOP_DEC:     select_idx = 6'd8;
            `UOP_NEG:     select_idx = 6'd9;
            `UOP_NOT:     select_idx = 6'd10;
            `UOP_CMP:     select_idx = 6'd11;
            `UOP_TEST:    select_idx = 6'd12;
            `UOP_SHL:     select_idx = 6'd13;
            `UOP_SHR:     select_idx = 6'd14;
            `UOP_SAR:     select_idx = 6'd15;
            `UOP_ROL:     select_idx = 6'd16;
            `UOP_ROR:     select_idx = 6'd17;
            `UOP_RCL:     select_idx = 6'd18;
            `UOP_RCR:     select_idx = 6'd19;
            `UOP_SHLD:    select_idx = 6'd20;
            `UOP_SHRD:    select_idx = 6'd21;
            `UOP_MOV:     if (reg_mov_only) select_idx = 6'd22;
            `UOP_MOVSX:   if (~i_mem_access) select_idx = 6'd23;
            `UOP_MOVZX:   if (~i_mem_access) select_idx = 6'd24;
            `UOP_LEA:     select_idx = 6'd25;
            `UOP_BRANCH:  if (~i_mem_access) select_idx = 6'd26;
            `UOP_CALL:    select_idx = 6'd27;
            `UOP_RET:     select_idx = 6'd28;
            `UOP_PUSH:    select_idx = 6'd29;
            `UOP_POP:     select_idx = 6'd30;
            `UOP_MUL:     select_idx = 6'd31;
            `UOP_IMUL:    select_idx = 6'd32;
            `UOP_DIV:     select_idx = 6'd33;
            `UOP_IDIV:    select_idx = 6'd34;
            `UOP_XADD:    select_idx = 6'd37;
            `UOP_CMPXCHG: select_idx = 6'd36;
            `UOP_BT:      select_idx = 6'd38;
            `UOP_BTS:     select_idx = 6'd39;
            `UOP_BTR:     select_idx = 6'd40;
            `UOP_BTC:     select_idx = 6'd41;
            `UOP_BSF:     select_idx = 6'd42;
            `UOP_BSR:     select_idx = 6'd43;
            `UOP_SETCC:   select_idx = 6'd44;
            `UOP_STRING:  select_idx = 6'd45;
            `UOP_FLAG_CTRL: select_idx = 6'd46;
            `UOP_MISC:    if (misc_simple) begin
                if (i_immediate[ 7: 0] == `MISC_SUB_BSWAP) select_idx = 6'd35;
                else select_idx = 6'd47;
            end
            `UOP_NOR:     select_idx = 6'd48;
            `UOP_CMOV:    select_idx = 6'd49;
            `UOP_MOVBE:   select_idx = 6'd50;
            `UOP_XCHG:    select_idx = 6'd63;
            default:      select_idx = 6'd63;
        endcase
    end

    exu_result_mux #(
        .LP_ENTRIES (LP_NUM_ENTRIES)
    ) u_result_mux (
        .i_entries  (entries),
        .i_select   (select_idx),
        .o_selected (mux_out)
    );

    assign o_dispatch = uop_is_xchg ? xchg_entry : mux_out;

    // High half for MUL/IMUL/DIV/IDIV → EDX writeback in EXU.
    always_comb begin
        unique case (i_uop_opcode)
            `UOP_MUL: begin
                // Byte: AX only (hi unused). Word: DX = product[31:16].
                // Dword: EDX = mul_hi_r.
                if (i_mem_size == 2'b00)
                    o_result_high = 32'h0;
                else if (mem_size_is_word)
                    o_result_high = {16'h0, mul_r.result[31: 16]};
                else
                    o_result_high = mul_hi_r;
            end
            `UOP_IMUL:   o_result_high = imul_hi_r;
            `UOP_DIV:    o_result_high = div_hi_r;
            `UOP_IDIV:   o_result_high = idiv_hi_r;
            default:     o_result_high = 32'h0;
        endcase
    end

    assign handled_opcode = exu_opcode_dispatched(i_uop_opcode) |
                            misc_simple |
                            uop_is_xchg |
                            (i_uop_opcode == `UOP_NOR) |
                            uop_is_cmov |
                            uop_is_movbe;
    assign mov_mem_access     = uop_is_mov & i_mem_access;
    assign mov_ext_mem_access = ((i_uop_opcode == `UOP_MOVZX) |
                                 (i_uop_opcode == `UOP_MOVSX)) & i_mem_access;
    assign branch_mem_access  = (i_uop_opcode == `UOP_BRANCH) & i_mem_access;
    assign movbe_mem_access   = uop_is_movbe & i_mem_access;
    assign cmov_mem_access    = uop_is_cmov & i_mem_access;
    assign o_handled = i_valid & handled_opcode &
                       ~(mov_mem_access | mov_ext_mem_access | branch_mem_access |
                         movbe_mem_access | cmov_mem_access);

endmodule
