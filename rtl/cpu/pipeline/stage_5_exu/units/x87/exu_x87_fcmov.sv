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
//  File   : exu_x87_fcmov.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Evaluate the x87 conditional move predicate.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_opcode, i_cf, i_pf and i_zf.
//
//  The output interface includes o_move.
//
//  Selection logic uses case decoding on i_opcode[4: 3].
// ============================================================================

module exu_x87_fcmov (
    input  logic [10: 0] i_opcode,
    input  logic         i_cf,
    input  logic         i_pf,
    input  logic         i_zf,
    output logic         o_move
);

    always_comb begin
        case (i_opcode[4: 3])
            2'b00: o_move = i_cf;
            2'b01: o_move = i_zf;
            2'b10: o_move = i_cf || i_zf;
            default: o_move = i_pf;
        endcase
        if (i_opcode[10: 8] == 3'd3)
            o_move = !o_move;
    end

endmodule
