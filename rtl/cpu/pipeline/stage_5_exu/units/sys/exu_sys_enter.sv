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
//  File   : exu_sys_enter.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  ENTER system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_enter_active_r, i_gpr_ebp, i_gpr_esp,
//  i_load_pending_r, i_mem_op_complete_eff, i_mem_size_is_word and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_enter (
    input  logic                            i_enter_active_r,
    input  logic                    [31: 0] i_gpr_ebp,
    input  logic                    [31: 0] i_gpr_esp,
    input  logic                            i_load_pending_r,
    input  logic                            i_mem_op_complete_eff,
    input  logic                            i_mem_size_is_word,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        // C8 first beat: push EBP; subsequent beats advance via the always_ff FSM
        if (~i_enter_active_r) begin
            o_effect.mem_address      = (i_mem_size_is_word) ?
                               {16'h0, 16'(i_gpr_esp - 32'd2)} :
                               (i_gpr_esp - 32'd4);
            o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
            o_effect.mem_write_enable = 1'b1;
            o_effect.mem_write_data   = i_gpr_ebp;
        end
    end

endmodule
