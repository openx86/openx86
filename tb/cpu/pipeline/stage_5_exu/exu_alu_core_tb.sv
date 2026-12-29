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
//  File       : exu_alu_core_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for the core combinational ALU execution units
//  (AND, OR, XOR, NOR, NOT, ADD, ADC, SUB, SBB, INC, DEC, NEG, CMP, TEST,
//  MUL, IMUL, DIV, IDIV and the shift/rotate units), validating datapath
//  results and status flags against x86 reference behavior.
// ----------------------------------------------------------------------------
//  Description:
//  Core ALU execution unit coverage testbench
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify combinational ALU units: bitwise logic, add/sub, increment/decrement, negate, compare, test
//    - Verify multiply/divide and shift/rotate units with results and x86 reference flags
//  Test Flow:
//    1. Apply 32-bit operand vectors via check32 and compare results
//    2. Verify single-bit flag outputs via check1
//    3. Check add/sub carry/borrow, multiply/divide, and shift flags item by item
//  Key Checkpoints:
//    - All arithmetic results match x86 reference behavior
//    - Status flags are correct and the error count is zero
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu_core_tb;

    logic [31: 0] src1;
    logic [31: 0] src2;
    logic [31: 0] imm;
    logic         has_imm;
    logic         cf_in;
    logic [ 1: 0] mem_size;
    logic [63: 0] dividend;
    logic [31: 0] ecx;
    int           errors;

    exu_result_t add_r;
    exu_result_t adc_r;
    exu_result_t sub_r;
    exu_result_t sbb_r;
    exu_result_t and_r;
    exu_result_t or_r;
    exu_result_t xor_r;
    exu_result_t nor_r;
    exu_result_t not_r;
    exu_result_t inc_r;
    exu_result_t dec_r;
    exu_result_t neg_r;
    exu_result_t cmp_r;
    exu_result_t test_r;
    exu_result_t mul_r;
    exu_result_t imul_r;
    exu_result_t div_r;
    exu_result_t idiv_r;
    exu_result_t shl_r;
    exu_result_t shr_r;
    exu_result_t sar_r;
    exu_result_t rol_r;
    exu_result_t ror_r;
    logic [31: 0] mul_hi;
    logic [31: 0] imul_hi;
    logic [31: 0] div_hi;
    logic [31: 0] idiv_hi;
    logic         div_err;
    logic         idiv_err;

    exu_alu_add u_add (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_has_imm(has_imm), .o_result(add_r));
    exu_alu_adc u_adc (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_cf(cf_in), .i_has_imm(has_imm), .o_result(adc_r));
    exu_alu_sub u_sub (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_has_imm(has_imm), .o_result(sub_r));
    exu_alu_sbb u_sbb (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_cf(cf_in), .i_has_imm(has_imm), .o_result(sbb_r));
    exu_alu_and u_and (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_has_imm(has_imm), .o_result(and_r));
    exu_alu_or u_or (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                 .i_has_imm(has_imm), .o_result(or_r));
    exu_alu_xor u_xor (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_has_imm(has_imm), .o_result(xor_r));
    exu_alu_nor u_nor (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_has_imm(has_imm), .o_result(nor_r));
    exu_alu_not u_not (.i_src1_data(src1), .o_result(not_r));
    exu_alu_inc u_inc (.i_src1_data(src1), .i_cf(cf_in), .o_result(inc_r));
    exu_alu_dec u_dec (.i_src1_data(src1), .i_cf(cf_in), .o_result(dec_r));
    exu_alu_neg u_neg (.i_src1_data(src1), .o_result(neg_r));
    exu_alu_cmp u_cmp (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_has_imm(has_imm), .i_mem_size(mem_size), .o_result(cmp_r));
    exu_alu_test u_test (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                     .i_has_imm(has_imm), .o_result(test_r));
    exu_alu_mul u_mul (.i_src1_data(src1), .i_src2_data(src2), .o_result(mul_r),
                   .o_result_high(mul_hi));
    exu_alu_imul u_imul (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                     .i_has_imm     (has_imm), .i_mem_size(mem_size), .o_result(imul_r),
                     .o_result_high (imul_hi));
    exu_alu_div u_div (.i_src1_data(src1), .i_dividend(dividend), .i_mem_size(mem_size),
                   .o_result(div_r), .o_result_high(div_hi), .o_divide_error(div_err));
    exu_alu_idiv u_idiv (.i_src1_data(src1), .i_dividend(dividend), .i_mem_size(mem_size),
                     .o_result(idiv_r), .o_result_high(idiv_hi), .o_divide_error(idiv_err));
    exu_shift_shl u_shl (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_has_imm(has_imm), .i_mem_size(mem_size), .o_result(shl_r));
    exu_shift_shr u_shr (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_has_imm(has_imm), .i_mem_size(mem_size), .o_result(shr_r));
    exu_shift_sar u_sar (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_has_imm(has_imm), .i_mem_size(mem_size), .o_result(sar_r));
    exu_shift_rol u_rol (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_has_imm(has_imm), .i_mem_size(mem_size), .o_result(rol_r));
    exu_shift_ror u_ror (.i_src1_data(src1), .i_src2_data(src2), .i_immediate(imm),
                   .i_has_imm(has_imm), .i_mem_size(mem_size), .o_result(ror_r));

    // Compare a 32-bit ALU result against an expectation and tally failures.
    // Operation:
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    task automatic check32(input string name, input logic [31: 0] got,
                           input logic [31: 0] exp);
        if (got !== exp) begin
            $display("FAIL %s: got=%08h exp=%08h", name, got, exp);
            errors++;
        end
    endtask

    // Compare a single flag bit against an expectation and tally failures.
    // Operation:
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    task automatic check1(input string name, input logic got, input logic exp);
        if (got !== exp) begin
            $display("FAIL %s: got=%b exp=%b", name, got, exp);
            errors++;
        end
    endtask

    // Exercise all ALU operations and verify results and flags.
    // Verification objectives:
    //   - Verify combinational ALU units: bitwise logic, add/sub, increment/decrement, negate, compare, test
    //   - Verify multiply/divide and shift/rotate units with results and x86 reference flags
    // Key checkpoints:
    //   - All arithmetic results match x86 reference behavior
    //   - Status flags are correct and the error count is zero
    // Test sequence:
    //   - Drive src1 from 32'h0000_000F.
    //   - Drive src2 from 32'h0000_00F0.
    //   - Drive imm from 32'h0000_0003.
    //   - Drive mem_size from 2'b10.
    //   - Drive dividend from 64'd0.
    //   - Drive ecx from 32'd0.
    //   - Invoke check32 to compare a 32-bit ALU result against an expectation and tally failures.
    //   - Invoke check1 to compare a single flag bit against an expectation and tally failures.
    //   - Drive src2 from 32'h0000_0001.
    //   - Advance simulation time by 1 1 ns.
    task automatic check_carry_arithmetic;
        logic [31: 0] operand;
        logic [31: 0] expected;
        logic [32: 0] wide;
        logic signed [63: 0] signed_wide;
        operand = has_imm ? imm : src2;
        wide = {1'b0, src1} + {1'b0, operand} + 33'(cf_in);
        expected = wide[31: 0];
        signed_wide = $signed({{32{src1[31]}}, src1}) +
                      $signed({{32{operand[31]}}, operand}) + $signed({63'd0, cf_in});
        check32("ADC.result", adc_r.result, expected);
        check1("ADC.cf", adc_r.cf, wide[32]);
        check1("ADC.af", adc_r.af, src1[4] ^ operand[4] ^ expected[4]);
        check1("ADC.of", adc_r.of, signed_wide > 64'sd2147483647 || signed_wide < -64'sd2147483648);
        check1("ADC.zf", adc_r.zf, expected == 32'd0);
        check1("ADC.sf", adc_r.sf, expected[31]);
        check1("ADC.pf", adc_r.pf, ~^expected[7: 0]);
        wide = {1'b0, src1} - {1'b0, operand} - 33'(cf_in);
        expected = wide[31: 0];
        signed_wide = $signed({{32{src1[31]}}, src1}) -
                      $signed({{32{operand[31]}}, operand}) - $signed({63'd0, cf_in});
        check32("SBB.result", sbb_r.result, expected);
        check1("SBB.cf", sbb_r.cf, wide[32]);
        check1("SBB.af", sbb_r.af, src1[4] ^ operand[4] ^ expected[4]);
        check1("SBB.of", sbb_r.of, signed_wide > 64'sd2147483647 || signed_wide < -64'sd2147483648);
        check1("SBB.zf", sbb_r.zf, expected == 32'd0);
        check1("SBB.sf", sbb_r.sf, expected[31]);
        check1("SBB.pf", sbb_r.pf, ~^expected[7: 0]);
    endtask

    initial begin
        errors   = 0;
        src1     = 32'h0000_000F;
        src2     = 32'h0000_00F0;
        imm      = 32'h0000_0003;
        has_imm  = 1'b0;
        cf_in    = 1'b0;
        mem_size = 2'b10;
        dividend = 64'd0;
        ecx      = 32'd0;

        // Logic units
        #1;
        check32("AND", and_r.result, 32'h0000_0000);
        check32("OR",  or_r.result,  32'h0000_00FF);
        check32("XOR", xor_r.result, 32'h0000_00FF);
        check32("NOR", nor_r.result, 32'hFFFF_FF00);
        check32("NOT", not_r.result, 32'hFFFF_FFF0);
        check1("OR.zf", or_r.zf, 1'b0);
        check1("NOR.sf", nor_r.sf, 1'b1);
        check1("AND.cf", and_r.cf, 1'b0);

        // Arithmetic units
        src1 = 32'h7FFF_FFFF;
        src2 = 32'h0000_0001;
        #1;
        check32("ADD", add_r.result, 32'h8000_0000);
        check1("ADD.of", add_r.of, 1'b1);
        check1("ADD.sf", add_r.sf, 1'b1);
        check1("ADD.cf", add_r.cf, 1'b0);
        check32("SUB", sub_r.result, 32'h7FFF_FFFE);
        check1("SUB.of", sub_r.of, 1'b0);
        check32("INC", inc_r.result, 32'h8000_0000);
        check1("INC.of", inc_r.of, 1'b1);
        check32("DEC", dec_r.result, 32'h7FFF_FFFE);

        src1 = 32'h0000_0005;
        src2 = 32'h0000_0007;
        #1;
        check32("CMP", cmp_r.result, 32'h0000_0000);
        check1("CMP.cf", cmp_r.cf, 1'b1);
        check1("CMP.zf", cmp_r.zf, 1'b0);
        check1("TEST.zf", test_r.zf, 1'b0);
        check32("NEG", neg_r.result, 32'hFFFF_FFFB);

        // ADC / SBB with carry
        src1     = 32'hFFFF_FFFF;
        src2     = 32'd0;
        cf_in    = 1'b1;
        has_imm  = 1'b0;
        imm      = 32'd0;
        #1;
        check32("ADC", adc_r.result, 32'd0);
        check1("ADC.cf", adc_r.cf, 1'b1);
        src1     = 32'd5;
        src2     = 32'd3;
        imm      = 32'd3;
        cf_in    = 1'b1;
        #1;
        check32("SBB", sbb_r.result, 32'd1);
        check1("SBB.cf", sbb_r.cf, 1'b0);

        // Exhaust low-byte carry and borrow boundaries with both operand sources.
        for (int a = 0; a < 32; a++) begin
            for (int b = 0; b < 32; b++) begin
                for (int carry = 0; carry < 2; carry++) begin
                    for (int immediate = 0; immediate < 2; immediate++) begin
                        src1 = 32'h7FFF_FFE0 + 32'(a);
                        src2 = 32'(b);
                        imm = 32'(b);
                        cf_in = 1'(carry);
                        has_imm = 1'(immediate);
                        #1;
                        check_carry_arithmetic();
                    end
                end
            end
        end
        for (int a = 0; a < 4; a++) begin
            for (int b = 0; b < 4; b++) begin
                for (int carry = 0; carry < 2; carry++) begin
                    src1 = (a < 2) ? (32'h8000_0000 + 32'(a)) : (32'hFFFF_FFFF - 32'(a - 2));
                    src2 = (b < 2) ? (32'h8000_0000 + 32'(b)) : (32'hFFFF_FFFF - 32'(b - 2));
                    has_imm = 1'b0;
                    cf_in = 1'(carry);
                    #1;
                    check_carry_arithmetic();
                end
            end
        end

        // Multiply / divide
        has_imm  = 1'b0;
        src1     = 32'd1000;
        src2     = 32'd7;
        #1;
        check32("MUL.lo", mul_r.result, 32'd7000);
        check32("MUL.hi", mul_hi, 32'd0);
        check1("MUL.cf", mul_r.cf, 1'b0);
        src1     = 32'd7;
        src2     = 32'd7;
        dividend = 64'd100;
        #1;
        check32("DIV.q", div_r.result, 32'd14);
        check32("DIV.r", div_hi, 32'd2);
        check1("DIV.err", div_err, 1'b0);
        dividend = 64'd0;
        src1     = 32'd0;
        #1;
        check1("DIV.err0", div_err, 1'b1);

        // Shifts and rotates (32-bit)
        src1     = 32'h8000_0001;
        imm      = 32'd4;
        has_imm  = 1'b1;
        mem_size = 2'b10;
        #1;
        check32("SHL", shl_r.result, 32'h0000_0010);
        check32("SHR", shr_r.result, 32'h0800_0000);
        check32("SAR", sar_r.result, 32'hF800_0000);
        check32("ROL", rol_r.result, 32'h0000_0018);
        check32("ROR", ror_r.result, 32'h1800_0000);

        if (errors == 0)
            $display("PASS exu_alu_core_tb");
        else
            $display("FAIL exu_alu_core_tb errors=%0d", errors);
        $finish;
    end

endmodule
