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
//  File        : exu_mmx_movd_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Self-checking exu_mmx_movd test
// ============================================================================

module exu_mmx_movd_tb;

    logic i_store;
    logic i_mem_access;
    logic [63: 0] i_mem_data;
    logic [63: 0] i_reg_data;
    logic [31: 0] i_gpr_data;
    logic [63: 0] i_store_data;
    logic o_rf_we;
    logic [63: 0] o_rf_data;
    logic [31: 0] o_gpr_data;

    exu_mmx_movd u_dut (
        .i_store      (i_store),
        .i_mem_access (i_mem_access),
        .i_mem_data   (i_mem_data),
        .i_reg_data   (i_reg_data),
        .i_gpr_data   (i_gpr_data),
        .i_store_data (i_store_data),
        .o_rf_we      (o_rf_we),
        .o_rf_data    (o_rf_data),
        .o_gpr_data   (o_gpr_data)
    );

    initial begin
        i_store = 1'b0;
        i_mem_access = 1'b0;
        i_mem_data = 64'h1234_5678_9abc_def0;
        i_reg_data = 64'hfedc_ba98_7654_3210;
        i_gpr_data = 32'h1122_3344;
        i_store_data = 64'h9988_7766_5544_3322;
        #1;
        if (!o_rf_we || o_rf_data != {32'd0, i_gpr_data}) $fatal(1, "Move mismatch");
        i_store = 1'b1;
        #1;
        if (o_rf_we != 1'b0 || o_gpr_data != i_store_data[31: 0]) $fatal(1, "Store mismatch");
        $display("PASS exu_mmx_movd_tb");
        $finish;
    end

endmodule
