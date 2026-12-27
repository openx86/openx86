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
//  File        : exu_string_ins_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking INS string request test
// ============================================================================

`include "exu_string_req.h.sv"

module exu_string_ins_tb;

    logic i_hold;
    logic i_phase;
    logic i_suppress;
    logic i_done;
    logic [31: 0] i_di;
    logic [15: 0] i_port;
    logic [31: 0] i_data;
    logic [31: 0] i_src1;
    exu_string_req_t req;

    exu_string_ins u_dut (
        .i_hold     (i_hold),
        .i_phase    (i_phase),
        .i_suppress (i_suppress),
        .i_done     (i_done),
        .i_di       (i_di),
        .i_port     (i_port),
        .i_data     (i_data),
        .i_src1     (i_src1),
        .o_req      (req)
    );

    initial begin
        i_hold = '0;
        i_phase = '0;
        i_suppress = '0;
        i_done = '0;
        i_di = '0;
        i_port = '0;
        i_data = '0;
        i_src1 = '0;
        i_di = 32'd30;
        i_port = 16'd40;
        i_data = 32'd50;
        i_src1 = 32'd60;
        #1;
        if (!req.valid) $fatal(1, "Issue mismatch");
        if (req.address != 32'd60) $fatal(1, "Issue address mismatch");
        i_suppress = 1'b1;
        #1;
        if (req.valid) $fatal(1, "Suppression mismatch");
        i_hold = 1'b1;
        #1;
        if (!req.valid) $fatal(1, "Hold mismatch");
        i_phase = 1'b1;
        #1;
        if (req.address != 32'd30) $fatal(1, "Phase address mismatch");
        i_done = 1'b1;
        #1;
        if (req.valid) $fatal(1, "Completion mismatch");
        $display("PASS exu_string_ins_tb");
        $finish;
    end

endmodule
