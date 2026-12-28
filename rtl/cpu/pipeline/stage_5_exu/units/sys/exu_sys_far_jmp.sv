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
//  File   : exu_sys_far_jmp.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  FAR_JMP system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_agu_addr, i_displacement, i_cr0_data,
//  i_immediate, i_mem_access, i_misc_load_pending_r and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_far_jmp (
    input  logic                    [31: 0] i_agu_addr,
    input  logic                    [31: 0] i_displacement,
    input  logic                    [31: 0] i_cr0_data,
    input  logic                    [31: 0] i_immediate,
    input  logic                            i_mem_access,
    input  logic                            i_misc_load_pending_r,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect                  = '0;
        o_effect.new_zf           = i_zf;
        o_effect.seg_load_op_type = 2'b01;
        if (i_mem_access) begin
            if (~i_misc_load_pending_r) begin
                o_effect.mem_address      = i_agu_addr;
                o_effect.mem_valid        = 1'b1;
                o_effect.mem_write_enable = 1'b0;
            end
        end else begin
            o_effect.seg_load_valid        = 1'b1;
            o_effect.seg_load_far_offset   = i_displacement;
            o_effect.seg_load_far_selector = i_immediate[23: 8];
            // Real-mode far JMP writes CS:EIP here. After PE=1 the
            // segment_load_unit owns CS+EIP (descriptor load).
            if (~i_cr0_data[0]) begin
                o_effect.mov_seg_real_enable   = 1'b1;
                o_effect.mov_seg_real_index    = `sreg_index_CS;
                o_effect.mov_seg_real_selector = i_immediate[23: 8];
                o_effect.write_ip              = 1'b1;
                o_effect.ip_data               = i_displacement;
            end
        end
    end

endmodule
