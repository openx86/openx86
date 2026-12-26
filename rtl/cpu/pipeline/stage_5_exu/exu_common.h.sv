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
//  File        : exu_common.h.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Common definitions for execution units
// ----------------------------------------------------------------------------
//  Module Overview:
//  Shared execution-unit definitions and helper functions: result/operand
//  structs, flag computation, condition-code evaluation and IEEE-754
//  single-precision arithmetic helpers.
// ============================================================================

`ifndef EXU_COMMON_SVH
`define EXU_COMMON_SVH
`include "openx86_defs.h.sv"

// ============================================================
// Execution unit result structure
// ============================================================
typedef struct packed {
    logic [31: 0] result;
    logic         cf;
    logic         pf;
    logic         af;
    logic         zf;
    logic         sf;
    logic         of;
    logic         mem_valid;
    logic         mem_write_enable;
    logic [31: 0] mem_address;
    logic [31: 0] mem_write_data;
} exu_result_t;

// Dispatcher control metadata bundled with datapath result
typedef struct packed {
    exu_result_t  data;
    logic         write_gpr;
    logic         write_flags;
    logic         write_ip;
    logic [31: 0] ip_data;
} exu_dispatch_out_t;

// Functional block: Return true when the opcode is an integer ALU operation.
function automatic logic exu_opcode_is_alu(input logic [ 5: 0] opcode);
    return (opcode == `UOP_ADD)  | (opcode == `UOP_SUB)  | (opcode == `UOP_AND) |
           (opcode == `UOP_OR)   | (opcode == `UOP_XOR)  | (opcode == `UOP_ADC) |
           (opcode == `UOP_SBB)   | (opcode == `UOP_INC)  | (opcode == `UOP_DEC) |
           (opcode == `UOP_NEG)   | (opcode == `UOP_NOT)  | (opcode == `UOP_CMP) |
           (opcode == `UOP_TEST);
endfunction

function automatic logic exu_opcode_is_shift(input logic [ 5: 0] opcode);
    return (opcode == `UOP_SHL)  | (opcode == `UOP_SHR)  | (opcode == `UOP_SAR) |
           (opcode == `UOP_ROL)  | (opcode == `UOP_ROR)  | (opcode == `UOP_RCL) |
           (opcode == `UOP_RCR)  | (opcode == `UOP_SHLD) | (opcode == `UOP_SHRD);
endfunction

function automatic logic exu_opcode_is_data_xfer(input logic [ 5: 0] opcode);
    return (opcode == `UOP_MOV)    | (opcode == `UOP_MOVSX) | (opcode == `UOP_MOVZX) |
           (opcode == `UOP_LEA)    | (opcode == `UOP_XCHG);
endfunction

function automatic logic exu_opcode_is_control(input logic [ 5: 0] opcode);
    return (opcode == `UOP_BRANCH) | (opcode == `UOP_CALL) | (opcode == `UOP_RET) |
           (opcode == `UOP_PUSH)   | (opcode == `UOP_POP);
endfunction

function automatic logic exu_opcode_is_muldiv(input logic [ 5: 0] opcode);
    return (opcode == `UOP_MUL) | (opcode == `UOP_IMUL) |
           (opcode == `UOP_DIV) | (opcode == `UOP_IDIV);
endfunction

function automatic logic exu_opcode_is_bitmanip(input logic [ 5: 0] opcode);
    return (opcode == `UOP_BT)  | (opcode == `UOP_BTS) | (opcode == `UOP_BTR) |
           (opcode == `UOP_BTC) | (opcode == `UOP_BSF) | (opcode == `UOP_BSR) |
           (opcode == `UOP_XADD) | (opcode == `UOP_CMPXCHG);
endfunction

// Functional block: Return true when a misc subcode is a simple single-cycle operation.
function automatic logic exu_opcode_is_misc_simple(input logic [ 7: 0] subcode);
    return (subcode == `MISC_SUB_BSWAP) | (subcode == `MISC_SUB_CPUID) |
           (subcode == `MISC_SUB_CBW)   | (subcode == `MISC_SUB_CWDE) |
           (subcode == `MISC_SUB_CDQ)   | (subcode == `MISC_SUB_AAA) |
           (subcode == `MISC_SUB_AAS)   | (subcode == `MISC_SUB_DAA) |
           (subcode == `MISC_SUB_DAS)   | (subcode == `MISC_SUB_AAD) |
           (subcode == `MISC_SUB_AAM);
endfunction

