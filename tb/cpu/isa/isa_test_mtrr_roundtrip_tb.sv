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
//  File       : isa_test_mtrr_roundtrip_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-30 20:18:54 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify independent MTRR MSR writes and reads through the CPU.
// ----------------------------------------------------------------------------
//  Description:
//  The test writes distinct values to all eight base and mask pairs, then
//  reads them back into memory to detect address or register aliasing errors.
// ============================================================================
`timescale 1ns/1ns
module isa_test_mtrr_roundtrip_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"

    task automatic emit_immediate(input logic [7: 0] opcode, input logic [31: 0] value);
        emit_byte(opcode);
        for (int b = 0; b < 4; b++)
            emit_byte(value[b * 8 +: 8]);
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        prepare_case(2);
        for (int i = 0; i < 16; i++) begin
            emit_immediate(8'hb9, 32'h0000_0200 + 32'(i));
            emit_immediate(8'hb8, 32'h1234_0000 + 32'(i));
            emit_immediate(8'hba, 32'h5678_0000 + 32'(i));
            emit_byte(8'h0f);
            emit_byte(8'h30);
        end
        for (int i = 0; i < 16; i++) begin
            logic [31: 0] address;
            emit_immediate(8'hb9, 32'h0000_0200 + 32'(i));
            emit_byte(8'h0f);
            emit_byte(8'h32);
            address = 32'h0000_0400 + 32'(i * 8);
            emit_byte(8'ha3);
            for (int b = 0; b < 4; b++)
                emit_byte(address[b * 8 +: 8]);
            emit_byte(8'h89);
            emit_byte(8'h15);
            address = address + 32'd4;
            for (int b = 0; b < 4; b++)
                emit_byte(address[b * 8 +: 8]);
        end
        run_case("mtrr_roundtrip");
        for (int i = 0; i < 16; i++) begin
            check_value("MTRR low", data_mem[256 + i * 2], 32'h1234_0000 + 32'(i));
            check_value("MTRR high", data_mem[257 + i * 2], 32'h5678_0000 + 32'(i));
        end
        $display("PASS isa_test_mtrr_roundtrip_tb");
        $finish;
    end
endmodule
