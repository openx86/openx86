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
//  File   : exu_sys_mov_from_cr.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MOV_FROM_CR system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cr0_data, i_cr2_data, i_cr3_data,
//  i_cr4_data, i_eee and i_zf.
//
//  The output interface includes o_effect.
//
//  Selection logic uses case decoding on i_eee[2: 0].
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_mov_from_cr (
    input  logic                    [31: 0] i_cr0_data,
    input  logic                    [31: 0] i_cr2_data,
    input  logic                    [31: 0] i_cr3_data,
    input  logic                    [31: 0] i_cr4_data,
    input  logic                    [2: 0]  i_eee,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        unique case (i_eee[2: 0])
            3'd0: o_effect.tmp_result = i_cr0_data;
            3'd2: o_effect.tmp_result = i_cr2_data;
            3'd3: o_effect.tmp_result = i_cr3_data;
            3'd4: o_effect.tmp_result = i_cr4_data;
            default: o_effect.tmp_result = 32'h0;
        endcase
        o_effect.write_gpr  = 1'b1;
    end

endmodule
