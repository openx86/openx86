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
//  File   : exu_misc_aaa.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  AAA miscellaneous execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_src1_data and i_af.
//
//  The output interface includes o_result.
//
//  Continuous assignments include al_in = i_src1_data[ 7: 0]; ah_in =
//  i_src1_data[15: 8]; af_in = i_af; al_nibble_gt9 = (al_in[ 3: 0] > 4'h9).
// ============================================================================

`include "exu_common.h.sv"

module exu_misc_aaa (
    input  logic        [31: 0] i_src1_data,
    input  logic                i_af,
    output exu_result_t         o_result
);

    logic [ 7: 0] al_in;
    logic [ 7: 0] ah_in;
    logic [ 7: 0] al_adj;
    logic         af_in;
    logic         al_nibble_gt9;

    assign al_in         = i_src1_data[ 7: 0];
    assign ah_in         = i_src1_data[15: 8];
    assign af_in         = i_af;
    assign al_nibble_gt9 = (al_in[ 3: 0] > 4'h9);

    always_comb begin
        o_result = '0;
        al_adj   = al_in;
        if (al_nibble_gt9 | af_in) begin
            al_adj          = al_in + 8'h06;
            o_result.result = {16'h0, ah_in + 8'h01, {4'h0, al_adj[ 3: 0]}};
            o_result.af     = 1'b1;
            o_result.cf     = 1'b1;
        end else begin
            o_result.result = {16'h0, ah_in, {4'h0, al_in[ 3: 0]}};
        end
    end

endmodule
