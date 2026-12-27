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
//  File        : exu_x87_fcmov_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_x87_fcmov test
// ============================================================================

module exu_x87_fcmov_tb;

    logic [10: 0] i_opcode;
    logic i_cf;
    logic i_pf;
    logic i_zf;
    logic o_move;

    exu_x87_fcmov u_dut (
        .i_opcode (i_opcode),
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_zf     (i_zf),
        .o_move   (o_move)
    );

    initial begin
        i_cf = 1'b1;
        i_pf = 1'b0;
        i_zf = 1'b0;
        i_opcode = 11'h200;
        #1;
        if (!o_move) $fatal(1, "Condition mismatch");
        i_opcode = 11'h300;
        #1;
        if (o_move) $fatal(1, "Inverse condition mismatch");
        $display("PASS exu_x87_fcmov_tb");
        $finish;
    end

endmodule
