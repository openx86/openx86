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
//  File        : exu_cmpxchg8b_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_cmpxchg8b test
// ============================================================================

module exu_cmpxchg8b_tb;
    logic [63: 0] accumulator, source_data, memory_data, store_data;
    logic equal;

    exu_cmpxchg8b u_dut (
        .i_accumulator (accumulator),
        .i_source      (source_data),
        .i_memory      (memory_data),
        .o_equal       (equal),
        .o_store_data  (store_data)
    );

    initial begin
        accumulator = 64'h1234_5678_9abc_def0;
        source_data = 64'hfedc_ba98_7654_3210;
        memory_data = accumulator;
        #1;
        if (!equal || store_data !== source_data) $fatal(1, "Equal case mismatch");
        memory_data = accumulator ^ 64'h0000_0001_0000_0000;
        #1;
        if (equal || store_data !== memory_data) $fatal(1, "Unequal case mismatch");
        $display("PASS exu_cmpxchg8b_tb");
        $finish;
    end
endmodule
