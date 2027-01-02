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
//  File       : uop_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-02 09:09:07 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify decode, conversion and queuing integration.
// ----------------------------------------------------------------------------
//  Description:
//  Checks NOP and MOV immediate, backpressure, EIP and flush.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module uop_tb;
    logic                    clk;
    logic                    rst_n;
    logic [15: 0][7: 0]      instruction;
    logic                    instruction_valid;
    logic [5: 0]             count;
    logic [31: 0]            eip;
    logic [3: 0]             consume;
    logic                    dec_error;
    logic                    flush;
    logic                    valid;
    logic                    reg_ready;
    logic                    stall;
    micro_op_t               uop_data;

    logic [ 2: 0]      w_dec_base_reg_index;
    logic              w_dec_base_reg_is_present;
    logic [31: 0]      w_dec_displacement;
    logic [31: 0]      w_dec_immediate;
    logic [ 2: 0]      w_dec_index_reg_index;
    logic              w_dec_index_reg_is_present;
    logic [ 1: 0]      w_dec_modrm_mod;
    logic [ 2: 0]      w_dec_segment_reg_index;
    logic [ 2: 0]      w_dec_target_sreg_index;
    logic [ 1: 0]      w_dec_sib_scale_factor;
    logic [ 2: 0]      w_gpr_bit_width;
    logic              w_dec_rep;
    logic              w_dec_repne;
    logic              w_dec_lock;
    logic              w_dec_opsz_32;
    logic              w_dec_addrsz_32;
    logic [ 2: 0]      w_eee;
    logic [ 5: 0]      w_x87_exe_subop;
    logic [ 2: 0]      w_x87_sti;
    logic              w_x87_mem_access;
    logic              w_x87_is_store;
    logic              w_x87_mem64;
    logic [10: 0]      w_x87_opcode;
    logic [ 1: 0]      w_x87_int_mem;
    logic [ 5: 0]      w_mmx_subop;
    logic              w_mmx_mem_store;
    logic [ 3: 0]      w_tttn;

    logic       uop_stage2_valid;
    logic uop_stage2_ready;
    logic ifu_dec_ready_raw;
    logic ifu_dec_fire_raw;

    // Fire is the decode consumption event. FSM advance, IFU EIP advance, IFU instruction pop, and queue push
    // must all observe the same event; previously only fire was gated by ~i_stall while the FSM used the raw condition,
    // so when fire collided with a stall cycle, IFU did not consume and the decoder decoded the same instruction twice (the true cause of
    // the progA add double-execution, silently masked by sticky in the static-fingerprint era). Stall is now applied consistently
    // to the FSM (can_fire_to_uop & ~i_dec_stall), keeping all four parties in agreement on the same cycle; during stalls
    // decode stays in READY, and backpressure is shared by o_stage2_ready (queue full) and i_stall
    // together.
    wire logic                    dec_ready = ifu_dec_ready_raw;
    wire logic                    dec_fire = ifu_dec_fire_raw;

    opcode_groups_pkg::mopcode_t decoded_mopcode;

    dec u_dec (
        .i_ifu_instruction            (instruction),
        .i_ifu_instruction_valid      (instruction_valid),
        .i_ifu_segment_fault          (1'b0),
        .i_ifu_fifo_count             (count),
        .i_ifu_eip                    (eip),
        .i_dec_stall                  (stall),
        .o_ifu_dec_ready              (ifu_dec_ready_raw),
        .o_ifu_dec_fire               (ifu_dec_fire_raw),
        .o_ifu_dec_consume_bytes      (consume),
        .o_ifu_dec_error              (dec_error),
        .o_uop_stage2_valid           (uop_stage2_valid),
        .i_uop_stage2_ready           (uop_stage2_ready),
        .i_uop_flush                  (flush),
        .i_default_size_32            (1'b0),
        .o_dec_base_reg_index         (w_dec_base_reg_index),
        .o_dec_base_reg_is_present    (w_dec_base_reg_is_present),
        .o_dec_displacement           (w_dec_displacement),
        .o_dec_immediate              (w_dec_immediate),
        .o_dec_index_reg_index        (w_dec_index_reg_index),
        .o_dec_index_reg_is_present   (w_dec_index_reg_is_present),
        .o_dec_modrm_mod              (w_dec_modrm_mod),
        .o_dec_segment_reg_index      (w_dec_segment_reg_index),
        .o_dec_target_sreg_index      (w_dec_target_sreg_index),
        .o_dec_sib_scale_factor       (w_dec_sib_scale_factor),
        .o_gpr_bit_width              (w_gpr_bit_width),
        .o_dec_rep                    (w_dec_rep),
        .o_dec_repne                  (w_dec_repne),
        .o_dec_lock                   (w_dec_lock),
        .o_dec_opsz_32                (w_dec_opsz_32),
        .o_dec_addrsz_32              (w_dec_addrsz_32),
        .o_eee                        (w_eee),
        .o_mopcode (decoded_mopcode),
        .o_x87_exe_subop              (w_x87_exe_subop),
        .o_x87_sti                    (w_x87_sti),
        .o_x87_mem_access             (w_x87_mem_access),
        .o_x87_is_store               (w_x87_is_store),
        .o_x87_mem64                  (w_x87_mem64),
        .o_x87_opcode                 (w_x87_opcode),
        .o_x87_int_mem                (w_x87_int_mem),
        .o_mmx_subop                  (w_mmx_subop),
        .o_mmx_mem_store              (w_mmx_mem_store),
        .o_tttn                       (w_tttn),
        .clk                          (clk),
        .rst_n                        (rst_n)
    );

    uop u_uop (
        .i_mopcode (decoded_mopcode),
        .i_x87_exe_subop              (w_x87_exe_subop),
        .i_x87_sti                    (w_x87_sti),
        .i_x87_mem_access             (w_x87_mem_access),
        .i_x87_is_store               (w_x87_is_store),
        .i_x87_mem64                  (w_x87_mem64),
        .i_x87_opcode                 (w_x87_opcode),
        .i_x87_int_mem                (w_x87_int_mem),
        .i_mmx_subop                  (w_mmx_subop),
        .i_mmx_mem_store              (w_mmx_mem_store),
        .i_tttn                       (w_tttn),
        .i_eee                        (w_eee),
        .i_insn_eip                   (eip),
        .i_insn_len                   (consume),
        .i_dec_displacement           (w_dec_displacement),
        .i_dec_immediate              (w_dec_immediate),
        .i_dec_base_reg_is_present    (w_dec_base_reg_is_present),
        .i_dec_base_reg_index         (w_dec_base_reg_index),
        .i_dec_index_reg_is_present   (w_dec_index_reg_is_present),
        .i_dec_index_reg_index        (w_dec_index_reg_index),
        .i_dec_segment_reg_index      (w_dec_segment_reg_index),
        .i_dec_target_sreg_index      (w_dec_target_sreg_index),
        .i_dec_sib_scale_factor       (w_dec_sib_scale_factor),
        .i_dec_modrm_mod              (w_dec_modrm_mod),
        .i_gpr_bit_width              (w_gpr_bit_width),
        .i_dec_rep                    (w_dec_rep),
        .i_dec_repne                  (w_dec_repne),
        .i_dec_lock                   (w_dec_lock),
        .i_dec_opsz_32                (w_dec_opsz_32),
        .i_dec_addrsz_32              (w_dec_addrsz_32),
        .i_stage2_valid               (uop_stage2_valid),
        .i_stage2_fire            (ifu_dec_fire_raw),
        .i_flush                  (flush),
        .o_stage2_ready           (uop_stage2_ready),
        .o_stage_valid            (valid),
        .o_uop                    (uop_data),
        .i_stage4_ready           (reg_ready),
        .clk                      (clk),
        .rst_n                    (rst_n)
    );



    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic issue(input logic [23: 0] bytes, input logic [3: 0] length);
        instruction       = '0;
        instruction[0]    = bytes[7: 0];
        instruction[1]    = bytes[15: 8];
        instruction[2]    = bytes[23:16];
        count             = {2'b00, length};
        instruction_valid = 1'b1;
        #1;
        if (!valid || dec_fire || uop_stage2_ready || dec_error || consume != length)
            $fatal(1, "FAIL: stalled decode");
    endtask

    task automatic consume_uop;
        reg_ready = 1'b1;
        #1;
        if (!dec_fire || !valid)
            $fatal(1, "FAIL: transfer handshake");
        @(negedge clk);
        instruction_valid = 1'b0;
        count = '0;
        reg_ready = 1'b0;
    endtask

    initial begin
        rst_n             = 1'b0;
        instruction       = '0;
        instruction_valid = 1'b0;
        count             = '0;
        eip               = 32'h1000;
        flush             = 1'b0;
        reg_ready         = 1'b0;
        stall             = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        issue(24'h000090, 4'd1);
        if (!valid || uop_data.uopcode !== `UOP_NOP || uop_data.uop_insn_eip !== 32'h1000)
            $fatal(1, "FAIL: NOP conversion");
        repeat (2) @(negedge clk);
        if (!valid || uop_data.uopcode !== `UOP_NOP)
            $fatal(1, "FAIL: uop changed while stalled");
        consume_uop();
        eip = 32'h1001;
        issue(24'h1234B8, 4'd3);
        if (!valid || uop_data.uopcode !== `UOP_MOV || uop_data.uop_immediate[15:0] !== 16'h1234 ||
            uop_data.uop_insn_eip !== 32'h1001 || uop_data.uop_next_eip !== 32'h1004)
            $fatal(1, "FAIL: immediate conversion");
        flush = 1'b1;
        reg_ready = 1'b1;
        #1;
        if (dec_fire || !valid)
            $fatal(1, "FAIL: flush must prevent decode consumption");
        @(negedge clk);
        instruction_valid = 1'b0;
        #1;
        if (valid)
            $fatal(1, "FAIL: invalid uop still visible");
        $display("uop_tb PASS");
        $finish;
    end
    if (1) begin : decode_checks
        logic nop, move, decode_valid;
        logic stage_ready, stage_valid, exu_ready, decode_flush;
        micro_op_t uop;
        opcode_groups_pkg::mopcode_t test_mopcode;
        always_comb begin
            test_mopcode = '0;
            test_mopcode.data.op_mov_imm_to_reg = move;
            test_mopcode.system_ops.op_nop = nop;
        end
        uop dut (
            .i_mopcode (test_mopcode),
            .i_x87_exe_subop              ('0),
            .i_x87_sti                    ('0),
            .i_x87_mem_access             ('0),
            .i_x87_is_store               ('0),
            .i_x87_mem64                  ('0),
            .i_x87_opcode                 ('0),
            .i_x87_int_mem                ('0),
            .i_mmx_subop                  ('0),
            .i_mmx_mem_store              ('0),
            .i_tttn                       ('0),
            .i_eee                        ('0),
            .i_insn_eip                   (32'h1000),
            .i_insn_len                   (4'd3),
            .i_dec_displacement           ('0),
            .i_dec_immediate              (32'h1234),
            .i_dec_base_reg_is_present    (1'b1),
            .i_dec_base_reg_index         (3'd1),
            .i_dec_index_reg_is_present   ('0),
            .i_dec_index_reg_index        ('0),
            .i_dec_segment_reg_index      ('0),
            .i_dec_target_sreg_index      ('0),
            .i_dec_sib_scale_factor       ('0),
            .i_dec_modrm_mod              ('0),
            .i_gpr_bit_width              (`bit_width_gpr_16),
            .i_dec_rep                    ('0),
            .i_dec_repne                  ('0),
            .i_dec_lock                   ('0),
            .i_dec_opsz_32                ('0),
            .i_dec_addrsz_32              ('0),
            .i_stage2_valid               (decode_valid),
            .i_stage2_fire                (1'b0),
            .i_flush                      (decode_flush),
            .o_stage2_ready               (stage_ready),
            .o_stage_valid                (stage_valid),
            .i_stage4_ready               (exu_ready),
            .clk                          (1'b0),
            .rst_n                        (1'b1),
            .o_uop                        (uop)
        );

        initial begin
            exu_ready = 1'b0;
            decode_flush = 1'b0;
            nop = 1'b1;
            move = 1'b0;
            decode_valid = 1'b1;
            #1;
            if (!uop.uop_valid || uop.uopcode !== `UOP_NOP)
                $fatal(1, "FAIL: NOP conversion");
            if (stage_ready || !stage_valid)
                $fatal(1, "FAIL: stalled transfer");
            exu_ready = 1'b1;
            decode_flush = 1'b1;
            nop = 1'b0;
            move = 1'b1;
            #1;
            if (!uop.uop_valid || uop.uopcode !== `UOP_MOV || !uop.uop_has_imm ||
                uop.uop_immediate !== 32'h1234 || uop.uop_dest_reg !== 3'd1 ||
                uop.uop_next_eip !== 32'h1003)
                $fatal(1, "FAIL: immediate register move");
            if (!stage_ready || !stage_valid)
                $fatal(1, "FAIL: branch transfer during flush");
            decode_valid = 1'b0;
            #1;
            if (uop.uop_valid)
                $fatal(1, "FAIL: invalid decode generated a valid uop");

        end
    end
endmodule
