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
//  File       : isa_test_cmp_direction_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 23:28:17 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check operand order for both register forms of CMP.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise word and high-byte comparisons in both ModRM directions.
// ============================================================================
`timescale 1ns/1ns
module isa_test_cmp_direction_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        prepare_case();
        // Each branch skips the failure value in BX when the comparison is correct.
        load_program(2048'h1234bb, 3); // mov bx,0x1234
        load_program(2048'h0001b8, 3); // mov ax,1
        load_program(2048'h0011b9, 3); // mov cx,17
        load_program(2048'hc13b, 2);   // cmp ax,cx
        load_program(2048'hdeadbb0372, 5); // jb +3; mov bx,0xdead
        load_program(2048'hc139, 2);   // cmp cx,ax
        load_program(2048'hdeadbb0377, 5); // ja +3; mov bx,0xdead
        load_program(2048'hc83b, 2);   // cmp cx,ax
        load_program(2048'hdeadbb0377, 5);
        load_program(2048'hc839, 2);   // cmp ax,cx
        load_program(2048'hdeadbb0372, 5);
        load_program(2048'h0102b8, 3); // mov ax,0x0102
        load_program(2048'h1103b9, 3); // mov cx,0x1103
        load_program(2048'he53a, 2);   // cmp ah,ch
        load_program(2048'hdeadbb0372, 5);
        load_program(2048'hec3a, 2);   // cmp ch,ah
        load_program(2048'hdeadbb0377, 5);
        run_case("cmp_direction");
        check_value("bx", dut.gpr_read_data[3], 32'h0000_1234);
        $display("isa_test_cmp_direction_tb PASS");
        $finish;
    end
endmodule
