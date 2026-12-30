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
//  File       : mmu_subsystem_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 19:08:29 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify simultaneous IFU and LSU translation.
// ----------------------------------------------------------------------------
//  Description:
//  Uses shared real-mode segment context and confirms separate physical addresses.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
module mmu_subsystem_tb;
    logic clk, rst_n, ifu_valid, lsu_start, ifu_ready, lsu_done, page_request;
    logic ifu_fault, lsu_fault;
    logic [31:0] ifu_physical, lsu_physical;
    logic [5:0][15:0] selector;
    logic [5:0][63:0] descriptor;
    mmu_subsystem dut (
        .i_protected_mode           ('0),
        .i_virtual_8086_mode        ('0),
        .i_seg_es_selector          (selector[`sreg_index_ES]),
        .i_seg_cs_selector          (selector[`sreg_index_CS]),
        .i_seg_ss_selector          (selector[`sreg_index_SS]),
        .i_seg_ds_selector          (selector[`sreg_index_DS]),
        .i_seg_fs_selector          (selector[`sreg_index_FS]),
        .i_seg_gs_selector          (selector[`sreg_index_GS]),
        .i_seg_es_descriptor        (descriptor[`sreg_index_ES]),
        .i_seg_cs_descriptor        (descriptor[`sreg_index_CS]),
        .i_seg_ss_descriptor        (descriptor[`sreg_index_SS]),
        .i_seg_ds_descriptor        (descriptor[`sreg_index_DS]),
        .i_seg_fs_descriptor        (descriptor[`sreg_index_FS]),
        .i_seg_gs_descriptor        (descriptor[`sreg_index_GS]),
        .i_cpl                      ('0),
        .i_paging_enable            ('0),
        .i_page_directory_base      ('0),
        .i_cr0_write_enable         ('0),
        .i_cr3_write_enable         ('0),
        .i_tlb_invlpg               ('0),
        .i_tlb_invlpg_linear        ('0),
        .i_ifu_valid                (ifu_valid),
        .i_ifu_effective_address    (32'h56),
        .o_ifu_ready                (ifu_ready),
        .o_ifu_physical_address     (ifu_physical),
        .o_ifu_segment_fault        (ifu_fault),
        .o_ifu_segment_not_present  (),
        .o_ifu_stack_segment_fault  (),
        .o_ifu_page_fault           (),
        .o_ifu_fault_present        (),
        .o_ifu_fault_linear_address (),
        .i_lsu_start                (lsu_start),
        .i_lsu_is_write             ('0),
        .i_lsu_effective_address    (32'h123),
        .i_lsu_segment_index        (`sreg_index_DS),
        .o_lsu_done                 (lsu_done),
        .o_lsu_busy                 (),
        .o_lsu_physical_address     (lsu_physical),
        .o_lsu_segment_fault        (lsu_fault),
        .o_lsu_segment_not_present  (),
        .o_lsu_stack_segment_fault  (),
        .o_lsu_page_fault           (),
        .o_lsu_fault_present        (),
        .o_lsu_fault_linear_address (),
        .o_mmu_valid                (page_request),
        .i_mmu_ready                ('0),
        .o_mmu_address              (),
        .i_mmu_data_read            ('0),
        .clk                        (clk),
        .rst_n                      (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;
    initial begin
        bit seen_ifu, seen_lsu;
        rst_n = 1'b0;
        ifu_valid = 1'b0;
        lsu_start = 1'b0;
        seen_ifu = 1'b0;
        seen_lsu = 1'b0;
        descriptor = '0;
        descriptor[`sreg_index_ES] = 64'h0000000000000001;
        descriptor[`sreg_index_CS] = 64'h0000000000000002;
        descriptor[`sreg_index_SS] = 64'h0000000000000003;
        descriptor[`sreg_index_DS] = 64'h0000000000000004;
        descriptor[`sreg_index_FS] = 64'h0000000000000005;
        descriptor[`sreg_index_GS] = 64'h0000000000000006;
        selector = '0;
        selector[`sreg_index_CS] = 16'h100;
        selector[`sreg_index_DS] = 16'h200;
        #1;
        if (dut.segment_selector !== selector || dut.segment_descriptor !== descriptor)
            $fatal(1, "FAIL: segment port mapping");
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        ifu_valid = 1'b1;
        lsu_start = 1'b1;
        @(negedge clk);
        lsu_start = 1'b0;
        repeat (30) begin
            if (page_request)
                $fatal(1, "FAIL: unexpected page-table access in real mode");
            if (ifu_ready) begin
                if (ifu_physical !== 32'h1056 || ifu_fault)
                    $fatal(1, "FAIL: IFU translation");
                ifu_valid = 1'b0;
                seen_ifu = 1'b1;
            end
            if (lsu_done) begin
                if (lsu_physical !== 32'h2123 || lsu_fault)
                    $fatal(1, "FAIL: LSU translation");
                seen_lsu = 1'b1;
            end
            if (seen_ifu && seen_lsu)
                break;
            @(negedge clk);
        end
        if (!seen_ifu || !seen_lsu)
            $fatal(1, "FAIL: simultaneous translations timed out");
        $display("mmu_subsystem_tb PASS");
        $finish;
    end
endmodule
