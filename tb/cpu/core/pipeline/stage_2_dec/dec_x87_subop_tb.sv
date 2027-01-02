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
//  File       : dec_x87_subop_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check x87 special encodings and memory attributes
// ----------------------------------------------------------------------------
//  Description:
//  Check x87 special encodings and memory attributes
// ----------------------------------------------------------------------------
// ============================================================================

`timescale 1ns/1ns
`include "openx86_defs.h.sv"

module dec_x87_subop_tb;
    logic [ 3: 0][ 7: 0] instruction;
    logic [ 5: 0]        encoded_subop;
    logic                encoded_mem_access;
    logic                encoded_is_store;
    logic [ 5: 0]        exe_subop;
    logic                mem64;
    logic [ 1: 0]        int_mem;
    logic [10: 0]        opcode;
    logic                mem_access;
    logic                is_store;

    dec_x87_subop u_dut (
        .i_instruction        (instruction),
        .i_encoded_subop      (encoded_subop),
        .i_encoded_mem_access (encoded_mem_access),
        .i_encoded_is_store   (encoded_is_store),
        .o_x87_exe_subop      (exe_subop),
        .o_x87_mem64          (mem64),
        .o_x87_int_mem        (int_mem),
        .o_x87_opcode         (opcode),
        .o_x87_mem_access     (mem_access),
        .o_x87_is_store       (is_store)
    );

    task automatic check_decode(
        input  logic [7: 0] first_byte,
        input  logic [7: 0] second_byte,
        input  logic [5: 0] expected_subop,
        input  logic        expected_mem64,
        input  logic [1: 0] expected_int_mem,
        input  logic        expected_mem_access,
        input  logic        expected_store
    );
        instruction = {16'h0000, second_byte, first_byte};
        #1;
        if ({exe_subop, mem64, int_mem, mem_access, is_store} !==
            {expected_subop, expected_mem64, expected_int_mem, expected_mem_access, expected_store} ||
            opcode !== {first_byte[2: 0], second_byte}) begin
            $fatal(1, "x87 decode mismatch for %h %h: subop=%h mem64=%b int=%b access=%b store=%b",
                   first_byte, second_byte, exe_subop, mem64, int_mem, mem_access, is_store);
        end
    endtask

    initial begin
        instruction        = '0;
        encoded_subop      = `EXE_X87_NOP;
        encoded_mem_access = 1'b0;
        encoded_is_store   = 1'b0;
        check_decode(8'hD9, 8'hE0, `EXE_X87_FCHS,   1'b0, 2'b00, 1'b0, 1'b0);
        check_decode(8'hD9, 8'hEB, `EXE_X87_FLDPI,  1'b0, 2'b00, 1'b0, 1'b0);
        check_decode(8'hD9, 8'hFA, `EXE_X87_FSQRT,  1'b0, 2'b00, 1'b0, 1'b0);
        check_decode(8'hD9, 8'hFC, `EXE_X87_FRNDINT,1'b0, 2'b00, 1'b0, 1'b0);
        check_decode(8'hD9, 8'h28, `EXE_X87_FLDCW,  1'b0, 2'b00, 1'b1, 1'b0);
        check_decode(8'hD9, 8'h38, `EXE_X87_FSTCW,  1'b0, 2'b00, 1'b1, 1'b1);
        check_decode(8'hDD, 8'h38, `EXE_X87_FSTSW,  1'b0, 2'b00, 1'b1, 1'b1);
        check_decode(8'hDF, 8'hE0, `EXE_X87_FSTSW,  1'b0, 2'b00, 1'b0, 1'b0);
        check_decode(8'hDC, 8'h00, `EXE_X87_FADD,   1'b1, 2'b00, 1'b1, 1'b0);
        check_decode(8'hDE, 8'hC1, `EXE_X87_FADDP,  1'b0, 2'b00, 1'b0, 1'b0);
        check_decode(8'hDE, 8'hD9, `EXE_X87_FCOMPP, 1'b0, 2'b00, 1'b0, 1'b0);
        check_decode(8'hDA, 8'h00, `EXE_X87_FADD,   1'b0, 2'b10, 1'b1, 1'b0);
        check_decode(8'hDE, 8'h08, `EXE_X87_FMUL,   1'b0, 2'b01, 1'b1, 1'b0);
        check_decode(8'hDB, 8'h28, `EXE_X87_FLD80,  1'b1, 2'b00, 1'b1, 1'b0);
        check_decode(8'hDF, 8'h38, `EXE_X87_FISTP,  1'b1, 2'b00, 1'b1, 1'b1);
        check_decode(8'hDD, 8'h08, `EXE_X87_NOP,    1'b1, 2'b00, 1'b1, 1'b1);
        encoded_subop      = `EXE_X87_FILD;
        encoded_mem_access = 1'b1;
        check_decode(8'hDF, 8'h00, `EXE_X87_FILD16, 1'b0, 2'b00, 1'b1, 1'b0);
        encoded_subop    = `EXE_X87_FIST;
        encoded_is_store = 1'b1;
        check_decode(8'hDF, 8'h10, `EXE_X87_FIST16, 1'b0, 2'b00, 1'b1, 1'b1);
        $display("PASS dec_x87_subop_tb");
        $finish;
    end
endmodule
