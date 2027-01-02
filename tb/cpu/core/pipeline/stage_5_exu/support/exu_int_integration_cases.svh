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
//  File        : exu_int_integration_cases.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Check integrated int execution units
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_unit_vectors.svh"

module exu_int_integration_cases (output logic done);
    logic i_alu_mask_en;
    logic [ 1: 0] i_alu_size;
    logic [31: 0] i_cpuid_eax;
    logic [31: 0] i_dispatch_src1_data;
    logic [31: 0] i_dispatch_src2_data;
    logic [31: 0] i_displacement;
    logic i_has_disp;
    logic i_has_imm;
    logic i_af;
    logic i_cf;
    logic i_df;
    logic [31: 0] i_gpr_ecx;
    logic i_of;
    logic i_pf;
    logic i_sf;
    micro_op_t i_uop;
    logic i_uop_valid;
    logic i_zf;
    logic [31: 0] i_immediate;
    logic i_is_store;
    logic i_load_pending_r;
    logic i_mem_access;
    logic [63: 0] i_muldiv_dividend;
    logic [ 3: 0] i_tttn;
    logic [ 5: 0] i_uop_opcode;
    logic o_disp_handled;
    exu_dispatch_out_t o_disp_out;
    logic o_divide_error;
    logic [31: 0] o_muldiv_hi_r;
    logic [31: 0] a;
    logic [31: 0] b;
    logic [31: 0] imm;
    logic [31: 0] calc;
    logic [31: 0] rhs;
    logic [32: 0] wide;
    logic [4: 0] flags;
    logic [4: 0] count;
    logic [1: 0] size;
    logic sel;

    exu_int_integration_test_adapter u_dut (
        .i_alu_mask_en        (i_alu_mask_en),
        .i_alu_size           (i_alu_size),
        .i_cpuid_eax          (i_cpuid_eax),
        .i_dispatch_src1_data (i_dispatch_src1_data),
        .i_dispatch_src2_data (i_dispatch_src2_data),
        .i_displacement       (i_displacement),
        .i_has_disp           (i_has_disp),
        .i_has_imm            (i_has_imm),
        .i_af                 (i_af),
        .i_cf                 (i_cf),
        .i_df                 (i_df),
        .i_gpr_ecx            (i_gpr_ecx),
        .i_of                 (i_of),
        .i_pf                 (i_pf),
        .i_sf                 (i_sf),
        .i_uop                (i_uop),
        .i_uop_valid          (i_uop_valid),
        .i_zf                 (i_zf),
        .i_immediate          (i_immediate),
        .i_is_store           (i_is_store),
        .i_load_pending_r     (i_load_pending_r),
        .i_mem_access         (i_mem_access),
        .i_muldiv_dividend    (i_muldiv_dividend),
        .i_tttn               (i_tttn),
        .i_uop_opcode         (i_uop_opcode),
        .o_disp_handled       (o_disp_handled),
        .o_disp_out           (o_disp_out),
        .o_divide_error       (o_divide_error),
        .o_muldiv_hi_r        (o_muldiv_hi_r)
    );

    initial begin
        done = 1'b0;
        for (int i = 0; i < 128; i++) begin
            a = exu_tb_word(i, 0);
            b = exu_tb_word(i, 1);
            imm = exu_tb_word(i, 2);
            sel = 1'(i);
            size = 2'(i % 3);
            flags = 5'(i >> 4);
            rhs = sel ? imm : b;
            i_alu_mask_en = '0;
            i_alu_size = '0;
            i_cpuid_eax = '0;
            i_dispatch_src1_data = '0;
            i_dispatch_src2_data = '0;
            i_displacement = imm;
            i_has_disp = '0;
            i_has_imm = sel;
            i_af = '0;
            i_cf = flags[0];
            i_df = '0;
            i_gpr_ecx = '0;
            i_of = flags[4];
            i_pf = flags[1];
            i_sf = flags[2];
            i_uop = '0;
            i_uop_valid = '0;
            i_zf = flags[3];
            i_immediate = imm;
            i_is_store = '0;
            i_load_pending_r = '0;
            i_mem_access = '0;
            i_muldiv_dividend = '0;
            i_tttn = 4'(i);
            i_uop_opcode = '0;
            #1;
                i_uop = '0;
                i_uop.uop_mem_size = 2'd2;
                i_uop_valid = 1'b1;
                i_dispatch_src1_data = a;
                i_dispatch_src2_data = b;
                i_immediate = imm;
                case (i % 4)
                    0: i_uop_opcode = `UOP_ADD;
                    1: i_uop_opcode = `UOP_SUB;
                    2: begin i_uop_opcode = `UOP_ADC; i_cf = flags[0]; end
                    default: i_uop_opcode = `UOP_MOV;
                endcase
                #1;
                case (i % 4)
                    0: calc = a + rhs;
                    1: calc = a - rhs;
                    2: calc = a + rhs + 32'(i_cf);
                    default: calc = rhs;
                endcase
                if (!o_disp_handled || o_disp_out.data.result !== calc || !o_disp_out.write_gpr ||
                    o_divide_error) $fatal(1, "Integer dispatch mismatch at %0d", i);
                i_mem_access = 1'b1;
                i_uop_opcode = `UOP_MOV;
                #1;
                if (o_disp_handled) $fatal(1, "Memory MOV should be deferred at %0d", i);
                i_mem_access = 1'b0;
                i_uop_valid = 1'b0;
                #1;
                if (o_disp_handled) $fatal(1, "Invalid uop should be suppressed at %0d", i);
        end
        done = 1'b1;
    end

endmodule
