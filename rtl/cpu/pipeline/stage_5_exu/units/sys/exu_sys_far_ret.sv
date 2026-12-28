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
//  File   : exu_sys_far_ret.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  FAR_RET system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_far_ret_disp_adjust, i_far_ret_real,
//  i_gpr_esp and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_far_ret (
    input  logic                    [31: 0] i_far_ret_disp_adjust,
    input  logic                            i_far_ret_real,
    input  logic                    [31: 0] i_gpr_esp,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        if (i_far_ret_real) begin
            o_effect.mem_address = {16'h0, i_gpr_esp[15: 0]};
            o_effect.mem_valid   = 1'b1;
        end else begin
            o_effect.seg_load_valid        = 1'b1;
            o_effect.seg_load_op_type      = 2'b11;
            o_effect.seg_load_far_offset   = i_gpr_esp;
            o_effect.far_ret_new_esp       = i_gpr_esp + i_far_ret_disp_adjust + 32'd8;
            o_effect.far_ret_new_esp_valid = 1'b1;
        end
    end

endmodule
