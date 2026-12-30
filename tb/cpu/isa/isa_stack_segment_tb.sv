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
//  File       : isa_stack_segment_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-30 03:35:00 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify stack accesses use SS when DS differs.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise PUSH, POP, near CALL and RET with a nonzero stack segment.
// ============================================================================
`timescale 1ns/1ns
module isa_stack_segment_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        prepare_case(0);
        // mov ax,0x10; mov ss,ax; mov sp,0x800; mov ax,0x1234
        // push ax; xor ax,ax; pop bx; call +2; jmp +2; inc ax; ret
        load_program(2048'hc34002eb0002e85bc031501234b80800bcd08e0010b8, 22);
        run_case("stack_segment");
        check_value("popped", dut.gpr_read_data[3], 32'h0000_1234);
        check_value("called", dut.gpr_read_data[0], 32'h0000_0001);
        check_value("sp", dut.gpr_read_data[4], 32'h0000_0800);
        check_value("return_address", data_mem[10'h23f], 32'h0012_0000);
        $display("isa_stack_segment_tb PASS");
        $finish;
    end
endmodule
