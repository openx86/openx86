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
//  File       : reg_exu_pipeline_reg_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 06:50:30 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify reg_exu_pipeline_reg behavior
// ----------------------------------------------------------------------------
//  Description:
//  Verify reg_exu_pipeline_reg behavior
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module reg_exu_pipeline_reg_tb;

    logic                               i_uop_valid;
    micro_op_t                          i_uop;
    logic        [31: 0]                i_src1_data;
    logic        [31: 0]                i_src2_data;
    logic        [31: 0]                i_src3_data;
    logic                               i_flag_cf;
    logic                               i_flag_pf;
    logic                               i_flag_af;
    logic                               i_flag_zf;
    logic                               i_flag_sf;
    logic                               i_flag_of;
    logic                               i_enable;
    logic                               i_flush;
    logic                               o_stage_valid;
    micro_op_t                          o_uop;
    logic        [31: 0]                o_src1_data;
    logic        [31: 0]                o_src2_data;
    logic        [31: 0]                o_src3_data;
    logic                               o_flag_cf;
    logic                               o_flag_pf;
    logic                               o_flag_af;
    logic                               o_flag_zf;
    logic                               o_flag_sf;
    logic                               o_flag_of;
    logic                               clk;
    logic                               rst_n;

    reg_exu_pipeline_reg dut (
        .i_uop_valid   (i_uop_valid),
        .i_uop         (i_uop),
        .i_src1_data   (i_src1_data),
        .i_src2_data   (i_src2_data),
        .i_src3_data   (i_src3_data),
        .i_flag_cf     (i_flag_cf),
        .i_flag_pf     (i_flag_pf),
        .i_flag_af     (i_flag_af),
        .i_flag_zf     (i_flag_zf),
        .i_flag_sf     (i_flag_sf),
        .i_flag_of     (i_flag_of),
        .i_enable      (i_enable),
        .i_flush       (i_flush),
        .o_stage_valid (o_stage_valid),
        .o_uop         (o_uop),
        .o_src1_data   (o_src1_data),
        .o_src2_data   (o_src2_data),
        .o_src3_data   (o_src3_data),
        .o_flag_cf     (o_flag_cf),
        .o_flag_pf     (o_flag_pf),
        .o_flag_af     (o_flag_af),
        .o_flag_zf     (o_flag_zf),
        .o_flag_sf     (o_flag_sf),
        .o_flag_of     (o_flag_of),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        i_uop_valid = '0;
        i_uop = '0;
        i_src1_data = '0;
        i_src2_data = '0;
        i_src3_data = '0;
        i_flag_cf = '0;
        i_flag_pf = '0;
        i_flag_af = '0;
        i_flag_zf = '0;
        i_flag_sf = '0;
        i_flag_of = '0;
        i_enable = '0;
        i_flush = '0;
        rst_n = '0;
        repeat (2) @(negedge clk);
        #1;
        rst_n = 1'b1;
        i_enable = 1'b1;
        i_uop_valid = 1'b1;
        i_uop.uop_opcode = `UOP_ADD;
        i_src1_data = 32'h1234;
        i_flag_cf = 1'b1;
        @(negedge clk);
        #1;
        if (!o_stage_valid || o_uop.uop_opcode != `UOP_ADD || o_src1_data != 32'h1234 || !o_flag_cf)
            $fatal(1, "FAIL capture");
        i_enable = 1'b0;
        i_src1_data = 32'h5678;
        @(negedge clk);
        #1;
        if (o_src1_data != 32'h1234 || !o_stage_valid)
            $fatal(1, "FAIL hold");
        i_flush = 1'b1;
        @(negedge clk);
        #1;
        if (o_stage_valid || o_src1_data != 32'h1234)
            $fatal(1, "FAIL flush priority");
        $display("PASS reg_exu_pipeline_reg_tb");
        $finish;
    end

endmodule
