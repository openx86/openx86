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
//  File        : exu_branch_count_dispatch.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Select count branch execution
// ============================================================================

`include "openx86_defs.h.sv"

module exu_branch_count_dispatch (
    input  logic [ 2: 0] i_kind,
    input  logic         i_count_zero,
    input  logic         i_dec_zero,
    input  logic         i_zf,
    input  logic [31: 0] i_dec,
    output logic         o_valid,
    output logic         o_taken,
    output logic         o_count_we,
    output logic [31: 0] o_count
);

    logic taken_cxz;
    logic we_cxz;
    logic [31: 0] count_cxz;
    logic taken_loop;
    logic we_loop;
    logic [31: 0] count_loop;
    logic taken_loope;
    logic we_loope;
    logic [31: 0] count_loope;
    logic taken_loopne;
    logic we_loopne;
    logic [31: 0] count_loopne;

    exu_branch_cxz u_cxz (
        .i_count_zero (i_count_zero),
        .i_dec_zero   (i_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (i_dec),
        .o_taken      (taken_cxz),
        .o_count_we   (we_cxz),
        .o_count      (count_cxz)
    );
    exu_branch_loop u_loop (
        .i_count_zero (i_count_zero),
        .i_dec_zero   (i_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (i_dec),
        .o_taken      (taken_loop),
        .o_count_we   (we_loop),
        .o_count      (count_loop)
    );
    exu_branch_loope u_loope (
        .i_count_zero (i_count_zero),
        .i_dec_zero   (i_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (i_dec),
        .o_taken      (taken_loope),
        .o_count_we   (we_loope),
        .o_count      (count_loope)
    );
    exu_branch_loopne u_loopne (
        .i_count_zero (i_count_zero),
        .i_dec_zero   (i_dec_zero),
        .i_zf         (i_zf),
        .i_dec        (i_dec),
        .o_taken      (taken_loopne),
        .o_count_we   (we_loopne),
        .o_count      (count_loopne)
    );

    always_comb begin
        o_valid    = 1'b1;
        o_taken    = 1'b0;
        o_count_we = 1'b0;
        o_count    = 32'd0;
        case (i_kind)
            `UOP_BRANCH_CXZ: begin
                o_taken    = taken_cxz;
                o_count_we = we_cxz;
                o_count    = count_cxz;
            end
            `UOP_BRANCH_LOOP: begin
                o_taken    = taken_loop;
                o_count_we = we_loop;
                o_count    = count_loop;
            end
            `UOP_BRANCH_LOOPE: begin
                o_taken    = taken_loope;
                o_count_we = we_loope;
                o_count    = count_loope;
            end
            `UOP_BRANCH_LOOPNE: begin
                o_taken    = taken_loopne;
                o_count_we = we_loopne;
                o_count    = count_loopne;
            end
            default: o_valid = 1'b0;
        endcase
    end

endmodule
