// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : rf_register_checks.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Shared self-checks for register storage and read views.
// ============================================================================

    task automatic tick;
        #2 clk = 1'b1;
        #2 clk = 1'b0;
    endtask

    task automatic check_value(input logic [LP_WIDTH-1: 0] expected);
        #1;
        if (read_data !== expected)
            $fatal(1, "FAIL %m got=%h expected=%h", read_data, expected);
        check_views(expected);
    endtask

    initial begin
        clk          = 1'b0;
        rst_n        = 1'b1;
        write_enable = 1'b0;
        write_data   = '0;
        #1 rst_n = 1'b0;
        check_value(LP_RESET);
        tick();
        rst_n = 1'b1;
        for (int bit_index = 0; bit_index < LP_WIDTH; bit_index++) begin
            write_enable = 1'b1;
            write_data   = LP_WIDTH'(1) << bit_index;
            tick();
            check_value(write_data);
            write_enable = 1'b0;
            write_data   = ~write_data;
            tick();
            check_value(~write_data);
            write_enable = 1'b1;
            tick();
            check_value(write_data);
        end
        write_enable = 1'b0;
        #1 rst_n = 1'b0;
        check_value(LP_RESET);
        tick();
        rst_n = 1'b1;
        test_partial();
        $display("%m PASS");
        $finish;
    end
