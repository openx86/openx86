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
//  File       : exu_x87_load_store.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  x87 memory access helper converting between IEEE-754 real formats and
//  internal 80-bit extended-precision register values.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_load, i_store, i_real64, i_real80,
//  i_integer, i_int16, i_bcd, among others.
//
//  The output interface includes o_st_val, o_mem_data, o_mem_write_enable,
//  o_store_exceptions, o_load_exceptions and o_store_rounded_up.
//
//  Selection logic uses case decoding on rc.
//
//  Continuous assignments include o_mem_write_enable = i_store.
//
//  Helper functions used by the module include f_float_to_ext,
//  f_double_to_ext, f_int64_to_ext, f_bcd_to_ext, f_ext_to_bcd, f_int_to_ext,
//  among others.
// ============================================================================

module exu_x87_load_store (
    input  logic         i_load, // Load
    input  logic         i_store, // Store
    input  logic         i_real64, // Real64
    input  logic         i_real80, // Real80
    input  logic         i_integer, // Integer
    input  logic         i_int16, // Int16
    input  logic         i_bcd, // Bcd
    input  logic [1: 0]  i_round_mode, // Rounding mode
    input  logic [79: 0] i_mem_data, // Memory data
    input  logic [79: 0] i_st_val, // Status val
    output logic [79: 0] o_st_val, // Status val
    output logic [79: 0] o_mem_data, // Memory data
    output logic         o_mem_write_enable, // Enables memory write
    output logic [5: 0]  o_store_exceptions, // Store exceptions
    output logic [5: 0]  o_load_exceptions, // Load exceptions
    output logic         o_store_rounded_up // Store rounded up
);

    function automatic logic [79: 0] f_float_to_ext(input logic [31: 0] value);
        logic [23: 0] significand;
        logic [14: 0] exponent;
        begin
            significand = {1'b1, value[22: 0]};
            exponent = {7'h0, value[30: 23]} + 15'd16256;
            if (value[30: 23] == 8'h00) begin
                significand = {1'b0, value[22: 0]};
                exponent = 15'd16257;
                for (int i = 0; i < 23; i++) begin
                    if (!significand[23] && significand != 24'h0) begin
                        significand = significand << 1;
                        exponent = exponent - 15'd1;
                    end
                end
                if (significand == 24'h0)
                    exponent = 15'h0;
            end else if (value[30: 23] == 8'hff) begin
                exponent = 15'h7fff;
                if (|value[22: 0])
                    significand[22] = 1'b1;
            end
            f_float_to_ext = {value[31], exponent, significand, 40'h0};
        end
    endfunction

    function automatic logic [79: 0] f_double_to_ext(input logic [63: 0] value);
        logic [63: 0] sig;
        logic [14: 0] exp;
        sig = {1'b1, value[51: 0], 11'd0};
        exp = 15'(value[62: 52]) + 15'd15360;
        if (value[62: 52] == 11'd0) begin
            sig = {1'b0, value[51: 0], 11'd0};
            exp = 15'd15361;
            for (int k = 0; k < 52; k++) begin
                if (sig != 64'd0 && !sig[63]) begin
                    sig = sig << 1;
                    exp = exp - 15'd1;
                end
            end
            if (sig == 64'd0) exp = 15'd0;
        end else if (value[62: 52] == 11'h7ff) begin
            exp = 15'h7fff;
            if (|value[51: 0])
                sig[62] = 1'b1;
        end
        return {value[63], exp, sig};
    endfunction

    function automatic logic [79: 0] f_int64_to_ext(input logic [63: 0] value);
        logic [63: 0] sig;
        logic [14: 0] exp;
        sig = value[63] ? ~value + 64'd1 : value;
        exp = 15'd16446;
        for (int k = 0; k < 63; k++) begin
            if (sig != 64'd0 && !sig[63]) begin
                sig = sig << 1;
                exp = exp - 15'd1;
            end
        end
        if (sig == 64'd0) exp = 15'd0;
        return {value[63], exp, sig};
    endfunction

    function automatic logic [79: 0] f_bcd_to_ext(input logic [79: 0] value);
        logic [63: 0] magnitude;
        logic [79: 0] result;
        magnitude = 64'd0;
        for (int k = 17; k >= 0; k--)
            magnitude = magnitude * 64'd10 + 64'(value[k * 4 +: 4]);
        result = f_int64_to_ext(magnitude);
        result[79] = value[79];
        return result;
    endfunction

    function automatic logic [79: 0] f_ext_to_bcd(input logic [79: 0] value);
        logic [79: 0] result;
        logic [63: 0] magnitude;
        int exponent;
        exponent = (value[78: 64] == 15'd0 ? 1 : int'(value[78: 64])) - 16383;
        if ((value[78: 64] != 15'd0 && !value[63]) || value[78: 64] == 15'h7fff || exponent >= 60)
            return 80'hffff_c000_0000_0000_0000;
        magnitude = value[63: 0] == 64'd0 ? 64'd0 :
                                            f_round_significand(value[63: 0], 63 - exponent, value[79], i_round_mode);
        if (magnitude > 64'd999999999999999999)
            return 80'hffff_c000_0000_0000_0000;
        result = 80'd0;
        result[79] = value[79];
        for (int k = 0; k < 18; k++) begin
            result[k * 4 +: 4] = 4'(magnitude % 64'd10);
            magnitude = magnitude / 64'd10;
        end
        return result;
    endfunction

    function automatic logic [79: 0] f_int_to_ext(input logic [31: 0] value);
        logic [31: 0] magnitude;
        logic [63: 0] significand;
        logic [14: 0] exponent;
        begin
            magnitude = value[31] ? (~value + 32'd1) : value;
            significand = {magnitude, 32'h0};
            exponent = 15'd16414;
            for (int i = 0; i < 63; i++) begin
                if (!significand[63] && significand != 64'h0) begin
                    significand = significand << 1;
                    exponent = exponent - 15'd1;
                end
            end
            if (significand == 64'h0)
                exponent = 15'h0;
            f_int_to_ext = {value[31], exponent, significand};
        end
    endfunction

    function automatic logic [63: 0] f_ext_to_double(input logic [79: 0] value);
        int exp;
        int shift;
        logic [63: 0] rounded;
        logic [10: 0] double_exp;
        logic overflow_inf;
        if (value[78: 64] != 15'd0 && !value[63])
            return 64'hfff8_0000_0000_0000;
        if (value[78: 64] == 15'h7fff) begin
            if (value[62: 0] == 63'd0)
                return {value[79], 11'h7ff, 52'd0};
            return {value[79], 11'h7ff, value[62: 11] | 52'h8_0000_0000_0000};
        end
        if (value[63: 0] == 64'd0)
            return {value[79], 63'd0};
        exp = (value[78: 64] == 15'd0 ? 1 : int'(value[78: 64])) - 16383;
        shift = exp < -1022 ? 11 + (-1022 - exp) : 11;
        rounded = f_round_significand(value[63: 0], shift, value[79], i_round_mode);
        if (exp < -1022) exp = -1022;
        if (rounded[53]) begin
            rounded = rounded >> 1;
            exp = exp + 1;
        end
        if (exp > 1023) begin
            overflow_inf = (i_round_mode == 2'b00) ||
                           ((i_round_mode == 2'b01) && value[79]) ||
                           ((i_round_mode == 2'b10) && !value[79]);
            return overflow_inf ? {value[79], 11'h7ff, 52'd0} :
                                  {value[79], 11'h7fe, 52'hf_ffff_ffff_ffff};
        end
        double_exp = rounded[52] ? 11'(exp + 1023) : 11'd0;
        return {value[79], double_exp, rounded[51: 0]};
    endfunction

    function automatic logic [63: 0] f_ext_to_int64(input logic [79: 0] value);
        int exp;
        logic [63: 0] magnitude;
        if (value[78: 64] == 15'h7fff)
            return 64'h8000_0000_0000_0000;
        if (value[63: 0] == 64'd0)
            return 64'd0;
        exp = (value[78: 64] == 15'd0 ? 1 : int'(value[78: 64])) - 16383;
        if (exp > 63)
            return 64'h8000_0000_0000_0000;
        magnitude = f_round_significand(value[63: 0], 63 - exp, value[79], i_round_mode);
        if (magnitude > (value[79] ? 64'h8000_0000_0000_0000 : 64'h7fff_ffff_ffff_ffff))
            return 64'h8000_0000_0000_0000;
        return value[79] ? ~magnitude + 64'd1 : magnitude;
    endfunction

    // Round an unsigned extended significand after a right shift.
    function automatic logic [63: 0] f_round_significand(input logic [63: 0] sig,
                                                          input int shift, input logic sign,
                                                          input logic [1: 0] rc);
        logic [63: 0] truncated;
        logic [63: 0] discarded;
        logic [63: 0] halfway;
        logic increment;
        logic above_half;
        logic at_half;
        if (shift <= 0)
            return sig;
        truncated = (shift >= 64) ? 64'd0 : sig >> shift;
        discarded = (shift >= 64) ? sig : sig & ((64'd1 << shift) - 64'd1);
        halfway = (shift <= 64) ? (64'd1 << (shift - 1)) : 64'd0;
        above_half = (shift <= 64) && (discarded > halfway);
        at_half = (shift <= 64) && (discarded == halfway);
        case (rc)
            2'b00  : increment = above_half || (at_half && truncated[0]);
            2'b01  : increment = sign && (discarded != 64'd0);
            2'b10  : increment = !sign && (discarded != 64'd0);
            default: increment = 1'b0;
        endcase
        return truncated + {63'd0, increment};
    endfunction

    function automatic logic [31: 0] f_ext_to_float(input logic [79: 0] value);
        int exp;
        int shift;
        logic [63: 0] rounded;
        logic [7: 0] float_exp;
        logic overflow_inf;
        if (value[78: 64] != 15'd0 && !value[63])
            return 32'hffc0_0000;
        if (value[78: 64] == 15'h7fff) begin
            if (value[62: 0] == 63'd0)
                return {value[79], 8'hff, 23'd0};
            return {value[79], 8'hff, value[62: 40] | 23'h400000};
        end
        if (value[63: 0] == 64'd0)
            return {value[79], 31'd0};
        exp = (value[78: 64] == 15'd0 ? 1 : int'(value[78: 64])) - 16383;
        shift = (exp < -126) ? 40 + (-126 - exp) : 40;
        rounded = f_round_significand(value[63: 0], shift, value[79], i_round_mode);
        if (exp < -126)
            exp = -126;
        if (rounded[24]) begin
            rounded = rounded >> 1;
            exp = exp + 1;
        end
        if (exp > 127) begin
            overflow_inf = (i_round_mode == 2'b00) ||
                           ((i_round_mode == 2'b01) && value[79]) ||
                           ((i_round_mode == 2'b10) && !value[79]);
            return overflow_inf ? {value[79], 8'hff, 23'd0} : {value[79], 8'hfe, 23'h7fffff};
        end
        float_exp = rounded[23] ? 8'(exp + 127) : 8'd0;
        return {value[79], float_exp, rounded[22: 0]};
    endfunction

    wire logic cond_i_load_and = i_load && !i_integer && !i_real80 && !i_bcd;

    always_comb begin
        o_load_exceptions = 6'd0;
        if (cond_i_load_and) begin
            if (i_real64) begin
                o_load_exceptions[1] = i_mem_data[62: 52] == 11'd0 && (|i_mem_data[51: 0]);
                o_load_exceptions[0] = i_mem_data[62: 52] == 11'h7ff &&
                                       (|i_mem_data[51: 0]) && !i_mem_data[51];
            end else begin
                o_load_exceptions[1] = i_mem_data[30: 23] == 8'd0 && (|i_mem_data[22: 0]);
                o_load_exceptions[0] = i_mem_data[30: 23] == 8'hff &&
                                       (|i_mem_data[22: 0]) && !i_mem_data[22];
            end
        end
    end

    wire logic cond_i_store_and = i_store && !i_real80;
    wire logic cond_i_st_val_eq = i_st_val[78: 64] == 15'h7fff;

    always_comb begin
        int exponent;
        int shift;
        int width_bits;
        int max_exp;
        int min_exp;
        logic [63: 0] rounded;
        logic [63: 0] limit;
        logic inexact;
        logic invalid_value;
        o_store_exceptions = 6'd0;
        o_store_rounded_up = 1'b0;
        exponent = (i_st_val[78: 64] == 15'd0 ? 1 : int'(i_st_val[78: 64])) - 16383;
        shift = 0;
        width_bits = 0;
        max_exp = 0;
        min_exp = 0;
        rounded = 64'd0;
        limit = 64'd0;
        inexact = 1'b0;
        invalid_value = 1'b0;
        if (cond_i_store_and) begin
            invalid_value = (i_st_val[78: 64] != 15'd0 && !i_st_val[63]);
            if (i_bcd) begin
                if (i_st_val[78: 64] == 15'h7fff || exponent >= 60)
                    invalid_value = 1'b1;
                if (!invalid_value && i_st_val[63: 0] != 64'd0) begin
                    shift = 63 - exponent;
                    rounded = f_round_significand(i_st_val[63: 0], shift, i_st_val[79], i_round_mode);
                    if (rounded > 64'd999999999999999999)
                        invalid_value = 1'b1;
                    inexact = shift >= 64 ? (|i_st_val[63: 0]) :
                                            shift > 0 && ((i_st_val[63: 0] & ((64'd1 << shift) - 64'd1)) != 64'd0);
                end
            end else if (i_integer) begin
                width_bits = i_real64 ? 64 : i_int16 ? 16 : 32;
                if (i_st_val[78: 64] == 15'h7fff || exponent >= width_bits)
                    invalid_value = 1'b1;
                if (!invalid_value && i_st_val[63: 0] != 64'd0) begin
                    shift = 63 - exponent;
                    rounded = f_round_significand(i_st_val[63: 0], shift, i_st_val[79], i_round_mode);
                    limit = (64'd1 << (width_bits - 1)) - (i_st_val[79] ? 64'd0 : 64'd1);
                    if (rounded > limit)
                        invalid_value = 1'b1;
                    inexact = shift >= 64 ? (|i_st_val[63: 0]) :
                                            shift > 0 && ((i_st_val[63: 0] & ((64'd1 << shift) - 64'd1)) != 64'd0);
                end
            end else if (cond_i_st_val_eq) begin
                invalid_value = invalid_value || ((|i_st_val[62: 0]) && !i_st_val[62]);
            end else if (!invalid_value && i_st_val[63: 0] != 64'd0) begin
                width_bits = i_real64 ? 53 : 24;
                max_exp = i_real64 ? 1023 : 127;
                min_exp = i_real64 ? -1022 : -126;
                shift = 64 - width_bits + (exponent < min_exp ? min_exp - exponent : 0);
                rounded = f_round_significand(i_st_val[63: 0], shift, i_st_val[79], i_round_mode);
                inexact = shift >= 64 ? (|i_st_val[63: 0]) :
                                        ((i_st_val[63: 0] & ((64'd1 << shift) - 64'd1)) != 64'd0);
                if (exponent > max_exp || (exponent == max_exp && rounded[width_bits])) begin
                    o_store_exceptions[3] = 1'b1;
                    inexact = 1'b1;
                end else if (exponent < min_exp && inexact) begin
                    o_store_exceptions[4] = 1'b1;
                end
            end
            o_store_exceptions[0] = invalid_value;
            o_store_exceptions[5] = inexact && !invalid_value;
            if (o_store_exceptions[3])
                o_store_rounded_up = i_round_mode == 2'b00 ||
                                     (i_round_mode == 2'b01 && i_st_val[79]) ||
                                     (i_round_mode == 2'b10 && !i_st_val[79]);
            else if (inexact && !invalid_value)
                o_store_rounded_up = rounded > (shift >= 64 ? 64'd0 : (i_st_val[63: 0] >> shift));
        end
    end

    function automatic logic [31: 0] f_ext_to_int(input logic [79: 0] value);
        int exp;
        logic [63: 0] magnitude;
        logic [63: 0] limit;
        logic [31: 0] indefinite;
        indefinite = i_int16 ? 32'h0000_8000 : 32'h8000_0000;
        if (value[78: 64] == 15'h7fff)
            return indefinite;
        if (value[63: 0] == 64'd0)
            return 32'd0;
        exp = (value[78: 64] == 15'd0 ? 1 : int'(value[78: 64])) - 16383;
        if (exp > 31)
            return indefinite;
        magnitude = f_round_significand(value[63: 0], 63 - exp, value[79], i_round_mode);
        if (i_int16)
            limit = value[79] ? 64'd32768 : 64'd32767;
        else
            limit = value[79] ? 64'd2147483648 : 64'd2147483647;
        if (magnitude > limit)
            return indefinite;
        return value[79] ? (~magnitude[31: 0] + 32'd1) : magnitude[31: 0];
    endfunction

    assign o_st_val = i_load ? (i_bcd ? f_bcd_to_ext(i_mem_data) : i_real80 ? i_mem_data : i_integer ?
                                (i_real64 ? f_int64_to_ext(i_mem_data[63: 0]) : f_int_to_ext(i_mem_data[31: 0])) :
                                (i_real64 ? f_double_to_ext(i_mem_data[63: 0]) : f_float_to_ext(i_mem_data[31: 0]))) :
                               i_st_val;
    assign o_mem_data = i_store ? (i_bcd ? f_ext_to_bcd(i_st_val) : i_real80 ? i_st_val : i_integer ?
                                   (i_real64 ? {16'd0, f_ext_to_int64(i_st_val)} : {48'd0, f_ext_to_int(i_st_val)}) :
                                   (i_real64 ? {16'd0, f_ext_to_double(i_st_val)} : {48'd0, f_ext_to_float(i_st_val)})) :
                                  80'd0;
    assign o_mem_write_enable = i_store;

endmodule
