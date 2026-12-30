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
//  File       : isa_mov_segment_store_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-30 04:26:38 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify segment loads, stores and indexed immediate stores.
// ----------------------------------------------------------------------------
//  Description:
//  Check segment values, address registers and indexed effective addresses.
// ============================================================================
`timescale 1ns/1ns
module isa_mov_segment_store_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        prepare_case(0);
        data_mem[10'h3f7] = 32'hffff_ffff;
        // mov eax,0x0fb8
        // mov [eax+0x24],ss
        load_program(2048'h24508c6700000fb8b866, 10);
        run_case("segment_store");
        check_value("eax", dut.gpr_read_data[0], 32'h0000_0fb8);
        check_value("memory", data_mem[10'h3f7], 32'hffff_0000);
        prepare_case(0);
        data_mem[10'h0c0] = 32'hffff_ffff;
        // mov ax,0x10; mov es,ax; mov bx,0x200; mov [es:bx+2],es
        load_program(2048'h02478c260200bbc08e0010b8, 12);
        run_case("segment_store_override");
        check_value("memory_es", data_mem[10'h0c0], 32'h0010_ffff);
        check_value("es", {16'h0, dut.u_rf_seg_es.o_selector}, 32'h0000_0010);
        prepare_case(0);
        data_mem[10'h382] = 32'h0000_0026;
        data_mem[10'h383] = 32'h0000_122a;
        // mov ax,0x10e; mov es,ax; mov si,0xd28
        // mov [es:si+6],es; mov [es:si+2],es; mov word [es:si+0xa],0x1234
        load_program(2048'h12340a44c72602448c2606448c260d28bec08e010eb8, 22);
        run_case("segment_store_si");
        check_value("first_pointer", data_mem[10'h382], 32'h010e_0026);
        check_value("second_pointer", data_mem[10'h383], 32'h010e_122a);
        check_value("indexed_immediate", data_mem[10'h384], 32'h1234_0000);
        prepare_case(0);
        data_mem[10'h08d] = 32'h8000_0000;
        data_mem[10'h08e] = 32'h0000_009f;
        // mov es,[0x237] crosses a dword boundary.
        load_program(2048'h0237_068e, 4);
        run_case("segment_load_unaligned");
        check_value("loaded_es", {16'h0, dut.u_rf_seg_es.o_selector}, 32'h0000_9f80);
        prepare_case(0);
        data_mem[10'h30d] = 32'h8000_0000;
        data_mem[10'h30e] = 32'h0000_009f;
        // mov ax,0x70; mov ds,ax; mov es,[0x537]; xor ax,ax; mov ds,ax
        load_program(2048'hd88e_c031_0537_068e_d88e_0070_b8, 13);
        run_case("segment_load_nonzero_ds");
        check_value("loaded_es_ds", {16'h0, dut.u_rf_seg_es.o_selector}, 32'h0000_9f80);
        $display("isa_mov_segment_store_tb PASS");
        $finish;
    end
endmodule
