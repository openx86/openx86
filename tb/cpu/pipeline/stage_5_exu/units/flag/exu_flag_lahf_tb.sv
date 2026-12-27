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
//  File        : exu_flag_lahf_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_flag_lahf test
// ============================================================================

module exu_flag_lahf_tb;

    logic i_cf;
    logic i_pf;
    logic i_af;
    logic i_zf;
    logic i_sf;
    logic [31: 0] o_result;

    exu_flag_lahf u_dut (
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_af     (i_af),
        .i_zf     (i_zf),
        .i_sf     (i_sf),
        .o_result (o_result)
    );

    initial begin
        i_cf = 1'b1;
        i_pf = 1'b0;
        i_af = 1'b1;
        i_zf = 1'b1;
        i_sf = 1'b0;
        #1;
        if (o_result != 32'h0000_5300) $fatal(1, "LAHF mismatch");
        $display("PASS exu_flag_lahf_tb");
        $finish;
    end

endmodule
