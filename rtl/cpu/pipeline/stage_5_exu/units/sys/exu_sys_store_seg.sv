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
//  File   : exu_sys_store_seg.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  STORE_SEG system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_agu_addr, i_load_pending_r, i_mem_access,
//  i_mem_op_complete_eff, i_segment_word and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_store_seg (
    input  logic                    [31: 0] i_agu_addr,
    input  logic                            i_load_pending_r,
    input  logic                            i_mem_access,
    input  logic                            i_mem_op_complete_eff,
    input  logic                    [31: 0] i_segment_word,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        // 8C: store Sreg selector to r/m
        o_effect.mem_write_data = i_segment_word;
        if (i_mem_access) begin
            o_effect.mem_address      = i_agu_addr;
            o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
            o_effect.mem_write_enable = 1'b1;
        end else begin
            o_effect.tmp_result = o_effect.mem_write_data;
            o_effect.write_gpr  = 1'b1;
        end
    end

endmodule
