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
//  File        : parallel_nor_flash_model_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : NOR boot sector geometry and CFI regression
// ============================================================================

`include "tb/peripheral/flash/parallel_nor_flash_model.svh"
module parallel_nor_flash_model_tb;

    logic [22: 0] addr;
    logic [ 7: 0] data_in, bottom_data, top_data;
    logic ce_n, oe_n, we_n, rst_n;

    parallel_nor_flash_model #(
        .P_BOOT_LAYOUT (1)
    ) bottom (
        .i_addr       (addr),
        .i_data       (data_in),
        .i_drive      (1'b1),
        .i_ce_n       (ce_n),
        .i_oe_n       (oe_n),
        .i_we_n       (we_n),
        .i_rst_n      (rst_n),
        .i_force_busy (1'b0),
        .o_data       (bottom_data),
        .o_ready      ()
    );

    parallel_nor_flash_model #(
        .P_BOOT_LAYOUT (2)
    ) top (
        .i_addr       (addr),
        .i_data       (data_in),
        .i_drive      (1'b1),
        .i_ce_n       (ce_n),
        .i_oe_n       (oe_n),
        .i_we_n       (we_n),
        .i_rst_n      (rst_n),
        .i_force_busy (1'b0),
        .o_data       (top_data),
        .o_ready      ()
    );

    task automatic write_byte(input logic [22: 0] a, input logic [7: 0] d);
        addr    = a;
        data_in = d;
        #1;
        we_n = 1'b0;
        #1;
        we_n = 1'b1;
        #1;
    endtask

    task automatic erase_sector(input logic [22: 0] a);
        write_byte(23'h000aaa, 8'haa);
        write_byte(23'h000555, 8'h55);
        write_byte(23'h000aaa, 8'h80);
        write_byte(23'h000aaa, 8'haa);
        write_byte(23'h000555, 8'h55);
        write_byte(a, 8'h30);
    endtask

    initial begin
        addr    = 23'h0;
        data_in = 8'h0;
        ce_n    = 1'b0;
        oe_n    = 1'b1;
        we_n    = 1'b1;
        rst_n   = 1'b0;
        #2;
        rst_n = 1'b1;
        bottom.mem[23'h001fff] = 8'h00;
        bottom.mem[23'h002000] = 8'h12;
        top.mem[23'h7f1fff]    = 8'h00;
        top.mem[23'h7f2000]    = 8'h34;
        erase_sector(23'h001fff);
        if (bottom.mem[23'h001fff] !== 8'hff || bottom.mem[23'h002000] !== 8'h12)
            $fatal(1, "Bottom boot sector crossed boundary");
        erase_sector(23'h7f1fff);
        if (top.mem[23'h7f1fff] !== 8'hff || top.mem[23'h7f2000] !== 8'h34)
            $fatal(1, "Top boot sector crossed boundary");
        write_byte(23'h0000aa, 8'h98);
        addr = 23'h000058;
        oe_n = 1'b0;
        #1;
        if (bottom_data !== 8'h02 || top_data !== 8'h02)
            $fatal(1, "CFI region count failed");
        addr = 23'h00005a;
        #1;
        if (bottom_data !== 8'h07 || top_data !== 8'h7e)
            $fatal(1, "CFI first region failed");
        addr = 23'h00005e;
        #1;
        if (bottom_data !== 8'h20 || top_data !== 8'h00)
            $fatal(1, "CFI first region size failed");
        addr = 23'h000062;
        #1;
        if (bottom_data !== 8'h7e || top_data !== 8'h07)
            $fatal(1, "CFI second region count failed");
        addr = 23'h000066;
        #1;
        if (bottom_data !== 8'h00 || top_data !== 8'h20)
            $fatal(1, "CFI second region size failed");
        $display("PASS parallel_nor_flash_model_tb");
        $finish;
    end

endmodule
