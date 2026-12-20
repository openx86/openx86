// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : exu_x87_load_store.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : x87 memory load/store helpers (80-bit extended)
// ----------------------------------------------------------------------------
//  Module Overview:
//  x87 memory access helper converting between IEEE-754 real formats and
//  internal 80-bit extended-precision register values.
// ============================================================================

module exu_x87_load_store (
    input  logic         i_load,
    input  logic         i_store,
    input  logic         i_real64,
    input  logic [31: 0] i_mem_data,
    input  logic [79: 0] i_st_val,
    output logic [79: 0] o_st_val,
    output logic [31: 0] o_mem_data,
    output logic         o_mem_write_enable
);

    logic [79: 0] load_ext;

    assign load_ext[79]    = i_mem_data[31];
    assign load_ext[78: 64] = 15'd16383;
    assign load_ext[63: 32] = 32'h0;
    assign load_ext[31: 0]  = i_mem_data;

    assign o_st_val           = i_load ? load_ext : i_st_val;
    assign o_mem_data         = i_store ? i_st_val[31: 0] : 32'd0;
    assign o_mem_write_enable = i_store;

endmodule
