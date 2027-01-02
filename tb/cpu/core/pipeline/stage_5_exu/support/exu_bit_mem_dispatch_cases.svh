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
//  File        : exu_bit_mem_dispatch_cases.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_bit_mem_dispatch test
// ============================================================================

`include "openx86_defs.h.sv"
`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"

module exu_bit_mem_dispatch_cases (output logic done);
    initial done = 1'b0;
    logic [ 5: 0] opcode;
    logic [31: 0] operand, result;
    logic [ 4: 0] index;
    logic cf;

    exu_bit_mem_dispatch_test_adapter u_dut (
        .i_opcode  (opcode),
        .i_operand (operand),
        .i_index   (index),
        .o_result  (result),
        .o_cf      (cf)
    );

    initial begin
        for (int n = 0; n < 32; n++) begin
            logic [31: 0] mask;
            index = n[4: 0];
            operand = 32'h55aa_55aa;
            mask = 32'd1 << index;
            opcode = `UOP_BT;
            #1;
            if (result !== operand || cf !== operand[index]) $fatal(1, "BT mismatch");
            opcode = `UOP_BTS;
            #1;
            if (result !== (operand | mask)) $fatal(1, "BTS mismatch");
            opcode = `UOP_BTR;
            #1;
            if (result !== (operand & ~mask)) $fatal(1, "BTR mismatch");
            opcode = `UOP_BTC;
            #1;
            if (result !== (operand ^ mask)) $fatal(1, "BTC mismatch");
        end
        $display("PASS exu_bit_mem_dispatch_tb");
        done = 1'b1;
    end
endmodule
