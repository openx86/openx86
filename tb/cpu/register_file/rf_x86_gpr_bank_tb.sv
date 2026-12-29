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
//  File       : rf_x86_gpr_bank_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:11 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify indexed x86 GPR write lanes and aliases.
// ----------------------------------------------------------------------------
//  Description:
//  Writes all registers, checks word and byte lane updates and priority.
// ============================================================================

`timescale 1ns/1ps

module rf_x86_gpr_bank_tb;
    logic                     clk;
    logic                     rst_n;
    logic [7: 0]              enable_dword;
    logic [7: 0][31: 0]       data_dword;
    logic [7: 0]              enable_word;
    logic [7: 0][15: 0]       data_word;
    logic [3: 0]              enable_low;
    logic [3: 0][ 7: 0]       data_low;
    logic [3: 0]              enable_high;
    logic [3: 0][ 7: 0]       data_high;
    logic [7: 0][31: 0]       read_data;

    rf_x86_gpr_bank dut (
        .i_write_enable_dword (enable_dword),
        .i_write_data_dword   (data_dword),
        .i_write_enable_word  (enable_word),
        .i_write_data_word    (data_word),
        .i_write_enable_low   (enable_low),
        .i_write_data_low     (data_low),
        .i_write_enable_high  (enable_high),
        .i_write_data_high    (data_high),
        .o_data               (read_data),
        .clk                  (clk),
        .rst_n                (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        rst_n        = 1'b0;
        enable_dword = '0;
        data_dword   = '0;
        enable_word  = '0;
        data_word    = '0;
        enable_low   = '0;
        data_low     = '0;
        enable_high  = '0;
        data_high    = '0;
        repeat (2) @(negedge clk);
        if (read_data !== '0)
            $fatal(1, "FAIL: GPR reset");
        rst_n = 1'b1;
        for (int i = 0; i < 8; i++) begin
            data_dword[i] = 32'h1234_0000 + 32'(i);
            data_word[i]  = 16'hA500 + 16'(i);
        end
        enable_dword = '1;
        enable_word  = '1;
        enable_low   = '1;
        enable_high  = '1;
        @(negedge clk);
        if (read_data !== data_dword)
            $fatal(1, "FAIL: dword write priority or register order");
        enable_dword = '0;
        @(negedge clk);
        for (int i = 0; i < 8; i++)
            if (read_data[i] !== {16'h1234, data_word[i]})
                $fatal(1, "FAIL: word write register %0d", i);
        enable_word = '0;
        data_low    = {8'h44, 8'h33, 8'h22, 8'h11};
        data_high   = {8'h88, 8'h77, 8'h66, 8'h55};
        @(negedge clk);
        for (int i = 0; i < 4; i++)
            if (read_data[i] !== {16'h1234, 8'hA5, data_low[i]})
                $fatal(1, "FAIL: low byte write priority register %0d", i);
        enable_low = '0;
        @(negedge clk);
        for (int i = 0; i < 4; i++)
            if (read_data[i] !== {16'h1234, data_high[i], data_low[i]})
                $fatal(1, "FAIL: high byte write register %0d", i);
        for (int i = 4; i < 8; i++)
            if (read_data[i] !== {16'h1234, data_word[i]})
                $fatal(1, "FAIL: byte write changed pointer/index register");
        $display("rf_x86_gpr_bank_tb PASS");
        $finish;
    end
endmodule
