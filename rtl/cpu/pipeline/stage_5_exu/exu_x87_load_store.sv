// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : exu_x87_load_store.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : x87 memory load/store helpers (80-bit extended)
// ----------------------------------------------------------------------------
//  Module Overview:
//  x87 memory access helper converting between IEEE-754 real formats and
//  internal 80-bit extended-precision register values.
// ============================================================================

module exu_x87_load_store (
    input  logic         i_load,
    input  logic         i_store,
    input  logic         i_real64,
    input  logic         i_integer,
    input  logic         i_int16,
    input  logic [ 1: 0] i_round_mode,
    input  logic [31: 0] i_mem_data,
    input  logic [79: 0] i_st_val,
    output logic [79: 0] o_st_val,
    output logic [31: 0] o_mem_data,
    output logic         o_mem_write_enable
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
            end
            f_float_to_ext = {value[31], exponent, significand, 40'h0};
        end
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
            2'b00: increment = above_half || (at_half && truncated[0]);
            2'b01: increment = sign && (discarded != 64'd0);
            2'b10: increment = !sign && (discarded != 64'd0);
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

    assign o_st_val           = i_load ? (i_integer ? f_int_to_ext(i_mem_data) :
                                                    f_float_to_ext(i_mem_data)) : i_st_val;
    assign o_mem_data         = i_store ? (i_integer ? f_ext_to_int(i_st_val) :
                                                     f_ext_to_float(i_st_val)) : 32'd0;
    assign o_mem_write_enable = i_store;

endmodule
