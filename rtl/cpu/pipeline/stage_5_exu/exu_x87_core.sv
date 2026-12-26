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
//  File        : exu_x87_core.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : x87 FPU control: decode EXE_X87 sub-ops, drive ST0-ST7
// ----------------------------------------------------------------------------
//  Module Overview:
//  x87 FPU controller that decodes EXE_X87 sub-operations, drives the ST0-ST7
//  stack registers and coordinates the ALU and load/store units.
// ============================================================================

`include "openx86_defs.h.sv"

module exu_x87_core (
    input  logic         i_valid,
    input  logic [ 5: 0] i_x87_subop,
    input  logic [ 2: 0] i_sti_index,
    input  logic [79: 0] i_mem_data,
    input  logic         i_mem_access,
    input  logic         i_mem64,
    input  logic         i_integer_mem,
    input  logic [ 7: 0] i_tags,
    input  logic [79: 0] i_st0,
    input  logic [79: 0] i_st1,
    input  logic [79: 0] i_st2,
    input  logic [79: 0] i_st3,
    input  logic [79: 0] i_st4,
    input  logic [79: 0] i_st5,
    input  logic [79: 0] i_st6,
    input  logic [79: 0] i_st7,
    input  logic [15: 0] i_fcw,
    input  logic [15: 0] i_fsw,
    output logic [79: 0] o_st0,
    output logic [79: 0] o_st1,
    output logic [79: 0] o_st2,
    output logic [79: 0] o_st3,
    output logic [79: 0] o_st4,
    output logic [79: 0] o_st5,
    output logic [79: 0] o_st6,
    output logic [79: 0] o_st7,
    output logic         o_st0_we,
    output logic         o_st1_we,
    output logic         o_st2_we,
    output logic         o_st3_we,
    output logic         o_st4_we,
    output logic         o_st5_we,
    output logic         o_st6_we,
    output logic         o_st7_we,
    output logic [15: 0] o_fsw,
    output logic         o_fsw_we,
    output logic [15: 0] o_fcw,
    output logic         o_fcw_we,
    output logic         o_stack_push,
    output logic         o_stack_pop,
    output logic         o_mem_valid,
    output logic         o_mem_write_enable,
    output logic [79: 0] o_mem_wdata,
    output logic         o_fpu_exception,
    output logic         o_stack_fault_unmasked,
    output logic         o_store_fault_unmasked,
    output logic         o_compare_flags_we,
    output logic [ 2: 0] o_compare_flags,
    input  logic         clk,
    input  logic         rst_n
);

    logic [79: 0] st_phys [0: 7];
    logic [79: 0] st_next  [0: 7];
    logic [ 7: 0] st_we;
    logic [ 2: 0] stack_top;
    logic [ 2: 0] phys_sti;
    logic [79: 0] st0_val;
    logic [79: 0] sti_val;
    logic [79: 0] alu_result;
    logic [79: 0] ls_result;
    logic [ 5: 0] alu_exceptions;
    logic         alu_rounded_up;
    logic [79: 0] ls_mem_data;
    logic         ls_mem_we;
    logic [5: 0]  store_exceptions;
    logic [5: 0]  load_exceptions;
    logic         store_rounded_up;
    logic         result_suppressed;
    logic [5: 0]  operation_exceptions;
    logic [15: 0] fsw_next;
    logic [ 2: 0] top_next;
    logic [15: 0] fcw_next;

    logic op_add;
    logic op_fstp;
    logic op_sub;
    logic op_mul;
    logic op_div;
    logic op_dst_sti;
    logic op_arith_pop;
    logic op_reverse;
    logic [79: 0] arith_dst;
    logic [79: 0] arith_src;
    logic op_load;
    logic op_store;
    logic op_fld_sti;
    logic op_fxch;
    logic op_fldcw;
    logic op_fstcw;
    logic op_fstsw;
    logic op_finit;
    logic op_compare;
    logic compare_unordered;
    logic compare_equal;
    logic compare_less;
    logic [79: 0] compare_operand;
    logic [79: 0] compare_lhs;
    logic [79: 0] compare_rhs;
    logic [ 5: 0] compare_exceptions;
    logic compare_nan_lhs;
    logic compare_nan_rhs;
    logic compare_bad_lhs;
    logic compare_bad_rhs;
    logic compare_quiet;
    logic compare_eflags;
    logic stack_push;
    logic op_constant;
    logic [79: 0] constant_value;
    logic stack_pop;
    logic stack_need_st0;
    logic stack_need_sti;
    logic stack_overflow;
    logic stack_fault;

    assign stack_top = i_fsw[13: 11];
    assign phys_sti  = stack_top + i_sti_index;

    assign st_phys[0] = i_st0;
    assign st_phys[1] = i_st1;
    assign st_phys[2] = i_st2;
    assign st_phys[3] = i_st3;
    assign st_phys[4] = i_st4;
    assign st_phys[5] = i_st5;
    assign st_phys[6] = i_st6;
    assign st_phys[7] = i_st7;

    assign st0_val = st_phys[stack_top];
    assign sti_val = st_phys[phys_sti[2: 0]];

    assign op_add     = (i_x87_subop == `EXE_X87_FADD) |
                        (i_x87_subop == `EXE_X87_FADD_STI) |
                        (i_x87_subop == `EXE_X87_FADDP);
    assign op_fstp    = (i_x87_subop == `EXE_X87_FSTP) | (i_x87_subop == `EXE_X87_FISTP) |
                        (i_x87_subop == `EXE_X87_FISTP16) | (i_x87_subop == `EXE_X87_FSTP80);
    assign op_sub     = (i_x87_subop == `EXE_X87_FSUB) | (i_x87_subop == `EXE_X87_FSUBR) |
                        (i_x87_subop == `EXE_X87_FSUB_STI) | (i_x87_subop == `EXE_X87_FSUBR_STI) |
                        (i_x87_subop == `EXE_X87_FSUBP) | (i_x87_subop == `EXE_X87_FSUBRP);
    assign op_mul     = (i_x87_subop == `EXE_X87_FMUL) | (i_x87_subop == `EXE_X87_FMUL_STI) |
                        (i_x87_subop == `EXE_X87_FMULP);
    assign op_div     = (i_x87_subop == `EXE_X87_FDIV) | (i_x87_subop == `EXE_X87_FDIVR) |
                        (i_x87_subop == `EXE_X87_FDIV_STI) | (i_x87_subop == `EXE_X87_FDIVR_STI) |
                        (i_x87_subop == `EXE_X87_FDIVP) | (i_x87_subop == `EXE_X87_FDIVRP);
    assign op_arith_pop = (i_x87_subop == `EXE_X87_FADDP) | (i_x87_subop == `EXE_X87_FMULP) |
                          (i_x87_subop == `EXE_X87_FSUBP) | (i_x87_subop == `EXE_X87_FSUBRP) |
                          (i_x87_subop == `EXE_X87_FDIVP) | (i_x87_subop == `EXE_X87_FDIVRP);
    assign op_dst_sti = op_arith_pop |
                        (i_x87_subop == `EXE_X87_FADD_STI) | (i_x87_subop == `EXE_X87_FMUL_STI) |
                        (i_x87_subop == `EXE_X87_FSUB_STI) | (i_x87_subop == `EXE_X87_FSUBR_STI) |
                        (i_x87_subop == `EXE_X87_FDIV_STI) | (i_x87_subop == `EXE_X87_FDIVR_STI);
    assign op_reverse = (i_x87_subop == `EXE_X87_FSUBR) | (i_x87_subop == `EXE_X87_FDIVR) |
                        (i_x87_subop == `EXE_X87_FSUBR_STI) | (i_x87_subop == `EXE_X87_FDIVR_STI) |
                        (i_x87_subop == `EXE_X87_FSUBRP) | (i_x87_subop == `EXE_X87_FDIVRP);
    assign arith_dst = op_dst_sti ? sti_val : st0_val;
    assign arith_src = op_dst_sti ? st0_val : (i_mem_access ? ls_result : sti_val);
    assign op_load    = (i_x87_subop == `EXE_X87_FLD) | (i_x87_subop == `EXE_X87_FLD80) |
                        (i_x87_subop == `EXE_X87_FILD) |
                        (i_x87_subop == `EXE_X87_FILD16);
    assign op_store   = (i_x87_subop == `EXE_X87_FST) | (i_x87_subop == `EXE_X87_FIST) |
                        (i_x87_subop == `EXE_X87_FIST16) | (op_fstp);
    assign op_fld_sti = i_x87_subop == `EXE_X87_FLD_STI;
    assign op_fxch    = i_x87_subop == `EXE_X87_FXCH;
    assign op_fldcw   = i_x87_subop == `EXE_X87_FLDCW;
    assign op_fstcw   = i_x87_subop == `EXE_X87_FSTCW;
    assign op_fstsw   = i_x87_subop == `EXE_X87_FSTSW;
    assign op_finit   = i_x87_subop == `EXE_X87_FINIT;
    assign op_compare = (i_x87_subop == `EXE_X87_FCOM) ||
                        (i_x87_subop == `EXE_X87_FCOMP) ||
                        (i_x87_subop == `EXE_X87_FCOMPP) ||
                        (i_x87_subop == `EXE_X87_FUCOM) ||
                        (i_x87_subop == `EXE_X87_FUCOMP) ||
                        (i_x87_subop == `EXE_X87_FUCOMPP) ||
                        compare_eflags ||
                        (i_x87_subop == `EXE_X87_FTST);
    assign compare_eflags = (i_x87_subop == `EXE_X87_FCOMI) ||
                             (i_x87_subop == `EXE_X87_FCOMIP) ||
                             (i_x87_subop == `EXE_X87_FUCOMI) ||
                             (i_x87_subop == `EXE_X87_FUCOMIP);
    assign compare_operand = (i_x87_subop == `EXE_X87_FTST) ? 80'h0 :
                             i_mem_access ? ls_result : sti_val;
    assign op_constant = i_x87_subop == `EXE_X87_FLD1 || i_x87_subop == `EXE_X87_FLDZ ||
                         i_x87_subop == `EXE_X87_FLDL2T || i_x87_subop == `EXE_X87_FLDL2E ||
                         i_x87_subop == `EXE_X87_FLDPI || i_x87_subop == `EXE_X87_FLDLG2 ||
                         i_x87_subop == `EXE_X87_FLDLN2;
    always_comb begin
        logic round_down;
        round_down = i_fcw[11: 10] == 2'b01 || i_fcw[11: 10] == 2'b11;
        case (i_x87_subop)
            `EXE_X87_FLD1:   constant_value = 80'h3fff_8000_0000_0000_0000;
            `EXE_X87_FLDL2T: constant_value = (round_down || i_fcw[11: 10] == 2'b00) ?
                                              80'h4000_d49a_784b_cd1b_8afe : 80'h4000_d49a_784b_cd1b_8aff;
            `EXE_X87_FLDL2E: constant_value = round_down ? 80'h3fff_b8aa_3b29_5c17_f0bb : 80'h3fff_b8aa_3b29_5c17_f0bc;
            `EXE_X87_FLDPI:  constant_value = round_down ? 80'h4000_c90f_daa2_2168_c234 : 80'h4000_c90f_daa2_2168_c235;
            `EXE_X87_FLDLG2: constant_value = round_down ? 80'h3ffd_9a20_9a84_fbcf_f798 : 80'h3ffd_9a20_9a84_fbcf_f799;
            `EXE_X87_FLDLN2: constant_value = round_down ? 80'h3ffe_b172_17f7_d1cf_79ab : 80'h3ffe_b172_17f7_d1cf_79ac;
            default:          constant_value = 80'd0;
        endcase
    end
    assign stack_push = op_load || op_fld_sti || op_constant;
    assign stack_pop = op_fstp || op_arith_pop || i_x87_subop == `EXE_X87_FCOMP ||
                       i_x87_subop == `EXE_X87_FUCOMP || i_x87_subop == `EXE_X87_FCOMIP ||
                       i_x87_subop == `EXE_X87_FUCOMIP;
    assign stack_need_st0 = op_add || op_sub || op_mul || op_div || op_compare || op_store || op_fxch ||
                            i_x87_subop == `EXE_X87_FCHS || i_x87_subop == `EXE_X87_FABS;
    assign stack_need_sti = op_fld_sti || op_fxch ||
                            (!i_mem_access && (op_add || op_sub || op_mul || op_div ||
                             (op_compare && i_x87_subop != `EXE_X87_FTST)));
    assign stack_overflow = stack_push && i_tags[3'(stack_top - 3'd1)];
    assign stack_fault = stack_overflow || (stack_need_st0 && !i_tags[stack_top]) ||
                         (stack_need_sti && !i_tags[phys_sti]);
    assign compare_nan_lhs = st0_val[78: 64] == 15'h7fff &&
                             st0_val[63] && (|st0_val[62: 0]);
    assign compare_nan_rhs = compare_operand[78: 64] == 15'h7fff &&
                             compare_operand[63] && (|compare_operand[62: 0]);
    assign compare_bad_lhs = st0_val[78: 64] != 15'd0 && !st0_val[63];
    assign compare_bad_rhs = compare_operand[78: 64] != 15'd0 && !compare_operand[63];
    assign compare_quiet = (i_x87_subop == `EXE_X87_FUCOM) ||
                           (i_x87_subop == `EXE_X87_FUCOMP) ||
                           (i_x87_subop == `EXE_X87_FUCOMPP) ||
                           (i_x87_subop == `EXE_X87_FUCOMI) ||
                           (i_x87_subop == `EXE_X87_FUCOMIP);
    assign compare_unordered = compare_nan_lhs || compare_nan_rhs || compare_bad_lhs || compare_bad_rhs;
    assign compare_lhs = (st0_val[78: 64] == 15'd0 && st0_val[63]) ?
                         {st0_val[79], 15'd1, st0_val[63: 0]} : st0_val;
    assign compare_rhs = (compare_operand[78: 64] == 15'd0 && compare_operand[63]) ?
                         {compare_operand[79], 15'd1, compare_operand[63: 0]} : compare_operand;
    assign compare_equal = (compare_lhs == compare_rhs) ||
                           ((compare_lhs[78: 0] == 79'd0) && (compare_rhs[78: 0] == 79'd0));
    assign compare_less = (compare_lhs[79] != compare_rhs[79]) ?
                          (compare_lhs[79] && !compare_equal) :
                          (compare_lhs[79] ? compare_lhs[78: 0] > compare_rhs[78: 0] :
                                            compare_lhs[78: 0] < compare_rhs[78: 0]);
    always_comb begin
        compare_exceptions = 6'd0;
        if (op_compare) begin
            if (compare_unordered)
                compare_exceptions[0] = !compare_quiet || compare_bad_lhs || compare_bad_rhs ||
                                        (compare_nan_lhs && !st0_val[62]) ||
                                        (compare_nan_rhs && !compare_operand[62]);
            else
                compare_exceptions[1] = ((st0_val[78: 64] == 15'd0) && (|st0_val[63: 0])) ||
                                        ((compare_operand[78: 64] == 15'd0) && (|compare_operand[63: 0]));
        end
    end

    exu_x87_alu u_alu (
        .i_op_add         (op_add),
        .i_op_sub         (op_sub),
        .i_op_mul         (op_mul),
        .i_op_div         (op_div),
        .i_round_mode     (i_fcw[11: 10]),
        .i_precision      (i_fcw[9: 8]),
        .i_exception_mask (i_fcw[5: 0]),
        .i_st0            (op_reverse ? arith_src : arith_dst),
        .i_sti            (op_reverse ? arith_dst : arith_src),
        .o_result         (alu_result),
        .o_exceptions     (alu_exceptions),
        .o_rounded_up     (alu_rounded_up),
        .o_divide_by_zero (),
        .o_invalid_op     ()
    );

    exu_x87_load_store u_ls (
        .i_load             (i_mem_access && (op_load || op_add || op_sub || op_mul || op_div || op_compare)),
        .i_store            (op_store && i_mem_access),
        .i_real64           (i_mem64),
        .i_real80           ((i_x87_subop == `EXE_X87_FLD80) || (i_x87_subop == `EXE_X87_FSTP80)),
        .i_int16            ((i_x87_subop == `EXE_X87_FILD16) ||
                             (i_x87_subop == `EXE_X87_FIST16) ||
                             (i_x87_subop == `EXE_X87_FISTP16)),
        .i_round_mode       (i_fcw[11: 10]),
        .i_integer          (i_integer_mem || (i_x87_subop == `EXE_X87_FILD) ||
                             (i_x87_subop == `EXE_X87_FILD16) ||
                             (i_x87_subop == `EXE_X87_FIST) ||
                             (i_x87_subop == `EXE_X87_FIST16) ||
                             (i_x87_subop == `EXE_X87_FISTP) ||
                             (i_x87_subop == `EXE_X87_FISTP16)),
        .i_mem_data         (i_mem_data),
        .i_st_val           (stack_fault ? 80'hffff_c000_0000_0000_0000 : st0_val),
        .o_st_val           (ls_result),
        .o_mem_data         (ls_mem_data),
        .o_mem_write_enable (ls_mem_we),
        .o_store_exceptions (store_exceptions),
        .o_load_exceptions  (load_exceptions),
        .o_store_rounded_up (store_rounded_up)
    );

    always_comb begin
        operation_exceptions = alu_exceptions | compare_exceptions | store_exceptions | load_exceptions;
        if (|(store_exceptions[4: 0] & ~i_fcw[4: 0]))
            operation_exceptions[5] = 1'b0;
    end
    assign result_suppressed = |(operation_exceptions & ~i_fcw[5: 0] & 6'h07) ||
                               |(store_exceptions & ~i_fcw[5: 0] & 6'h18) ||
                               (stack_fault && !i_fcw[0]);

    // Functional block: x87 core FSM: update stack registers and status/control words, and raise FPU exceptions.
    always_comb begin
        for (int k = 0; k < 8; k++) begin
            st_next[k] = st_phys[k];
        end
        st_we      = 8'h0;
        fsw_next   = i_fsw;
        fcw_next   = i_fcw;
        top_next   = stack_top;
        o_fsw_we   = 1'b0;
        o_fcw_we   = 1'b0;
        o_fpu_exception = 1'b0;

        if (i_valid) begin
            if (op_add || op_sub || op_mul || op_div) begin
                fsw_next[9] = alu_rounded_up;
                o_fsw_we = 1'b1;
            end
            if (op_store && i_mem_access) begin
                fsw_next[9] = store_rounded_up && !result_suppressed;
                o_fsw_we = 1'b1;
            end
            o_fpu_exception = |(operation_exceptions & ~i_fcw[5: 0]);
            if (|operation_exceptions) begin
                fsw_next[5: 0] = i_fsw[5: 0] | operation_exceptions;
                if (o_fpu_exception) begin
                    fsw_next[7] = 1'b1;
                    fsw_next[15] = 1'b1;
                end
                o_fsw_we = 1'b1;
            end

            if (op_finit) begin
                fcw_next = 16'h037F;
                fsw_next = 16'h0000;
                o_fcw_we = 1'b1;
                o_fsw_we = 1'b1;
            end else if (i_x87_subop == `EXE_X87_FCLEX) begin
                fsw_next[7: 0] = 8'h00;
                fsw_next[15]   = 1'b0;
                o_fsw_we       = 1'b1;
            end else if (op_fldcw) begin
                fcw_next = i_mem_data[15: 0];
                fsw_next[7]  = |(i_fsw[5: 0] & ~i_mem_data[5: 0]);
                fsw_next[15] = fsw_next[7];
                o_fpu_exception = fsw_next[7] && !i_fsw[7];
                o_fcw_we     = 1'b1;
                o_fsw_we     = 1'b1;
            end else if (op_fxch) begin
                st_next[stack_top]       = st_phys[phys_sti[2: 0]];
                st_next[phys_sti[2: 0]]  = st_phys[stack_top];
                st_we[stack_top]         = 1'b1;
                st_we[phys_sti[2: 0]]    = 1'b1;
            end else if (op_compare && !result_suppressed) begin
                fsw_next[9]  = 1'b0;
                if (!compare_eflags) begin
                    fsw_next[14] = compare_unordered || compare_equal;
                    fsw_next[10] = compare_unordered;
                    fsw_next[8]  = compare_unordered || (!compare_equal && compare_less);
                end
                o_fsw_we     = 1'b1;
            end else if (i_x87_subop == `EXE_X87_FCHS || i_x87_subop == `EXE_X87_FABS) begin
                st_next[stack_top]     = st0_val;
                st_next[stack_top][79] = (i_x87_subop == `EXE_X87_FCHS) ? ~st0_val[79] : 1'b0;
                st_we[stack_top]       = 1'b1;
            end else if (op_constant) begin
                st_next[3'(stack_top - 3'd1)] = constant_value;
                st_we[3'(stack_top - 3'd1)] = 1'b1;
                fsw_next[9] = 1'b0;
                o_fsw_we = 1'b1;
            end else if (op_fld_sti) begin
                st_next[3'(stack_top - 3'd1)] = sti_val;
                st_we[3'(stack_top - 3'd1)] = 1'b1;
            end else if (op_load && !result_suppressed) begin
                st_next[3'(stack_top - 3'd1)] = ls_result;
                st_we[3'(stack_top - 3'd1)] = 1'b1;
            end else if (op_store && !i_mem_access) begin
                st_next[phys_sti] = st0_val;
                st_we[phys_sti] = 1'b1;
            end else if ((op_add | op_sub | op_mul | op_div) && !result_suppressed) begin
                st_next[op_dst_sti ? phys_sti : stack_top] = alu_result;
                st_we[op_dst_sti ? phys_sti : stack_top]   = 1'b1;
            end

            if (i_x87_subop == `EXE_X87_FINCSTP || i_x87_subop == `EXE_X87_FDECSTP) begin
                top_next = (i_x87_subop == `EXE_X87_FINCSTP) ? stack_top + 3'd1 : stack_top - 3'd1;
                fsw_next[13: 11] = top_next;
                fsw_next[9]      = 1'b0;
                o_fsw_we         = 1'b1;
            end else if ((op_load || op_fld_sti || op_constant) && !result_suppressed) begin
                top_next = stack_top - 3'd1;
                fsw_next[13: 11] = top_next;
                o_fsw_we = 1'b1;
            end else if ((i_x87_subop == `EXE_X87_FCOMPP || i_x87_subop == `EXE_X87_FUCOMPP) &&
                         !result_suppressed) begin
                top_next         = stack_top + 3'd2;
                fsw_next[13: 11] = top_next;
                o_fsw_we         = 1'b1;
            end else if ((op_fstp || op_arith_pop || i_x87_subop == `EXE_X87_FCOMP ||
                          i_x87_subop == `EXE_X87_FUCOMP || i_x87_subop == `EXE_X87_FCOMIP ||
                          i_x87_subop == `EXE_X87_FUCOMIP) &&
                         !result_suppressed) begin
                top_next         = stack_top + 3'd1;
                fsw_next[13: 11] = top_next;
                o_fsw_we         = 1'b1;
            end
            if (stack_fault) begin
                for (int k = 0; k < 8; k++)
                    st_next[k] = st_phys[k];
                st_we = 8'd0;
                fsw_next = i_fsw;
                fsw_next[0] = 1'b1;
                fsw_next[6] = 1'b1;
                fsw_next[9] = stack_overflow;
                o_fpu_exception = !i_fcw[0];
                o_fsw_we = 1'b1;
                if (o_fpu_exception) begin
                    fsw_next[7] = 1'b1;
                    fsw_next[15] = 1'b1;
                end else if (stack_push) begin
                    fsw_next[13: 11] = stack_top - 3'd1;
                    st_next[3'(stack_top - 3'd1)] = 80'hffff_c000_0000_0000_0000;
                    st_we[3'(stack_top - 3'd1)] = 1'b1;
                end else begin
                    if (op_compare && !compare_eflags) begin
                        fsw_next[14] = 1'b1;
                        fsw_next[10] = 1'b1;
                        fsw_next[8]  = 1'b1;
                    end else if (op_fxch) begin
                        st_next[stack_top] = i_tags[phys_sti] ? sti_val : 80'hffff_c000_0000_0000_0000;
                        st_next[phys_sti] = i_tags[stack_top] ? st0_val : 80'hffff_c000_0000_0000_0000;
                        st_we[stack_top] = 1'b1;
                        st_we[phys_sti] = 1'b1;
                    end else if (op_add || op_sub || op_mul || op_div ||
                                 (op_store && !i_mem_access) ||
                                 i_x87_subop == `EXE_X87_FCHS || i_x87_subop == `EXE_X87_FABS) begin
                        st_next[(op_dst_sti || (op_store && !i_mem_access)) ? phys_sti : stack_top] =
                            80'hffff_c000_0000_0000_0000;
                        st_we[(op_dst_sti || (op_store && !i_mem_access)) ? phys_sti : stack_top] = 1'b1;
                    end
                    if (stack_pop)
                        fsw_next[13: 11] = stack_top + 3'd1;
                    if (i_x87_subop == `EXE_X87_FCOMPP || i_x87_subop == `EXE_X87_FUCOMPP)
                        fsw_next[13: 11] = stack_top + 3'd2;
                end
            end
        end
    end

    assign o_st0 = st_next[0];
    assign o_st1 = st_next[1];
    assign o_st2 = st_next[2];
    assign o_st3 = st_next[3];
    assign o_st4 = st_next[4];
    assign o_st5 = st_next[5];
    assign o_st6 = st_next[6];
    assign o_st7 = st_next[7];
    assign o_fsw = fsw_next;
    assign o_fcw = fcw_next;
    assign o_compare_flags_we = i_valid && compare_eflags && !result_suppressed;
    assign o_stack_fault_unmasked = stack_fault && !i_fcw[0];
    assign o_store_fault_unmasked = |(store_exceptions & ~i_fcw[5: 0] & 6'h1f);
    assign o_compare_flags = {stack_fault || compare_unordered || compare_equal,
                              stack_fault || compare_unordered,
                              stack_fault || compare_unordered || (!compare_equal && compare_less)};

    assign o_st0_we = i_valid & st_we[0];
    assign o_st1_we = i_valid & st_we[1];
    assign o_st2_we = i_valid & st_we[2];
    assign o_st3_we = i_valid & st_we[3];
    assign o_st4_we = i_valid & st_we[4];
    assign o_st5_we = i_valid & st_we[5];
    assign o_st6_we = i_valid & st_we[6];
    assign o_st7_we = i_valid & st_we[7];

    // Functional block: Drive x87 memory write data for FSTCW/FSTSW and store operations.
    always_comb begin
        o_stack_push       = 1'b0;
        o_stack_pop        = (op_fstp);
        o_mem_valid        = i_valid & (op_fstcw | op_fstsw | ls_mem_we);
        o_mem_write_enable = op_fstcw | op_fstsw | ls_mem_we;
        if (op_fstcw)
            o_mem_wdata = {64'h0, i_fcw};
        else if (op_fstsw)
            o_mem_wdata = {64'h0, i_fsw};
        else
            o_mem_wdata = ls_mem_data;
    end

endmodule
