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
//  File       : exu_x87_trans.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-02 07:57:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Iterative x87 transcendental arithmetic.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_start, i_accept, i_cancel, i_op, i_st0,
//  i_st1, i_round, among others.
//
//  The output interface includes o_special_op, o_special_a, o_special_b,
//  o_special_exp, o_special_sig, o_special_round, o_busy, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates state_r, op_r, a_r, b_r, rc_r, mask_r, flags_r, inexact_r,
//  range_r, rounded_r, among others.
//
//  Selection logic uses case decoding on quadrant_r, mul_kind_r, rc and
//  state_r.
//
//  Continuous assignments include o_special_op = op_r; o_special_a = a_r;
//  o_special_b = b_r; o_special_exp = exp_a; o_special_sig = sig_a.
//
//  Helper functions used by the module include f_norm, f_qsig, f_msb180,
//  f_pack, f_nan, f_bad, among others.
//
//  Clocked updates include state_r <= IDLE; op_r <= i_op; a_r <= i_st0; b_r <=
//  i_st1; rc_r <= i_round; mask_r <= i_exception_mask.
//
//  The CORDIC angle table uses constant selection and a synchronous read register.
//
//  Interface control equations include o_busy = state_r != IDLE && state_r !=
//  DONE; o_done = state_r == DONE.
// ============================================================================

