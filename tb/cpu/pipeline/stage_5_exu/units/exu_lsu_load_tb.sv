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
//  File        : exu_lsu_load_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_lsu_load test
// ============================================================================

module exu_lsu_load_tb;
    logic [31: 0] base, displacement, address;
    logic valid, write_enable;
    logic pending, complete;

    exu_lsu_load u_dut (
        .i_base         (base),
        .i_displacement (displacement),
        .i_pending      (pending),
        .i_complete     (complete),
        .o_address      (address),
        .o_valid        (valid),
        .o_write        (write_enable)
    );

    initial begin
        base = 32'hffff_fff0;
        displacement = 32'h0000_0020;
        pending = 1'b0;
        complete = 1'b0;
        #1;
        if (address !== 32'h10 || !valid || write_enable) $fatal(1, "Load mismatch");
        pending = 1'b1;
        #1;
        if (valid) $fatal(1, "Pending load mismatch");
        pending = 1'b0;
        complete = 1'b1;
        #1;
        if (valid) $fatal(1, "Complete load mismatch");
        $display("PASS exu_lsu_load_tb");
        $finish;
    end
endmodule
