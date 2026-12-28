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
//  File   : exu_lsu_load.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  LOAD memory request.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_base, i_displacement, i_pending and
//  i_complete.
//
//  The output interface includes o_address, o_valid and o_write.
//
//  Continuous assignments include o_address = i_base + i_displacement; o_valid
//  = !i_pending && !i_complete; o_write = 1'b0.
//
//  Interface control equations include o_valid = !i_pending && !i_complete.
// ============================================================================

module exu_lsu_load (
    input  logic [31: 0] i_base,
    input  logic [31: 0] i_displacement,
    input  logic         i_pending,
    input  logic         i_complete,
    output logic [31: 0] o_address,
    output logic         o_valid,
    output logic         o_write
);

    assign o_address = i_base + i_displacement;
    assign o_valid   = !i_pending && !i_complete;
    assign o_write   = 1'b0;
endmodule