`include "exu_common.h.sv"

module exu_x87_trans (
    input  logic                           i_start, // Start
    input  logic                           i_accept, // Accept
    input  logic                           i_cancel, // Cancel
    input  logic                   [3: 0]  i_op, // Operation
    input  logic                   [79: 0] i_st0, // Value of x87 stack register ST0
    input  logic                   [79: 0] i_st1, // St1
    input  logic                   [1: 0]  i_round, // Rounding
    input  logic                   [5: 0]  i_exception_mask, // Exception mask
    input  exu_x87_trans_special_t         i_special, // Special
    output logic                   [3: 0]  o_special_op, // Special operation
    output logic                   [79: 0] o_special_a, // Special address
    output logic                   [79: 0] o_special_b, // Special b
    output logic signed            [31: 0] o_special_exp, // Special exp
    output logic                   [63: 0] o_special_sig, // Special sig
    output logic                   [1: 0]  o_special_round, // Special rounding
    output logic                           o_busy, // Indicates the module is busy
    output logic                           o_done, // Done
    output logic                           o_range, // Range
    output logic                   [79: 0] o_result, // Computed result
    output logic                   [79: 0] o_aux, // Auxiliary
    output logic                   [5: 0]  o_exceptions, // Exception flags for the result
    output logic                           o_rounded_up, // Indicates the result was rounded up
    input  logic                           clk, // Module clock
    input  logic                           rst_n // Active-low reset
);

    localparam logic [179: 0] LP_ONE  = 180'd1 << 160; // One constant
    localparam logic [179: 0] LP_PI   = 180'h00003243f6a8885a308d313198a2e03707344a4093822; // Pi constant
    localparam logic [179: 0] LP_PIO2 = 180'h00001921fb54442d18469898cc51701b839a252049c11; // Pio2 constant
    localparam logic [179: 0] LP_PIO4 = 180'h00000c90fdaa22168c234c4c6628b80dc1cd129024e08; // Pio4 constant
    // x87 trigonometric reduction uses a finite approximation of pi.
    localparam logic [179: 0] LP_REDUCE_PIO2 = (LP_PIO2 >> 95) << 95; // Reduce pio2 constant
    localparam logic [179: 0] LP_REDUCE_PIO4 = LP_REDUCE_PIO2 >> 1; // Reduce pio4 constant
    localparam logic [179: 0] LP_LN2  = 180'h00000b17217f7d1cf79abc9e3b39803f2f6af40f34326; // Ln2 constant
    localparam logic [179: 0] LP_LOGE = 180'h0000171547652b82fe1777d0ffda0d23a7d11d6aef551; // Loge constant
    localparam logic [179: 0] LP_CK = 180'h000009b74eda8435e5a67f5f9092bd7fd40e9c288c51a; // Ck constant
    localparam logic [179: 0] LP_HK = 180'h00001351e87200eec232964a4ec8ea7c3df32cc319ed1; // Hk constant
    localparam logic [79: 0] LP_INF = 80'h7fff_8000_0000_0000_0000; // Inf constant
    localparam logic [79: 0] LP_INDEF = 80'hffff_c000_0000_0000_0000; // Indef constant
    localparam logic [79: 0] LP_FPONE = 80'h3fff_8000_0000_0000_0000; // Fpone constant

    function automatic logic [95: 0] f_norm(input logic [79: 0] value);
        int exponent;
        int shift;
        logic [63: 0] sig;
        exponent = (value[78: 64] == 15'd0 ? 1 : int'(value[78: 64])) - 16383;
        sig = value[63: 0];
        shift = 0;
        for (int k = 0; k < 64; k++)
            if (sig[k]) shift = 63 - k;
        return {32'(exponent - shift), sig << shift};
    endfunction

    function automatic logic [179: 0] f_qsig(input logic [63: 0] sig, input int exponent);
        logic [179: 0] value;
        int shift;
        value = 180'(sig) << 97;
        shift = exponent;
        if (shift >= 180 || shift <= -180)
            return 180'd0;
        return shift >= 0 ? value << shift : value >> (-shift);
    endfunction

    function automatic int f_msb180(input logic [179: 0] value);
        int msb;
        msb = -1;
        for (int k = 0; k < 180; k++)
            if (value[k]) msb = k;
        return msb;
    endfunction

    // Round an unsigned integer times 2**scale to extended precision.
    function automatic logic [86: 0] f_pack(
        input logic [341: 0] magnitude, input int scale, input logic sign,
        input logic [1: 0] rc, input logic [5: 0] masks
    );
        int msb;
        int exponent;
        int shift;
        logic [341: 0] rounded;
        logic [341: 0] lost;
        logic [341: 0] half;
        logic increment;
        logic [5: 0] flags;
        logic [14: 0] encoded;
        logic [63: 0] sig;
        logic inf;
        logic unmasked_tiny;
        msb = -1;
        for (int k = 0; k < 342; k++)
            if (magnitude[k]) msb = k;
        flags = 6'd0;
        if (msb < 0)
            return {1'b0, flags, sign, 79'd0};
        exponent = scale + msb;
        unmasked_tiny = exponent < -16382 && exponent >= -40958 && !masks[4];
        if (exponent < -40958 && !masks[4]) begin
            flags[4] = 1'b1;
            flags[5] = 1'b1;
            return {1'b0, flags, sign, 79'd0};
        end
        shift = ((exponent < -16382 && !unmasked_tiny ? -16382 : exponent) - 63) - scale;
        rounded = magnitude;
        lost = 342'd0;
        half = 342'd0;
        if (shift > 0) begin
            rounded = shift >= 342 ? 342'd0 : magnitude >> shift;
            lost = shift >= 342 ? magnitude : magnitude & ((342'd1 << shift) - 342'd1);
            if (shift <= 342)
                half = 342'd1 << (shift - 1);
        end else if (shift < 0) begin
            rounded = magnitude << (-shift);
        end
        case (rc)
            2'b00: increment = shift > 0 && shift <= 342 &&
                               ((lost > half) || ((lost == half) && rounded[0]));
            2'b01  : increment = sign && (|lost);
            2'b10  : increment = !sign && (|lost);
            default: increment = 1'b0;
        endcase
        flags[5] = |lost;
        rounded = rounded + 342'(increment);
        if (exponent < -16382 && !unmasked_tiny)
            exponent = -16382;
        if (rounded[64]) begin
            rounded = rounded >> 1;
            exponent = exponent + 1;
        end
        if (exponent > 16383) begin
            flags[3] = 1'b1;
            if (!masks[3] && exponent <= 40959)
                return {increment, flags, sign, 15'(exponent + 16383 - 24576), rounded[63: 0]};
            flags[5] = 1'b1;
            inf = !masks[3] || rc == 2'b00 || (rc == 2'b01 && sign) || (rc == 2'b10 && !sign);
            return {inf, flags, sign, inf ? 15'h7fff : 15'h7ffe,
                    inf ? 64'h8000_0000_0000_0000 : 64'hffff_ffff_ffff_ffff};
        end
        sig = rounded[63: 0];
        if (unmasked_tiny && exponent < -16382) begin
            flags[4] = 1'b1;
            return {increment, flags, sign, 15'(exponent + 16383 + 24576), sig};
        end
        encoded = sig[63] ? 15'(exponent + 16383) : 15'd0;
        if (!sig[63] && (|lost))
            flags[4] = 1'b1;
        return {increment, flags, sign, encoded, sig};
    endfunction

    function automatic logic f_nan(input logic [79: 0] value);
        return value[78: 64] == 15'h7fff && value[63] && (|value[62: 0]);
    endfunction

    function automatic logic f_bad(input logic [79: 0] value);
        return value[78: 64] != 15'd0 && !value[63];
    endfunction

    function automatic logic f_inf(input logic [79: 0] value);
        return value[78: 0] == {15'h7fff, 64'h8000_0000_0000_0000};
    endfunction

    function automatic logic f_zero(input logic [79: 0] value);
        return value[78: 0] == 79'd0;
    endfunction

    function automatic logic [79: 0] f_quiet(input logic [79: 0] value);
        return {value[79: 63], 1'b1, value[61: 0]};
    endfunction

    typedef enum logic [3: 0] {
        IDLE, PREP, REDUCE, RED_END, ROTATE, VECTOR, CIRC_END,
        MUL_INIT, MUL_RUN, MUL_END, DIV_INIT, DIV_RUN, DIV_END, PACK, DONE, PACK_AUX
    } trans_state_t;
    typedef enum logic [2: 0] {
        EXP_Z, LOG_FRAC, LOG_Y, TINY_XY, TINY_LOG, LOG_EXACT
    } mul_kind_t;

    trans_state_t state_r;
    mul_kind_t mul_kind_r;
    logic [3: 0] op_r;
    logic [79: 0] a_r;
    logic [79: 0] b_r;
    logic [1: 0] rc_r;
    logic [5: 0] mask_r;
    logic [95: 0] norm_a;
    logic [95: 0] norm_b;
    int exp_a;
    int exp_b;
    logic [63: 0] sig_a;
    logic [63: 0] sig_b;
    wire logic uses_b = op_r == 4'h1 || op_r == 4'h3 || op_r == 4'h9;
    wire logic bad_operand = f_bad(a_r) || (uses_b && f_bad(b_r));
    wire logic nan_a = f_nan(a_r);
    wire logic nan_b_used = uses_b && f_nan(b_r);
    wire logic nan_operand = nan_a || nan_b_used;
    wire logic signaling_nan = (nan_a && !a_r[62]) || (nan_b_used && !b_r[62]);

    wire logic trig_op = op_r == 4'h2 || op_r == 4'hb || op_r == 4'he || op_r == 4'hf;
    logic special;
    logic [79: 0] special_result;
    logic [79: 0] special_aux;
    logic [5: 0] special_flags;
    logic special_range;
    wire logic operand_denormal = ((a_r[78: 64] == 15'd0) && (|a_r[62: 0])) ||
                              (uses_b && (b_r[78: 64] == 15'd0) && (|b_r[62: 0]));
    logic [179: 0] special_angle;
    logic [179: 0] sum_q;
    logic [179: 0] mant_q;
    int sum_exp;
    int sum_msb;
    int base_exp;
    logic signed [179: 0] x_r;
    logic signed [179: 0] y_r;
    logic signed [179: 0] z_r;
    logic signed [179: 0] log_q_r;
    int log_exp_r;
    logic [7: 0] iter_r;
    logic repeat_r;
    logic hyper_r;
    logic [1: 0] quadrant_r;
    logic [223: 0] reduce_r;
    logic [5: 0] reduce_idx_r;
    logic signed [179: 0] sin_q;
    logic signed [179: 0] cos_q;
    logic signed [179: 0] angle_q;
    logic signed [179: 0] exp_q;
    wire logic [179: 0] abs_x = x_r[179] ? $unsigned(-x_r) : $unsigned(x_r);
    wire logic [179: 0] abs_y = y_r[179] ? $unsigned(-y_r) : $unsigned(y_r);
    wire logic [179: 0] abs_log = log_q_r[179] ? $unsigned(-log_q_r) : $unsigned(log_q_r);
    wire logic [179: 0] abs_sin = sin_q[179] ? $unsigned(-sin_q) : $unsigned(sin_q);
    wire logic [179: 0] abs_cos = cos_q[179] ? $unsigned(-cos_q) : $unsigned(cos_q);
    logic [341: 0] mul_a_r;
    logic [160: 0] mul_b_r;
    logic [341: 0] mul_acc_r;
    logic [341: 0] mul_product_r;
    logic [7: 0] mul_count_r;
    logic [179: 0] div_num_r;
    logic [179: 0] div_den_r;
    logic [180: 0] div_rem_r;
    logic [180: 0] div_den_norm_r;
    logic [65: 0] div_quot_r;
    logic [6: 0] div_count_r;
    int div_scale_r;
    int div_extra_r;
    int num_msb;
    int den_msb;
    logic div_sign_r;
    logic [341: 0] pack_mag_r;
    int pack_scale_r;
    logic pack_sign_r;
    logic [5: 0] flags_r;
    logic inexact_r;
    logic range_r;
    logic [79: 0] result_r;
    logic [79: 0] aux_r;
    logic [5: 0] exceptions_r;
    logic rounded_r;
    wire logic [86: 0] packed_value = f_pack(pack_mag_r, pack_scale_r, pack_sign_r, rc_r, mask_r);
    logic [179: 0] angle_step;
    logic [179: 0] angle_rom_rdata;
    logic [ 8: 0] angle_rom_addr;
    wire logic [ 7: 0] angle_iter_next = (hyper_r && (iter_r == 8'd4 || iter_r == 8'd13 ||
                                          iter_r == 8'd40 || iter_r == 8'd121) &&
                              !repeat_r) ? iter_r : iter_r + 8'd1;
    logic signed [179: 0] x_step;
    logic signed [179: 0] y_step;
    logic signed [179: 0] z_step;
    wire logic direction = state_r == VECTOR ? !y_r[179] : !z_r[179];
    wire logic [180: 0] div_trial = div_rem_r - div_den_norm_r;

    assign norm_a   = f_norm(a_r);
    assign norm_b   = f_norm(b_r);
    assign exp_a    = int'($signed(norm_a[95: 64]));
    assign exp_b    = int'($signed(norm_b[95: 64]));
    assign sig_a    = norm_a[63: 0];
    assign sig_b    = norm_b[63: 0];
    assign base_exp = exp_a > 0 ? exp_a : 0;
    assign sum_q    = a_r[79] ? f_qsig(64'h8000_0000_0000_0000, -base_exp) -
                           f_qsig(sig_a, exp_a - base_exp) :
                           f_qsig(64'h8000_0000_0000_0000, -base_exp) +
                           f_qsig(sig_a, exp_a - base_exp);
    assign sum_msb      = f_msb180(sum_q);
    assign sum_exp      = base_exp + sum_msb - 160;
    assign mant_q       = sum_msb > 160 ? sum_q >> (sum_msb - 160) : sum_q << (160 - sum_msb);
    wire logic [223: 0] reduce_trial = 224'(LP_REDUCE_PIO2) << reduce_idx_r;
    // Precomputed atan/atanh CORDIC step constants.
    // The angle step ROM is synchronous: present the next iteration's address
    // during the current cycle so angle_step matches iter_r/hyper_r when the
    // CORDIC step is registered at the next clock edge.
    wire logic cond_state_r_eq = state_r == ROTATE || state_r == VECTOR;
    wire logic cond_state_r_eq_2 = state_r == RED_END;
    wire logic cond_state_r_eq_3 = state_r == PREP;
    wire logic cond_state_r_eq_4 = state_r == MUL_END;

    always_comb begin : comb_angle_rom_addr
        angle_rom_addr = 9'd0;
        if (cond_state_r_eq)
            angle_rom_addr = {hyper_r, angle_iter_next};
        else if (cond_state_r_eq_2)
            angle_rom_addr = {1'b0, 8'd0};
        else if (cond_state_r_eq_3)
            angle_rom_addr = (op_r == 4'h1 || op_r == 4'h9) ?
                             {1'b1, 8'd1} : {1'b0, 8'd0};
        else if (cond_state_r_eq_4)
            angle_rom_addr = (mul_kind_r == EXP_Z && exp_a >= -90) ?
                             {1'b1, 8'd1} : 9'd0;
    end
    assign angle_step = angle_rom_rdata;

    logic [179: 0] angle_rom_value;
    always_comb begin : comb_angle_rom_value
        case (angle_rom_addr)
            9'd0   : angle_rom_value = 180'h00000c90fdaa22168c234c4c6628b80dc1cd129024e08;
            9'd1   : angle_rom_value = 180'h0000076b19c1586ed3da2b7f222f65e1d4681b70a0ac3;
            9'd2   : angle_rom_value = 180'h000003eb6ebf25901bac55b71e7bd7de885f96a9fea40;
            9'd3   : angle_rom_value = 180'h000001fd5ba9aac2f6dc65912f313e7d111def1672afb;
            9'd4   : angle_rom_value = 180'h000000ffaaddb967ef4e36cb2792dc0e2e0d51319c12c;
            9'd5   : angle_rom_value = 180'h0000007ff556eea5d892a13bcebbb6ed463109c036814;
            9'd6   : angle_rom_value = 180'h0000003ffeaab776e5356ef9e31590057dd812083bd97;
            9'd7   : angle_rom_value = 180'h0000001fffd555bbba972d00c46a3f77cc15e8ed0ad40;
            9'd8   : angle_rom_value = 180'h0000000ffffaaaaddddb94bb12afb6b6d4f7e167c18ba;
            9'd9   : angle_rom_value = 180'h00000007ffff55556eeeea5ca6adeab02251ce8f2409f;
            9'd10  : angle_rom_value = 180'h00000003ffffeaaaab77776e52e5a019fbcea5f34dbc3;
            9'd11  : angle_rom_value = 180'h00000001fffffd55555bbbbba97297625624a8279c359;
            9'd12  : angle_rom_value = 180'h00000000ffffffaaaaaaddddddb94b94d5bd5bbe778a7;
            9'd13  : angle_rom_value = 180'h000000007ffffff5555556eeeeeea5ca5cb40340311a8;
            9'd14  : angle_rom_value = 180'h000000003ffffffeaaaaaab7777776e52e52ec4ac4abe;
            9'd15  : angle_rom_value = 180'h000000001fffffffd5555555bbbbbbba9729729ab7ab7;
            9'd16  : angle_rom_value = 180'h000000000ffffffffaaaaaaaaddddddddb94b94b96806;
            9'd17  : angle_rom_value = 180'h0000000007ffffffff555555556eeeeeeeea5ca5ca5d8;
            9'd18  : angle_rom_value = 180'h0000000003ffffffffeaaaaaaaab777777776e52e52e5;
            9'd19  : angle_rom_value = 180'h0000000001fffffffffd555555555bbbbbbbbba972972;
            9'd20  : angle_rom_value = 180'h0000000000ffffffffffaaaaaaaaaaddddddddddb94b9;
            9'd21  : angle_rom_value = 180'h00000000007ffffffffff55555555556eeeeeeeeeea5c;
            9'd22  : angle_rom_value = 180'h00000000003ffffffffffeaaaaaaaaaab77777777776e;
            9'd23  : angle_rom_value = 180'h00000000001fffffffffffd55555555555bbbbbbbbbbb;
            9'd24  : angle_rom_value = 180'h00000000000ffffffffffffaaaaaaaaaaaadddddddddd;
            9'd25  : angle_rom_value = 180'h000000000007ffffffffffff5555555555556eeeeeeee;
            9'd26  : angle_rom_value = 180'h000000000003ffffffffffffeaaaaaaaaaaaab7777777;
            9'd27  : angle_rom_value = 180'h000000000001fffffffffffffd5555555555555bbbbbb;
            9'd28  : angle_rom_value = 180'h000000000000ffffffffffffffaaaaaaaaaaaaaaddddd;
            9'd29  : angle_rom_value = 180'h0000000000007ffffffffffffff555555555555556eee;
            9'd30  : angle_rom_value = 180'h0000000000003ffffffffffffffeaaaaaaaaaaaaaab77;
            9'd31  : angle_rom_value = 180'h0000000000001fffffffffffffffd555555555555555b;
            9'd32  : angle_rom_value = 180'h0000000000000ffffffffffffffffaaaaaaaaaaaaaaaa;
            9'd33  : angle_rom_value = 180'h00000000000007ffffffffffffffff555555555555555;
            9'd34  : angle_rom_value = 180'h00000000000003ffffffffffffffffeaaaaaaaaaaaaaa;
            9'd35  : angle_rom_value = 180'h00000000000001fffffffffffffffffd5555555555555;
            9'd36  : angle_rom_value = 180'h00000000000000ffffffffffffffffffaaaaaaaaaaaaa;
            9'd37  : angle_rom_value = 180'h000000000000007ffffffffffffffffff555555555555;
            9'd38  : angle_rom_value = 180'h000000000000003ffffffffffffffffffeaaaaaaaaaaa;
            9'd39  : angle_rom_value = 180'h000000000000001fffffffffffffffffffd5555555555;
            9'd40  : angle_rom_value = 180'h000000000000000ffffffffffffffffffffaaaaaaaaaa;
            9'd41  : angle_rom_value = 180'h0000000000000007ffffffffffffffffffff555555555;
            9'd42  : angle_rom_value = 180'h0000000000000003ffffffffffffffffffffeaaaaaaaa;
            9'd43  : angle_rom_value = 180'h0000000000000001fffffffffffffffffffffd5555555;
            9'd44  : angle_rom_value = 180'h0000000000000000ffffffffffffffffffffffaaaaaaa;
            9'd45  : angle_rom_value = 180'h00000000000000007ffffffffffffffffffffff555555;
            9'd46  : angle_rom_value = 180'h00000000000000003ffffffffffffffffffffffeaaaaa;
            9'd47  : angle_rom_value = 180'h00000000000000001fffffffffffffffffffffffd5555;
            9'd48  : angle_rom_value = 180'h00000000000000000ffffffffffffffffffffffffaaaa;
            9'd49  : angle_rom_value = 180'h000000000000000007ffffffffffffffffffffffff555;
            9'd50  : angle_rom_value = 180'h000000000000000003ffffffffffffffffffffffffeaa;
            9'd51  : angle_rom_value = 180'h000000000000000001fffffffffffffffffffffffffd5;
            9'd52  : angle_rom_value = 180'h000000000000000000ffffffffffffffffffffffffffa;
            9'd53  : angle_rom_value = 180'h0000000000000000007ffffffffffffffffffffffffff;
            9'd54  : angle_rom_value = 180'h0000000000000000003ffffffffffffffffffffffffff;
            9'd55  : angle_rom_value = 180'h0000000000000000001ffffffffffffffffffffffffff;
            9'd56  : angle_rom_value = 180'h0000000000000000000ffffffffffffffffffffffffff;
            9'd57  : angle_rom_value = 180'h00000000000000000007fffffffffffffffffffffffff;
            9'd58  : angle_rom_value = 180'h00000000000000000003fffffffffffffffffffffffff;
            9'd59  : angle_rom_value = 180'h00000000000000000001fffffffffffffffffffffffff;
            9'd60  : angle_rom_value = 180'h00000000000000000000fffffffffffffffffffffffff;
            9'd61  : angle_rom_value = 180'h000000000000000000007ffffffffffffffffffffffff;
            9'd62  : angle_rom_value = 180'h000000000000000000003ffffffffffffffffffffffff;
            9'd63  : angle_rom_value = 180'h000000000000000000001ffffffffffffffffffffffff;
            9'd64  : angle_rom_value = 180'h000000000000000000000ffffffffffffffffffffffff;
            9'd65  : angle_rom_value = 180'h0000000000000000000007fffffffffffffffffffffff;
            9'd66  : angle_rom_value = 180'h0000000000000000000003fffffffffffffffffffffff;
            9'd67  : angle_rom_value = 180'h0000000000000000000001fffffffffffffffffffffff;
            9'd68  : angle_rom_value = 180'h0000000000000000000000fffffffffffffffffffffff;
            9'd69  : angle_rom_value = 180'h00000000000000000000007ffffffffffffffffffffff;
            9'd70  : angle_rom_value = 180'h00000000000000000000003ffffffffffffffffffffff;
            9'd71  : angle_rom_value = 180'h00000000000000000000001ffffffffffffffffffffff;
            9'd72  : angle_rom_value = 180'h00000000000000000000000ffffffffffffffffffffff;
            9'd73  : angle_rom_value = 180'h000000000000000000000007fffffffffffffffffffff;
            9'd74  : angle_rom_value = 180'h000000000000000000000003fffffffffffffffffffff;
            9'd75  : angle_rom_value = 180'h000000000000000000000001fffffffffffffffffffff;
            9'd76  : angle_rom_value = 180'h000000000000000000000000fffffffffffffffffffff;
            9'd77  : angle_rom_value = 180'h0000000000000000000000007ffffffffffffffffffff;
            9'd78  : angle_rom_value = 180'h0000000000000000000000003ffffffffffffffffffff;
            9'd79  : angle_rom_value = 180'h0000000000000000000000001ffffffffffffffffffff;
            9'd80  : angle_rom_value = 180'h0000000000000000000000000ffffffffffffffffffff;
            9'd81  : angle_rom_value = 180'h00000000000000000000000007fffffffffffffffffff;
            9'd82  : angle_rom_value = 180'h00000000000000000000000003fffffffffffffffffff;
            9'd83  : angle_rom_value = 180'h00000000000000000000000001fffffffffffffffffff;
            9'd84  : angle_rom_value = 180'h00000000000000000000000000fffffffffffffffffff;
            9'd85  : angle_rom_value = 180'h000000000000000000000000008000000000000000000;
            9'd86  : angle_rom_value = 180'h000000000000000000000000004000000000000000000;
            9'd87  : angle_rom_value = 180'h000000000000000000000000002000000000000000000;
            9'd88  : angle_rom_value = 180'h000000000000000000000000001000000000000000000;
            9'd89  : angle_rom_value = 180'h000000000000000000000000000800000000000000000;
            9'd90  : angle_rom_value = 180'h000000000000000000000000000400000000000000000;
            9'd91  : angle_rom_value = 180'h000000000000000000000000000200000000000000000;
            9'd92  : angle_rom_value = 180'h000000000000000000000000000100000000000000000;
            9'd93  : angle_rom_value = 180'h000000000000000000000000000080000000000000000;
            9'd94  : angle_rom_value = 180'h000000000000000000000000000040000000000000000;
            9'd95  : angle_rom_value = 180'h000000000000000000000000000020000000000000000;
            9'd96  : angle_rom_value = 180'h000000000000000000000000000010000000000000000;
            9'd97  : angle_rom_value = 180'h000000000000000000000000000008000000000000000;
            9'd98  : angle_rom_value = 180'h000000000000000000000000000004000000000000000;
            9'd99  : angle_rom_value = 180'h000000000000000000000000000002000000000000000;
            9'd100 : angle_rom_value = 180'h000000000000000000000000000001000000000000000;
            9'd101 : angle_rom_value = 180'h000000000000000000000000000000800000000000000;
            9'd102 : angle_rom_value = 180'h000000000000000000000000000000400000000000000;
            9'd103 : angle_rom_value = 180'h000000000000000000000000000000200000000000000;
            9'd104 : angle_rom_value = 180'h000000000000000000000000000000100000000000000;
            9'd105 : angle_rom_value = 180'h000000000000000000000000000000080000000000000;
            9'd106 : angle_rom_value = 180'h000000000000000000000000000000040000000000000;
            9'd107 : angle_rom_value = 180'h000000000000000000000000000000020000000000000;
            9'd108 : angle_rom_value = 180'h000000000000000000000000000000010000000000000;
            9'd109 : angle_rom_value = 180'h000000000000000000000000000000008000000000000;
            9'd110 : angle_rom_value = 180'h000000000000000000000000000000004000000000000;
            9'd111 : angle_rom_value = 180'h000000000000000000000000000000002000000000000;
            9'd112 : angle_rom_value = 180'h000000000000000000000000000000001000000000000;
            9'd113 : angle_rom_value = 180'h000000000000000000000000000000000800000000000;
            9'd114 : angle_rom_value = 180'h000000000000000000000000000000000400000000000;
            9'd115 : angle_rom_value = 180'h000000000000000000000000000000000200000000000;
            9'd116 : angle_rom_value = 180'h000000000000000000000000000000000100000000000;
            9'd117 : angle_rom_value = 180'h000000000000000000000000000000000080000000000;
            9'd118 : angle_rom_value = 180'h000000000000000000000000000000000040000000000;
            9'd119 : angle_rom_value = 180'h000000000000000000000000000000000020000000000;
            9'd120 : angle_rom_value = 180'h000000000000000000000000000000000010000000000;
            9'd121 : angle_rom_value = 180'h000000000000000000000000000000000008000000000;
            9'd122 : angle_rom_value = 180'h000000000000000000000000000000000004000000000;
            9'd123 : angle_rom_value = 180'h000000000000000000000000000000000002000000000;
            9'd124 : angle_rom_value = 180'h000000000000000000000000000000000001000000000;
            9'd125 : angle_rom_value = 180'h000000000000000000000000000000000000800000000;
            9'd126 : angle_rom_value = 180'h000000000000000000000000000000000000400000000;
            9'd127 : angle_rom_value = 180'h000000000000000000000000000000000000200000000;
            9'd128 : angle_rom_value = 180'h000000000000000000000000000000000000100000000;
            9'd129 : angle_rom_value = 180'h000000000000000000000000000000000000080000000;
            9'd130 : angle_rom_value = 180'h000000000000000000000000000000000000040000000;
            9'd131 : angle_rom_value = 180'h000000000000000000000000000000000000020000000;
            9'd132 : angle_rom_value = 180'h000000000000000000000000000000000000010000000;
            9'd133 : angle_rom_value = 180'h000000000000000000000000000000000000008000000;
            9'd134 : angle_rom_value = 180'h000000000000000000000000000000000000004000000;
            9'd135 : angle_rom_value = 180'h000000000000000000000000000000000000002000000;
            9'd136 : angle_rom_value = 180'h000000000000000000000000000000000000001000000;
            9'd137 : angle_rom_value = 180'h000000000000000000000000000000000000000800000;
            9'd138 : angle_rom_value = 180'h000000000000000000000000000000000000000400000;
            9'd139 : angle_rom_value = 180'h000000000000000000000000000000000000000200000;
            9'd140 : angle_rom_value = 180'h000000000000000000000000000000000000000100000;
            9'd141 : angle_rom_value = 180'h000000000000000000000000000000000000000080000;
            9'd142 : angle_rom_value = 180'h000000000000000000000000000000000000000040000;
            9'd143 : angle_rom_value = 180'h000000000000000000000000000000000000000020000;
            9'd144 : angle_rom_value = 180'h000000000000000000000000000000000000000010000;
            9'd145 : angle_rom_value = 180'h000000000000000000000000000000000000000008000;
            9'd146 : angle_rom_value = 180'h000000000000000000000000000000000000000004000;
            9'd147 : angle_rom_value = 180'h000000000000000000000000000000000000000002000;
            9'd148 : angle_rom_value = 180'h000000000000000000000000000000000000000001000;
            9'd149 : angle_rom_value = 180'h000000000000000000000000000000000000000000800;
            9'd150 : angle_rom_value = 180'h000000000000000000000000000000000000000000400;
            9'd151 : angle_rom_value = 180'h000000000000000000000000000000000000000000200;
            9'd152 : angle_rom_value = 180'h000000000000000000000000000000000000000000100;
            9'd153 : angle_rom_value = 180'h000000000000000000000000000000000000000000080;
            9'd154 : angle_rom_value = 180'h000000000000000000000000000000000000000000040;
            9'd155 : angle_rom_value = 180'h000000000000000000000000000000000000000000020;
            9'd156 : angle_rom_value = 180'h000000000000000000000000000000000000000000010;
            9'd157 : angle_rom_value = 180'h000000000000000000000000000000000000000000008;
            9'd158 : angle_rom_value = 180'h000000000000000000000000000000000000000000004;
            9'd159 : angle_rom_value = 180'h000000000000000000000000000000000000000000002;
            9'd257 : angle_rom_value = 180'h000008c9f53d5681854bb520cc6aa829dbe5adf0a216c;
            9'd258 : angle_rom_value = 180'h000004162bbea0451469c9daf0be0810eda9f459c16f3;
            9'd259 : angle_rom_value = 180'h00000202b12393d5deed328cf41ed722d8c9297f95ba7;
            9'd260 : angle_rom_value = 180'h000001005588ad375acdcb1312a563c685255e7d9d319;
            9'd261 : angle_rom_value = 180'h000000800aac448d77125a4ee9fee2db3774f8fae0a84;
            9'd262 : angle_rom_value = 180'h0000004001556222b47263834e958ab3b4ca2d42c7eaf;
            9'd263 : angle_rom_value = 180'h00000020002aab111235a6e87a29f88bb425de56f1240;
            9'd264 : angle_rom_value = 180'h0000001000055558888ad1aee1ef9340407975af91ad4;
            9'd265 : angle_rom_value = 180'h000000080000aaaac44448d68e4c64f4d81187a63f4d2;
            9'd266 : angle_rom_value = 180'h00000004000015555622222b46b4dd0dd6ae827cb9443;
            9'd267 : angle_rom_value = 180'h00000002000002aaaab11111235a35dc3dc4966c51f54;
            9'd268 : angle_rom_value = 180'h00000001000000555555888888ad1ad1c98c98e0d26a5;
            9'd269 : angle_rom_value = 180'h000000008000000aaaaaac4444448d68d69ba1ba1e8a7;
            9'd270 : angle_rom_value = 180'h000000004000000155555562222222b46b46bb87b87be;
            9'd271 : angle_rom_value = 180'h00000000200000002aaaaaab1111111235a35a3931931;
            9'd272 : angle_rom_value = 180'h000000001000000005555555588888888ad1ad1ad3743;
            9'd273 : angle_rom_value = 180'h000000000800000000aaaaaaaac444444448d68d68d77;
            9'd274 : angle_rom_value = 180'h0000000004000000001555555556222222222b46b46b4;
            9'd275 : angle_rom_value = 180'h00000000020000000002aaaaaaaab111111111235a35a;
            9'd276 : angle_rom_value = 180'h0000000001000000000055555555558888888888ad1ad;
            9'd277 : angle_rom_value = 180'h000000000080000000000aaaaaaaaaac44444444448d6;
            9'd278 : angle_rom_value = 180'h00000000004000000000015555555555622222222222b;
            9'd279 : angle_rom_value = 180'h00000000002000000000002aaaaaaaaaab11111111111;
            9'd280 : angle_rom_value = 180'h000000000010000000000005555555555558888888888;
            9'd281 : angle_rom_value = 180'h000000000008000000000000aaaaaaaaaaaac44444444;
            9'd282 : angle_rom_value = 180'h000000000004000000000000155555555555562222222;
            9'd283 : angle_rom_value = 180'h00000000000200000000000002aaaaaaaaaaaab111111;
            9'd284 : angle_rom_value = 180'h000000000001000000000000005555555555555588888;
            9'd285 : angle_rom_value = 180'h000000000000800000000000000aaaaaaaaaaaaaac444;
            9'd286 : angle_rom_value = 180'h000000000000400000000000000155555555555555622;
            9'd287 : angle_rom_value = 180'h00000000000020000000000000002aaaaaaaaaaaaaab1;
            9'd288 : angle_rom_value = 180'h000000000000100000000000000005555555555555555;
            9'd289 : angle_rom_value = 180'h000000000000080000000000000000aaaaaaaaaaaaaaa;
            9'd290 : angle_rom_value = 180'h000000000000040000000000000000155555555555555;
            9'd291 : angle_rom_value = 180'h00000000000002000000000000000002aaaaaaaaaaaaa;
            9'd292 : angle_rom_value = 180'h000000000000010000000000000000005555555555555;
            9'd293 : angle_rom_value = 180'h000000000000008000000000000000000aaaaaaaaaaaa;
            9'd294 : angle_rom_value = 180'h000000000000004000000000000000000155555555555;
            9'd295 : angle_rom_value = 180'h00000000000000200000000000000000002aaaaaaaaaa;
            9'd296 : angle_rom_value = 180'h000000000000001000000000000000000005555555555;
            9'd297 : angle_rom_value = 180'h000000000000000800000000000000000000aaaaaaaaa;
            9'd298 : angle_rom_value = 180'h000000000000000400000000000000000000155555555;
            9'd299 : angle_rom_value = 180'h00000000000000020000000000000000000002aaaaaaa;
            9'd300 : angle_rom_value = 180'h000000000000000100000000000000000000005555555;
            9'd301 : angle_rom_value = 180'h000000000000000080000000000000000000000aaaaaa;
            9'd302 : angle_rom_value = 180'h000000000000000040000000000000000000000155555;
            9'd303 : angle_rom_value = 180'h00000000000000002000000000000000000000002aaaa;
            9'd304 : angle_rom_value = 180'h000000000000000010000000000000000000000005555;
            9'd305 : angle_rom_value = 180'h000000000000000008000000000000000000000000aaa;
            9'd306 : angle_rom_value = 180'h000000000000000004000000000000000000000000155;
            9'd307 : angle_rom_value = 180'h00000000000000000200000000000000000000000002a;
            9'd308 : angle_rom_value = 180'h000000000000000001000000000000000000000000005;
            9'd309 : angle_rom_value = 180'h000000000000000000800000000000000000000000000;
            9'd310 : angle_rom_value = 180'h000000000000000000400000000000000000000000000;
            9'd311 : angle_rom_value = 180'h000000000000000000200000000000000000000000000;
            9'd312 : angle_rom_value = 180'h000000000000000000100000000000000000000000000;
            9'd313 : angle_rom_value = 180'h000000000000000000080000000000000000000000000;
            9'd314 : angle_rom_value = 180'h000000000000000000040000000000000000000000000;
            9'd315 : angle_rom_value = 180'h000000000000000000020000000000000000000000000;
            9'd316 : angle_rom_value = 180'h000000000000000000010000000000000000000000000;
            9'd317 : angle_rom_value = 180'h000000000000000000008000000000000000000000000;
            9'd318 : angle_rom_value = 180'h000000000000000000004000000000000000000000000;
            9'd319 : angle_rom_value = 180'h000000000000000000002000000000000000000000000;
            9'd320 : angle_rom_value = 180'h000000000000000000001000000000000000000000000;
            9'd321 : angle_rom_value = 180'h000000000000000000000800000000000000000000000;
            9'd322 : angle_rom_value = 180'h000000000000000000000400000000000000000000000;
            9'd323 : angle_rom_value = 180'h000000000000000000000200000000000000000000000;
            9'd324 : angle_rom_value = 180'h000000000000000000000100000000000000000000000;
            9'd325 : angle_rom_value = 180'h000000000000000000000080000000000000000000000;
            9'd326 : angle_rom_value = 180'h000000000000000000000040000000000000000000000;
            9'd327 : angle_rom_value = 180'h000000000000000000000020000000000000000000000;
            9'd328 : angle_rom_value = 180'h000000000000000000000010000000000000000000000;
            9'd329 : angle_rom_value = 180'h000000000000000000000008000000000000000000000;
            9'd330 : angle_rom_value = 180'h000000000000000000000004000000000000000000000;
            9'd331 : angle_rom_value = 180'h000000000000000000000002000000000000000000000;
            9'd332 : angle_rom_value = 180'h000000000000000000000001000000000000000000000;
            9'd333 : angle_rom_value = 180'h000000000000000000000000800000000000000000000;
            9'd334 : angle_rom_value = 180'h000000000000000000000000400000000000000000000;
            9'd335 : angle_rom_value = 180'h000000000000000000000000200000000000000000000;
            9'd336 : angle_rom_value = 180'h000000000000000000000000100000000000000000000;
            9'd337 : angle_rom_value = 180'h000000000000000000000000080000000000000000000;
            9'd338 : angle_rom_value = 180'h000000000000000000000000040000000000000000000;
            9'd339 : angle_rom_value = 180'h000000000000000000000000020000000000000000000;
            9'd340 : angle_rom_value = 180'h000000000000000000000000010000000000000000000;
            9'd341 : angle_rom_value = 180'h000000000000000000000000008000000000000000000;
            9'd342 : angle_rom_value = 180'h000000000000000000000000004000000000000000000;
            9'd343 : angle_rom_value = 180'h000000000000000000000000002000000000000000000;
            9'd344 : angle_rom_value = 180'h000000000000000000000000001000000000000000000;
            9'd345 : angle_rom_value = 180'h000000000000000000000000000800000000000000000;
            9'd346 : angle_rom_value = 180'h000000000000000000000000000400000000000000000;
            9'd347 : angle_rom_value = 180'h000000000000000000000000000200000000000000000;
            9'd348 : angle_rom_value = 180'h000000000000000000000000000100000000000000000;
            9'd349 : angle_rom_value = 180'h000000000000000000000000000080000000000000000;
            9'd350 : angle_rom_value = 180'h000000000000000000000000000040000000000000000;
            9'd351 : angle_rom_value = 180'h000000000000000000000000000020000000000000000;
            9'd352 : angle_rom_value = 180'h000000000000000000000000000010000000000000000;
            9'd353 : angle_rom_value = 180'h000000000000000000000000000008000000000000000;
            9'd354 : angle_rom_value = 180'h000000000000000000000000000004000000000000000;
            9'd355 : angle_rom_value = 180'h000000000000000000000000000002000000000000000;
            9'd356 : angle_rom_value = 180'h000000000000000000000000000001000000000000000;
            9'd357 : angle_rom_value = 180'h000000000000000000000000000000800000000000000;
            9'd358 : angle_rom_value = 180'h000000000000000000000000000000400000000000000;
            9'd359 : angle_rom_value = 180'h000000000000000000000000000000200000000000000;
            9'd360 : angle_rom_value = 180'h000000000000000000000000000000100000000000000;
            9'd361 : angle_rom_value = 180'h000000000000000000000000000000080000000000000;
            9'd362 : angle_rom_value = 180'h000000000000000000000000000000040000000000000;
            9'd363 : angle_rom_value = 180'h000000000000000000000000000000020000000000000;
            9'd364 : angle_rom_value = 180'h000000000000000000000000000000010000000000000;
            9'd365 : angle_rom_value = 180'h000000000000000000000000000000008000000000000;
            9'd366 : angle_rom_value = 180'h000000000000000000000000000000004000000000000;
            9'd367 : angle_rom_value = 180'h000000000000000000000000000000002000000000000;
            9'd368 : angle_rom_value = 180'h000000000000000000000000000000001000000000000;
            9'd369 : angle_rom_value = 180'h000000000000000000000000000000000800000000000;
            9'd370 : angle_rom_value = 180'h000000000000000000000000000000000400000000000;
            9'd371 : angle_rom_value = 180'h000000000000000000000000000000000200000000000;
            9'd372 : angle_rom_value = 180'h000000000000000000000000000000000100000000000;
            9'd373 : angle_rom_value = 180'h000000000000000000000000000000000080000000000;
            9'd374 : angle_rom_value = 180'h000000000000000000000000000000000040000000000;
            9'd375 : angle_rom_value = 180'h000000000000000000000000000000000020000000000;
            9'd376 : angle_rom_value = 180'h000000000000000000000000000000000010000000000;
            9'd377 : angle_rom_value = 180'h000000000000000000000000000000000008000000000;
            9'd378 : angle_rom_value = 180'h000000000000000000000000000000000004000000000;
            9'd379 : angle_rom_value = 180'h000000000000000000000000000000000002000000000;
            9'd380 : angle_rom_value = 180'h000000000000000000000000000000000001000000000;
            9'd381 : angle_rom_value = 180'h000000000000000000000000000000000000800000000;
            9'd382 : angle_rom_value = 180'h000000000000000000000000000000000000400000000;
            9'd383 : angle_rom_value = 180'h000000000000000000000000000000000000200000000;
            9'd384 : angle_rom_value = 180'h000000000000000000000000000000000000100000000;
            9'd385 : angle_rom_value = 180'h000000000000000000000000000000000000080000000;
            9'd386 : angle_rom_value = 180'h000000000000000000000000000000000000040000000;
            9'd387 : angle_rom_value = 180'h000000000000000000000000000000000000020000000;
            9'd388 : angle_rom_value = 180'h000000000000000000000000000000000000010000000;
            9'd389 : angle_rom_value = 180'h000000000000000000000000000000000000008000000;
            9'd390 : angle_rom_value = 180'h000000000000000000000000000000000000004000000;
            9'd391 : angle_rom_value = 180'h000000000000000000000000000000000000002000000;
            9'd392 : angle_rom_value = 180'h000000000000000000000000000000000000001000000;
            9'd393 : angle_rom_value = 180'h000000000000000000000000000000000000000800000;
            9'd394 : angle_rom_value = 180'h000000000000000000000000000000000000000400000;
            9'd395 : angle_rom_value = 180'h000000000000000000000000000000000000000200000;
            9'd396 : angle_rom_value = 180'h000000000000000000000000000000000000000100000;
            9'd397 : angle_rom_value = 180'h000000000000000000000000000000000000000080000;
            9'd398 : angle_rom_value = 180'h000000000000000000000000000000000000000040000;
            9'd399 : angle_rom_value = 180'h000000000000000000000000000000000000000020000;
            9'd400 : angle_rom_value = 180'h000000000000000000000000000000000000000010000;
            9'd401 : angle_rom_value = 180'h000000000000000000000000000000000000000008000;
            9'd402 : angle_rom_value = 180'h000000000000000000000000000000000000000004000;
            9'd403 : angle_rom_value = 180'h000000000000000000000000000000000000000002000;
            9'd404 : angle_rom_value = 180'h000000000000000000000000000000000000000001000;
            9'd405 : angle_rom_value = 180'h000000000000000000000000000000000000000000800;
            9'd406 : angle_rom_value = 180'h000000000000000000000000000000000000000000400;
            9'd407 : angle_rom_value = 180'h000000000000000000000000000000000000000000200;
            9'd408 : angle_rom_value = 180'h000000000000000000000000000000000000000000100;
            9'd409 : angle_rom_value = 180'h000000000000000000000000000000000000000000080;
            9'd410 : angle_rom_value = 180'h000000000000000000000000000000000000000000040;
            9'd411 : angle_rom_value = 180'h000000000000000000000000000000000000000000020;
            9'd412 : angle_rom_value = 180'h000000000000000000000000000000000000000000010;
            9'd413 : angle_rom_value = 180'h000000000000000000000000000000000000000000008;
            9'd414 : angle_rom_value = 180'h000000000000000000000000000000000000000000004;
            9'd415 : angle_rom_value = 180'h000000000000000000000000000000000000000000002;
            default: angle_rom_value = '0;
        endcase
    end
    always_ff @(posedge clk) begin : ff_angle_rom_read
        if (!rst_n)
            angle_rom_rdata <= '0;
        else
            angle_rom_rdata <= angle_rom_value;
    end
    wire logic cond_state_r_eq_5 = state_r == VECTOR;
    wire logic cond_state_r_eq_6 = state_r == ROTATE;

    always_comb begin
        x_step = x_r;
        y_step = y_r;
        z_step = z_r;
        if (cond_state_r_eq_5) begin
            if (hyper_r) begin
                x_step = direction ? x_r - (y_r >>> iter_r) : x_r + (y_r >>> iter_r);
                y_step = direction ? y_r - (x_r >>> iter_r) : y_r + (x_r >>> iter_r);
            end else begin
                x_step = direction ? x_r + (y_r >>> iter_r) : x_r - (y_r >>> iter_r);
                y_step = direction ? y_r - (x_r >>> iter_r) : y_r + (x_r >>> iter_r);
            end
            z_step = direction ? z_r + $signed(angle_step) : z_r - $signed(angle_step);
        end else if (cond_state_r_eq_6) begin
            x_step = hyper_r ?
                     (direction ? x_r + (y_r >>> iter_r) : x_r - (y_r >>> iter_r)) :
                     (direction ? x_r - (y_r >>> iter_r) : x_r + (y_r >>> iter_r));
            y_step = direction ? y_r + (x_r >>> iter_r) : y_r - (x_r >>> iter_r);
            z_step = direction ? z_r - $signed(angle_step) : z_r + $signed(angle_step);
        end
    end
    always_comb begin
        sin_q = y_r;
        cos_q = x_r;
        case (quadrant_r)
            2'd1: begin sin_q = x_r;  cos_q = -y_r; end
            2'd2: begin sin_q = -y_r; cos_q = -x_r; end
            2'd3: begin sin_q = -x_r; cos_q = y_r;  end
            default: begin end
        endcase
        if (a_r[79])
            sin_q = -sin_q;
    end
    assign angle_q          = a_r[79] ? $signed(LP_PI) - z_r : z_r;
    assign exp_q            = x_r + y_r - $signed(LP_ONE);
    assign num_msb          = f_msb180(div_num_r);
    assign den_msb          = f_msb180(div_den_r);

    // Resolve invalid and NaN operands before the operation-specific cases.
    // Export the registered operands for the external special-case units.
    assign o_special_op    = op_r;
    assign o_special_a     = a_r;
    assign o_special_b     = b_r;
    assign o_special_exp   = exp_a;
    assign o_special_sig   = sig_a;
    assign o_special_round = rc_r;

    always_comb begin
        special = 1'b1;
        special_result = 80'd0;
        special_aux = LP_FPONE;
        special_flags = 6'd0;
        special_range = 1'b0;
        special_angle = 180'd0;
        if (bad_operand) begin
            special_result = LP_INDEF;
            special_aux = LP_INDEF;
            special_flags[0] = 1'b1;
        end else if (nan_operand) begin
            special_result = nan_a ? f_quiet(a_r) : f_quiet(b_r);
            special_aux = special_result;
            special_flags[0] = signaling_nan;
        end else begin
            special = i_special.special;
            special_result = i_special.result;
            special_aux = i_special.aux;
            special_flags = i_special.flags;
            special_range = i_special.range_error;
            special_angle = i_special.angle;
        end
    end

    logic [341: 0] mul_left;
    logic [160: 0] mul_right;
    wire logic [341: 0] mul_sum = mul_acc_r + (mul_b_r[0] ? mul_a_r : 342'd0);
    always_comb begin
        mul_left = 342'd0;
        mul_right = 161'd0;
        case (mul_kind_r)
            EXP_Z: begin
                mul_left = 342'(sig_a);
                mul_right = LP_LN2[160: 0];
            end
            LOG_FRAC: begin
                mul_left = 342'($unsigned(z_r));
                mul_right = LP_LOGE[160: 0];
            end
            LOG_Y: begin
                mul_left = 342'(abs_log);
                mul_right = 161'(sig_b);
            end
            TINY_XY: begin
                mul_left = 342'(sig_a);
                mul_right = 161'(sig_b);
            end
            TINY_LOG: begin
                mul_left = mul_product_r;
                mul_right = LP_LOGE[160: 0];
            end
            LOG_EXACT: begin
                mul_left = 342'(exp_a < 0 ? -exp_a : exp_a);
                mul_right = 161'(sig_b);
            end
            default: begin end
        endcase
    end

    assign o_busy       = state_r != IDLE && state_r != DONE;
    assign o_done       = state_r == DONE;
    assign o_range      = range_r;
    assign o_result     = result_r;
    assign o_aux        = aux_r;
    assign o_exceptions = exceptions_r;
    assign o_rounded_up = rounded_r;

    // PREP captures classification before iterative arithmetic. Preserve the
    // operand, opcode and exception state across the existing state boundaries.
    always_ff @(posedge clk or negedge rst_n) begin : ff_trans
        if (!rst_n) begin
            // Datapath registers are initialized by their entry states.
            state_r <= IDLE;
        end else if (i_cancel) begin
            state_r <= IDLE;
        end else begin
            case (state_r)
                IDLE: begin
                    if (i_start) begin
                        op_r <= i_op;
                        a_r <= i_st0;
                        b_r <= i_st1;
                        rc_r <= i_round;
                        mask_r <= i_exception_mask;
                        state_r <= PREP;
                    end
                end
                PREP: begin
                    flags_r <= {4'd0, operand_denormal, 1'b0};
                    inexact_r <= 1'b1;
                    range_r <= 1'b0;
                    rounded_r <= 1'b0;
                    aux_r <= LP_FPONE;
                    if (operand_denormal && !mask_r[1] && !f_nan(a_r) &&
                        !(uses_b && f_nan(b_r)) && !special_flags[0] && !special_flags[2]) begin
                        result_r <= a_r;
                        exceptions_r <= 6'h02;
                        state_r <= DONE;
                    end else if (special && op_r == 4'h3 && special_angle != 0) begin
                        pack_mag_r <= 342'(special_angle);
                        pack_scale_r <= -160;
                        pack_sign_r <= b_r[79];
                        state_r <= PACK;
                    end else if (special) begin
                        result_r <= special_result;
                        aux_r <= special_aux;
                        exceptions_r <= special_flags |
                            {4'd0, operand_denormal && !special_flags[0] && !special_flags[2] &&
                                    !f_nan(a_r) && !(uses_b && f_nan(b_r)), 1'b0};
                        range_r <= special_range;
                        state_r <= DONE;
                    end else if (trig_op) begin
                        reduce_r <= 224'(sig_a) << (exp_a + 97);
                        reduce_idx_r <= 6'd63;
                        quadrant_r <= 2'd0;
                        state_r <= REDUCE;
                    end else if (op_r == 4'h0) begin
                        mul_kind_r <= EXP_Z;
                        state_r <= MUL_INIT;
                    end else if (op_r == 4'h1 || op_r == 4'h9) begin
                        if (op_r == 4'h1 && sig_a == 64'h8000_0000_0000_0000) begin
                            mul_kind_r <= LOG_EXACT;
                            state_r <= MUL_INIT;
                        end else if (op_r == 4'h9 && exp_a < -90) begin
                            mul_kind_r <= TINY_XY;
                            state_r <= MUL_INIT;
                        end else begin
                            x_r <= $signed(op_r == 4'h1 ? f_qsig(sig_a, 0) : mant_q) + $signed(LP_ONE);
                            y_r <= $signed(op_r == 4'h1 ? f_qsig(sig_a, 0) : mant_q) - $signed(LP_ONE);
                            log_exp_r <= op_r == 4'h1 ? exp_a : sum_exp;
                            z_r <= '0;
                            hyper_r <= 1'b1;
                            iter_r <= 8'd1;
                            repeat_r <= 1'b0;
                            state_r <= VECTOR;
                        end
                    end else if (op_r == 4'h3) begin
                        if (exp_b - exp_a < -90 && !a_r[79]) begin
                            div_num_r <= f_qsig(sig_b, 0);
                            div_den_r <= f_qsig(sig_a, 0);
                            div_extra_r <= exp_b - exp_a;
                            div_sign_r <= b_r[79];
                            state_r <= DIV_INIT;
                        end else begin
                            x_r <= $signed(f_qsig(sig_a, exp_a - (exp_a > exp_b ? exp_a : exp_b)));
                            y_r <= $signed(f_qsig(sig_b, exp_b - (exp_a > exp_b ? exp_a : exp_b)));
                            z_r <= '0;
                            hyper_r <= 1'b0;
                            iter_r <= 8'd0;
                            repeat_r <= 1'b0;
                            state_r <= VECTOR;
                        end
                    end
                end
                REDUCE: begin
                    if (reduce_r >= reduce_trial) begin
                        reduce_r <= reduce_r - reduce_trial;
                        if (reduce_idx_r == 6'd1)
                            quadrant_r[1] <= 1'b1;
                        if (reduce_idx_r == 6'd0)
                            quadrant_r[0] <= 1'b1;
                    end
                    if (reduce_idx_r == 6'd0)
                        state_r <= RED_END;
                    else
                        reduce_idx_r <= reduce_idx_r - 6'd1;
                end
                RED_END: begin
                    if (reduce_r > 224'(LP_REDUCE_PIO4)) begin
                        z_r <= $signed(180'(reduce_r)) - $signed(LP_REDUCE_PIO2);
                        quadrant_r <= quadrant_r + 2'd1;
                    end else
                        z_r <= $signed(180'(reduce_r));
                    x_r <= $signed(LP_CK);
                    y_r <= '0;
                    iter_r <= 8'd0;
                    hyper_r <= 1'b0;
                    state_r <= ROTATE;
                end
                ROTATE, VECTOR: begin
                    x_r <= x_step;
                    y_r <= y_step;
                    z_r <= z_step;
                    if (hyper_r && (iter_r == 8'd4 || iter_r == 8'd13 ||
                                    iter_r == 8'd40 || iter_r == 8'd121) && !repeat_r) begin
                        repeat_r <= 1'b1;
                    end else begin
                        repeat_r <= 1'b0;
                        if (iter_r == 8'd159) begin
                            if (state_r == VECTOR && hyper_r) begin
                                mul_kind_r <= LOG_FRAC;
                                state_r <= MUL_INIT;
                            end else
                                state_r <= CIRC_END;
                        end else
                            iter_r <= iter_r + 8'd1;
                    end
                end
                CIRC_END: begin
                    if (op_r == 4'h0) begin
                        pack_mag_r <= 342'($unsigned(exp_q[179] ? -exp_q : exp_q));
                        pack_scale_r <= -160;
                        pack_sign_r <= exp_q[179];
                        state_r <= PACK;
                    end else if (op_r == 4'h3) begin
                        pack_mag_r <= 342'($unsigned(angle_q));
                        pack_scale_r <= -160;
                        pack_sign_r <= b_r[79];
                        state_r <= PACK;
                    end else if (op_r == 4'h2) begin
                        div_num_r <= abs_sin;
                        div_den_r <= abs_cos;
                        div_extra_r <= 0;
                        div_sign_r <= sin_q[179] ^ cos_q[179];
                        state_r <= DIV_INIT;
                    end else begin
                        pack_mag_r <= 342'(op_r == 4'hf ? abs_cos : abs_sin);
                        pack_scale_r <= -160;
                        pack_sign_r <= op_r == 4'hf ? cos_q[179] : sin_q[179];
                        state_r <= PACK;
                    end
                end
                MUL_INIT: begin
                    mul_a_r <= mul_left;
                    mul_b_r <= mul_right;
                    mul_acc_r <= 342'd0;
                    mul_count_r <= 8'd0;
                    state_r <= MUL_RUN;
                end
                MUL_RUN: begin
                    mul_acc_r <= mul_sum;
                    mul_a_r <= mul_a_r << 1;
                    mul_b_r <= mul_b_r >> 1;
                    if (mul_count_r == 8'd160) begin
                        mul_product_r <= mul_sum;
                        state_r <= MUL_END;
                    end else
                        mul_count_r <= mul_count_r + 8'd1;
                end
                MUL_END: begin
                    case (mul_kind_r)
                        EXP_Z: begin
                            if (exp_a < -90) begin
                                pack_mag_r <= mul_product_r;
                                pack_scale_r <= exp_a - 63 - 160;
                                pack_sign_r <= a_r[79];
                                state_r <= PACK;
                            end else begin
                                x_r <= $signed(LP_HK);
                                y_r <= '0;
                                z_r <= a_r[79] ?
                                       -$signed(180'(mul_product_r >> (63 - exp_a))) :
                                        $signed(180'(mul_product_r >> (63 - exp_a)));
                                hyper_r <= 1'b1;
                                iter_r <= 8'd1;
                                repeat_r <= 1'b0;
                                state_r <= ROTATE;
                            end
                        end
                        LOG_FRAC: begin
                            log_q_r <= ($signed(180'(log_exp_r)) <<< 160) +
                                       $signed(180'(mul_product_r >> 159));
                            mul_kind_r <= LOG_Y;
                            state_r <= MUL_INIT;
                        end
                        LOG_Y: begin
                            pack_mag_r <= mul_product_r;
                            pack_scale_r <= exp_b - 63 - 160;
                            pack_sign_r <= log_q_r[179] ^ b_r[79];
                            state_r <= PACK;
                        end
                        TINY_XY: begin
                            mul_kind_r <= TINY_LOG;
                            state_r <= MUL_INIT;
                        end
                        TINY_LOG: begin
                            pack_mag_r <= mul_product_r;
                            pack_scale_r <= exp_a + exp_b - 126 - 160;
                            pack_sign_r <= a_r[79] ^ b_r[79];
                            state_r <= PACK;
                        end
                        LOG_EXACT: begin
                            pack_mag_r <= mul_product_r;
                            pack_scale_r <= exp_b - 63;
                            pack_sign_r <= (exp_a < 0) ^ b_r[79];
                            state_r <= PACK;
                        end
                        default: state_r <= IDLE;
                    endcase
                end
                DIV_INIT: begin
                    div_rem_r <= 181'(div_num_r << (179 - num_msb));
                    div_den_norm_r <= 181'(div_den_r << (179 - den_msb));
                    div_scale_r <= num_msb - den_msb + div_extra_r - 65;
                    div_quot_r <= 66'd0;
                    div_count_r <= 7'd65;
                    state_r <= DIV_RUN;
                end
                DIV_RUN: begin
                    if (div_rem_r >= div_den_norm_r) begin
                        div_quot_r[div_count_r] <= 1'b1;
                        div_rem_r <= div_trial << 1;
                    end else
                        div_rem_r <= div_rem_r << 1;
                    if (div_count_r == 7'd0)
                        state_r <= DIV_END;
                    else
                        div_count_r <= div_count_r - 7'd1;
                end
                DIV_END: begin
                    // atan(x) is slightly smaller than x for a tiny positive magnitude.
                    if (op_r == 4'h3 && div_rem_r == 0)
                        pack_mag_r <= 342'(div_quot_r - 66'd1);
                    else
                        pack_mag_r <= 342'(div_quot_r | 66'(|div_rem_r));
                    if (op_r == 4'h3 && mask_r[4] && div_rem_r != 0 &&
                        div_scale_r + f_msb180(180'(div_quot_r)) < -16382)
                        flags_r[4] <= 1'b1;
                    pack_scale_r <= div_scale_r;
                    pack_sign_r <= div_sign_r;
                    state_r <= PACK;
                end
                PACK: begin
                    result_r <= packed_value[79: 0];
                    exceptions_r <= flags_r | packed_value[85: 80] | (inexact_r ? 6'h20 : 6'd0) |
                                    {1'b0, (inexact_r && packed_value[78: 64] == 15'd0 &&
                                             pack_mag_r != 342'd0), 4'd0};
                    rounded_r <= packed_value[86];
                    if (op_r == 4'hb) begin
                        pack_mag_r <= 342'(abs_cos);
                        pack_scale_r <= -160;
                        pack_sign_r <= cos_q[179];
                        state_r <= PACK_AUX;
                    end else
                        state_r <= DONE;
                end
                PACK_AUX: begin
                    aux_r <= packed_value[79: 0];
                    exceptions_r <= exceptions_r | packed_value[85: 80];
                    state_r <= DONE;
                end
                DONE: begin
                    if (i_accept)
                        state_r <= IDLE;
                end
                default: state_r <= IDLE;
            endcase
        end
    end
endmodule
