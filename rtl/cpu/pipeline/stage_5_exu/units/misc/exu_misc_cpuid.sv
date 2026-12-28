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
//  File   : exu_misc_cpuid.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  CPUID miscellaneous execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cpuid_eax.
//
//  The output interface includes o_result.
// ============================================================================

`include "exu_common.h.sv"

module exu_misc_cpuid (
    input  logic        [31: 0] i_cpuid_eax,
    output exu_result_t         o_result
);

    always_comb begin
        o_result        = '0;
        o_result.result = i_cpuid_eax;
    end

endmodule
