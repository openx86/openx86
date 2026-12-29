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
//  File       : exu_mmx_movd_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_mmx_movd test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_mmx_movd test
// ============================================================================

module exu_mmx_movd_tb;

    logic i_store;
    logic i_mem_access;
    logic [63: 0] i_mem_data;
    logic [63: 0] i_reg_data;
    logic [31: 0] i_gpr_data;
    logic [63: 0] i_store_data;
    logic o_rf_we;
    logic [63: 0] o_rf_data;
    logic [31: 0] o_gpr_data;

    exu_mmx_movd u_dut (
        .i_store      (i_store),
        .i_mem_access (i_mem_access),
        .i_mem_data   (i_mem_data),
        .i_reg_data   (i_reg_data),
        .i_gpr_data   (i_gpr_data),
        .i_store_data (i_store_data),
        .o_rf_we      (o_rf_we),
        .o_rf_data    (o_rf_data),
        .o_gpr_data   (o_gpr_data)
    );

    initial begin
        i_store = 1'b0;
        i_mem_access = 1'b0;
        i_mem_data = 64'h1234_5678_9abc_def0;
        i_reg_data = 64'hfedc_ba98_7654_3210;
        i_gpr_data = 32'h1122_3344;
        i_store_data = 64'h9988_7766_5544_3322;
        #1;
        if (!o_rf_we || o_rf_data != {32'd0, i_gpr_data}) $fatal(1, "Move mismatch");
        i_store = 1'b1;
        #1;
        if (o_rf_we != 1'b0 || o_gpr_data != i_store_data[31: 0]) $fatal(1, "Store mismatch");
        $display("PASS exu_mmx_movd_tb");
        $finish;
    end

endmodule
