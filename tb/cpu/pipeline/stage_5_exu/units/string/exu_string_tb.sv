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
//  File       : exu_string_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: Verify exu_string step size for byte/half/dword and DF.
// ----------------------------------------------------------------------------
//  Description:
//  Verify exu_string step size for byte/half/dword and DF
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify address stepping of the string unit for different data widths
//    - Verify the effect of the direction flag DF on stepping direction
//  Test Flow:
//    1. Apply STOSB/STOSW/STOSD stepping stimuli
//    2. Check the next address for DF=0 and DF=1
//    3. Compare stepping results
//  Key Checkpoints:
//    - Step lengths are correct for each width
//    - With DF set, addresses change in the negative direction
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_string_tb;

    logic [31: 0] src1;
    logic [31: 0] src2;
    logic [31: 0] ecx;
    logic [ 1: 0] mem_size;
    logic         is_store;
    logic         df;
    logic         rep;
    logic         repne;
    logic         zf;
    exu_result_t  result;
    logic         rep_restart;
    logic [31: 0] ecx_next;

    exu_string dut (
        .i_src1_data   (src1),
        .i_src2_data   (src2),
        .i_ecx         (ecx),
        .i_mem_size    (mem_size),
        .i_is_store    (is_store),
        .i_df          (df),
        .i_rep         (rep),
        .i_repne       (repne),
        .i_zf          (zf),
        .o_result      (result),
        .o_rep_restart (rep_restart),
        .o_ecx_next    (ecx_next)
    );

    // Verify string step size and address update for byte, word, and dword forms.
    // Verification objectives:
    //   - Verify address stepping of the string unit for different data widths
    //   - Verify the effect of the direction flag DF on stepping direction
    // Key checkpoints:
    //   - Step lengths are correct for each width
    //   - With DF set, addresses change in the negative direction
    // Test sequence:
    //   - Drive src1 from 32'h1000.
    //   - Drive src2 from 32'h55.
    //   - Drive ecx from 32'd4.
    //   - Drive the stimulus/control signals is_store, df, rep, repne, zf to their programmed values.
    //   - Drive mem_size from 2'b00.
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Abort the simulation with $fatal when a protocol or data check fails (check failure).
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin
        src1     = 32'h1000;
        src2     = 32'h55;
        ecx      = 32'd4;
        is_store = 1'b1;
        df       = 1'b0;
        rep      = 1'b0;
        repne    = 1'b0;
        zf       = 1'b0;

        mem_size = 2'b00;
        #1;
        if (result.mem_address !== 32'h1000 || result.result !== 32'h1001) begin
            $display("FAIL STOSB step: addr=%h next=%h", result.mem_address, result.result);
            $fatal(1);
        end

        mem_size = 2'b01;
        #1;
        if (result.result !== 32'h1002) begin
            $display("FAIL STOSW step: next=%h", result.result);
            $fatal(1);
        end

        mem_size = 2'b10;
        #1;
        if (result.result !== 32'h1004) begin
            $display("FAIL STOSD step: next=%h", result.result);
            $fatal(1);
        end

        df = 1'b1;
        mem_size = 2'b00;
        #1;
        if (result.result !== 32'h0FFF) begin
            $display("FAIL STOSB DF: next=%h", result.result);
            $fatal(1);
        end

        $display("PASS exu_string_tb");
        $finish;
    end

endmodule
