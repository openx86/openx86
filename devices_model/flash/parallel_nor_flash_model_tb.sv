// ============================================================================
//  Copyright (c) 2026 OpenX86
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//
// ----------------------------------------------------------------------------
//  File       : parallel_nor_flash_model_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:44 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for the parallel NOR flash model checking
//  boot-sector layout, CFI geometry queries and address decoding.
// ----------------------------------------------------------------------------
//  Description:
//  NOR boot sector geometry and CFI regression
// ============================================================================

`include "devices_model/flash/parallel_nor_flash_model.svh"
module parallel_nor_flash_model_tb;

    logic [22: 0] addr;
    logic [ 7: 0] data_in, bottom_data, top_data;
    logic ce_n, oe_n, we_n, rst_n, wp_n;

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
        .i_wp_n       (wp_n),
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
        .i_wp_n       (wp_n),
        .i_force_busy (1'b0),
        .o_data       (top_data),
        .o_ready      ()
    );

    task automatic write_byte(input logic [22: 0] a, input logic [7: 0] d);
        addr    = a;
        data_in = d;
        #40;
        we_n = 1'b0;
        #40;
        we_n = 1'b1;
        #40;
    endtask

    task automatic erase_sector(input logic [22: 0] a);
        write_byte(23'h000aaa, 8'haa);
        write_byte(23'h000555, 8'h55);
        write_byte(23'h000aaa, 8'h80);
        write_byte(23'h000aaa, 8'haa);
        write_byte(23'h000555, 8'h55);
        write_byte(a, 8'h30);
    endtask

    task automatic write_byte_ce(input logic [22: 0] a, input logic [ 7: 0] d);
        ce_n = 1'b1;
        addr = a;
        data_in = d;
        we_n = 1'b0;
        #50 ce_n = 1'b0;
        #50 ce_n = 1'b1;
        #50 we_n = 1'b1;
        #50 ce_n = 1'b0;
    endtask

    task automatic program_byte(input logic [22: 0] a, input logic [ 7: 0] d);
        write_byte(23'h000aaa, 8'haa);
        write_byte(23'h000555, 8'h55);
        write_byte(23'h000aaa, 8'ha0);
        write_byte(a, d);
    endtask

    initial begin
        addr    = 23'h0;
        data_in = 8'h0;
        ce_n    = 1'b0;
        oe_n    = 1'b1;
        we_n    = 1'b1;
        rst_n   = 1'b0;
        wp_n    = 1'b1;
        #2;
        rst_n = 1'b1;
        if ($test$plusargs("TEST_BAD_WRITE_PULSE")) begin
            #40 we_n = 1'b0;
            #10 we_n = 1'b1;
            #40;
            $fatal(1, "NOR write timing violation was not detected");
        end
        addr = 23'h0000aa;
        data_in = 8'h00;
        #40 we_n = 1'b0;
        #10 data_in = 8'h98;
        #40 we_n = 1'b1;
        #40;
        oe_n = 1'b0;
        addr = 23'h000020;
        #1;
        if (bottom_data !== 8'h51 || top_data !== 8'h51)
            $fatal(1, "NOR command was not latched at the end of the write cycle");
        oe_n = 1'b1;
        write_byte(23'h000000, 8'hf0);
        write_byte_ce(23'h0000aa, 8'h98);
        addr = 23'h000020;
        oe_n = 1'b0;
        #10;
        if (bottom_data !== 8'h51 || top_data !== 8'h51)
            $fatal(1, "NOR CE-controlled write failed");
        oe_n = 1'b1;
        write_byte(23'h000000, 8'hf0);
        wp_n = 1'b0;
        program_byte(23'h000100, 8'h5a);
        program_byte(23'h7fff00, 8'ha5);
        if (bottom.mem[23'h000100] !== 8'hff || top.mem[23'h7fff00] !== 8'hff ||
            top.mem[23'h000100] !== 8'h5a || bottom.mem[23'h7fff00] !== 8'ha5)
            $fatal(1, "NOR hardware write protection mismatch");
        bottom.mem[23'h000100] = 8'h00;
        top.mem[23'h7fff00] = 8'h00;
        erase_sector(23'h000100);
        erase_sector(23'h7fff00);
        if (bottom.mem[23'h000100] !== 8'h00 || top.mem[23'h7fff00] !== 8'h00)
            $fatal(1, "NOR protected sector was erased");
        wp_n = 1'b1;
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
