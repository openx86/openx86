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
    return (x[30: 23] == 8'h00);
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

// Functional block: IEEE-754 single-precision add/subtract with significand alignment and normalization.
function automatic logic [31:0] f_fp32_add(input logic [31:0] a,
                                           input logic [31:0] b,
                                           input logic         sub_b);
    logic         sa;
    logic         sb;
    logic [ 7: 0] ea;
    logic [ 7: 0] eb;
    logic [31: 0] ma;
    logic [31: 0] mb;
    logic [ 7: 0] diff;
    logic signed [10: 0] er;
    logic [32: 0] sum;
    logic [31: 0] mr;
    logic         sr;
    logic [ 5: 0] lz;

    sa = a[31];
    sb = b[31] ^ sub_b;
    ea = a[30: 23];
    eb = b[30: 23];
    if (f_fp32_is_nan(a) || f_fp32_is_nan(b))
        return 32'h7FC0_0000;
    if (f_fp32_is_inf(a) && f_fp32_is_inf(b)) begin
        if (sa != sb)
            return 32'h7FC0_0000;
        return {sa, 8'hFF, 23'h0};
    end
    if (f_fp32_is_inf(a))
        return {sa, 8'hFF, 23'h0};
    if (f_fp32_is_inf(b))
        return {sb, 8'hFF, 23'h0};
    if (f_fp32_is_zero(a) && f_fp32_is_zero(b))
        return {sa & sb, 31'h0};
    if (f_fp32_is_zero(a))
        return {sb, b[30: 0]};
    if (f_fp32_is_zero(b))
        return {sa, a[30: 0]};
    ma = {1'b1, a[22: 0], 8'h0};
    mb = {1'b1, b[22: 0], 8'h0};
    if (ea >= eb) begin
        diff = ea - eb;
        er   = $signed({3'b0, ea});
        if (diff >= 8'd32)
            mb = 32'h0;
        else
            mb = mb >> diff;
    end else begin
        diff = eb - ea;
        er   = $signed({3'b0, eb});
        if (diff >= 8'd32)
            ma = 32'h0;
        else
            ma = ma >> diff;
    end
    if (sa == sb) begin
        sum = {1'b0, ma} + {1'b0, mb};
        if (sum[32]) begin
            mr = sum[32: 1];
            er = er + 11'sd1;
        end else begin
            mr = sum[31: 0];
        end
        sr = sa;
    end else begin
        if (ma >= mb) begin
            mr = ma - mb;
            sr = sa;
        end else begin
            mr = mb - ma;
            sr = sb;
        end
    end
    if (mr == 32'h0)
        return 32'h0000_0000;
    lz = 6'd0;
    for (int i = 0; i < 32; i++) begin
        if (mr[31] == 1'b0) begin
            mr = mr << 1;
            lz = lz + 6'd1;
        end
    end
    er = er - $signed({5'b0, lz});
    if (er >= 11'sd255)
        return {sr, 8'hFF, 23'h0};
    if (er <= 11'sd0)
        return {sr, 31'h0};
    return {sr, er[7: 0], mr[30: 8]};
endfunction

// Functional block: IEEE-754 single-precision multiply with NaN, infinity, and zero handling.
function automatic logic [31:0] f_fp32_mul(input logic [31:0] a, input logic [31:0] b);
    logic         sr;
    logic signed [10: 0] er;
    logic [47: 0] prod;
    logic [23: 0] ma;
    logic [23: 0] mb;

    sr = a[31] ^ b[31];
    if (f_fp32_is_nan(a) || f_fp32_is_nan(b))
        return 32'h7FC0_0000;
    if ((f_fp32_is_inf(a) && f_fp32_is_zero(b)) ||
        (f_fp32_is_zero(a) && f_fp32_is_inf(b)))
        return 32'h7FC0_0000;
    if (f_fp32_is_inf(a) || f_fp32_is_inf(b))
        return {sr, 8'hFF, 23'h0};
    if (f_fp32_is_zero(a) || f_fp32_is_zero(b))
        return {sr, 31'h0};
    ma   = {1'b1, a[22: 0]};
    mb   = {1'b1, b[22: 0]};
    prod = ma * mb;
    er   = $signed({3'b0, a[30: 23]}) + $signed({3'b0, b[30: 23]}) - 11'sd127;
    if (prod[47]) begin
        er   = er + 11'sd1;
        prod = prod >> 1;
    end
    if (er >= 11'sd255)
        return {sr, 8'hFF, 23'h0};
    if (er <= 11'sd0)
        return {sr, 31'h0};
    return {sr, er[7: 0], prod[45: 23]};
endfunction

// Functional block: IEEE-754 single-precision divide with NaN, infinity, and divide-by-zero handling.
function automatic logic [31:0] f_fp32_div(input logic [31:0] a, input logic [31:0] b);
    logic         sr;
    logic signed [10: 0] er;
    logic [47: 0] dividend;
    logic [47: 0] quot;
    logic [23: 0] ma;
    logic [23: 0] mb;

    sr = a[31] ^ b[31];
    if (f_fp32_is_nan(a) || f_fp32_is_nan(b))
        return 32'h7FC0_0000;
    if ((f_fp32_is_zero(a) && f_fp32_is_zero(b)) ||
        (f_fp32_is_inf(a) && f_fp32_is_inf(b)))
        return 32'h7FC0_0000;
    if (f_fp32_is_zero(b))
        return {sr, 8'hFF, 23'h0};
    if (f_fp32_is_inf(a))
        return {sr, 8'hFF, 23'h0};
    if (f_fp32_is_zero(a) || f_fp32_is_inf(b))
        return {sr, 31'h0};
    ma       = {1'b1, a[22: 0]};
    mb       = {1'b1, b[22: 0]};
    dividend = {ma, 24'h0};
    quot     = dividend / {24'h0, mb};
    er       = $signed({3'b0, a[30: 23]}) - $signed({3'b0, b[30: 23]}) + 11'sd127;
    if (quot[24]) begin
        quot = quot >> 1;
    end else begin
        er   = er - 11'sd1;
    end
    if (er >= 11'sd255)
        return {sr, 8'hFF, 23'h0};
    if (er <= 11'sd0)
        return {sr, 31'h0};
    return {sr, er[7: 0], quot[22: 0]};
endfunction

// Functional block: Compute a 24-bit integer square root with the restoring algorithm.
function automatic logic [23: 0] f_isqrt24(input logic [47: 0] x);
    logic [63: 0] rem;
    logic [63: 0] root;
    logic [63: 0] trial;
    rem  = 64'h0;
    root = 64'h0;
    for (int i = 23; i >= 0; i--) begin
        rem   = (rem << 2) | {62'h0, x[2*i +: 2]};
        root  = root << 1;
        trial = (root << 1) + 64'h1;
        if (rem >= trial) begin
            rem  = rem - trial;
            root = root + 64'h1;
        end
    end
    return root[23: 0];
endfunction

// Functional block: IEEE-754 single-precision square root via integer square root of the significand.
function automatic logic [31:0] f_fp32_sqrt(input logic [31:0] a);
    logic signed [10: 0] er;
    logic signed [10: 0] eunb;
    logic [47: 0] rad;
    logic [23: 0] root;
    logic [23: 0] ma;

    if (f_fp32_is_nan(a))
        return 32'h7FC0_0000;
    if (f_fp32_is_zero(a))
        return a;
    if (a[31])
        return 32'h7FC0_0000;
    if (f_fp32_is_inf(a))
        return a;
    ma   = {1'b1, a[22: 0]};
    eunb = $signed({3'b0, a[30: 23]}) - 11'sd127;
    if (eunb[0]) begin
        rad = {ma, 24'h0};
        er  = ((eunb - 11'sd1) >>> 1) + 11'sd127;
    end else begin
        rad = {1'b0, ma, 23'h0};
        er  = (eunb >>> 1) + 11'sd127;
    end
    root = f_isqrt24(rad);
    if (er <= 11'sd0)
        return 32'h0000_0000;
    if (er >= 11'sd255)
        return 32'h7F80_0000;
    return {1'b0, er[7: 0], root[22: 0]};
endfunction

function automatic logic [31:0] f_fp32_rcp(input logic [31:0] a);
    return f_fp32_div(32'h3F80_0000, a);
endfunction

function automatic logic [31:0] f_fp32_rsqrt(input logic [31:0] a);
    return f_fp32_rcp(f_fp32_sqrt(a));
endfunction

// Functional block: IEEE-754 single-precision minimum with NaN and signed-zero handling.
function automatic logic [31:0] f_fp32_min(input logic [31:0] a, input logic [31:0] b);
    if (f_fp32_is_nan(a) || f_fp32_is_nan(b))
        return b;
    if (f_fp32_is_zero(a) && f_fp32_is_zero(b))
        return (a[31] && b[31]) ? 32'h8000_0000 : 32'h0000_0000;
    if (f_fp32_lt(a, b))
        return a;
    return b;
endfunction

// Functional block: IEEE-754 single-precision maximum with NaN and signed-zero handling.
function automatic logic [31:0] f_fp32_max(input logic [31:0] a, input logic [31:0] b);
    if (f_fp32_is_nan(a) || f_fp32_is_nan(b))
        return b;
    if (f_fp32_is_zero(a) && f_fp32_is_zero(b))
        return (a[31] || b[31]) ? 32'h0000_0000 : 32'h0000_0000;
    if (f_fp32_lt(a, b))
        return b;
    return a;
endfunction

// Functional block: Convert a 32-bit signed integer to IEEE-754 single-precision format.
function automatic logic [31:0] f_fp32_from_int(input logic [31: 0] v);
    logic         sign;
    logic [31: 0] mag;
    logic [ 5: 0] msb;
    logic [ 5: 0] sh;
    logic [31: 0] mant;
    logic [ 7: 0] exp;

    sign = v[31];
    mag  = sign ? (~v + 32'd1) : v;
    if (mag == 32'd0)
        return 32'h0000_0000;
    msb = 6'd0;
    for (int i = 0; i < 32; i++) begin
        if (mag[i])
            msb = 6'(i);
    end
    sh = 6'd23 - msb;
    if (sh[5])
        mant = mag >> (6'd0 - sh);
    else
        mant = mag << sh;
    exp = 8'd127 + {2'b0, msb};
    return {sign, exp, mant[22: 0]};
endfunction

// Functional block: Convert an IEEE-754 single-precision value to a 32-bit signed integer.
function automatic logic [31: 0] f_fp32_to_int(input logic [31: 0] v);
    logic         sign;
    logic [ 7: 0] exp;
    logic [23: 0] mant;
    logic [ 7: 0] sh;
    logic [31: 0] mag;

    sign = v[31];
    exp  = v[30: 23];
    mant = {1'b1, v[22: 0]};
    if (f_fp32_is_nan(v) || f_fp32_is_inf(v))
        return 32'h8000_0000;
    if (exp < 8'd127)
        return 32'h0000_0000;
    if (exp >= 8'd158)
        return 32'h8000_0000;
    sh = exp - 8'd127;
    if (sh >= 8'd23)
        mag = {8'h0, mant} << (sh - 8'd23);
    else
        mag = {8'h0, mant} >> (8'd23 - sh);
    if (sign)
        return ~mag + 32'd1;
    return mag;
endfunction

`endif
