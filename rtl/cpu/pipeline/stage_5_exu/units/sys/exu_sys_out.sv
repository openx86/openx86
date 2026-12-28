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
//  File   : exu_sys_out.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  OUT system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_immediate, i_load_pending_r,
//  i_mem_op_complete_eff, i_src1_data, i_src2_data and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_out (
    input  logic                    [31: 0] i_immediate,
    input  logic                            i_load_pending_r,
    input  logic                            i_mem_op_complete_eff,
    input  logic                    [31: 0] i_src1_data,
    input  logic                    [31: 0] i_src2_data,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect                = '0;
        o_effect.new_zf         = i_zf;
        o_effect.data_io_access = 1'b1;
        o_effect.mem_address    = i_immediate[31] ?
                           {16'h0, i_src1_data[15: 0]} :
                           {24'h0, i_immediate[15: 8]};
        o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
        o_effect.mem_write_enable = 1'b1;
        o_effect.mem_write_data   = i_src2_data;
    end

endmodule
