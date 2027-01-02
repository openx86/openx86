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
//  File       : dec_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-02 09:09:07 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Directed decode testbench for dec, exercising its opcode and operand
//  decode cases.
// ----------------------------------------------------------------------------
//  Description:
//  Directed decode coverage for dec
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify recognition of multiple instruction classes by the top-level decoder and byte consumption
//    - Verify hit flags for NOP, MMX PADDB, CMOVcc, and rejected SIMD encodings
//  Test Flow:
//    1. Apply instruction bytes one at a time via drive_instruction
//    2. Check opcode hit flags and the any summary signals
//    3. Verify the IFU byte-consumption count
//  Key Checkpoints:
//    - Each instruction hits the correct opcode without crosstalk
//    - NOP byte consumption and summary signals are correct
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module dec_tb;

    logic [15: 0][ 7: 0] i_ifu_instruction;
    logic i_ifu_instruction_valid;
    logic i_ifu_segment_fault;
    logic [ 5: 0] i_ifu_fifo_count;
    logic [31: 0] i_ifu_eip;
    logic i_uop_stage2_ready;
    logic i_dec_stall;
    logic i_uop_flush;
    logic i_default_size_32;
    logic clk;
    logic rst_n;
    logic o_ifu_dec_ready;
    logic o_ifu_dec_fire;
    logic [ 3: 0] o_ifu_dec_consume_bytes;
    logic o_ifu_dec_error;
    logic o_uop_stage2_valid;
    logic [ 5: 0] o_x87_exe_subop;
    logic [ 2: 0] o_x87_sti;
    logic o_x87_mem_access;
    logic o_x87_is_store;
    logic [ 3: 0] o_tttn;
    logic [ 2: 0] o_eee;
    logic [31: 0] o_dec_displacement;
    logic [31: 0] o_dec_immediate;
    logic o_dec_base_reg_is_present;
    logic [ 2: 0] o_dec_base_reg_index;
    logic o_dec_index_reg_is_present;
    logic [ 2: 0] o_dec_index_reg_index;
    logic [ 2: 0] o_dec_segment_reg_index;
    logic [ 2: 0] o_dec_target_sreg_index;
    logic [ 1: 0] o_dec_sib_scale_factor;
    logic [ 1: 0] o_dec_modrm_mod;
    logic [ 2: 0] o_gpr_bit_width;
    logic o_dec_rep;
    logic o_dec_repne;
    logic o_dec_opsz_32;
    logic o_dec_addrsz_32;

    opcode_groups_pkg::mopcode_t decoded_mopcode;

    dec u_dut (
        .i_ifu_instruction            (i_ifu_instruction),
        .i_ifu_instruction_valid      (i_ifu_instruction_valid),
        .i_ifu_segment_fault          (i_ifu_segment_fault),
        .i_ifu_fifo_count             (i_ifu_fifo_count),
        .i_ifu_eip                    (i_ifu_eip),
        .o_ifu_dec_ready              (o_ifu_dec_ready),
        .o_ifu_dec_fire               (o_ifu_dec_fire),
        .o_ifu_dec_consume_bytes      (o_ifu_dec_consume_bytes),
        .o_ifu_dec_error              (o_ifu_dec_error),
        .o_uop_stage2_valid           (o_uop_stage2_valid),
        .i_uop_stage2_ready           (i_uop_stage2_ready),
        .i_dec_stall                  (i_dec_stall),
        .i_uop_flush                  (i_uop_flush),
        .i_default_size_32            (i_default_size_32),
        .o_mopcode (decoded_mopcode),
        .o_x87_exe_subop              (o_x87_exe_subop),
        .o_x87_sti                    (o_x87_sti),
        .o_x87_mem_access             (o_x87_mem_access),
        .o_x87_is_store               (o_x87_is_store),
        .o_tttn                       (o_tttn),
        .o_eee                        (o_eee),
        .o_dec_displacement           (o_dec_displacement),
        .o_dec_immediate              (o_dec_immediate),
        .o_dec_base_reg_is_present    (o_dec_base_reg_is_present),
        .o_dec_base_reg_index         (o_dec_base_reg_index),
        .o_dec_index_reg_is_present   (o_dec_index_reg_is_present),
        .o_dec_index_reg_index        (o_dec_index_reg_index),
        .o_dec_segment_reg_index      (o_dec_segment_reg_index),
        .o_dec_target_sreg_index      (o_dec_target_sreg_index),
        .o_dec_sib_scale_factor       (o_dec_sib_scale_factor),
        .o_dec_modrm_mod              (o_dec_modrm_mod),
        .o_gpr_bit_width              (o_gpr_bit_width),
        .o_dec_rep                    (o_dec_rep),
        .o_dec_repne                  (o_dec_repne),
        .o_dec_opsz_32                (o_dec_opsz_32),
        .o_dec_addrsz_32              (o_dec_addrsz_32),
        .o_mmx_subop                  (),
        .o_mmx_mem_store              (),
        .clk                          (clk),
        .rst_n                        (rst_n)
    );

    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    event timeout_event;

    // Load an instruction byte window into the decoder and check that it fires.
    // Operation:
    //   - Drive the stimulus/control signals i_ifu_instruction[1], i_ifu_instruction[2], i_ifu_instruction[3] to their programmed values.
    //   - Drive i_ifu_fifo_count from {2'b0, count}.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Advance to the next falling edge of the clock.
    task automatic drive_instruction(
        input  logic [7: 0] b0,
        input  logic [7: 0] b1,
        input  logic [7: 0] b2,
        input  logic [7: 0] b3,
        input  logic [3: 0] count
    );

        // For block: Iterate over int i = 0; i < 16; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 16; i++) begin
            i_ifu_instruction[i] = 8'h00;
        end
        i_ifu_instruction[0]  = b0;
        i_ifu_instruction[1]  = b1;
        i_ifu_instruction[2]  = b2;
        i_ifu_instruction[3]  = b3;
        i_ifu_fifo_count      = {2'b0, count};
        i_ifu_instruction_valid = 1'b1;
        begin
            bit fired;
            fired = 1'b0;

            // Fork block: Launch concurrent threads and wait for all branches to complete before continuing.
            fork
                begin
                    repeat (20) @(posedge clk);
                    ->timeout_event;
                end
                begin
                    @(o_ifu_dec_fire);
                    fired = 1'b1;
                end
            join_any
            disable fork;
            if (!fired) begin
                $display("FAIL dec_tb: instruction %0h %0h %0h %0h did not fire",
                         b0, b1, b2, b3);
                $finish(1);
            end
        end
        i_ifu_instruction_valid = 1'b0;
        @(negedge clk);
    endtask

    // Main stimulus: drive representative instruction windows and verify decode outputs.
    // Verification objectives:
    //   - Verify recognition of multiple instruction classes by the top-level decoder and byte consumption
    //   - Verify hit flags for NOP, MMX PADDB, CMOVcc, and rejected SIMD encodings
    // Key checkpoints:
    //   - Each instruction hits the correct opcode without crosstalk
    //   - NOP byte consumption and summary signals are correct
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, i_ifu_instruction_valid, i_ifu_segment_fault to their programmed values.
    //   - Drive i_ifu_fifo_count from 6'd0.
    //   - Drive i_ifu_eip from 32'd0.
    //   - Drive the stimulus/control signals i_uop_stage2_ready, i_dec_stall, i_uop_flush, i_default_size_32 to their programmed values.
    //   - Iterate over int i = 0; i < 16; i++ to apply/check each directed vector or index.
    //   - Advance to the next falling edge of the clock.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    initial begin
        clk                = 1'b0;
        rst_n              = 1'b0;
        i_ifu_instruction_valid = 1'b0;
        i_ifu_segment_fault = 1'b0;
        i_ifu_fifo_count    = 6'd0;
        i_ifu_eip           = 32'd0;
        i_uop_stage2_ready  = 1'b1;
        i_dec_stall         = 1'b0;
        i_uop_flush         = 1'b0;
        i_default_size_32   = 1'b0;

        // For block: Iterate over int i = 0; i < 16; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 16; i++) begin
            i_ifu_instruction[i] = 8'h00;
        end
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);

        // 1-byte legacy opcode: NOP
        drive_instruction(8'h90, 8'h00, 8'h00, 8'h00, 4'd1);
        if (!decoded_mopcode.system_ops.op_nop || (o_ifu_dec_consume_bytes != 4'd1)) begin
            $display("FAIL NOP: nop=%b consume=%0d", decoded_mopcode.system_ops.op_nop, o_ifu_dec_consume_bytes);
            $finish(1);
        end

        // MMX: 0F FC C0 (PADDB mm0, mm0)
        drive_instruction(8'h0F, 8'hFC, 8'hC0, 8'h00, 4'd3);
        if (!decoded_mopcode.mmx.op_mmx_PADDB || !decoded_mopcode.mmx.op_mmx_any) begin
            $display("FAIL MMX PADDB: hit=%b any=%b", decoded_mopcode.mmx.op_mmx_PADDB, decoded_mopcode.mmx.op_mmx_any);
            $finish(1);
        end

        // SSE and mandatory-prefix SIMD encodings must not select MMX.
        drive_instruction(8'hF3, 8'h0F, 8'h58, 8'hC0, 4'd4);
        if (decoded_mopcode.mmx.op_mmx_any) begin
            $display("FAIL SSE ADDSS selected MMX");
            $finish(1);
        end
        drive_instruction(8'h66, 8'h0F, 8'hFC, 8'hC0, 4'd4);
        if (decoded_mopcode.mmx.op_mmx_any) begin
            $display("FAIL SSE PADDB selected MMX");
            $finish(1);
        end

        // P6: 0F 40 C1 (CMOVcc)
        drive_instruction(8'h0F, 8'h40, 8'hC1, 8'h00, 4'd3);
        if (!decoded_mopcode.data.op_x86_CMOVcc) begin
            $display("FAIL CMOVcc: hit=%b", decoded_mopcode.data.op_x86_CMOVcc);
            $finish(1);
        end

        $display("PASS dec_tb");
        $finish;
    end

endmodule
