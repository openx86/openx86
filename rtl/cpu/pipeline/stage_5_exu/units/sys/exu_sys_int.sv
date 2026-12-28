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
//  File   : exu_sys_int.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  INT system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_displacement, i_has_disp, i_eip, i_of,
//  i_immediate and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_int (
    input  logic                    [31: 0] i_displacement,
    input  logic                            i_has_disp,
    input  logic                    [31: 0] i_eip,
    input  logic                            i_of,
    input  logic                    [31: 0] i_immediate,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect                     = '0;
        o_effect.new_zf              = i_zf;
        o_effect.software_int_valid  = !i_immediate[31] || i_of;
        o_effect.software_int_vector = i_immediate[15: 8];
        // Return EIP from decode (insn_eip+len); fall back to i_eip
        o_effect.software_int_eip    = i_has_disp ? i_displacement : i_eip;
    end

endmodule
