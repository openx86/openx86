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
//  File       : exu_mmx_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check exu_mmx result selection.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise decoded operations and their output fields.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_misc_system_effect.h.sv"
`include "exu_string_req.h.sv"

module exu_mmx_tb;
    logic [7: 0]  i_subcode;
    logic [63: 0] i_dest;
    logic [63: 0] i_src;
    logic [7: 0]  i_imm8;
    logic         i_store;
    logic         i_mem_access;
    logic [63: 0] i_mem_data;
    logic [63: 0] i_reg_data;
    logic [31: 0] i_gpr_data;
    logic [63: 0] i_store_data;
    logic         o_move_rf_we;
    logic [63: 0] o_move_rf_data;
    logic [31: 0] o_move_gpr_data;
    logic [7: 0]  o_emms_tag_mask;
    logic [63: 0] o_result;

    exu_mmx dut (
        .i_subcode          (i_subcode),
        .i_dest             (i_dest),
        .i_src              (i_src),
        .i_imm8             (i_imm8),
        .i_store            (i_store),
        .i_mem_access       (i_mem_access),
        .i_mem_data         (i_mem_data),
        .i_reg_data         (i_reg_data),
        .i_gpr_data         (i_gpr_data),
        .i_store_data       (i_store_data),
        .o_move_rf_we       (o_move_rf_we),
        .o_move_rf_data     (o_move_rf_data),
        .o_move_gpr_data    (o_move_gpr_data),
        .o_emms_tag_mask    (o_emms_tag_mask),
        .o_result           (o_result)
    );

    initial begin
        i_subcode = '0;
        i_dest = '0;
        i_src = '0;
        i_imm8 = '0;
        i_store = '0;
        i_mem_access = '0;
        i_mem_data = '0;
        i_reg_data = '0;
        i_gpr_data = '0;
        i_store_data = '0;
        i_subcode = `MMX_OP_PADDB; i_dest = 64'h0102030405060708; i_src = 64'h1010101010101010;
        #1;
        if (!(o_result == 64'h1112131415161718)) $fatal(1, "exu_mmx selection mismatch");
        i_subcode = `MMX_OP_MOVD; i_gpr_data = 32'h12345678;
        #1;
        if (!(o_move_rf_we && o_move_rf_data == 64'h12345678)) $fatal(1, "exu_mmx selection mismatch");
        $display("exu_mmx_tb PASS");
        $finish;
    end
endmodule
