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
//  File        : exu_unit_vectors.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Deterministic execution unit test vectors
// ============================================================================


`ifndef EXU_UNIT_VECTORS_SVH
`define EXU_UNIT_VECTORS_SVH
function automatic logic [31: 0] exu_tb_word(input int index, input int salt);
    logic [31: 0] x;
    case ((index + salt) % 16)
        0: return 32'h0000_0000;
        1: return 32'h0000_0001;
        2: return 32'hffff_ffff;
        3: return 32'h8000_0000;
        4: return 32'h7fff_ffff;
        5: return 32'h0000_0080;
        6: return 32'h0000_8000;
        7: return 32'hffff_0001;
        default: begin
            x = 32'(index) * 32'h9e37_79b9 + 32'(salt) * 32'h85eb_ca6b;
            x = (x ^ (x >> 16)) * 32'h7feb_352d;
            x = (x ^ (x >> 15)) * 32'h846c_a68b;
            return x ^ (x >> 16);
        end
    endcase
endfunction
function automatic logic exu_tb_condition(input logic [3: 0] cc, input logic [4: 0] f);
    logic value;
    case (cc[3: 1])
        3'd0: value = f[4];
        3'd1: value = f[0];
        3'd2: value = f[3];
        3'd3: value = f[0] | f[3];
        3'd4: value = f[2];
        3'd5: value = f[1];
        3'd6: value = f[2] ^ f[4];
        default: value = f[3] | (f[2] ^ f[4]);
    endcase
    return value ^ cc[0];
endfunction
`endif
