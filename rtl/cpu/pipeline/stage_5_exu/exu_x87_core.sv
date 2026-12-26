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

`include "exu_x87_arith_req.h.sv"
`include "exu_x87_compare_req.h.sv"
`include "exu_x87_mem_req.h.sv"

module exu_x87_core (
    input  logic         i_valid,
    input  logic [ 5: 0] i_x87_subop,
    input  logic [10: 0] i_x87_opcode,
    input  logic [ 2: 0] i_sti_index,
    input  logic         i_cf,
    input  logic         i_pf,
    input  logic         i_zf,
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
    input  logic [79: 0] i_trans_result,
    input  logic [79: 0] i_trans_aux,
    input  logic [ 5: 0] i_trans_exceptions,
    input  logic         i_trans_range,
    input  logic         i_trans_rounded,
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

    exu_x87_arith_req_t arith_req;
    logic op_add;
    logic op_fstp;
    logic op_sub;
    logic op_mul;
    logic op_div;
    logic op_sqrt;
    logic op_round;
    logic op_fcmov;
    logic op_fxam;
    logic op_fxtract;
    logic op_trans;
    logic trans_push;
    logic trans_pop;
    logic op_fprem;
    logic op_fprem1;
    logic op_fscale;
    logic op_fbld;
    logic op_fbstp;
    logic [3: 0] remainder_cc;
    logic move_condition;
    logic [2: 0] examine_class;
    logic [79: 0] extract_significand;
    logic [79: 0] extract_exponent;
    logic [5: 0] extract_exceptions;


    logic op_dst_sti;
    logic op_arith_pop;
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
    logic [ 5: 0] compare_exceptions;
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

    exu_x87_mem_req_t mem_req;

    exu_x87_mem_dispatch u_mem_dispatch (
        .i_subop  (i_x87_subop),
        .i_opcode (i_x87_opcode),
        .i_sti    (sti_val),
        .o_req    (mem_req)
    );

    assign op_add = arith_req.add;
    assign op_fstp = mem_req.pop;
    assign op_sub = arith_req.sub;
    assign op_mul = arith_req.mul;
    assign op_div = arith_req.div;
    assign op_sqrt = arith_req.sqrt;
    assign op_round = arith_req.round;
    assign op_fcmov   = i_x87_subop == `EXE_X87_FCMOV &&
                        (i_x87_opcode[10: 8] == 3'd2 || i_x87_opcode[10: 8] == 3'd3);
    assign op_fxam    = i_x87_subop == `EXE_X87_FXAM && i_x87_opcode == 11'h1e5;
    assign op_fxtract = i_x87_subop == `EXE_X87_FXTRACT && i_x87_opcode == 11'h1f4;
    assign op_trans = i_x87_subop == `EXE_X87_FNOP && i_x87_opcode[10: 4] == 7'h1f &&
                      (i_x87_opcode[3: 0] <= 4'h3 || i_x87_opcode[3: 0] == 4'h9 ||
                       i_x87_opcode[3: 0] == 4'hb || i_x87_opcode[3: 0] == 4'he ||
                       i_x87_opcode[3: 0] == 4'hf);
    assign trans_push = op_trans && (i_x87_opcode[3: 0] == 4'h2 || i_x87_opcode[3: 0] == 4'hb) &&
                        !i_trans_range;
    assign trans_pop = op_trans && (i_x87_opcode[3: 0] == 4'h1 || i_x87_opcode[3: 0] == 4'h3 ||
                                    i_x87_opcode[3: 0] == 4'h9);
    assign op_fprem = arith_req.rem;
    assign op_fprem1 = arith_req.rem_nearest;
    assign op_fscale = arith_req.scale;
    assign op_fbld = (mem_req.bcd && mem_req.load);
    assign op_fbstp = (mem_req.bcd && mem_req.store);
    logic [ 5: 0] fxtract_exceptions;

    exu_x87_fxtract u_fxtract (
        .i_st0         (st0_val),
        .o_significand (extract_significand),
        .o_exponent    (extract_exponent),
        .o_exceptions  (fxtract_exceptions)
    );

    assign extract_exceptions = op_fxtract ? fxtract_exceptions : 6'd0;
    exu_x87_fcmov u_fcmov (
        .i_opcode (i_x87_opcode),
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_zf     (i_zf),
        .o_move   (move_condition)
    );
    exu_x87_fxam u_fxam (
        .i_tag   (i_tags[stack_top]),
        .i_st0   (st0_val),
        .o_class (examine_class)
    );
    assign op_arith_pop = arith_req.pop;
    assign op_dst_sti = arith_req.dst_sti;
    assign op_load = mem_req.load;
    assign op_store = mem_req.store;
    assign op_fld_sti = mem_req.fld_sti;
    assign op_fxch    = i_x87_subop == `EXE_X87_FXCH;
    assign op_fldcw = mem_req.fldcw;
    assign op_fstcw = mem_req.fstcw;
    assign op_fstsw = mem_req.fstsw;
    assign op_finit = mem_req.finit;
    assign op_compare = compare_req.active;
    assign compare_eflags = compare_req.eflags;
    assign compare_operand = compare_req.operand;
    assign op_constant = i_x87_subop == `EXE_X87_FLD1 || i_x87_subop == `EXE_X87_FLDZ ||
                         i_x87_subop == `EXE_X87_FLDL2T || i_x87_subop == `EXE_X87_FLDL2E ||
                         i_x87_subop == `EXE_X87_FLDPI || i_x87_subop == `EXE_X87_FLDLG2 ||
                         i_x87_subop == `EXE_X87_FLDLN2;
    logic [79: 0] constant_fld1;
    logic [79: 0] constant_fldl2t;
    logic [79: 0] constant_fldl2e;
    logic [79: 0] constant_fldpi;
    logic [79: 0] constant_fldlg2;
    logic [79: 0] constant_fldln2;
    logic [79: 0] constant_fldz;

    exu_x87_fld1 u_fld1 (
        .o_value (constant_fld1)
    );
    exu_x87_fldl2t u_fldl2t (
        .i_round (i_fcw[11: 10]),
        .o_value (constant_fldl2t)
    );
    exu_x87_fldl2e u_fldl2e (
        .i_round (i_fcw[11: 10]),
        .o_value (constant_fldl2e)
    );
    exu_x87_fldpi u_fldpi (
        .i_round (i_fcw[11: 10]),
        .o_value (constant_fldpi)
    );
    exu_x87_fldlg2 u_fldlg2 (
        .i_round (i_fcw[11: 10]),
        .o_value (constant_fldlg2)
    );
    exu_x87_fldln2 u_fldln2 (
        .i_round (i_fcw[11: 10]),
        .o_value (constant_fldln2)
    );
    exu_x87_fldz u_fldz (
        .o_value (constant_fldz)
    );

    always_comb begin
        constant_value = 80'd0;
        case (i_x87_subop)
            `EXE_X87_FLD1: constant_value = constant_fld1;
            `EXE_X87_FLDL2T: constant_value = constant_fldl2t;
            `EXE_X87_FLDL2E: constant_value = constant_fldl2e;
            `EXE_X87_FLDPI: constant_value = constant_fldpi;
            `EXE_X87_FLDLG2: constant_value = constant_fldlg2;
            `EXE_X87_FLDLN2: constant_value = constant_fldln2;
            `EXE_X87_FLDZ: constant_value = constant_fldz;
            default: ;
        endcase
    end
    logic [79: 0] fchs_value;
    logic [79: 0] fabs_value;
    logic [79: 0] sign_value;

    exu_x87_fchs u_fchs (
        .i_st0   (st0_val),
        .o_value (fchs_value)
    );
    exu_x87_fabs u_fabs (
        .i_st0   (st0_val),
        .o_value (fabs_value)
    );
    assign sign_value = (i_x87_subop == `EXE_X87_FCHS) ? fchs_value : fabs_value;

    logic [79: 0] exchange_st0;
    logic [79: 0] exchange_sti;

    exu_x87_fxch u_fxch (
        .i_st0 (st0_val),
        .i_sti (sti_val),
        .o_st0 (exchange_st0),
        .o_sti (exchange_sti)
    );

    assign stack_push = op_load || op_fld_sti || op_constant || op_fxtract || trans_push;
    assign stack_pop = op_fstp || op_arith_pop || trans_pop || i_x87_subop == `EXE_X87_FCOMP ||
                       i_x87_subop == `EXE_X87_FUCOMP || i_x87_subop == `EXE_X87_FCOMIP ||
                       i_x87_subop == `EXE_X87_FUCOMIP;
    assign stack_need_st0 = op_add || op_sub || op_mul || op_div || op_sqrt || op_round || op_fcmov || op_fxtract || op_trans ||
                            op_fprem || op_fprem1 || op_fscale || op_compare || op_store || op_fxch ||
                            i_x87_subop == `EXE_X87_FCHS || i_x87_subop == `EXE_X87_FABS;
    assign stack_need_sti = op_fld_sti || op_fxch || op_fcmov ||
                            (!i_mem_access && (op_add || op_sub || op_mul || op_div ||
                             (op_compare && i_x87_subop != `EXE_X87_FTST)));
    assign stack_overflow = stack_push && i_tags[3'(stack_top - 3'd1)];
    assign stack_fault = stack_overflow || (stack_need_st0 && !i_tags[stack_top]) ||
                         (stack_need_sti && !i_tags[phys_sti]) ||
                         ((op_fprem || op_fprem1 || op_fscale || trans_pop) && !i_tags[3'(stack_top + 3'd1)]);
    exu_x87_compare_req_t compare_req;

    exu_x87_compare_dispatch u_compare_dispatch (
        .i_subop      (i_x87_subop),
        .i_sti        (sti_val),
        .i_mem        (ls_result),
        .i_mem_access (i_mem_access),
        .o_req        (compare_req)
    );

    exu_x87_compare u_compare (
        .i_st0        (st0_val),
        .i_operand    (compare_operand),
        .i_active     (op_compare),
        .i_quiet      (compare_quiet),
        .o_unordered  (compare_unordered),
        .o_equal      (compare_equal),
        .o_less       (compare_less),
        .o_exceptions (compare_exceptions)
    );

    assign compare_quiet = compare_req.quiet;

    exu_x87_arith_dispatch u_arith_dispatch (
        .i_subop      (i_x87_subop),
        .i_opcode     (i_x87_opcode),
        .i_st0        (st0_val),
        .i_sti        (sti_val),
        .i_st1        (st_phys[3'(stack_top + 3'd1)]),
        .i_mem        (ls_result),
        .i_mem_access (i_mem_access),
        .o_req        (arith_req)
    );
    exu_x87_alu u_alu (
        .i_op_add         (op_add),
        .i_op_sub         (op_sub),
        .i_op_mul         (op_mul),
        .i_op_div         (op_div),
        .i_op_sqrt        (op_sqrt),
        .i_op_round       (op_round),
        .i_op_rem         (op_fprem || op_fprem1),
        .i_rem_nearest    (op_fprem1),
        .i_op_scale       (op_fscale),
        .i_round_mode     (i_fcw[11: 10]),
        .i_precision      (i_fcw[9: 8]),
        .i_exception_mask (i_fcw[5: 0]),
        .i_st0            (arith_req.lhs),
        .i_sti            (arith_req.rhs),
        .o_result         (alu_result),
        .o_exceptions     (alu_exceptions),
        .o_rounded_up     (alu_rounded_up),
        .o_divide_by_zero (),
        .o_invalid_op     (),
        .o_remainder_cc   (remainder_cc)
    );

    exu_x87_load_store u_ls (
        .i_load             (i_mem_access && (op_load || op_add || op_sub || op_mul || op_div || op_compare)),
        .i_store            (op_store && i_mem_access),
        .i_real64           (i_mem64),
        .i_real80           (mem_req.real80),
        .i_int16            (mem_req.int16),
        .i_round_mode       (i_fcw[11: 10]),
        .i_bcd              (mem_req.bcd),
        .i_integer          (i_integer_mem || mem_req.int_mode),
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
        operation_exceptions = alu_exceptions | compare_exceptions | store_exceptions | load_exceptions | extract_exceptions;
        if (op_trans)
            operation_exceptions = operation_exceptions | i_trans_exceptions;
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
            if (op_trans) begin
                fsw_next[9] = i_trans_rounded;
                if (i_x87_opcode[3: 0] == 4'h2 || i_x87_opcode[3: 0] == 4'hb ||
                    i_x87_opcode[3: 0] == 4'he || i_x87_opcode[3: 0] == 4'hf)
                    fsw_next[10] = i_trans_range;
                o_fsw_we = 1'b1;
            end
            if (op_add || op_sub || op_mul || op_div || op_sqrt || op_round || op_fscale) begin
                fsw_next[9] = alu_rounded_up;
                o_fsw_we = 1'b1;
            end
            if (op_fprem || op_fprem1) begin
                {fsw_next[14], fsw_next[10], fsw_next[9], fsw_next[8]} = remainder_cc;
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
            end else if (mem_req.fclex) begin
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
            end else if (op_trans && !i_trans_range && !result_suppressed) begin
                if (trans_pop) begin
                    st_next[3'(stack_top + 3'd1)] = i_trans_result;
                    st_we[3'(stack_top + 3'd1)] = 1'b1;
                end else begin
                    st_next[stack_top] = i_trans_result;
                    st_we[stack_top] = 1'b1;
                    if (trans_push) begin
                        st_next[3'(stack_top - 3'd1)] = i_trans_aux;
                        st_we[3'(stack_top - 3'd1)] = 1'b1;
                    end
                end
            end else if (op_fxtract && !result_suppressed) begin
                st_next[stack_top] = extract_exponent;
                st_we[stack_top] = 1'b1;
                st_next[3'(stack_top - 3'd1)] = extract_significand;
                st_we[3'(stack_top - 3'd1)] = 1'b1;
                fsw_next[9] = 1'b0;
                o_fsw_we = 1'b1;
            end else if (op_fxam) begin
                {fsw_next[14], fsw_next[10], fsw_next[8]} = examine_class;
                fsw_next[9] = st0_val[79];
                o_fsw_we = 1'b1;
            end else if (op_fcmov && !result_suppressed) begin
                if (move_condition) begin
                    st_next[stack_top] = sti_val;
                    st_we[stack_top] = 1'b1;
                end
            end else if (op_fxch) begin
                st_next[stack_top]       = exchange_st0;
                st_next[phys_sti[2: 0]]  = exchange_sti;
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
                st_next[stack_top]     = sign_value;
                st_we[stack_top]       = 1'b1;
            end else if (op_constant) begin
                st_next[3'(stack_top - 3'd1)] = constant_value;
                st_we[3'(stack_top - 3'd1)] = 1'b1;
                fsw_next[9] = 1'b0;
                o_fsw_we = 1'b1;
            end else if (op_fld_sti) begin
                st_next[3'(stack_top - 3'd1)] = mem_req.stack_value;
                st_we[3'(stack_top - 3'd1)] = 1'b1;
            end else if (op_load && !result_suppressed) begin
                st_next[3'(stack_top - 3'd1)] = ls_result;
                st_we[3'(stack_top - 3'd1)] = 1'b1;
            end else if (op_store && !i_mem_access) begin
                st_next[phys_sti] = st0_val;
                st_we[phys_sti] = 1'b1;
            end else if ((op_add || op_sub || op_mul || op_div || op_sqrt || op_round ||
                          op_fprem || op_fprem1 || op_fscale) && !result_suppressed) begin
                st_next[op_dst_sti ? phys_sti : stack_top] = alu_result;
                st_we[op_dst_sti ? phys_sti : stack_top]   = 1'b1;
            end

            if (mem_req.inc_top || mem_req.dec_top) begin
                top_next = mem_req.inc_top ? stack_top + 3'd1 : stack_top - 3'd1;
                fsw_next[13: 11] = top_next;
                fsw_next[9]      = 1'b0;
                o_fsw_we         = 1'b1;
            end else if (stack_push && !result_suppressed) begin
                top_next = stack_top - 3'd1;
                fsw_next[13: 11] = top_next;
                o_fsw_we = 1'b1;
            end else if ((i_x87_subop == `EXE_X87_FCOMPP || i_x87_subop == `EXE_X87_FUCOMPP) &&
                         !result_suppressed) begin
                top_next         = stack_top + 3'd2;
                fsw_next[13: 11] = top_next;
                o_fsw_we         = 1'b1;
            end else if ((op_fstp || op_arith_pop || trans_pop || i_x87_subop == `EXE_X87_FCOMP ||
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
                    if ((op_fxtract || trans_push) && !stack_overflow) begin
                        st_next[stack_top] = 80'hffff_c000_0000_0000_0000;
                        st_we[stack_top] = 1'b1;
                    end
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
                    end else if (trans_pop) begin
                        st_next[3'(stack_top + 3'd1)] = 80'hffff_c000_0000_0000_0000;
                        st_we[3'(stack_top + 3'd1)] = 1'b1;
                    end else if (op_trans || op_add || op_sub || op_mul || op_div || op_sqrt || op_round || op_fcmov ||
                                 op_fprem || op_fprem1 || op_fscale ||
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
