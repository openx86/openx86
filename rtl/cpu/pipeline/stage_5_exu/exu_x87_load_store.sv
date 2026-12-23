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

    function automatic logic [31: 0] f_ext_to_float(input logic [79: 0] value);
        logic [14: 0] exponent;
        logic [24: 0] rounded;
        logic [7: 0] float_exp;
        begin
            exponent = value[78: 64];
            rounded = {1'b0, value[63: 40]} +
                      {24'h0, (value[39] && ((|value[38: 0]) || value[40]))};
            float_exp = 8'h00;
            if (exponent == 15'h0 || exponent < 15'd16257) begin
                f_ext_to_float = {value[79], 31'h0};
            end else if (exponent >= 15'd16511) begin
                f_ext_to_float = {value[79], 8'hff, (value[62: 40] != 23'h0) ? 23'h400000 : 23'h0};
            end else begin
                float_exp = 8'(exponent - 15'd16256) + {7'h0, rounded[24]};
                f_ext_to_float = {value[79], float_exp,
                                  rounded[24] ? 23'h0 : rounded[22: 0]};
            end
        end
    endfunction

    function automatic logic [31: 0] f_ext_to_int(input logic [79: 0] value);
        logic [63: 0] magnitude;
        logic [14: 0] shift;
        begin
            shift = 15'd16446 - value[78: 64];
            magnitude = (value[78: 64] < 15'd16383 || shift >= 15'd64) ?
                        64'h0 : (value[63: 0] >> shift);
            f_ext_to_int = value[79] ? (~magnitude[31: 0] + 32'd1) : magnitude[31: 0];
        end
    endfunction

    assign o_st_val           = i_load ? (i_integer ? f_int_to_ext(i_mem_data) :
                                                    f_float_to_ext(i_mem_data)) : i_st_val;
    assign o_mem_data         = i_store ? (i_integer ? f_ext_to_int(i_st_val) :
                                                     f_ext_to_float(i_st_val)) : 32'd0;
    assign o_mem_write_enable = i_store;

endmodule
