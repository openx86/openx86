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
//  File       : exu_x87_alu.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-02 07:57:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Extended-precision x87 arithmetic and exception flags.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_op_add, i_op_sub, i_op_mul, i_op_div,
//  i_op_sqrt, i_op_round, i_op_rem, among others.
//
//  The output interface includes o_result, o_exceptions, o_rounded_up,
//  o_divide_by_zero, o_invalid_op and o_remainder_cc.
//
//  Selection logic uses case decoding on i_round_mode, precision and rc.
//
//  Continuous assignments include o_divide_by_zero = o_exceptions[2];
//  o_invalid_op = o_exceptions[0]; o_exceptions = flags; o_rounded_up =
//  rounded_up; o_remainder_cc = remainder_cc.
//
//  Helper functions used by the module include f_normalize, f_shift_jam and
//  f_pack.
// ============================================================================

module exu_x87_alu (
    input  logic         i_op_add, // Selects the add operation
    input  logic         i_op_sub, // Selects the subtraction operation
    input  logic         i_op_mul, // Selects the multiplication operation
    input  logic         i_op_div, // Selects the division operation
    input  logic         i_op_sqrt, // Selects the square root operation
    input  logic         i_op_round, // Selects the rounding operation
    input  logic         i_op_rem, // Selects the remainder operation
    input  logic         i_rem_nearest, // Selects nearest-integer rounding for the remainder
    input  logic         i_op_scale, // Selects the scale operation
    input  logic [1: 0]  i_round_mode, // Rounding mode
    input  logic [1: 0]  i_precision, // Precision
    input  logic [5: 0]  i_exception_mask, // Exception mask
    input  logic [79: 0] i_st0, // Value of x87 stack register ST0
    input  logic [79: 0] i_sti, // Value of the selected x87 stack register
    output logic [79: 0] o_result, // Computed result
    output logic [5: 0]  o_exceptions, // Exception flags for the result
    output logic         o_rounded_up, // Indicates the result was rounded up
    output logic         o_divide_by_zero, // Indicates a divide-by-zero exception
    output logic         o_invalid_op, // Indicates an invalid operation
    output logic [3: 0]  o_remainder_cc // Remainder condition codes
);

    function automatic logic [95: 0] f_normalize(input logic [79: 0] value);
        int exponent;
        int shift;
        logic [63: 0] sig;
        exponent = (value[78: 64] == 15'd0 ? 1 : int'(value[78: 64])) - 16383;
        sig = value[63: 0];
        shift = 0;
        for (int k = 0; k < 64; k++)
            if (sig[k]) shift = 63 - k;
        sig = sig << shift;
        exponent = exponent - shift;
        return {32'(exponent), sig};
    endfunction

    function automatic logic [127: 0] f_shift_jam(input logic [127: 0] value, input int shift);
        logic [127: 0] shifted;
        logic sticky;
        if (shift <= 0)
            return value;
        if (shift >= 128)
            return {127'd0, |value};
        shifted = value >> shift;
        sticky = |(value << (128 - shift));
        shifted[0] = shifted[0] | sticky;
        return shifted;
    endfunction

    // The magnitude represents magnitude * 2**scale. Round once at the
    // selected precision, including the extended-format subnormal boundary.
    function automatic logic [86: 0] f_pack(
        input logic [127: 0] magnitude, input int scale, input logic sign,
        input logic [1: 0] precision, input logic [1: 0] rc, input logic [5: 0] masks
    );
        int msb;
        int exponent;
        int bits;
        int shift;
        logic [127: 0] rounded;
        logic [127: 0] remainder_bits;
        logic [127: 0] halfway;
        logic increment;
        logic [5: 0] flags;
        logic [14: 0] encoded_exp;
        logic [63: 0] sig;
        logic overflow_inf;
        logic unmasked_tiny;
        msb = -1;
        for (int k = 0; k < 128; k++)
            if (magnitude[k]) msb = k;
        flags = 6'd0;
        if (msb < 0)
            return {1'b0, flags, sign, 79'd0};
        case (precision)
            2'b00  : bits = 24;
            2'b10  : bits = 53;
            default: bits = 64;
        endcase
        exponent = scale + msb;
        // An unmasked x87 range exception adjusts the exponent by 24576.
        // Values outside the adjusted format still overflow or underflow.
        unmasked_tiny = exponent < -16382 && exponent >= -40958 && !masks[4];
        if (exponent < -40958 && !masks[4]) begin
            flags[4] = 1'b1;
            flags[5] = 1'b1;
            return {1'b0, flags, sign, 79'd0};
        end
        shift = (((exponent < -16382 && !unmasked_tiny) ? -16382 : exponent) - (bits - 1)) - scale;
        rounded = magnitude;
        remainder_bits = 128'd0;
        halfway = 128'd0;
        if (shift > 0) begin
            rounded = shift >= 128 ? 128'd0 : magnitude >> shift;
            remainder_bits = shift >= 128 ? magnitude : magnitude & ((128'd1 << shift) - 128'd1);
            if (shift <= 128)
                halfway = 128'd1 << (shift - 1);
        end else if (shift < 0) begin
            rounded = magnitude << (-shift);
        end
        case (rc)
            2'b00: increment = shift > 0 && shift <= 128 &&
                              ((remainder_bits > halfway) ||
                               ((remainder_bits == halfway) && rounded[0]));
            2'b01  : increment = sign && (|remainder_bits);
            2'b10  : increment = !sign && (|remainder_bits);
            default: increment = 1'b0;
        endcase
        if (|remainder_bits)
            flags[5] = 1'b1;
        rounded = rounded + 128'(increment);
        if (exponent < -16382 && !unmasked_tiny)
            exponent = -16382;
        if (rounded[bits]) begin
            rounded = rounded >> 1;
            exponent = exponent + 1;
        end
        if (exponent > 16383) begin
            flags[3] = 1'b1;
            if (!masks[3] && exponent <= 40959) begin
                sig = 64'(rounded) << (64 - bits);
                return {increment, flags, sign, 15'(exponent + 16383 - 24576), sig};
            end
            flags[5] = 1'b1;
            overflow_inf = !masks[3] || (rc == 2'b00) || ((rc == 2'b01) && sign) ||
                           ((rc == 2'b10) && !sign);
            if (overflow_inf)
                return {1'b1, flags, sign, 15'h7fff, 64'h8000_0000_0000_0000};
            sig = 64'hffff_ffff_ffff_ffff << (64 - bits);
            return {1'b0, flags, sign, 15'h7ffe, sig};
        end
        sig = 64'(rounded) << (64 - bits);
        if (unmasked_tiny && exponent < -16382) begin
            flags[4] = 1'b1;
            return {increment, flags, sign, 15'(exponent + 16383 + 24576), sig};
        end
        encoded_exp = sig[63] ? 15'(exponent + 16383) : 15'd0;
        if (!sig[63] && (|remainder_bits))
            flags[4] = 1'b1;
        if (sig == 64'd0)
            encoded_exp = 15'd0;
        return {increment, flags, sign, encoded_exp, sig};
    endfunction

    wire logic [95: 0] norm_a = f_normalize(i_st0);
    wire logic [95: 0] norm_b = f_normalize(i_sti);
    int exp_a;
    int exp_b;
    logic [63: 0] sig_a;
    logic [63: 0] sig_b;
    wire logic zero_a = i_st0[78: 0] == 79'd0;
    wire logic zero_b = i_sti[78: 0] == 79'd0;
    wire logic inf_a = i_st0[78: 0] == {15'h7fff, 64'h8000_0000_0000_0000};
    wire logic inf_b = i_sti[78: 0] == {15'h7fff, 64'h8000_0000_0000_0000};
    wire logic nan_a = i_st0[78: 64] == 15'h7fff && i_st0[63] && !inf_a;
    wire logic nan_b = i_sti[78: 64] == 15'h7fff && i_sti[63] && !inf_b;
    wire logic unsupported_a = i_st0[78: 64] != 15'd0 && !i_st0[63];
    wire logic unsupported_b = i_sti[78: 64] != 15'd0 && !i_sti[63];
    wire logic sign_b = i_sti[79] ^ i_op_sub;
    wire logic arithmetic_op = i_op_add || i_op_sub || i_op_mul || i_op_div;
    wire logic add_sub_op = i_op_add || i_op_sub;
    wire logic unsupported_operand = unsupported_a || unsupported_b;
    wire logic nan_operand = nan_a || nan_b;
    wire logic infinite_operand = inf_a || inf_b;
    wire logic invalid_infinite_sum = add_sub_op && inf_a && inf_b && i_st0[79] != sign_b;
    wire logic invalid_infinite_product = i_op_mul && ((inf_a && zero_b) || (inf_b && zero_a));
    wire logic invalid_quotient = i_op_div && ((zero_a && zero_b) || (inf_a && inf_b));
    wire logic invalid_arithmetic = invalid_infinite_sum || invalid_infinite_product || invalid_quotient;
    wire logic denormal_a = i_st0[78: 64] == 15'd0 && !zero_a;
    wire logic denormal_b = i_sti[78: 64] == 15'd0 && !zero_b;
    wire logic divide_zero = i_op_div && zero_b;
    wire logic infinite_sum = add_sub_op && infinite_operand;
    wire logic infinite_product = i_op_mul && infinite_operand;
    wire logic divide_infinite_a = i_op_div && inf_a;
    wire logic divide_infinite_b = i_op_div && inf_b;
    wire logic quotient_sign = i_st0[79] ^ i_sti[79];
    wire logic sqrt_round_op = i_op_sqrt || i_op_round;
    wire logic rem_scale_op = i_op_rem || i_op_scale;
    wire logic finite_nonzero_a = !inf_a && !zero_a;
    wire logic negative_sqrt = i_op_sqrt && i_st0[79] && !zero_a;
    wire logic invalid_remainder = inf_a || zero_b;
    wire logic invalid_scale = inf_b && ((!i_sti[79] && zero_a) || (i_sti[79] && inf_a));
    // Candidate pipeline boundary: register operand classification and normalized
    // operands before arithmetic. Align opcode, masks and exception metadata.

    wire logic a_larger = (exp_a > exp_b) || ((exp_a == exp_b) && (sig_a >= sig_b));
    wire logic [127: 0] large_mag = a_larger ? {61'd0, sig_a, 3'd0} : {61'd0, sig_b, 3'd0};
    wire logic [127: 0] small_mag = a_larger ? f_shift_jam({61'd0, sig_b, 3'd0}, exp_a - exp_b) :
                                               f_shift_jam({61'd0, sig_a, 3'd0}, exp_b - exp_a);
    logic [127: 0] magnitude;
    logic [127: 0] numerator;
    logic [127: 0] quotient;
    logic [63: 0] remainder_sig;
    logic [66: 0] fraction_num;
    logic [66: 0] fraction_q;
    logic [63: 0] fraction_rem;
    logic [135: 0] radicand;
    logic [135: 0] sqrt_root;
    logic [135: 0] sqrt_rem;
    logic [135: 0] sqrt_trial;
    logic [63: 0] integer_part;
    logic [63: 0] discarded;
    logic [63: 0] halfway_int;
    logic round_increment;
    int integer_shift;
    int exponent_difference;
    int scale_count;
    logic [127: 0] rem_numerator;
    logic [127: 0] rem_quotient;
    logic [64: 0] rem_residue;
    logic rem_increment;
    logic [3: 0] remainder_cc;
    logic [86: 0] packed_result;
    logic [5: 0] flags;
    logic result_sign;
    logic rounded_up;
    int scale;

    assign exp_a = int'(norm_a[95: 64]);
    assign exp_b = int'(norm_b[95: 64]);
    assign sig_a = norm_a[63: 0];
    assign sig_b = norm_b[63: 0];
    assign o_divide_by_zero = o_exceptions[2];
    assign o_invalid_op = o_exceptions[0];

    wire logic cond_nan_a_and = nan_a && nan_b;
    wire logic cond_i_st0_ne = i_st0[62] != i_sti[62];
    wire logic cond_i_st0_ne_2 = i_st0[62: 0] != i_sti[62: 0];
    wire logic cond_i_op_add_or = i_op_add || i_op_sub;
    wire logic cond_zero_a_and = zero_a && zero_b;
    wire logic cond_zero_a_or = zero_a || zero_b;
    wire logic cond_exp_a_lt = exp_a < 63;
    wire logic cond_zero_a_and_2 = !zero_a && !inf_b;
    wire logic cond_zero_b_and = !zero_b && exp_b >= 0;
    wire logic cond_exp_b_gt = exp_b >= 16;

    always_comb begin
        o_result = i_st0;
        flags = 6'd0;
        magnitude = 128'd0;
        numerator = 128'd0;
        quotient = 128'd0;
        remainder_sig = 64'd0;
        fraction_num = 67'd0;
        fraction_q = 67'd0;
        fraction_rem = 64'd0;
        radicand = 136'd0;
        sqrt_root = 136'd0;
        sqrt_rem = 136'd0;
        sqrt_trial = 136'd0;
        integer_part = 64'd0;
        discarded = 64'd0;
        halfway_int = 64'd0;
        round_increment = 1'b0;
        integer_shift = 0;
        exponent_difference = exp_a - exp_b;
        scale_count = 0;
        rem_numerator = 128'd0;
        rem_quotient = 128'd0;
        rem_residue = 65'd0;
        rem_increment = 1'b0;
        remainder_cc = 4'd0;
        packed_result = 87'd0;
        result_sign = 1'b0;
        rounded_up = 1'b0;
        scale = 0;
        if (arithmetic_op) begin
            if (unsupported_operand) begin
                o_result = 80'hffff_c000_0000_0000_0000;
                flags[0] = 1'b1;
            end else if (nan_operand) begin
                if (cond_nan_a_and) begin
                    o_result = ((|(cond_i_st0_ne)) === 1'b1)       ? i_st0[62] ? i_st0 : i_sti                   :
                               ((|(cond_i_st0_ne_2)) === 1'b1) ? i_st0[62: 0] > i_sti[62: 0] ? i_st0 : i_sti :
                                                                              i_st0[79] ? i_sti : i_st0;
                end else begin
                    o_result = nan_a ? i_st0 : i_sti;
                end
                o_result[62] = 1'b1;
                flags[0] = (nan_a && !i_st0[62]) || (nan_b && !i_sti[62]);
            end else if (invalid_arithmetic) begin
                o_result = 80'hffff_c000_0000_0000_0000;
                flags[0] = 1'b1;
            end else begin
                flags[1] = denormal_a || denormal_b;
                if (divide_zero)
                    flags[1] = 1'b0;
                // Priority is significant when operation inputs overlap.
                priority case (1'b1)
                    infinite_sum: begin
                        o_result = {inf_a ? i_st0[79] : sign_b, 15'h7fff, 64'h8000_0000_0000_0000};
                    end
                    infinite_product, divide_infinite_a: begin
                        o_result = {quotient_sign, 15'h7fff, 64'h8000_0000_0000_0000};
                    end
                    divide_infinite_b: begin
                        o_result = {quotient_sign, 79'd0};
                    end
                    divide_zero: begin
                        o_result = {quotient_sign, 15'h7fff, 64'h8000_0000_0000_0000};
                        flags[2] = 1'b1;
                    end
                    default: begin
                        if (cond_i_op_add_or) begin
                            if (cond_zero_a_and) begin
                                result_sign = (i_st0[79] == sign_b) ? i_st0[79] : (i_round_mode == 2'b01);
                            end else if (cond_zero_a_or) begin
                                magnitude = zero_a ? {64'd0, sig_b} : {64'd0, sig_a};
                                scale = (zero_a ? exp_b : exp_a) - 63;
                                result_sign = zero_a ? sign_b : i_st0[79];
                            end else begin
                                magnitude = (i_st0[79] == sign_b) ? large_mag + small_mag : large_mag - small_mag;
                                scale = (a_larger ? exp_a : exp_b) - 66;
                                result_sign = a_larger ? i_st0[79] : sign_b;
                                if (magnitude == 128'd0)
                                    result_sign = i_round_mode == 2'b01;
                            end
                        end else if (i_op_mul) begin
                            magnitude = 128'(sig_a) * 128'(sig_b);
                            scale = exp_a + exp_b - 126;
                            result_sign = i_st0[79] ^ i_sti[79];
                        end else begin
                            result_sign = i_st0[79] ^ i_sti[79];
                            if (!zero_a) begin
                                // Long path: quotient and remainder feed rounding.
                                // Candidate boundary after division, before packing.
                                numerator = {sig_a, 64'd0};
                                quotient = numerator / 128'(sig_b);
                                remainder_sig = 64'(numerator % 128'(sig_b));
                                fraction_num = {remainder_sig, 3'd0};
                                fraction_q = fraction_num / 67'(sig_b);
                                fraction_rem = 64'(fraction_num % 67'(sig_b));
                                magnitude = (quotient << 3) | 128'(fraction_q[2: 0]);
                                magnitude[0] = magnitude[0] | (|fraction_rem);
                                scale = exp_a - exp_b - 67;
                            end
                        end
                        // Pack consumes magnitude, scale, sign, precision and masks together.
                        packed_result = f_pack(magnitude, scale, result_sign, i_precision, i_round_mode, i_exception_mask);
                        o_result = packed_result[79: 0];
                        flags = flags | packed_result[85: 80];
                        rounded_up = packed_result[86];
                    end
                endcase
            end
        end
        if (sqrt_round_op) begin
            if (unsupported_a) begin
                o_result = 80'hffff_c000_0000_0000_0000;
                flags[0] = 1'b1;
            end else if (nan_a) begin
                o_result[62] = 1'b1;
                flags[0] = !i_st0[62];
            end else if (negative_sqrt) begin
                o_result = 80'hffff_c000_0000_0000_0000;
                flags[0] = 1'b1;
            end else if (finite_nonzero_a) begin
                flags[1] = i_st0[78: 64] == 15'd0;
                if (i_op_sqrt) begin
                    // Restoring integer square root with three extra rounding bits.
                    radicand = 136'(sig_a) << (69 + (exp_a & 1));
                    for (int k = 67; k >= 0; k--) begin
                        sqrt_rem = (sqrt_rem << 2) | 136'(radicand[2*k +: 2]);
                        sqrt_trial = (sqrt_root << 2) | 136'd1;
                        if (sqrt_rem >= sqrt_trial) begin
                            sqrt_rem = sqrt_rem - sqrt_trial;
                            sqrt_root = (sqrt_root << 1) | 136'd1;
                        end else begin
                            sqrt_root = sqrt_root << 1;
                        end
                    end
                    magnitude = 128'(sqrt_root);
                    magnitude[0] = magnitude[0] | (|sqrt_rem);
                    scale = (exp_a >>> 1) - 66;
                    packed_result = f_pack(magnitude, scale, 1'b0, i_precision, i_round_mode, i_exception_mask);
                    o_result = packed_result[79: 0];
                    flags = flags | packed_result[85: 80];
                    rounded_up = packed_result[86];
                end else if (cond_exp_a_lt) begin
                    // FRNDINT uses the rounding control independently of precision control.
                    integer_shift = 63 - exp_a;
                    integer_part = integer_shift >= 64 ? 64'd0 : sig_a >> integer_shift;
                    discarded = integer_shift >= 64 ? sig_a : sig_a & ((64'd1 << integer_shift) - 64'd1);
                    if (integer_shift <= 64)
                        halfway_int = 64'd1 << (integer_shift - 1);
                    case (i_round_mode)
                        2'b00: round_increment = integer_shift <= 64 &&
                            ((discarded > halfway_int) || ((discarded == halfway_int) && integer_part[0]));
                        2'b01  : round_increment = i_st0[79] && (|discarded);
                        2'b10  : round_increment = !i_st0[79] && (|discarded);
                        default: round_increment = 1'b0;
                    endcase
                    integer_part = integer_part + 64'(round_increment);
                    packed_result = f_pack(128'(integer_part), 0, i_st0[79], 2'b11, i_round_mode, i_exception_mask);
                    o_result = packed_result[79: 0];
                    flags[5] = |discarded;
                    rounded_up = round_increment;
                end
            end
        end
        if (rem_scale_op) begin
            if (unsupported_operand) begin
                o_result = 80'hffff_c000_0000_0000_0000;
                flags[0] = 1'b1;
            end else if (nan_operand) begin
                if (cond_nan_a_and) begin
                    o_result = ((|(cond_i_st0_ne)) === 1'b1)       ? i_st0[62] ? i_st0 : i_sti                   :
                               ((|(cond_i_st0_ne_2)) === 1'b1) ? i_st0[62: 0] > i_sti[62: 0] ? i_st0 : i_sti :
                                                                              i_st0[79] ? i_sti : i_st0;
                end else begin
                    o_result = nan_a ? i_st0 : i_sti;
                end
                o_result[62] = 1'b1;
                flags[0] = (nan_a && !i_st0[62]) || (nan_b && !i_sti[62]);
            end else if (i_op_rem) begin
                if (invalid_remainder) begin
                    o_result = 80'hffff_c000_0000_0000_0000;
                    flags[0] = 1'b1;
                end else begin
                    flags[1] = ((i_st0[78: 64] == 15'd0) && !zero_a) ||
                               ((i_sti[78: 64] == 15'd0) && !zero_b);
                    if (cond_zero_a_and_2) begin
                        result_sign = i_st0[79];
                        if (exponent_difference >= 64) begin
                            // Reduce the exponent by at least 32 bits per partial step.
                            rem_numerator = 128'(sig_a) << 32;
                            rem_residue = 65'(rem_numerator % 128'(sig_b));
                            magnitude = 128'(rem_residue);
                            scale = exp_a - 63 - 32;
                            remainder_cc[2] = 1'b1;
                        end else if (exponent_difference >= 0) begin
                            rem_numerator = 128'(sig_a) << exponent_difference;
                            rem_quotient = rem_numerator / 128'(sig_b);
                            rem_residue = 65'(rem_numerator % 128'(sig_b));
                            rem_increment = i_rem_nearest &&
                                ((rem_residue << 1) > 65'(sig_b) ||
                                 ((rem_residue << 1) == 65'(sig_b) && rem_quotient[0]));
                            if (rem_increment) begin
                                rem_residue = 65'(sig_b) - rem_residue;
                                rem_quotient = rem_quotient + 128'd1;
                                result_sign = !result_sign;
                            end
                            magnitude = 128'(rem_residue);
                            scale = exp_b - 63;
                            {remainder_cc[0], remainder_cc[3], remainder_cc[1]} = rem_quotient[2: 0];
                        end else if (i_rem_nearest && exponent_difference == -1 && sig_a > sig_b) begin
                            rem_residue = (65'(sig_b) << 1) - 65'(sig_a);
                            magnitude = 128'(rem_residue);
                            scale = exp_a - 63;
                            result_sign = !result_sign;
                            remainder_cc[1] = 1'b1;
                        end else begin
                            magnitude = 128'(sig_a);
                            scale = exp_a - 63;
                        end
                        packed_result = f_pack(magnitude, scale, result_sign, 2'b11, 2'b00, i_exception_mask);
                        o_result = packed_result[79: 0];
                        flags = flags | packed_result[85: 80];
                    end
                end
            end else begin
                if (invalid_scale) begin
                    o_result = 80'hffff_c000_0000_0000_0000;
                    flags[0] = 1'b1;
                end else begin
                    flags[1] = ((i_st0[78: 64] == 15'd0) && !zero_a) ||
                               ((i_sti[78: 64] == 15'd0) && !zero_b);
                    if (inf_b) begin
                        o_result = i_sti[79] ? {i_st0[79], 79'd0} :
                                               {i_st0[79], 15'h7fff, 64'h8000_0000_0000_0000};
                    end else if (finite_nonzero_a) begin
                        if (cond_zero_b_and) begin
                            if (cond_exp_b_gt)
                                scale_count = 65536;
                            else
                                scale_count = int'(sig_b >> (63 - exp_b));
                            if (i_sti[79]) scale_count = -scale_count;
                        end
                        packed_result = f_pack(128'(sig_a), exp_a - 63 + scale_count, i_st0[79],
                                               2'b11, i_round_mode, i_exception_mask);
                        o_result = packed_result[79: 0];
                        flags = flags | packed_result[85: 80];
                        rounded_up = packed_result[86];
                    end
                end
            end
            // An unmasked denormal operand stops the operation before rounding.
            if (flags[1] && !i_exception_mask[1]) begin
                flags = 6'h02;
                o_result = i_st0;
                rounded_up = 1'b0;
                remainder_cc = 4'd0;
            end
        end
    end
    assign o_exceptions = flags;
    assign o_rounded_up = rounded_up;
    assign o_remainder_cc = remainder_cc;
endmodule
