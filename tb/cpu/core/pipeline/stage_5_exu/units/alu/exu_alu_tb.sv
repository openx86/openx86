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
//  File       : exu_alu_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check ALU selection and operand-width flags.
// ----------------------------------------------------------------------------
//  Description:
//  Exercise arithmetic at byte, word and doubleword widths, then check
//  division errors and unsupported opcodes.
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu_tb;
    logic [5: 0] opcode;
    logic [31: 0] src1, src2, immediate;
    logic [63: 0] dividend;
    logic [1: 0] size;
    logic has_imm, cf, lane_enable;
    exu_result_t result, lane_result;
    logic [31: 0] result_high;
    logic divide_error;
    logic [32: 0] wide;
    logic [31: 0] mask, a, b, expected;
    logic expected_cf, expected_of, expected_af, subtract_op, carry_in;
    int width_bits;

    exu_alu dut (
        .i_opcode       (opcode),
        .i_src1_data    (src1),
        .i_src2_data    (src2),
        .i_immediate    (immediate),
        .i_has_imm      (has_imm),
        .i_cf           (cf),
        .i_lane_enable  (lane_enable),
        .i_mem_size     (size),
        .i_dividend     (dividend),
        .o_result       (result),
        .o_lane_result  (lane_result),
        .o_result_high  (result_high),
        .o_divide_error (divide_error)
    );

    task automatic check_arithmetic(
        input logic [5: 0] op,
        input logic [31: 0] lhs,
        input logic [31: 0] rhs,
        input logic carry
    );
        opcode = op;
        src1 = lhs & mask;
        src2 = rhs & mask;
        cf = carry;
        subtract_op = op == `UOP_SUB || op == `UOP_SBB;
        carry_in = (op == `UOP_ADC || op == `UOP_SBB) && carry;
        if (subtract_op)
            wide = {1'b0, src1} - {1'b0, src2} - {32'd0, carry_in};
        else
            wide = {1'b0, src1} + {1'b0, src2} + {32'd0, carry_in};
        expected = wide[31: 0] & mask;
        expected_cf = subtract_op ? ({1'b0, src1} < ({1'b0, src2} + {32'd0, carry_in})) :
                                    ((wide >> width_bits) != 0);
        expected_of = subtract_op ?
            ((src1[width_bits-1] != src2[width_bits-1]) &&
             (expected[width_bits-1] != src1[width_bits-1])) :
            ((src1[width_bits-1] == src2[width_bits-1]) &&
             (expected[width_bits-1] != src1[width_bits-1]));
        expected_af = src1[4] ^ src2[4] ^ expected[4];
        #1;
        if ((lane_result.result & mask) != expected || lane_result.cf != expected_cf ||
            lane_result.of != expected_of || lane_result.af != expected_af ||
            lane_result.zf != (expected == 0) || lane_result.sf != expected[width_bits-1])
            $fatal(1, "ALU lane mismatch op=%0d size=%0d", op, size);
    endtask

    initial begin
        opcode = '0;
        src1 = '0;
        src2 = '0;
        immediate = '0;
        dividend = '0;
        size = '0;
        has_imm = 1'b0;
        cf = 1'b0;
        lane_enable = 1'b1;
        for (int n = 0; n < 3; n++) begin
            size = 2'(n);
            width_bits = n == 0 ? 8 : n == 1 ? 16 : 32;
            mask = 32'hffff_ffff >> (32 - width_bits);
            check_arithmetic(`UOP_ADD, mask, 32'd1, 1'b0);
            check_arithmetic(`UOP_ADC, mask >> 1, 32'd0, 1'b1);
            check_arithmetic(`UOP_SUB, 32'd0, 32'd1, 1'b0);
            check_arithmetic(`UOP_SBB, 32'd0, mask, 1'b1);
        end
        opcode = `UOP_DIV;
        src1 = 32'd0;
        dividend = 64'd10;
        #1;
        if (!divide_error) $fatal(1, "Missing divide error");
        src1 = 32'd3;
        #1;
        if (divide_error || result.result != 32'd3 || result_high != 32'd1)
            $fatal(1, "Division result mismatch");
        opcode = 6'h3f;
        lane_enable = 1'b0;
        #1;
        if (result != '0 || lane_result != '0 || divide_error)
            $fatal(1, "Unexpected result for unsupported opcode");
        $display("exu_alu_tb PASS");
        $finish;
    end
endmodule
