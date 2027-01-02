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
//  File       : exu_x87_fxtract.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Extract x87 significand and exponent.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_st0.
//
//  The output interface includes o_significand, o_exponent and o_exceptions.
//
//  Continuous assignments include extract_normalized =
//  f_extract_normalize(i_st0).
//
//  Helper functions used by the module include f_extract_normalize and
//  f_integer_ext.
// ============================================================================

module exu_x87_fxtract (
    input  logic [79: 0] i_st0, // Value of x87 stack register ST0
    output logic [79: 0] o_significand, // Significand
    output logic [79: 0] o_exponent, // Exponent
    output logic [5: 0]  o_exceptions // Exception flags for the result
);

    function automatic logic [95: 0] f_extract_normalize(input logic [79: 0] value);
        int exponent;
        int shift;
        logic [63: 0] significand;
        exponent    = (value[78: 64] == 15'd0 ? 1 : int'(value[78: 64])) - 16383;
        significand = value[63: 0];
        shift       = 0;
        for (int k = 0; k < 64; k++)
            if (significand[k]) shift = 63 - k;
        significand = significand << shift;
        exponent    = exponent - shift;
        return {32'(exponent), significand};
    endfunction

    function automatic logic [79: 0] f_integer_ext(input int value);
        logic [31: 0] magnitude;
        int exponent;
        magnitude = value < 0 ? 32'(-value) : 32'(value);
        exponent  = 0;
        for (int k = 0; k < 32; k++)
            if (magnitude[k]) exponent = k;
        magnitude = magnitude << (31 - exponent);
        if (value == 0)
            return 80'd0;
        return {value < 0, 15'(16383 + exponent), magnitude, 32'd0};
    endfunction

    logic [95: 0] extract_normalized;

    assign extract_normalized = f_extract_normalize(i_st0);
    wire logic cond_i_st0_ne = i_st0[78: 64] != 15'd0 && !i_st0[63];
    wire logic cond_i_st0_eq = i_st0[78: 64] == 15'h7fff;
    wire logic cond_i_st0_ne_2 = i_st0[62: 0] != 63'd0;
    wire logic cond_i_st0_eq_2 = i_st0[78: 0] == 79'd0;

    always_comb begin
        o_significand = i_st0;
        o_exponent    = 80'd0;
        o_exceptions  = 6'd0;
        begin
            if (cond_i_st0_ne) begin
                o_significand   = 80'hffff_c000_0000_0000_0000;
                o_exponent      = o_significand;
                o_exceptions[0] = 1'b1;
            end else if (cond_i_st0_eq) begin
                if (cond_i_st0_ne_2) begin
                    o_significand[62] = 1'b1;
                    o_exponent        = o_significand;
                    o_exceptions[0]   = !i_st0[62];
                end else begin
                    o_exponent = 80'h7fff_8000_0000_0000_0000;
                end
            end else if (cond_i_st0_eq_2) begin
                o_exponent      = 80'hffff_8000_0000_0000_0000;
                o_exceptions[2] = 1'b1;
            end else begin
                o_significand   = {i_st0[79], 15'h3fff, extract_normalized[63: 0]};
                o_exponent      = f_integer_ext(int'(extract_normalized[95: 64]));
                o_exceptions[1] = i_st0[78: 64] == 15'd0;
            end
        end
    end

endmodule
