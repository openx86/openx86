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
//  File       : lsu_mmu_translate_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:10 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify the LSU translation handshake.
// ----------------------------------------------------------------------------
//  Description:
//  Checks that the effective address is latched and real-mode translation completes.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
module lsu_mmu_translate_tb;
    logic clk, rst_n, start, done, busy, page_request, segment_fault, page_fault;
    logic [31:0] offset, physical;
    logic [5:0][15:0] selector;
    lsu_mmu_translate dut (
        .i_start                (start),
        .i_is_write             ('0),
        .i_effective_address    (offset),
        .i_segment_index        (`sreg_index_DS),
        .i_protected_mode       ('0),
        .i_virtual_8086_mode    ('0),
        .i_segment_selector     (selector),
        .i_segment_descriptor   ('0),
        .i_cpl                  ('0),
        .i_paging_enable        ('0),
        .i_page_directory_base  ('0),
        .i_tlb_invall           ('0),
        .i_tlb_invlpg           ('0),
        .i_tlb_invlpg_linear    ('0),
        .o_done                 (done),
        .o_busy                 (busy),
        .o_physical_address     (physical),
        .o_segment_fault        (segment_fault),
        .o_segment_not_present  (),
        .o_stack_segment_fault  (),
        .o_page_fault           (page_fault),
        .o_fault_present        (),
        .o_fault_linear_address (),
        .o_mmu_bus_valid        (page_request),
        .i_mmu_bus_ready        ('0),
        .o_mmu_bus_addr         (),
        .i_mmu_bus_rdata        ('0),
        .clk                    (clk),
        .rst_n                  (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;
    initial begin
        rst_n = 1'b0;
        start = 1'b0;
        selector = '0;
        selector[`sreg_index_DS] = 16'h200;
        offset = 32'h123;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        offset = 32'hFFFFFF00;
        repeat (20) begin
            if (page_request)
                $fatal(1, "FAIL: unexpected page walk");
            if (done)
                break;
            @(negedge clk);
        end
        if (!done || physical !== 32'h2123 || segment_fault || page_fault)
            $fatal(1, "FAIL: latched LSU translation");
        @(negedge clk);
        if (busy)
            $fatal(1, "FAIL: LSU stayed busy after completion");
        $display("lsu_mmu_translate_tb PASS");
        $finish;
    end
endmodule
