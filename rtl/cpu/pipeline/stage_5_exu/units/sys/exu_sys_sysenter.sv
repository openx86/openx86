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
//  File   : exu_sys_sysenter.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  SYSENTER system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_fast_seg_allowed, i_msr_sysenter_eip,
//  i_msr_sysenter_esp and i_zf.
//
//  The output interface includes o_effect.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_sysenter (
    input  logic                            i_fast_seg_allowed,
    input  logic                    [31: 0] i_msr_sysenter_eip,
    input  logic                    [31: 0] i_msr_sysenter_esp,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect        = '0;
        o_effect.new_zf = i_zf;
        if (i_fast_seg_allowed) begin
            o_effect.tmp_result  = i_msr_sysenter_esp;
            o_effect.write_gpr   = 1'b1;
            o_effect.write_ip    = 1'b1;
            o_effect.ip_data     = i_msr_sysenter_eip;
            o_effect.write_flags = 1'b1;
        end else begin
            o_effect.exc_gp_valid = 1'b1;
            o_effect.write_gpr    = 1'b0;
            o_effect.write_ip     = 1'b0;
        end
    end

endmodule
