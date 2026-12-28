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
//  File   : exu_mmx_movd.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  MOVD MMX move.
// ----------------------------------------------------------------------------
//  Description:
//  A 32-bit value moved into an MMX register occupies the low half and clears
//  the upper half. In the reverse direction only the low 32 bits are
//  transferred. The store and memory controls select the appropriate data
//  path.
//
//  Intel Intrinsics Guide reference: _mm_cvtsi32_si64 (MOVD).
// ============================================================================

module exu_mmx_movd (
    input  logic         i_store,
    input  logic         i_mem_access,
    input  logic [63: 0] i_mem_data,
    input  logic [63: 0] i_reg_data,
    input  logic [31: 0] i_gpr_data,
    input  logic [63: 0] i_store_data,
    output logic         o_rf_we,
    output logic [63: 0] o_rf_data,
    output logic [31: 0] o_gpr_data
);

    always_comb begin
        o_rf_we    = !i_store;
        o_rf_data  = 64'd0;
        o_gpr_data = i_store_data[31: 0];
        if (!i_store) begin
            if (i_mem_access)
                o_rf_data = {32'd0, i_mem_data[31: 0]};
            else
                o_rf_data = {32'd0, i_gpr_data};
        end
    end

endmodule
