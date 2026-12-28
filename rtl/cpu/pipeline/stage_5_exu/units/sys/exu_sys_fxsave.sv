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
//  File   : exu_sys_fxsave.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  FXSAVE system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The instruction saves the processor floating-point and related register
//  state in a memory image. This unit checks the required address alignment
//  and issues the corresponding memory request; misalignment reports a general
//  protection exception.
//
//  Intel Intrinsics Guide reference: _fxsave (FXSAVE).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_fxsave (
    input  logic                    [31: 0] i_agu_addr,
    input  logic                            i_fx_restore,
    input  logic                            i_load_pending_r,
    input  logic                            i_mem_op_complete_eff,
    input  logic                    [31: 0] i_fx_save_word,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        if (i_agu_addr[3: 0] != 4'd0) begin
            o_effect.exc_gp_valid = 1'b1;
        end else begin
            o_effect.mem_address      = i_agu_addr;
            o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
            o_effect.mem_write_enable = !i_fx_restore;
            o_effect.mem_write_data   = i_fx_save_word;
        end
    end

endmodule
