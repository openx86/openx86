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
//  File        : exu_x87_load_store_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : x87 memory conversion boundary tests
// ============================================================================

`timescale 1ns/1ns
module exu_x87_load_store_tb;
    logic load_en;
    logic store_en;
    logic integer_mode;
    logic word_mode;
    logic [1: 0] rc;
    logic [31: 0] mem_data;
    logic [79: 0] st_val;
    logic [79: 0] st_out;
    logic [31: 0] mem_out;
    logic mem_we;

    exu_x87_load_store dut (
        .i_load            (load_en),
        .i_store           (store_en),
        .i_real64          (1'b0),
        .i_integer         (integer_mode),
        .i_int16           (word_mode),
        .i_round_mode      (rc),
        .i_mem_data        (mem_data),
        .i_st_val          (st_val),
        .o_st_val          (st_out),
        .o_mem_data        (mem_out),
        .o_mem_write_enable (mem_we)
    );

    initial begin
        load_en = 1'b1;
        store_en = 1'b0;
        integer_mode = 1'b0;
        word_mode = 1'b0;
        rc = 2'b00;
        st_val = 80'd0;
        mem_data = 32'h0000_0001;
        #1;
        if (st_out !== 80'h3f6a_8000_0000_0000_0000)
            $fatal(1, "FAIL FLD minimum subnormal result=%h", st_out);
        load_en = 1'b0;
        store_en = 1'b1;
        st_val = 80'h3f6a_8000_0000_0000_0000;
        #1;
        if (!mem_we || mem_out !== 32'h0000_0001)
            $fatal(1, "FAIL FST minimum subnormal result=%h", mem_out);
        integer_mode = 1'b1;
        st_val = 80'hc000_e000_0000_0000_0000;
        for (int mode = 0; mode < 4; mode++) begin
            rc = 2'(mode);
            #1;
            if (!mem_we || mem_out !== ((mode == 0 || mode == 1) ? 32'hffff_fffc : 32'hffff_fffd))
                $fatal(1, "FAIL FIST negative rounding rc=%0d result=%h", mode, mem_out);
        end
        word_mode = 1'b1;
        st_val = 80'h400e_8000_0000_0000_0000;
        #1;
        if (mem_out !== 32'h0000_8000)
            $fatal(1, "FAIL FIST word overflow result=%h", mem_out);
        $display("PASS exu_x87_load_store_tb");
        $finish;
    end
endmodule