// Functional block: Return true when the opcode is handled by the primary EXU dispatch path.
function automatic logic exu_opcode_dispatched(input logic [ 5: 0] opcode);
    return exu_opcode_is_alu(opcode)       | exu_opcode_is_shift(opcode) |
           exu_opcode_is_data_xfer(opcode) | exu_opcode_is_control(opcode) |
           exu_opcode_is_muldiv(opcode)   | exu_opcode_is_bitmanip(opcode) |
           (opcode == `UOP_SETCC)         | (opcode == `UOP_STRING) |
           (opcode == `UOP_FLAG_CTRL);
endfunction

// Functional block: Evaluate a Jcc/SETcc condition code from the supplied status flags.
function automatic logic compute_condition (
    input  logic [ 3: 0] tttn_val,
    input  logic         of_val,
    input  logic         cf_val,
    input  logic         zf_val,
    input  logic         sf_val,
    input  logic         pf_val
);
    case (tttn_val)
        4'h0: compute_condition = of_val;
        4'h1: compute_condition = ~of_val;
        4'h2: compute_condition = cf_val;
        4'h3: compute_condition = ~cf_val;
        4'h4: compute_condition = zf_val;
        4'h5: compute_condition = ~zf_val;
        4'h6: compute_condition = cf_val | zf_val;
        4'h7: compute_condition = ~(cf_val | zf_val);
        4'h8: compute_condition = sf_val;
        4'h9: compute_condition = ~sf_val;
        4'hA: compute_condition = pf_val;
        4'hB: compute_condition = ~pf_val;
        4'hC: compute_condition = sf_val ^ of_val;                 // JL/JNGE
        4'hD: compute_condition = ~(sf_val ^ of_val);              // JNL/JGE
        4'hE: compute_condition = (sf_val ^ of_val) | zf_val;      // JLE/JNG
        4'hF: compute_condition = ~((sf_val ^ of_val) | zf_val);   // JG/JNLE
        default: compute_condition = 1'b0;
    endcase
endfunction

// ============================================================
// Flag computation helper functions
// ============================================================

// Pack arith/logic status flags into architected EFLAGS bit positions.
// Preserves TF/IF/DF/IOPL/NT/RF/VM from base (ALU ops must not clear IF).
function automatic logic [31: 0] pack_eflags_status (
    input  logic [31: 0] base,
    input  logic         cf_val,
    input  logic         pf_val,
    input  logic         af_val,
    input  logic         zf_val,
    input  logic         sf_val,
    input  logic         of_val
);
    logic [31: 0] r;
    r     = base;
    r[0]  = cf_val;
    r[1]  = 1'b1; // reserved, always 1
    r[2]  = pf_val;
    r[4]  = af_val;
    r[6]  = zf_val;
    r[7]  = sf_val;
    r[11] = of_val;
    return r;
endfunction

// Rotate count reduction for ROL/ROR: modulo operand width (8/16/32).
function automatic logic [ 5: 0] exu_rotate_count (
    input logic [ 4: 0] count,
    input logic [ 1: 0] size
);
    if (count == 5'd0)
        return 6'd0;
    unique case (size)
        2'b00:   return {1'b0, count} % 6'd8;
        2'b01:   return {1'b0, count} % 6'd16;
        default: return {1'b0, count};
    endcase
endfunction

// The five-bit x86 count is reduced modulo the carry-inclusive width.
function automatic logic [ 4: 0] carry_rotate_count (
    input  logic [ 4: 0] count,
    input  logic [ 1: 0] size
);
    unique case (size)
        2'b00:   return count % 5'd9;
        2'b01:   return count % 5'd17;
        default: return count;
    endcase
endfunction

// Functional block: Perform an RCL/RCR rotate through carry at the selected operand width.
function automatic exu_result_t rotate_through_carry (
    input  logic [31: 0] operand,
    input  logic [ 4: 0] count,
    input  logic [ 1: 0] size,
    input  logic         carry_in,
    input  logic         rotate_right
);
    logic [ 5: 0] operand_width;
    logic [ 5: 0] wrap_count;
    logic [31: 0] operand_mask;
    logic [32: 0] carry_ring;
    logic [32: 0] rotated_ring;
    exu_result_t  result;

    operand_width = (size == 2'b00) ? 6'd8 : (size == 2'b01) ? 6'd16 : 6'd32;
    operand_mask  = (size == 2'b00) ? 32'h0000_00FF : (size == 2'b01) ? 32'h0000_FFFF : 32'hFFFF_FFFF;
    wrap_count    = operand_width + 6'd1 - {1'b0, count};
    carry_ring    = {1'b0, operand & operand_mask} | ({32'h0, carry_in} << operand_width);
    rotated_ring  = rotate_right ? (carry_ring >> count) | (carry_ring << wrap_count) :
                                   (carry_ring << count) | (carry_ring >> wrap_count);
    result        = '0;
    result.result = (operand & ~operand_mask) | (rotated_ring[31: 0] & operand_mask);
    result.cf     = rotated_ring[operand_width];
    result.of     = rotated_ring[operand_width - 6'd1] ^
                    (rotate_right ? rotated_ring[operand_width - 6'd2] : result.cf);
    return result;
endfunction

// ============================================================
// Shared execution-unit operand helpers
// ============================================================

// Second ALU/bit operand: immediate form uses imm, register form uses src2.
function automatic logic [31: 0] exu_select_src2 (
    input logic         has_imm,
    input logic [31: 0] imm,
    input logic [31: 0] src2
);
    return has_imm ? imm : src2;
endfunction

// Shift/bit count (CL or imm8 low five bits).
function automatic logic [ 4: 0] exu_select_count (
    input logic         has_imm,
    input logic [31: 0] imm,
    input logic [31: 0] src
);
    return has_imm ? imm[4: 0] : src[4: 0];
endfunction

// Width-mask an operand by mem_size: 2'b00=byte, 2'b01=word, 2'b10=dword.
function automatic logic [31: 0] exu_width_mask (
    input logic [31: 0] data,
    input logic [ 1: 0] size
);
    unique case (size)
        2'b00:   return {24'h0, data[ 7: 0]};
        2'b01:   return {16'h0, data[15: 0]};
        default: return data;
    endcase
endfunction

// Stack slot size: 16-bit operand uses 2 bytes, otherwise 4 bytes.
function automatic logic [31: 0] exu_stack_slot_bytes (
    input logic [ 1: 0] size
);
    return (size == 2'b01) ? 32'd2 : 32'd4;
endfunction

// Parity flag: even parity of low 8 bits
function automatic logic compute_pf (input logic [31: 0] data);
    return ~^data[ 7: 0];
endfunction

// Zero flag
function automatic logic compute_zf (input logic [31: 0] data);
    return (data == 32'd0);
endfunction

// Sign flag
function automatic logic compute_sf (input logic [31: 0] data);
    return data[31];
endfunction

// Auxiliary carry flag (for BCD arithmetic)
function automatic logic compute_af (input logic [31: 0] src1,
                                     input  logic [31: 0] src2,
                                     input  logic         is_sub);
    logic [ 3: 0] low_src1;
    logic [ 3: 0] low_src2;
    logic [ 4: 0] low_result;
    low_src1 = src1[ 3: 0];
    low_src2 = src2[ 3: 0];
    if (is_sub) begin
        low_result = low_src1 - low_src2;
    end else begin
        low_result = low_src1 + low_src2;
    end
    return low_result[4];
endfunction

// Carry flag for addition
function automatic logic compute_cf_add (input logic [31: 0] src1,
                                         input logic [31: 0] src2);
    logic [32: 0] result;
    result = src1 + src2;
    return result[32];
endfunction

// Carry flag for subtraction (borrow)
function automatic logic compute_cf_sub (input logic [31: 0] src1,
                                         input logic [31: 0] src2);
    return (src1 < src2);
endfunction

// Shared arithmetic overflow predicate for add/sub and carry/borrow forms.
function automatic logic f_arith_overflow (
    input logic src1_sign,
    input logic src2_sign,
    input logic result_sign,
    input logic is_sub
);
    if (is_sub)
        return (~src1_sign & src2_sign & result_sign) |
               (src1_sign & ~src2_sign & ~result_sign);
    return (~src1_sign & ~src2_sign & result_sign) |
           (src1_sign & src2_sign & ~result_sign);
endfunction

// Bit scan helpers: index of lowest/highest set bit (0 when operand is zero).
function automatic logic [ 4: 0] exu_bit_scan_lsb (input logic [31: 0] data);
    logic [ 4: 0] idx;
    idx = 5'd0;
    for (int i = 31; i >= 0; i--)
        if (data[i])
            idx = i[4: 0];
    return idx;
endfunction

// Functional block: Return the index of the most significant set bit in a 32-bit word.
function automatic logic [ 4: 0] exu_bit_scan_msb (input logic [31: 0] data);
    logic [ 4: 0] idx;
    idx = 5'd0;
    for (int i = 0; i < 32; i++)
        if (data[i])
            idx = i[4: 0];
    return idx;
endfunction

// Overflow flag for addition
function automatic logic compute_of_add (input logic [31: 0] src1,
                                         input logic [31: 0] src2);
    logic [31: 0] result;
    result = src1 + src2;
    return f_arith_overflow(src1[31], src2[31], result[31], 1'b0);
endfunction

// Overflow flag for subtraction
function automatic logic compute_of_sub (input logic [31: 0] src1,
                                         input logic [31: 0] src2);
    logic [31: 0] result;
    result = src1 - src2;
    return f_arith_overflow(src1[31], src2[31], result[31], 1'b1);
endfunction

// Overflow flag for addition with carry
function automatic logic compute_of_adc (input logic [31: 0] src1,
                                         input logic [31: 0] src2,
                                         input logic         cf_in);
    logic [31: 0] result;
    result = src1 + src2 + {31'h0, cf_in};
    return f_arith_overflow(src1[31], src2[31], result[31], 1'b0);
endfunction

// Overflow flag for subtraction with borrow
function automatic logic compute_of_sbb (input logic [31: 0] src1,
                                         input logic [31: 0] src2,
                                         input logic         cf_in);
    logic [31: 0] result;
    result = src1 - src2 - {31'h0, cf_in};
    return f_arith_overflow(src1[31], src2[31], result[31], 1'b1);
endfunction

// Overflow flag for increment
function automatic logic compute_of_inc (input logic [31: 0] src1);
    logic [31: 0] result;
    result = src1 + 32'd1;
    return f_arith_overflow(src1[31], 1'b0, result[31], 1'b0);
endfunction

// Overflow flag for decrement
function automatic logic compute_of_dec (input logic [31: 0] src1);
    logic [31: 0] result;
    result = src1 - 32'd1;
    return f_arith_overflow(src1[31], 1'b0, result[31], 1'b1);
endfunction

// ============================================================
// Register index to write enable mapping
// ============================================================

// GPR index mapping (32-bit registers)
// 0: EAX, 1: ECX, 2: EDX, 3: EBX, 4: ESP, 5: EBP, 6: ESI, 7: EDI

// Segment register index mapping
// 0: ES, 1: CS, 2: SS, 3: DS, 4: FS, 5: GS

// ============================================================
// IEEE-754 single-precision helpers for SSE execution
// ============================================================
function automatic logic f_fp32_is_nan(input logic [31:0] x);
    return (x[30: 23] == 8'hFF) && (x[22: 0] != 23'h0);
endfunction

function automatic logic f_fp32_is_inf(input logic [31:0] x);
    return (x[30: 23] == 8'hFF) && (x[22: 0] == 23'h0);
endfunction

function automatic logic f_fp32_is_zero(input logic [31:0] x);
    return (x[30: 0] == 31'h0);
endfunction

// Functional block: IEEE-754 single-precision equality with NaN and zero handling.
function automatic logic f_fp32_eq(input logic [31:0] a, input logic [31:0] b);
    if (f_fp32_is_nan(a) || f_fp32_is_nan(b))
        return 1'b0;
    if (f_fp32_is_zero(a) && f_fp32_is_zero(b))
        return 1'b1;
    return (a == b);
endfunction

// Functional block: IEEE-754 single-precision less-than with NaN and zero handling.
function automatic logic f_fp32_lt(input logic [31:0] a, input logic [31:0] b);
    logic [30: 0] ma;
    logic [30: 0] mb;
    if (f_fp32_is_nan(a) || f_fp32_is_nan(b))
        return 1'b0;
    if (f_fp32_is_zero(a) && f_fp32_is_zero(b))
        return 1'b0;
    if (a[31] != b[31])
        return a[31];
    ma = a[30: 0];
    mb = b[30: 0];
    if (a[31])
        return (ma > mb);
    return (ma < mb);
endfunction

// Decide whether discarded bits increment the magnitude under MXCSR.RC.
function automatic logic f_fp_round_up(input logic sign, input logic [1: 0] rc,
                                         input logic odd, input logic inexact,
                                         input logic above_half, input logic at_half);
    case (rc)
        2'b00: return above_half || (at_half && odd);
        2'b01: return sign && inexact;
        2'b10: return !sign && inexact;
        default: return 1'b0;
    endcase
endfunction

// Normalize finite binary32 operands into an explicit significand and exponent.
typedef struct packed {
    logic signed [10: 0] exp;
    logic        [23: 0] sig;
} fp32_parts_t;

function automatic logic [31: 0] f_fp32_input(input logic [31: 0] v, input logic daz);
    if (daz && v[30: 23] == 8'd0)
        return {v[31], 31'd0};
    return v;
endfunction

function automatic fp32_parts_t f_fp32_unpack(input logic [31: 0] v);
    fp32_parts_t p;
    if (v[30: 23] == 8'd0) begin
        p.exp = -11'sd126;
        p.sig = {1'b0, v[22: 0]};
        for (int i = 0; i < 23; i++) begin
            if (!p.sig[23] && p.sig != 24'd0) begin
                p.sig = p.sig << 1;
                p.exp = p.exp - 11'sd1;
            end
        end
    end else begin
        p.exp = $signed({3'd0, v[30: 23]}) - 11'sd127;
        p.sig = {1'b1, v[22: 0]};
    end
    return p;
endfunction

// Shift right while retaining the OR of all discarded bits.
function automatic logic [63: 0] f_fp32_shift_jam(input logic [63: 0] v, input int unsigned shift);
    logic [63: 0] mask;
    if (shift == 0)
        return v;
    if (shift >= 64)
        return {63'd0, |v};
    mask = (64'd1 << shift) - 64'd1;
    return (v >> shift) | {63'd0, |(v & mask)};
endfunction

// Pack sig * 2**scale with guard, round and sticky bits.
function automatic logic [31: 0] f_fp32_pack(input logic sign, input logic signed [10: 0] scale,
                                             input logic [63: 0] sig, input logic [31: 0] mxcsr);
    int signed msb;
    int signed exp;
    logic [63: 0] ext;
    logic [24: 0] mant;
    logic increment;
    logic overflow_inf;
    logic [7: 0] exp_field;
    if (sig == 64'd0)
        return {sign, 31'd0};
    msb = 0;
    for (int i = 0; i < 64; i++)
        if (sig[i])
            msb = i;
    exp = int'($signed(scale)) + msb;
    if (msb > 26)
        ext = f_fp32_shift_jam(sig, unsigned'(msb - 26));
    else
        ext = sig << (26 - msb);
    if (exp < -126) begin
        if (mxcsr[15])
            return {sign, 31'd0};
        ext = f_fp32_shift_jam(ext, unsigned'(-126 - exp));
        exp = -126;
    end
    mant = {1'b0, ext[26: 3]};
    increment = f_fp_round_up(sign, mxcsr[14: 13], mant[0], |ext[2: 0],
                              ext[2] && (|ext[1: 0]), ext[2: 0] == 3'b100);
    if (increment)
        mant = mant + 25'd1;
    if (mant[24]) begin
        mant = mant >> 1;
        exp = exp + 1;
    end
    if (exp > 127) begin
        overflow_inf = (mxcsr[14: 13] == 2'b00) ||
                       ((mxcsr[14: 13] == 2'b01) && sign) ||
                       ((mxcsr[14: 13] == 2'b10) && !sign);
        return overflow_inf ? {sign, 8'hff, 23'd0} : {sign, 8'hfe, 23'h7f_ffff};
    end
    exp_field = mant[23] ? 8'(exp + 127) : 8'd0;
    if (exp_field == 8'd0 && mxcsr[15])
        return {sign, 31'd0};
    return {sign, exp_field, mant[22: 0]};
endfunction

function automatic logic [31: 0] f_fp32_quiet_nan(input logic [31: 0] a, input logic [31: 0] b);
    if (f_fp32_is_nan(a))
        return a | 32'h0040_0000;
    if (f_fp32_is_nan(b))
        return b | 32'h0040_0000;
    return 32'hffc0_0000;
endfunction

function automatic logic [31: 0] f_fp32_add(input logic [31: 0] a, input logic [31: 0] b,
                                            input logic sub_b, input logic [31: 0] mxcsr);
    logic [31: 0] av;
    logic [31: 0] bv;
    fp32_parts_t pa;
    fp32_parts_t pb;
    logic sa;
    logic sb;
    logic sr;
    logic [63: 0] ma;
    logic [63: 0] mb;
    logic [63: 0] mag;
    logic signed [10: 0] exp;
    av = f_fp32_input(a, mxcsr[6]);
    bv = f_fp32_input(b, mxcsr[6]);
    sa = av[31];
    sb = bv[31] ^ sub_b;
    if (f_fp32_is_nan(av) || f_fp32_is_nan(bv))
        return f_fp32_quiet_nan(av, bv);
    if (f_fp32_is_inf(av) && f_fp32_is_inf(bv))
        return (sa != sb) ? 32'hffc0_0000 : {sa, 8'hff, 23'd0};
    if (f_fp32_is_inf(av))
        return {sa, 8'hff, 23'd0};
    if (f_fp32_is_inf(bv))
        return {sb, 8'hff, 23'd0};
    if (f_fp32_is_zero(av) && f_fp32_is_zero(bv))
        return {((sa == sb) ? sa : (mxcsr[14: 13] == 2'b01)), 31'd0};
    if (f_fp32_is_zero(av))
        return {sb, bv[30: 0]};
    if (f_fp32_is_zero(bv))
        return av;
    pa = f_fp32_unpack(av);
    pb = f_fp32_unpack(bv);
    ma = {37'd0, pa.sig, 3'd0};
    mb = {37'd0, pb.sig, 3'd0};
    if (pa.exp >= pb.exp) begin
        exp = pa.exp;
        mb = f_fp32_shift_jam(mb, unsigned'(int'($signed(pa.exp)) - int'($signed(pb.exp))));
    end else begin
        exp = pb.exp;
        ma = f_fp32_shift_jam(ma, unsigned'(int'($signed(pb.exp)) - int'($signed(pa.exp))));
    end
    if (sa == sb) begin
        mag = ma + mb;
        sr = sa;
    end else if (ma >= mb) begin
        mag = ma - mb;
        sr = sa;
    end else begin
        mag = mb - ma;
        sr = sb;
    end
    if (mag == 64'd0)
        sr = mxcsr[14: 13] == 2'b01;
    return f_fp32_pack(sr, exp - 11'sd26, mag, mxcsr);
endfunction

function automatic logic [31: 0] f_fp32_mul(input logic [31: 0] a, input logic [31: 0] b,
                                            input logic [31: 0] mxcsr);
    logic [31: 0] av;
    logic [31: 0] bv;
    fp32_parts_t pa;
    fp32_parts_t pb;
    logic sign;
    logic [47: 0] product;
    av = f_fp32_input(a, mxcsr[6]);
    bv = f_fp32_input(b, mxcsr[6]);
    sign = av[31] ^ bv[31];
    if (f_fp32_is_nan(av) || f_fp32_is_nan(bv))
        return f_fp32_quiet_nan(av, bv);
    if ((f_fp32_is_inf(av) && f_fp32_is_zero(bv)) ||
        (f_fp32_is_zero(av) && f_fp32_is_inf(bv)))
        return 32'hffc0_0000;
    if (f_fp32_is_inf(av) || f_fp32_is_inf(bv))
        return {sign, 8'hff, 23'd0};
    if (f_fp32_is_zero(av) || f_fp32_is_zero(bv))
        return {sign, 31'd0};
    pa = f_fp32_unpack(av);
    pb = f_fp32_unpack(bv);
    product = pa.sig * pb.sig;
    return f_fp32_pack(sign, pa.exp + pb.exp - 11'sd46, {16'd0, product}, mxcsr);
endfunction

function automatic logic [31: 0] f_fp32_div(input logic [31: 0] a, input logic [31: 0] b,
                                            input logic [31: 0] mxcsr);
    logic [31: 0] av;
    logic [31: 0] bv;
    fp32_parts_t pa;
    fp32_parts_t pb;
    logic sign;
    logic [63: 0] numerator;
    logic [63: 0] quotient;
    logic [63: 0] remainder;
    av = f_fp32_input(a, mxcsr[6]);
    bv = f_fp32_input(b, mxcsr[6]);
    sign = av[31] ^ bv[31];
    if (f_fp32_is_nan(av) || f_fp32_is_nan(bv))
        return f_fp32_quiet_nan(av, bv);
    if ((f_fp32_is_zero(av) && f_fp32_is_zero(bv)) ||
        (f_fp32_is_inf(av) && f_fp32_is_inf(bv)))
        return 32'hffc0_0000;
    if (f_fp32_is_inf(av) || f_fp32_is_zero(bv))
        return {sign, 8'hff, 23'd0};
    if (f_fp32_is_zero(av) || f_fp32_is_inf(bv))
        return {sign, 31'd0};
    pa = f_fp32_unpack(av);
    pb = f_fp32_unpack(bv);
    numerator = {8'd0, pa.sig, 32'd0};
    quotient = numerator / {40'd0, pb.sig};
    remainder = numerator % {40'd0, pb.sig};
    quotient[0] = quotient[0] | (|remainder);
    return f_fp32_pack(sign, pa.exp - pb.exp - 11'sd32, quotient, mxcsr);
endfunction

function automatic logic [31: 0] f_fp32_sqrt(input logic [31: 0] a, input logic [31: 0] mxcsr);
    logic [31: 0] av;
    fp32_parts_t p;
    logic [63: 0] rad;
    logic [63: 0] rem;
    logic [63: 0] root;
    logic [63: 0] trial;
    logic signed [10: 0] exp;
    av = f_fp32_input(a, mxcsr[6]);
    if (f_fp32_is_nan(av))
        return f_fp32_quiet_nan(av, 32'd0);
    if (f_fp32_is_zero(av))
        return av;
    if (av[31])
        return 32'hffc0_0000;
    if (f_fp32_is_inf(av))
        return av;
    p = f_fp32_unpack(av);
    rad = {40'd0, p.sig} << (p.exp[0] ? 30 : 29);
    rem = 64'd0;
    root = 64'd0;
    trial = 64'd0;
    for (int i = 31; i >= 0; i--) begin
        rem = (rem << 2) | {62'd0, rad[2*i +: 2]};
        root = root << 1;
        trial = (root << 1) | 64'd1;
        if (rem >= trial) begin
            rem = rem - trial;
            root = root + 64'd1;
        end
    end
    root[0] = root[0] | (|rem);
    exp = (p.exp >>> 1) - 11'sd26;
    return f_fp32_pack(1'b0, exp, root, mxcsr);
endfunction

// RCP and RSQRT treat denormal inputs as zero and flush tiny results.
function automatic logic [31: 0] f_fp32_rcp(input logic [31: 0] a);
    return f_fp32_div(32'h3f80_0000, a, 32'h0000_8040);
endfunction

function automatic logic [31: 0] f_fp32_rsqrt(input logic [31: 0] a);
    return f_fp32_rcp(f_fp32_sqrt(a, 32'h0000_8040));
endfunction

// Functional block: IEEE-754 single-precision minimum with NaN and signed-zero handling.
function automatic logic [31:0] f_fp32_min(input logic [31:0] a, input logic [31:0] b);
    if (f_fp32_is_nan(a) || f_fp32_is_nan(b))
        return b;
    if (f_fp32_lt(a, b))
        return a;
    return b;
endfunction

// Functional block: IEEE-754 single-precision maximum with NaN and signed-zero handling.
function automatic logic [31:0] f_fp32_max(input logic [31:0] a, input logic [31:0] b);
    if (f_fp32_is_nan(a) || f_fp32_is_nan(b))
        return b;
    if (f_fp32_lt(b, a))
        return a;
    return b;
endfunction

// Convert a signed integer to binary32 using the selected rounding direction.
function automatic logic [31: 0] f_fp32_from_int(input logic [31: 0] v, input logic [1: 0] rc);
    logic sign;
    logic [31: 0] mag;
    logic [ 5: 0] msb;
    logic [ 5: 0] shift;
    logic [31: 0] mant;
    logic [31: 0] discarded;
    logic [31: 0] halfway;
    logic [ 7: 0] exp;
    sign = v[31];
    mag = sign ? (~v + 32'd1) : v;
    if (mag == 32'd0)
        return 32'd0;
    msb = 6'd0;
    for (int i = 0; i < 32; i++)
        if (mag[i])
            msb = 6'(i);
    exp = 8'd127 + {2'b0, msb};
    if (msb <= 6'd23) begin
        mant = mag << (6'd23 - msb);
    end else begin
        shift = msb - 6'd23;
        mant = mag >> shift;
        discarded = mag & ((32'd1 << shift) - 32'd1);
        halfway = 32'd1 << (shift - 6'd1);
        if (f_fp_round_up(sign, rc, mant[0], discarded != 32'd0,
                          discarded > halfway, discarded == halfway))
            mant = mant + 32'd1;
        if (mant[24]) begin
            mant = mant >> 1;
            exp = exp + 8'd1;
        end
    end
    return {sign, exp, mant[22: 0]};
endfunction

// Convert binary32 to a signed integer. Invalid conversions return the
// integer-indefinite value. CVTT uses RC=11 regardless of MXCSR.RC.
function automatic logic [31: 0] f_fp32_to_int(input logic [31: 0] v, input logic [1: 0] rc);
    logic sign;
    logic [ 7: 0] exp;
    logic [23: 0] mant;
    logic [ 7: 0] shift;
    logic [32: 0] mag;
    logic [31: 0] discarded;
    logic [31: 0] halfway;
    logic inexact;
    logic above_half;
    logic at_half;
    sign = v[31];
    exp = v[30: 23];
    mant = {1'b1, v[22: 0]};
    mag = 33'd0;
    inexact = 1'b0;
    above_half = 1'b0;
    at_half = 1'b0;
    if (exp == 8'hff || exp > 8'd158)
        return 32'h8000_0000;
    if (exp < 8'd127) begin
        inexact = v[30: 0] != 31'd0;
        above_half = v[30: 0] > 31'h3f00_0000;
        at_half = v[30: 0] == 31'h3f00_0000;
    end else if (exp < 8'd150) begin
        shift = 8'd150 - exp;
        mag = {9'd0, mant} >> shift;
        discarded = {8'd0, mant} & ((32'd1 << shift) - 32'd1);
        halfway = 32'd1 << (shift - 8'd1);
        inexact = discarded != 32'd0;
        above_half = discarded > halfway;
        at_half = discarded == halfway;
    end else begin
        mag = {9'd0, mant} << (exp - 8'd150);
    end
    if (f_fp_round_up(sign, rc, mag[0], inexact, above_half, at_half))
        mag = mag + 33'd1;
    if ((!sign && mag > 33'h07fff_ffff) || (sign && mag > 33'h08000_0000))
        return 32'h8000_0000;
    return sign ? (~mag[31: 0] + 32'd1) : mag[31: 0];
endfunction

function automatic logic f_fp32_is_snan(input logic [31: 0] v);
    return f_fp32_is_nan(v) && !v[22];
endfunction

function automatic logic f_fp32_is_denormal(input logic [31: 0] v);
    return (v[30: 23] == 8'd0) && (v[22: 0] != 23'd0);
endfunction

// Derive MXCSR overflow, underflow and precision from the same extended
// significand used by f_fp32_pack. Bit positions match MXCSR status bits.
function automatic logic [5: 0] f_fp32_pack_flags(input logic sign, input logic signed [10: 0] scale,
                                                  input logic [63: 0] sig, input logic [31: 0] mxcsr);
    int signed msb;
    int signed exp;
    logic [63: 0] ext;
    logic [24: 0] mant;
    logic [5: 0] flags;
    logic inexact;
    logic tiny;
    flags = 6'd0;
    if (sig == 64'd0)
        return flags;
    msb = 0;
    for (int i = 0; i < 64; i++)
        if (sig[i])
            msb = i;
    exp = int'($signed(scale)) + msb;
    ext = (msb > 26) ? f_fp32_shift_jam(sig, unsigned'(msb - 26)) : sig << (26 - msb);
    tiny = exp < -126;
    if (tiny) begin
        if (mxcsr[15])
            return 6'h30;
        ext = f_fp32_shift_jam(ext, unsigned'(-126 - exp));
        exp = -126;
    end
    mant = {1'b0, ext[26: 3]};
    inexact = |ext[2: 0];
    if (f_fp_round_up(sign, mxcsr[14: 13], mant[0], inexact,
                      ext[2] && (|ext[1: 0]), ext[2: 0] == 3'b100))
        mant = mant + 25'd1;
    if (mant[24])
        exp = exp + 1;
    if (exp > 127)
        flags = 6'h28;
    else if (inexact) begin
        flags[5] = 1'b1;
        flags[4] = tiny;
    end
    return flags;
endfunction

// operation 0..4 selects add, subtract, multiply, divide or square root.
function automatic logic [5: 0] f_fp32_arith_flags(input logic [2: 0] op,
                                                   input logic [31: 0] a, input logic [31: 0] b,
                                                   input logic [31: 0] mxcsr);
    logic [31: 0] av;
    logic [31: 0] bv;
    fp32_parts_t pa;
    fp32_parts_t pb;
    logic [5: 0] flags;
    logic [63: 0] ma;
    logic [63: 0] mb;
    logic [63: 0] mag;
    logic [63: 0] numerator;
    logic [63: 0] quotient;
    logic [63: 0] remainder;
    logic [63: 0] rad;
    logic [63: 0] root;
    logic [63: 0] trial;
    logic [47: 0] product;
    logic signed [10: 0] exp;
    logic sa;
    logic sb;
    logic sign;
    av = f_fp32_input(a, mxcsr[6]);
    bv = f_fp32_input(b, mxcsr[6]);
    flags = 6'd0;
    if (op == 3'd4) begin
        if (f_fp32_is_nan(bv))
            flags[0] = f_fp32_is_snan(bv);
        else if (bv[31] && !f_fp32_is_zero(bv))
            flags[0] = 1'b1;
        else begin
            flags[1] = f_fp32_is_denormal(bv);
            if (!f_fp32_is_zero(bv) && !f_fp32_is_inf(bv)) begin
                pb = f_fp32_unpack(bv);
                rad = {40'd0, pb.sig} << (pb.exp[0] ? 30 : 29);
                remainder = 64'd0;
                root = 64'd0;
                for (int i = 31; i >= 0; i--) begin
                    remainder = (remainder << 2) | {62'd0, rad[2*i +: 2]};
                    root = root << 1;
                    trial = (root << 1) | 64'd1;
                    if (remainder >= trial) begin
                        remainder = remainder - trial;
                        root = root + 64'd1;
                    end
                end
                root[0] = root[0] | (|remainder);
                flags = flags | f_fp32_pack_flags(1'b0, (pb.exp >>> 1) - 11'sd26, root, mxcsr);
            end
        end
        return flags;
    end
    if (f_fp32_is_nan(av) || f_fp32_is_nan(bv)) begin
        flags[0] = f_fp32_is_snan(av) || f_fp32_is_snan(bv);
        return flags;
    end
    sa = av[31];
    sb = bv[31] ^ (op == 3'd1);
    sign = av[31] ^ bv[31];
    if (((op <= 3'd1) && f_fp32_is_inf(av) && f_fp32_is_inf(bv) && sa != sb) ||
        ((op == 3'd2) && ((f_fp32_is_inf(av) && f_fp32_is_zero(bv)) ||
                          (f_fp32_is_zero(av) && f_fp32_is_inf(bv)))) ||
        ((op == 3'd3) && ((f_fp32_is_zero(av) && f_fp32_is_zero(bv)) ||
                          (f_fp32_is_inf(av) && f_fp32_is_inf(bv))))) begin
        flags[0] = 1'b1;
        return flags;
    end
    flags[1] = f_fp32_is_denormal(av) || f_fp32_is_denormal(bv);
    if ((op == 3'd3) && f_fp32_is_zero(bv) && !f_fp32_is_inf(av)) begin
        flags[2] = 1'b1;
        return flags;
    end
    if (f_fp32_is_inf(av) || f_fp32_is_inf(bv) ||
        f_fp32_is_zero(av) || f_fp32_is_zero(bv))
        return flags;
    pa = f_fp32_unpack(av);
    pb = f_fp32_unpack(bv);
    if (op <= 3'd1) begin
        ma = {37'd0, pa.sig, 3'd0};
        mb = {37'd0, pb.sig, 3'd0};
        if (pa.exp >= pb.exp) begin
            exp = pa.exp;
            mb = f_fp32_shift_jam(mb, unsigned'(int'($signed(pa.exp)) - int'($signed(pb.exp))));
        end else begin
            exp = pb.exp;
            ma = f_fp32_shift_jam(ma, unsigned'(int'($signed(pb.exp)) - int'($signed(pa.exp))));
        end
        mag = (sa == sb) ? ma + mb : (ma >= mb) ? ma - mb : mb - ma;
        flags = flags | f_fp32_pack_flags(sa, exp - 11'sd26, mag, mxcsr);
    end else if (op == 3'd2) begin
        product = pa.sig * pb.sig;
        flags = flags | f_fp32_pack_flags(sign, pa.exp + pb.exp - 11'sd46, {16'd0, product}, mxcsr);
    end else begin
        numerator = {8'd0, pa.sig, 32'd0};
        quotient = numerator / {40'd0, pb.sig};
        remainder = numerator % {40'd0, pb.sig};
        quotient[0] = quotient[0] | (|remainder);
        flags = flags | f_fp32_pack_flags(sign, pa.exp - pb.exp - 11'sd32, quotient, mxcsr);
    end
    return flags;
endfunction

function automatic logic [5: 0] f_fp32_compare_flags(input logic [31: 0] a, input logic [31: 0] b,
                                                      input logic signal_qnan, input logic daz);
    logic [5: 0] flags;
    logic [31: 0] av;
    logic [31: 0] bv;
    av = f_fp32_input(a, daz);
    bv = f_fp32_input(b, daz);
    flags = 6'd0;
    if (f_fp32_is_nan(av) || f_fp32_is_nan(bv))
        flags[0] = signal_qnan || f_fp32_is_snan(av) || f_fp32_is_snan(bv);
    else
        flags[1] = f_fp32_is_denormal(av) || f_fp32_is_denormal(bv);
    return flags;
endfunction

function automatic logic [5: 0] f_fp32_to_int_flags(input logic [31: 0] value, input logic daz);
    logic [31: 0] v;
    logic [7: 0] exp;
    logic [7: 0] shift;
    logic [5: 0] flags;
    v = f_fp32_input(value, daz);
    exp = v[30: 23];
    flags = 6'd0;
    if (v[30: 0] > 31'h4f00_0000 || (!v[31] && v[30: 0] == 31'h4f00_0000))
        flags[0] = 1'b1;
    else if (exp < 8'd127)
        flags[5] = |v[30: 0];
    else if (exp < 8'd150) begin
        shift = 8'd150 - exp;
        flags[5] = |(v[22: 0] & ((23'd1 << shift) - 23'd1));
    end
    return flags;
endfunction

function automatic logic [5: 0] f_int32_to_fp_flags(input logic [31: 0] value);
    logic [31: 0] mag;
    logic [5: 0] msb;
    logic [5: 0] flags;
    mag = value[31] ? ~value + 32'd1 : value;
    msb = 6'd0;
    flags = 6'd0;
    for (int i = 0; i < 32; i++)
        if (mag[i])
            msb = 6'(i);
    if (msb > 6'd23)
        flags[5] = |(mag & ((32'd1 << (msb - 6'd23)) - 32'd1));
    return flags;
endfunction

`endif
