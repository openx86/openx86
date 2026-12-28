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
//  File   : exu_sys_mov_seg.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MOV_SEG system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_agu_addr, i_immediate, i_mem_access,
//  i_misc_load_pending_r, i_src2_data and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_mov_seg (
    input  logic                    [31: 0] i_agu_addr,
    input  logic                    [31: 0] i_immediate,
    input  logic                            i_mem_access,
    input  logic                            i_misc_load_pending_r,
    input  logic                    [31: 0] i_src2_data,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect                       = '0;
        o_effect.new_zf                = i_zf;
        o_effect.seg_load_target_index = i_immediate[10: 8];
        if (i_mem_access) begin
            if (~i_misc_load_pending_r) begin
                o_effect.mem_address      = i_agu_addr;
                o_effect.mem_valid        = 1'b1;
                o_effect.mem_write_enable = 1'b0;
            end
        end else begin
            o_effect.seg_load_valid        = 1'b1;
            o_effect.seg_load_op_type      = 2'b00;
            o_effect.seg_load_selector     = i_src2_data[15: 0];
            o_effect.mov_seg_real_enable   = 1'b1;
            o_effect.mov_seg_real_index    = i_immediate[10: 8];
            o_effect.mov_seg_real_selector = i_src2_data[15: 0];
        end
    end

endmodule
