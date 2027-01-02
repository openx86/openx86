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
//  File       : cpu_core_pipeline_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-30 22:26:56 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify MOV AX retirement through the core pipeline.
// ----------------------------------------------------------------------------
//  Description:
//  Supplies MOV AX,1234h followed by NOP and checks the word writeback.
// ============================================================================

`timescale 1ns/1ps
module cpu_core_pipeline_tb;
    logic clk;
    logic rst_n;
    logic code_valid;
    logic data_valid;

    cpu_core #(.P_EXTERNAL_CHANNELS(1'b1)) dut (
        .o_mmu_valid         (),
        .i_mmu_ready         (1'b1),
        .o_mmu_address       (),
        .i_mmu_data_read     ('0),
        .o_code_valid        (code_valid),
        .i_code_ready        (code_valid),
        .o_code_address      (),
        .i_code_data_read    (32'h901234B8),
        .o_data_valid        (data_valid),
        .i_data_ready        ('0),
        .o_data_write_enable (),
        .o_data_io_access    (),
        .o_data_size         (),
        .o_data_address      (),
        .i_data_data_read    ('0),
        .o_data_data_write   (),
        .i_intr              ('0),
        .i_nmi               ('0),
        .i_inta_vector       ('0),
        .o_inta              (),
        .o_ads_n             (),
        .o_address           (),
        .o_data_out          (),
        .o_data_oe           (),
        .i_data_in           ('0),
        .o_be_n              (),
        .o_wr_n              (),
        .o_mio_n             (),
        .o_blast_n           (),
        .i_bready_n          ('0),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        bit wrote_ax;
        rst_n = 1'b0;
        wrote_ax = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        repeat (500) begin
            @(negedge clk);
            if (data_valid)
                $fatal(1, "FAIL: register-immediate instruction issued a data access");
            if (dut.gpr_write_enable_word[0]) begin
                if (dut.gpr_write_data_word[0] !== 16'h1234 ||
                    dut.gpr_write_enable_word !== 8'h01 ||
                    (|dut.gpr_write_enable_dword) ||
                    (|dut.gpr_write_enable_low) || (|dut.gpr_write_enable_high))
                    $fatal(1, "FAIL: incorrect MOV AX writeback");
                wrote_ax = 1'b1;
                break;
            end
        end
        if (!wrote_ax)
            $fatal(1, "FAIL: core did not retire MOV AX");
        $display("cpu_core_pipeline_tb PASS");
        $finish;
    end
endmodule
