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
//  File       : segmentation_unit_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:11 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify segmentation boundaries.
// ----------------------------------------------------------------------------
//  Description:
//  Checks real-mode linear address, protected-mode limit and presence faults.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
module segmentation_unit_tb;
    logic [5:0][15:0] selector;
    logic [5:0][63:0] descriptor;
    logic [31:0] offset, linear_address;
    logic protected_mode, fault, not_present, stack_fault;
    segmentation_unit dut (
        .i_protected_mode          (protected_mode),
        .i_virtual_8086_mode       ('0),
        .i_segment_selector        (selector),
        .i_segment_descriptor      (descriptor),
        .i_segment_index           (`sreg_index_DS),
        .i_current_privilege_level ('0),
        .i_effective_address       (offset),
        .i_write_enable            ('0),
        .o_linear_address          (linear_address),
        .o_segment_not_present     (not_present),
        .o_stack_segment_fault     (stack_fault),
        .o_segment_fault           (fault),
        .clk                       ('0),
        .rst_n                     (1'b1)
    );

    initial begin
        selector = '0;
        descriptor = '0;
        selector[`sreg_index_DS] = 16'h1234;
        offset = 32'h56;
        protected_mode = 1'b0;
        #1;
        if (linear_address !== 32'h12396 || fault || not_present || stack_fault)
            $fatal(1, "FAIL: real mode segment");
        protected_mode = 1'b1;
        selector[`sreg_index_DS] = 16'h8;
        descriptor[`sreg_index_DS] = 64'h0000_000F_0000_9200;
        offset = 32'hF;
        #1;
        if (linear_address !== 32'hF || fault || not_present || stack_fault)
            $fatal(1, "FAIL: limit endpoint");
        offset = 32'h10;
        #1;
        if (!fault || stack_fault)
            $fatal(1, "FAIL: limit violation");
        offset = 32'h0;
        descriptor[`sreg_index_DS][15] = 1'b0;
        #1;
        if (!not_present)
            $fatal(1, "FAIL: nonpresent descriptor");
        $display("segmentation_unit_tb PASS");
        $finish;
    end
endmodule
