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
//  File   : exu_sys_xlat.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  XLAT system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_gpr_eax, i_gpr_ebx, i_load_pending_r,
//  i_mem_op_complete_eff and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_xlat (
    input  logic                    [31: 0] i_gpr_eax,
    input  logic                    [31: 0] i_gpr_ebx,
    input  logic                            i_load_pending_r,
    input  logic                            i_mem_op_complete_eff,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        // D7: AL := [DS:BX+AL]
        o_effect.mem_address      = i_gpr_ebx + {24'h0, i_gpr_eax[ 7: 0]};
        o_effect.mem_valid        = ~i_load_pending_r & ~i_mem_op_complete_eff;
        o_effect.mem_write_enable = 1'b0;
    end

endmodule
