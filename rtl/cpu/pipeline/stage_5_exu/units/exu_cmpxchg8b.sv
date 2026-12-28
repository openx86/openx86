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
//  File   : exu_cmpxchg8b.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  CMPXCHG8B comparison and store selection.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_accumulator, i_source and i_memory.
//
//  The output interface includes o_equal and o_store_data.
//
//  Continuous assignments include o_equal = i_accumulator == i_memory;
//  o_store_data = o_equal ? i_source : i_memory.
// ============================================================================

module exu_cmpxchg8b (
    input  logic [63: 0] i_accumulator,
    input  logic [63: 0] i_source,
    input  logic [63: 0] i_memory,
    output logic         o_equal,
    output logic [63: 0] o_store_data
);

    assign o_equal      = i_accumulator == i_memory;
    assign o_store_data = o_equal ? i_source : i_memory;
endmodule
