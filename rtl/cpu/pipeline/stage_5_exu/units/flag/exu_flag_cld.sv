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
//  File   : exu_flag_cld.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  CLD flag execution unit.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cf, i_pf, i_af, i_zf, i_sf and i_of.
//
//  The output interface includes o_result.
// ============================================================================

`include "exu_common.h.sv"

module exu_flag_cld (
    input  logic         i_cf,
    input  logic         i_pf,
    input  logic         i_af,
    input  logic         i_zf,
    input  logic         i_sf,
    input  logic         i_of,
    output exu_result_t  o_result
);

    always_comb begin
        o_result            = '0;
        o_result.cf         = i_cf;
        o_result.pf         = i_pf;
        o_result.af         = i_af;
        o_result.zf         = i_zf;
        o_result.sf         = i_sf;
        o_result.of         = i_of;
        o_result.result[10] = 1'b0;
    end

endmodule
