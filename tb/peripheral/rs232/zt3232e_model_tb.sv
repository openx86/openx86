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
//  File        : zt3232e_model_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Verify both channels of the digital RS-232 transceiver
// ============================================================================

`include "tb/peripheral/rs232/zt3232e_model.svh"
module zt3232e_model_tb;

    logic [ 1: 0] ttl_tx, rs232_rx, rs232_tx, ttl_rx;
    logic clk, rst_n;

    zt3232e_model dut (
        .i_ttl_tx   (ttl_tx),
        .i_rs232_rx (rs232_rx),
        .o_rs232_tx (rs232_tx),
        .o_ttl_rx   (ttl_rx),
        .clk        (clk),
        .rst_n      (rst_n)
    );

    initial begin
        clk   = 1'b0;
        rst_n = 1'b1;
        for (int i = 0; i < 4; i++) begin
            ttl_tx   = 2'(i);
            rs232_rx = 2'(3 - i);
            #1;
            if (rs232_tx !== ~ttl_tx || ttl_rx !== ~rs232_rx)
                $fatal(1, "RS-232 level inversion failed");
        end
        $display("PASS zt3232e_model_tb");
        $finish;
    end

endmodule
