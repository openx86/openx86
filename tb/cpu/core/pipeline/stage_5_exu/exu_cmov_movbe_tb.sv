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
//  File       : exu_cmov_movbe_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for exu_data_cmov and exu_data_movbe. Verifies
//  condition selection for taken/not-taken predicates and byte-swap semantics
//  for both 16-bit and 32-bit operands.
// ----------------------------------------------------------------------------
//  Description:
//  CMOVcc and MOVBE execution unit coverage testbench
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify conditional move CMOV for taken and not-taken conditions
//    - Verify byte-swap semantics of MOVBE for 16-bit and 32-bit operands
//  Test Flow:
//    1. Apply taken and not-taken CMOV conditions
//    2. Apply MOVBE16 and MOVBE32 byte-swap stimuli
//    3. Compare output data against expectations
//  Key Checkpoints:
//    - CMOV selects the source based on the condition
//    - MOVBE byte-swap results are correct
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_cmov_movbe_tb;

    logic [31: 0] src1;
    logic [31: 0] src2;
    logic [ 3: 0] tttn;
    logic         cf;
    logic         pf;
    logic         zf;
    logic         sf;
    logic         of;
    logic [ 1: 0] mem_size;
    exu_result_t  cmov_r;
    exu_result_t  movbe_r;

    exu_data_cmov u_cmov (
        .i_src1_data (src1),
        .i_src2_data (src2),
        .i_tttn      (tttn),
        .i_cf        (cf),
        .i_pf        (pf),
        .i_zf        (zf),
        .i_sf        (sf),
        .i_of        (of),
        .o_result    (cmov_r)
    );

    exu_data_movbe u_movbe (
        .i_src1_data (src1),
        .i_mem_size  (mem_size),
        .o_result    (movbe_r)
    );

    // Verify CMOV condition evaluation for taken and not-taken cases.
    // Verification objectives:
    //   - Verify conditional move CMOV for taken and not-taken conditions
    //   - Verify byte-swap semantics of MOVBE for 16-bit and 32-bit operands
    // Key checkpoints:
    //   - CMOV selects the source based on the condition
    //   - MOVBE byte-swap results are correct
    // Test sequence:
    //   - Drive src1 from 32'hDEAD_BEEF.
    //   - Drive src2 from 32'h1234_5678.
    //   - Drive tttn from 4'h4.
    //   - Drive the stimulus/control signals pf, zf, sf, of to their programmed values.
    //   - Drive mem_size from 2'b10.
    //   - Advance simulation time by 1 1 ns.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin
        src1     = 32'hDEAD_BEEF;
        src2     = 32'h1234_5678;
        tttn     = 4'h4; // E / Z
        cf       = 1'b0;
        pf       = 1'b0;
        zf       = 1'b1;
        sf       = 1'b0;
        of       = 1'b0;
        mem_size = 2'b10;
        #1;
        if (cmov_r.result !== src1) begin
            $display("FAIL CMOV E taken: %h", cmov_r.result);
            $finish(1);
        end
        tttn = 4'h5; // NE
        #1;
        if (cmov_r.result !== src2) begin
            $display("FAIL CMOV NE not taken: %h", cmov_r.result);
            $finish(1);
        end
        if (movbe_r.result !== 32'hEFBE_ADDE) begin
            $display("FAIL MOVBE32: %h", movbe_r.result);
            $finish(1);
        end
        mem_size = 2'b01;
        #1;
        if (movbe_r.result !== 32'h0000_EFBE) begin
            $display("FAIL MOVBE16: %h", movbe_r.result);
            $finish(1);
        end
        $display("PASS exu_cmov_movbe_tb");
        $finish;
    end

endmodule
