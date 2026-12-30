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
//  File       : isa_lgdt_unaligned_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-30 01:32:00 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check a descriptor table load across a dword boundary.
// ----------------------------------------------------------------------------
//  Description:
//  Load a six-byte GDTR operand at an address with a two-byte offset.
// ============================================================================
`timescale 1ns/1ns
module isa_lgdt_unaligned_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        prepare_case(0);
        data_mem[10'h088] = 32'h002f_abcd;
        data_mem[10'h089] = 32'h9312_3456;
        // lgdt [0x222]
        load_program(2048'h0222_1601_0f, 5);
        run_case("unaligned_lgdt");
        check_value("limit", {16'b0, dut.u_rf_gdtr.o_limit}, 32'h0000_002f);
        check_value("base", dut.u_rf_gdtr.o_base, 32'h0012_3456);
        $display("isa_lgdt_unaligned_tb PASS");
        $finish;
    end
endmodule
