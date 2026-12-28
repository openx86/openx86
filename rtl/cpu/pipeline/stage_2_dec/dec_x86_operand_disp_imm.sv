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
//  File   : dec_x86_operand_disp_imm.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Extracts displacement and immediate values of the requested sizes from the
//  instruction byte stream.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_instruction_bytes, i_disp_size_1b,
//  i_disp_size_2b, i_disp_size_4b, i_imm_size_1b, i_imm_size_2b,
//  i_imm_size_4b, among others.
//
//  The output interface includes o_disp_value, o_imm_value,
//  o_consume_byte_count and o_decode_error.
//
//  Continuous assignments include o_consume_byte_count = disp_byte_count +
//  imm_byte_count; o_decode_error = 1'b0.
// ============================================================================

/* ref:
Intel486(TM) DX MICROPROCESSOR 32-BIT CHMOS MICROPROCESSOR WITH INTEGRATED MEMORY MANAGEMENT
6.2.3.4 ENCODING OF ADDRESS MODE
*/

`include "openx86_defs.h.sv"

module dec_x86_operand_disp_imm (
    // Contiguous byte window starting at the displacement (up to 8 bytes, covering combined disp+imm)
    input  logic [7: 0][7: 0] i_instruction_bytes,
    input  logic              i_disp_size_1b,
    input  logic              i_disp_size_2b,
    input  logic              i_disp_size_4b,
    input  logic              i_imm_size_1b,
    input  logic              i_imm_size_2b,
    input  logic              i_imm_size_4b,
    input  logic              i_imm_size_full,
    output logic [31: 0]      o_disp_value,
    output logic [31: 0]      o_imm_value,
    output logic [3: 0]       o_consume_byte_count,
    output logic              o_decode_error
);

    logic [ 7: 0] instruction_for_immediate [ 0: 3]; // immediate bytes sliced relative to the displacement

    wire logic [31: 0] disp8_sign_ext = {{24{i_instruction_bytes[0][7]}}, i_instruction_bytes[0][7: 0]};
    wire logic [15: 0] disp16_value   = {i_instruction_bytes[1][7: 0], i_instruction_bytes[0][7: 0]};
    wire logic [31: 0] disp32_value   = {i_instruction_bytes[3][7: 0], i_instruction_bytes[2][7: 0],
                             i_instruction_bytes[1][7: 0], i_instruction_bytes[0][7: 0]};
    wire logic [15: 0] imm16_value    = {instruction_for_immediate[1][7: 0],
                             instruction_for_immediate[0][7: 0]};
    wire logic [31: 0] imm32_value    = {instruction_for_immediate[3][7: 0], instruction_for_immediate[2][7: 0],
                             instruction_for_immediate[1][7: 0], instruction_for_immediate[0][7: 0]};

    // Select the byte window after the displacement.
    assign instruction_for_immediate[0] =
        i_disp_size_1b ? i_instruction_bytes[1] :
        i_disp_size_2b ? i_instruction_bytes[2] :
        i_disp_size_4b ? i_instruction_bytes[4] :
        i_instruction_bytes[0];
    assign instruction_for_immediate[1] =
        i_disp_size_1b ? i_instruction_bytes[2] :
        i_disp_size_2b ? i_instruction_bytes[3] :
        i_disp_size_4b ? i_instruction_bytes[5] :
        i_instruction_bytes[1];
    assign instruction_for_immediate[2] =
        i_disp_size_1b ? i_instruction_bytes[3] :
        i_disp_size_2b ? i_instruction_bytes[4] :
        i_disp_size_4b ? i_instruction_bytes[6] :
        i_instruction_bytes[2];
    assign instruction_for_immediate[3] =
        i_disp_size_1b ? i_instruction_bytes[4] :
        i_disp_size_2b ? i_instruction_bytes[5] :
        i_disp_size_4b ? i_instruction_bytes[7] :
        i_instruction_bytes[3];
    assign o_disp_value                 =
        i_disp_size_1b ? disp8_sign_ext :
        i_disp_size_2b ? {16'b0, disp16_value} :
        i_disp_size_4b ? disp32_value :
        32'b0;
    assign o_imm_value                  =
        i_imm_size_1b   ? {24'b0, instruction_for_immediate[0]} :
        i_imm_size_2b   ? {16'b0, imm16_value} :
        i_imm_size_4b   ? imm32_value :
        i_imm_size_full ? imm32_value :
        32'b0;
    wire logic [ 3: 0] disp_byte_count  =
        i_disp_size_1b ? 4'd1 :
        i_disp_size_2b ? 4'd2 :
        i_disp_size_4b ? 4'd4 :
        4'd0;
    wire logic [ 3: 0] imm_byte_count   =
        i_imm_size_1b   ? 4'd1 :
        i_imm_size_2b   ? 4'd2 :
        i_imm_size_4b   ? 4'd4 :
        i_imm_size_full ? 4'd4 :
        4'd0;
    assign o_consume_byte_count         = disp_byte_count + imm_byte_count;
    // The current displacement/immediate slice path produces no independent error code; a zero placeholder is provided for upstream OR aggregation
    assign o_decode_error = 1'b0;

endmodule
