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
//  File       : isa_string_segment_override_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-30 01:10:13 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check source segment overrides for string loads and copies.
// ----------------------------------------------------------------------------
//  Description:
//  Execute CS-prefixed LODSB and MOVSB with distinct DS and ES selectors.
// ============================================================================
`timescale 1ns/1ns
module isa_string_segment_override_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        prepare_case(0);
        data_mem[10'h040] = 32'h0000_005a;
        data_mem[10'h0c0] = 32'h0000_00a5;
        // mov ax,0x20; mov ds,ax; mov si,0x100; cs lodsb; mov bl,al
        // mov ax,0x40; mov es,ax; mov si,0x100; mov di,0x100; cs movsb
        load_program(2048'hd88e_c031_a42e_0100_bf01_00be_c08e_0040_b8c3_88ac_2e01_00be_d88e_0020_b8, 29);
        run_case("string_segment_override");
        check_value("source", data_mem[10'h140], 32'h0000_005a);
        check_value("lodsb", dut.gpr_read_data[3], 32'h0000_005a);
        check_value("si", dut.gpr_read_data[6], 32'h0000_0101);
        check_value("di", dut.gpr_read_data[7], 32'h0000_0101);
        $display("isa_string_segment_override_tb PASS");
        $finish;
    end
endmodule
