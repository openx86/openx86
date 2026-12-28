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
//  File   : exu_misc_aad.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  AAD miscellaneous execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data.
//
//  The output interface includes o_result.
//
//  Continuous assignments include al_in = i_src1_data[ 7: 0]; ah_in =
//  i_src1_data[15: 8].
// ============================================================================

`include "exu_common.h.sv"

module exu_misc_aad (
    input  logic        [31: 0] i_src1_data,
    output exu_result_t         o_result
);

    logic [ 7: 0] al_in;
    logic [ 7: 0] ah_in;
    logic [ 7: 0] al_adj;

    assign al_in         = i_src1_data[ 7: 0];
    assign ah_in         = i_src1_data[15: 8];

    always_comb begin
        o_result = '0;
        al_adj   = al_in;
        // AL := AH*10 + AL; AH := 0
        al_adj          = (ah_in * 8'd10) + al_in;
        o_result.result = {24'h0, al_adj};
        o_result.sf     = al_adj[7];
        o_result.zf     = (al_adj == 8'h00);
    end

endmodule
