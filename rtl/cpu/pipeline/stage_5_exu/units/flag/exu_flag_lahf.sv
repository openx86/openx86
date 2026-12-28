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
//  File   : exu_flag_lahf.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Load status flags into AH.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cf, i_pf, i_af, i_zf and i_sf.
//
//  The output interface includes o_result.
//
//  Continuous assignments include o_result = {16'd0, i_sf, i_zf, 1'b0, i_af,
//  1'b0, i_pf, 1'b1, i_cf, 8'd0}.
// ============================================================================

module exu_flag_lahf (
    input  logic         i_cf,
    input  logic         i_pf,
    input  logic         i_af,
    input  logic         i_zf,
    input  logic         i_sf,
    output logic [31: 0] o_result
);

    assign o_result = {16'd0, i_sf, i_zf, 1'b0, i_af, 1'b0, i_pf, 1'b1, i_cf, 8'd0};

endmodule
