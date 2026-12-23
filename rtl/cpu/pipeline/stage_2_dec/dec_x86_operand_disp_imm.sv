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
//  File        : dec_x86_operand_disp_imm.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : dec_x86_operand_disp_imm module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Extracts displacement and immediate values of the requested sizes from the
//  instruction byte stream.
// ============================================================================

/*
project: w80386dx
author: Chang Wei<changwei1006@gmail.com>
repo: https://github.com/openx86/w80386dx
module: dec_x86_operand_disp_imm
create at: 2022-02-25 04:29:04
description: decode the s-i-b means scale-index-base
*/

/* ref:
Intel486(TM) DX MICROPROCESSOR 32-BIT CHMOS MICROPROCESSOR WITH INTEGRATED MEMORY MANAGEMENT
6.2.3.4 ENCODING OF ADDRESS MODE
*/

`include "openx86_defs.h.sv"

module dec_x86_operand_disp_imm (
    // Contiguous byte window starting at the displacement (up to 8 bytes, covering combined disp+imm)
    input  logic [ 7: 0][ 7: 0] i_instruction_bytes,
    input  logic                i_disp_size_1b,
    input  logic                i_disp_size_2b,
    input  logic                i_disp_size_4b,
    input  logic                i_imm_size_1b,
    input  logic                i_imm_size_2b,
    input  logic                i_imm_size_4b,
    input  logic                i_imm_size_full,
    output logic [31: 0]        o_disp_value,
    output logic [31: 0]        o_imm_value,
    output logic [ 3: 0]        o_consume_byte_count,
    output logic                o_decode_error
);

logic [ 7: 0] instruction_for_immediate [ 0: 3]; // immediate bytes sliced relative to the displacement
logic [31: 0] disp8_sign_ext;
logic [15: 0] disp16_value;
logic [31: 0] disp32_value;
logic [15: 0] imm16_value;
logic [31: 0] imm32_value;

assign disp8_sign_ext = {{24{i_instruction_bytes[0][7]}}, i_instruction_bytes[0][7: 0]};
assign disp16_value   = {i_instruction_bytes[1][7: 0], i_instruction_bytes[0][7: 0]};
assign disp32_value   = {i_instruction_bytes[3][7: 0], i_instruction_bytes[2][7: 0],
                         i_instruction_bytes[1][7: 0], i_instruction_bytes[0][7: 0]};
assign imm16_value    = {instruction_for_immediate[1][7: 0],
                         instruction_for_immediate[0][7: 0]};
assign imm32_value    = {instruction_for_immediate[3][7: 0], instruction_for_immediate[2][7: 0],
                         instruction_for_immediate[1][7: 0], instruction_for_immediate[0][7: 0]};

// First extract the displacement by its width and adjust the immediate byte start offset
always_comb begin
    case (1'b1)
        i_disp_size_1b: begin
            instruction_for_immediate[0] = i_instruction_bytes[1];
            instruction_for_immediate[1] = i_instruction_bytes[2];
            instruction_for_immediate[2] = i_instruction_bytes[3];
            instruction_for_immediate[3] = i_instruction_bytes[4];
            // ModRM/SIB disp8 is sign-extended (FreeDOS MOV [BP-40h],imm used
            // C0 as unsigned and corrupted LES at BP+C0).
            o_disp_value               = disp8_sign_ext;
        end
        i_disp_size_2b: begin
            instruction_for_immediate[0] = i_instruction_bytes[2];
            instruction_for_immediate[1] = i_instruction_bytes[3];
            instruction_for_immediate[2] = i_instruction_bytes[4];
            instruction_for_immediate[3] = i_instruction_bytes[5];
            o_disp_value               = {16'b0, disp16_value};
        end
        i_disp_size_4b: begin
            instruction_for_immediate[0] = i_instruction_bytes[4];
            instruction_for_immediate[1] = i_instruction_bytes[5];
            instruction_for_immediate[2] = i_instruction_bytes[6];
            instruction_for_immediate[3] = i_instruction_bytes[7];
            o_disp_value               = disp32_value;
        end
        default: begin
            instruction_for_immediate[0] = i_instruction_bytes[0];
            instruction_for_immediate[1] = i_instruction_bytes[1];
            instruction_for_immediate[2] = i_instruction_bytes[2];
            instruction_for_immediate[3] = i_instruction_bytes[3];
            o_disp_value               = 32'b0;
        end
    endcase
end

// Immediate: 1/2/4-byte zero-extension or 32-bit assembly (4 bytes in full mode)
always_comb begin
    case (1'b1)
        i_imm_size_1b:   o_imm_value = {24'b0, instruction_for_immediate[0][7: 0]};
        i_imm_size_2b:   o_imm_value = {16'b0, imm16_value};
        i_imm_size_4b:   o_imm_value = imm32_value;
        i_imm_size_full: o_imm_value = imm32_value;
        default:         o_imm_value = 32'b0;
    endcase
end

logic [ 3: 0] disp_byte_count;
// Count bytes occupied by the displacement
always_comb begin
    case (1'b1)
        i_disp_size_1b: disp_byte_count = 4'h1;
        i_disp_size_2b: disp_byte_count = 4'h2;
        i_disp_size_4b: disp_byte_count = 4'h4;
        default         : disp_byte_count = 4'h0;
    endcase
end

logic [ 3: 0] imm_byte_count;
// Count bytes occupied by the immediate
always_comb begin
    case (1'b1)
        i_imm_size_1b:  imm_byte_count = 4'h1;
        i_imm_size_2b:  imm_byte_count = 4'h2;
        i_imm_size_4b:  imm_byte_count = 4'h4;
        i_imm_size_full: imm_byte_count = 4'h4;
        default          : imm_byte_count = 4'h0;
    endcase
end

assign o_consume_byte_count = disp_byte_count + imm_byte_count;
// The current displacement/immediate slice path produces no independent error code; a zero placeholder is provided for upstream OR aggregation
assign o_decode_error       = 1'b0;

endmodule
