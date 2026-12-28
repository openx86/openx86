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
//  File   : exu_sys_rdpmc.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  RDPMC system execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  RDPMC reads a selected performance counter. This unit forwards the low 32
//  bits of the supplied counter value and reports a general protection
//  exception on an access fault.
//
//  Intel Intrinsics Guide reference: _rdpmc (RDPMC).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_misc_system_effect.h.sv"

module exu_sys_rdpmc (
    input  logic                    [63: 0] i_pmc_data,
    input  logic                            i_rdpmc_access_fault,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);

    always_comb begin
        o_effect              = '0;
        o_effect.new_zf       = i_zf;
        o_effect.tmp_result   = i_pmc_data[31: 0];
        o_effect.write_gpr    = !i_rdpmc_access_fault;
        o_effect.exc_gp_valid = i_rdpmc_access_fault;
    end

endmodule
