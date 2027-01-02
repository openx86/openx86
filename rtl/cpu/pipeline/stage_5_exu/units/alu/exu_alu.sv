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
//  File       : exu_alu.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Execute alu operations and select the result for the decoded opcode.
// ----------------------------------------------------------------------------
//  Description:
//  The combinational subunits operate on the supplied operands. The opcode
//  selects the result and any auxiliary outputs. Unselected operations return zero.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_alu (
    input  logic [5: 0]  i_opcode,
    input  logic [31: 0] i_src1_data,
    input  logic [31: 0] i_src2_data,
    input  logic [31: 0] i_immediate,
    input  logic         i_has_imm,
    input  logic         i_cf,
    input  logic         i_lane_enable,
    input  logic [1: 0]  i_mem_size,
    input  logic [63: 0] i_dividend,
    output exu_result_t  o_result,
    output exu_result_t  o_lane_result,
    output logic [31: 0] o_result_high,
    output logic         o_divide_error
);

    exu_result_t r_add_result;
    exu_alu_add u_add (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_add_result)
    );
    exu_result_t r_sub_result;
    exu_alu_sub u_sub (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_sub_result)
    );
    exu_result_t r_and_result;
    exu_alu_and u_and (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_and_result)
    );
    exu_result_t r_or_result;
    exu_alu_or u_or (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_or_result)
    );
    exu_result_t r_xor_result;
    exu_alu_xor u_xor (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_xor_result)
    );
    exu_result_t r_adc_result;
    exu_alu_adc u_adc (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_cf        (i_cf),
        .i_has_imm   (i_has_imm),
        .o_result    (r_adc_result)
    );
    exu_result_t r_sbb_result;
    exu_alu_sbb u_sbb (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_cf        (i_cf),
        .i_has_imm   (i_has_imm),
        .o_result    (r_sbb_result)
    );
    exu_result_t r_inc_result;
    exu_alu_inc u_inc (
        .i_src1_data (i_src1_data),
        .i_cf        (i_cf),
        .o_result    (r_inc_result)
    );
    exu_result_t r_dec_result;
    exu_alu_dec u_dec (
        .i_src1_data (i_src1_data),
        .i_cf        (i_cf),
        .o_result    (r_dec_result)
    );
    exu_result_t r_neg_result;
    exu_alu_neg u_neg (
        .i_src1_data (i_src1_data),
        .o_result    (r_neg_result)
    );
    exu_result_t r_not_result;
    exu_alu_not u_not (
        .i_src1_data (i_src1_data),
        .o_result    (r_not_result)
    );
    exu_result_t r_cmp_result;
    exu_alu_cmp u_cmp (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .i_mem_size  (i_mem_size),
        .o_result    (r_cmp_result)
    );
    exu_result_t r_test_result;
    exu_alu_test u_test (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_test_result)
    );
    exu_result_t r_mul_result;
    logic        [31: 0] r_mul_result_high;
    wire logic [31: 0] mul_src1 = i_mem_size == 2'b01 ? {16'd0, i_src1_data[15: 0]} : i_src1_data;
    wire logic [31: 0] mul_src2 = i_mem_size == 2'b01 ? {16'd0, i_src2_data[15: 0]} : i_src2_data;
    exu_alu_mul u_mul (
        .i_src1_data   (mul_src1),
        .i_src2_data   (mul_src2),
        .o_result      (r_mul_result),
        .o_result_high (r_mul_result_high)
    );
    exu_result_t r_imul_result;
    logic        [31: 0] r_imul_result_high;
    exu_alu_imul u_imul (
        .i_src1_data   (i_src1_data),
        .i_src2_data   (i_src2_data),
        .i_immediate   (i_immediate),
        .i_has_imm     (i_has_imm),
        .i_mem_size    (i_mem_size),
        .o_result      (r_imul_result),
        .o_result_high (r_imul_result_high)
    );
    exu_result_t r_div_result;
    logic        [31: 0] r_div_result_high;
    logic r_div_divide_error;
    exu_alu_div u_div (
        .i_src1_data    (i_src1_data),
        .i_dividend     (i_dividend),
        .i_mem_size     (i_mem_size),
        .o_result       (r_div_result),
        .o_result_high  (r_div_result_high),
        .o_divide_error (r_div_divide_error)
    );
    exu_result_t r_idiv_result;
    logic        [31: 0] r_idiv_result_high;
    logic r_idiv_divide_error;
    exu_alu_idiv u_idiv (
        .i_src1_data    (i_src1_data),
        .i_dividend     (i_dividend),
        .i_mem_size     (i_mem_size),
        .o_result       (r_idiv_result),
        .o_result_high  (r_idiv_result_high),
        .o_divide_error (r_idiv_divide_error)
    );
    exu_result_t r_nor_result;
    exu_alu_nor u_nor (
        .i_src1_data (i_src1_data),
        .i_src2_data (i_src2_data),
        .i_immediate (i_immediate),
        .i_has_imm   (i_has_imm),
        .o_result    (r_nor_result)
    );

    always_comb begin
        o_result = '0;
        case (i_opcode)
            `UOP_ADD : o_result = r_add_result;
            `UOP_SUB : o_result = r_sub_result;
            `UOP_AND : o_result = r_and_result;
            `UOP_OR  : o_result = r_or_result;
            `UOP_XOR : o_result = r_xor_result;
            `UOP_ADC : o_result = r_adc_result;
            `UOP_SBB : o_result = r_sbb_result;
            `UOP_INC : o_result = r_inc_result;
            `UOP_DEC : o_result = r_dec_result;
            `UOP_NEG : o_result = r_neg_result;
            `UOP_NOT : o_result = r_not_result;
            `UOP_CMP : o_result = r_cmp_result;
            `UOP_TEST: o_result = r_test_result;
            `UOP_MUL : o_result = r_mul_result;
            `UOP_IMUL: o_result = r_imul_result;
            `UOP_DIV : o_result = r_div_result;
            `UOP_IDIV: o_result = r_idiv_result;
            `UOP_NOR : o_result = r_nor_result;
            default  : ;
        endcase
    end
    always_comb begin
        o_result_high = '0;
        case (i_opcode)
            `UOP_MUL : o_result_high = r_mul_result_high;
            `UOP_IMUL: o_result_high = r_imul_result_high;
            `UOP_DIV : o_result_high = r_div_result_high;
            `UOP_IDIV: o_result_high = r_idiv_result_high;
            default  : ;
        endcase
    end
    always_comb begin
        o_divide_error = '0;
        case (i_opcode)
            `UOP_DIV : o_divide_error = r_div_divide_error;
            `UOP_IDIV: o_divide_error = r_idiv_divide_error;
            default  : ;
        endcase
    end
    // Width-aware arithmetic and flags for register lanes and memory RMW.
    wire logic lane_byte = i_mem_size == 2'b00;
    wire logic lane_word = i_mem_size == 2'b01;
    wire logic [4: 0] lane_sign_index = lane_byte ? 5'd7 : lane_word ? 5'd15 : 5'd31;
    wire logic lane_ci = (i_opcode == `UOP_ADC || i_opcode == `UOP_SBB) && i_cf;
    logic lane_is_sub;
    logic [32: 0] lane_sum33, lane_diff33;
    logic [4: 0] lane_low_nibble_sum, lane_low_nibble_diff;
    logic [31: 0] lane_res;
    logic lane_cf, lane_pf, lane_af, lane_zf, lane_sf, lane_of;
    assign lane_is_sub = (i_opcode == `UOP_SUB) | (i_opcode == `UOP_SBB) |
                         (i_opcode == `UOP_CMP) | (i_opcode == `UOP_DEC) |
                         (i_opcode == `UOP_NEG);

    assign lane_sum33           = {1'b0, i_src1_data} + {1'b0, i_src2_data} + {32'h0, lane_ci};
    assign lane_diff33          = {1'b0, i_src1_data} - {1'b0, i_src2_data} - {32'h0, lane_ci};
    assign lane_low_nibble_sum  = {1'b0, i_src1_data[ 3: 0]} + {1'b0, i_src2_data[ 3: 0]} + {4'h0, lane_ci};
    assign lane_low_nibble_diff = {1'b0, i_src1_data[ 3: 0]} - {1'b0, i_src2_data[ 3: 0]} - {4'h0, lane_ci};

    // Functional block: Compute the ALU result and status flags for the current uop.
    always_comb begin
        lane_res = 32'd0;
        lane_cf  = 1'b0;
        lane_of  = 1'b0;
        lane_af  = 1'b0;
        lane_zf  = 1'b0;
        lane_sf  = 1'b0;
        lane_pf  = 1'b0;
        if (i_lane_enable) begin
            unique case (i_opcode)
                `UOP_ADD, `UOP_ADC: begin
                    lane_res = lane_sum33[31: 0];
                    lane_cf  = (lane_byte) ? lane_sum33[8] :
                              (lane_word) ? lane_sum33[16] : lane_sum33[32];
                    lane_of  = ((i_src1_data[lane_sign_index] == i_src2_data[lane_sign_index]) &
                               (lane_res[lane_sign_index] != i_src1_data[lane_sign_index]));
                    lane_af  = lane_low_nibble_sum[4];
                end
                `UOP_SUB, `UOP_SBB, `UOP_CMP, `UOP_NEG: begin
                    lane_res = lane_diff33[31: 0];
                    lane_cf  = (lane_byte) ? lane_diff33[8] :
                              (lane_word) ? lane_diff33[16] : lane_diff33[32];
                    lane_of  = ((i_src1_data[lane_sign_index] != i_src2_data[lane_sign_index]) &
                               (lane_res[lane_sign_index] != i_src1_data[lane_sign_index]));
                    lane_af  = lane_low_nibble_diff[4];
                end
                `UOP_AND, `UOP_OR, `UOP_XOR, `UOP_TEST: begin
                    lane_res = (i_opcode == `UOP_AND) ? (i_src1_data & i_src2_data) :
                               (i_opcode == `UOP_OR)  ? (i_src1_data | i_src2_data) :
                               (i_opcode == `UOP_XOR) ? (i_src1_data ^ i_src2_data) :
                                                        (i_src1_data & i_src2_data);
                    lane_cf = 1'b0;
                    lane_of = 1'b0;
                    lane_af = 1'b0;
                end
                `UOP_INC, `UOP_DEC: begin
                    lane_res = lane_is_sub ? (i_src1_data - 32'd1) : (i_src1_data + 32'd1);
                    lane_cf  = i_cf; // INC/DEC do not modify CF
                    lane_of  = lane_is_sub ?
                              ((i_src1_data[lane_sign_index] == 1'b1) &
                               (lane_res[lane_sign_index] == 1'b0)) :
                              ((i_src1_data[lane_sign_index] == 1'b0) &
                               (lane_res[lane_sign_index] == 1'b1));
                    lane_af  = lane_is_sub ? (i_src1_data[ 3: 0] == 4'h0) : (i_src1_data[ 3: 0] == 4'hF);
                end
                `UOP_NOT: begin
                    lane_res = ~i_src1_data;
                end
                `UOP_MOV: begin
                    // MOV r/m, r/imm: result = masked source operand (i_src2_data)
                    lane_res = i_src2_data;
                end
                default: lane_res = 32'd0;
            endcase
            lane_zf = ((lane_byte) ? (lane_res[ 7: 0] == 8'h0) :
                      (lane_word) ? (lane_res[15: 0] == 16'h0) :
                      (lane_res == 32'h0));
            lane_sf = lane_res[lane_sign_index];
            lane_pf = compute_pf(lane_res);
        end
    end

    always_comb begin
        o_lane_result = '0;
        o_lane_result.result = lane_res;
        o_lane_result.cf = lane_cf;
        o_lane_result.pf = lane_pf;
        o_lane_result.af = lane_af;
        o_lane_result.zf = lane_zf;
        o_lane_result.sf = lane_sf;
        o_lane_result.of = lane_of;
    end
endmodule
