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
//  File       : dec.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Combinational x86 instruction decoder.
// ----------------------------------------------------------------------------
//  Description:
//  Decodes prefixes, opcode and operands from the current fetch window using
//  the code segment size and size overrides. The byte count and error
//  indications are derived from the same window.
//
//  Decode fire requires a valid window, downstream readiness and no flush
//  or decode stall. IFU retains the window until fire. The decoder has no
//  intermediate stage registers or clocked state.
// ============================================================================

`include "openx86_defs.h.sv"

module dec (
    // =========================
    // IFU to DEC handshake
    // =========================
    input  logic [15: 0][7: 0] i_ifu_instruction, // Instruction fetch unit instruction
    input  logic               i_ifu_instruction_valid, // Indicates a valid instruction fetch unit instruction transfer
    input  logic               i_ifu_segment_fault, // Instruction fetch unit segment fault
    input  logic [5: 0]        i_ifu_fifo_count, // Instruction fetch unit FIFO count
    input  logic [31: 0]       i_ifu_eip, // Instruction fetch unit instruction pointer
    output logic               o_ifu_dec_ready, // Indicates readiness for instruction fetch unit decode
    output logic               o_ifu_dec_fire, // Instruction fetch unit decode fire
    output logic [3: 0]        o_ifu_dec_consume_bytes, // Number of bytes for instruction fetch unit decode consume
    output logic               o_ifu_dec_error, // Instruction fetch unit decode error

    // =========================
    // DEC to UOP handshake
    // =========================
    output logic               o_uop_stage2_valid, // Indicates a valid micro-operation stage2 transfer
    input  logic               i_uop_stage2_ready, // Indicates readiness for micro-operation stage2
    // Pipeline stall (EXU memory/multicycle): fire is held during the stall and the FSM stays in READY:
    // fire is the decode consumption event; all four parties (FSM advance, IFU EIP, IFU pop, queue push) must
    // agree on the same cycle, otherwise a stall-cycle fire leaves IFU unconsumed and the decoder decodes the same instruction twice.
    input  logic               i_dec_stall, // Stall
    input  logic               i_uop_flush, // Micro-operation flush

    // CS.D / default operand+address size (0=16-bit, 1=32-bit)
    input  logic               i_default_size_32, // Default size 32

    // =========================
    // Decoded opcode outputs (to uop)
    // =========================
    output logic               o_mopcode_aaa, // Opcode aaa
    output logic               o_mopcode_aad, // Opcode aad
    output logic               o_mopcode_aam, // Opcode aam
    output logic               o_mopcode_aas, // Opcode aas
    output logic               o_mopcode_adc_reg_to_reg_mem, // Opcode adc register to register memory
    output logic               o_mopcode_adc_reg_mem_to_reg, // Opcode adc register memory to register
    output logic               o_mopcode_adc_imm_to_reg_mem, // Opcode adc immediate to register memory
    output logic               o_mopcode_adc_imm_to_acc, // Opcode adc immediate to accumulator
    output logic               o_mopcode_add_reg_to_reg_mem, // Opcode add register to register memory
    output logic               o_mopcode_add_reg_mem_to_reg, // Opcode add register memory to register
    output logic               o_mopcode_add_imm_to_reg_mem, // Opcode add immediate to register memory
    output logic               o_mopcode_add_imm_to_acc, // Opcode add immediate to accumulator
    output logic               o_mopcode_and_reg_to_reg_mem, // Opcode and register to register memory
    output logic               o_mopcode_and_reg_mem_to_reg, // Opcode and register memory to register
    output logic               o_mopcode_and_imm_to_reg_mem, // Opcode and immediate to register memory
    output logic               o_mopcode_and_imm_to_acc, // Opcode and immediate to accumulator
    output logic               o_mopcode_arpl, // Opcode arpl
    output logic               o_mopcode_bound, // Opcode bound
    output logic               o_mopcode_bsf, // Opcode bsf
    output logic               o_mopcode_bsr, // Opcode bsr
    output logic               o_mopcode_bswap, // Opcode bswap
    output logic               o_mopcode_bt_imm, // Opcode bt immediate
    output logic               o_mopcode_bt_reg, // Opcode bt register
    output logic               o_mopcode_btc_imm, // Opcode btc immediate
    output logic               o_mopcode_btc_reg, // Opcode btc register
    output logic               o_mopcode_btr_imm, // Opcode btr immediate
    output logic               o_mopcode_btr_reg, // Opcode btr register
    output logic               o_mopcode_bts_imm, // Opcode bts immediate
    output logic               o_mopcode_bts_reg, // Opcode bts register
    output logic               o_mopcode_call_near_direct, // Opcode call near direct
    output logic               o_mopcode_call_near_indirect, // Opcode call near indirect
    output logic               o_mopcode_call_far_direct, // Opcode call far direct
    output logic               o_mopcode_call_far_indirect, // Opcode call far indirect
    output logic               o_mopcode_cbw, // Opcode cbw
    output logic               o_mopcode_cdq, // Opcode cdq
    output logic               o_mopcode_clc, // Opcode clc
    output logic               o_mopcode_cld, // Opcode cld
    output logic               o_mopcode_cli, // Opcode cli
    output logic               o_mopcode_clts, // Opcode clts
    output logic               o_mopcode_cmc, // Opcode cmc
    output logic               o_mopcode_cmp_mem_reg, // Opcode cmp memory register
    output logic               o_mopcode_cmp_reg_mem, // Opcode cmp register memory
    output logic               o_mopcode_cmp_imm_reg_mem, // Opcode cmp immediate register memory
    output logic               o_mopcode_cmp_imm_acc, // Opcode cmp immediate accumulator
    output logic               o_mopcode_cmps, // Opcode cmps
    output logic               o_mopcode_cmpxchg, // Opcode cmpxchg
    output logic               o_mopcode_cpuid, // Opcode cpuid
    output logic               o_mopcode_cwd, // Opcode cwd
    output logic               o_mopcode_cwde, // Opcode cwde
    output logic               o_mopcode_daa, // Opcode daa
    output logic               o_mopcode_das, // Opcode das
    output logic               o_mopcode_dec_reg_mem, // Opcode decode register memory
    output logic               o_mopcode_dec_reg, // Opcode decode register
    output logic               o_mopcode_div, // Opcode division
    output logic               o_mopcode_hlt, // Opcode hlt
    output logic               o_mopcode_idiv, // Opcode idiv
    output logic               o_mopcode_imul_acc, // Opcode imul accumulator
    output logic               o_mopcode_imul_reg, // Opcode imul register
    output logic               o_mopcode_imul_imm, // Opcode imul immediate
    output logic               o_mopcode_in_fixed, // Opcode in fixed
    output logic               o_mopcode_in_var, // Opcode in var
    output logic               o_mopcode_inc_reg_mem, // Opcode inc register memory
    output logic               o_mopcode_inc_reg, // Opcode inc register
    output logic               o_mopcode_ins, // Opcode ins
    output logic               o_mopcode_str_w, // Opcode str write
    output logic               o_mopcode_int_n, // Opcode interrupt (active-low)
    output logic               o_mopcode_int_3, // Opcode interrupt 3
    output logic               o_mopcode_int_4, // Opcode interrupt 4
    output logic               o_mopcode_invd, // Opcode invd
    output logic               o_mopcode_invlpg, // Opcode invalidate page
    output logic               o_mopcode_invpcid, // Opcode invpcid
    output logic               o_mopcode_iret, // Opcode iret
    output logic               o_mopcode_jcc_short, // Opcode jcc short
    output logic               o_mopcode_jcc_near, // Opcode jcc near
    output logic               o_mopcode_jcxz, // Opcode jcxz
    output logic               o_mopcode_jmp_short, // Opcode jump short
    output logic               o_mopcode_jmp_near_direct, // Opcode jump near direct
    output logic               o_mopcode_jmp_near_indirect, // Opcode jump near indirect
    output logic               o_mopcode_jmp_far_direct, // Opcode jump far direct
    output logic               o_mopcode_jmp_far_indirect, // Opcode jump far indirect
    output logic               o_mopcode_lahf, // Opcode lahf
    output logic               o_mopcode_lar, // Opcode lar
    output logic               o_mopcode_lds, // Opcode lds
    output logic               o_mopcode_lea, // Opcode lea
    output logic               o_mopcode_enter, // Opcode enter
    output logic               o_mopcode_leave, // Opcode leave
    output logic               o_mopcode_les, // Opcode les
    output logic               o_mopcode_lfs, // Opcode lfs
    output logic               o_mopcode_lgdt, // Opcode lgdt
    output logic               o_mopcode_lgs, // Opcode lgs
    output logic               o_mopcode_lidt, // Opcode lidt
    output logic               o_mopcode_lldt, // Opcode lldt
    output logic               o_mopcode_lmsw, // Opcode lmsw
    output logic               o_mopcode_lods, // Opcode lods
    output logic               o_mopcode_loop, // Opcode loop
    output logic               o_mopcode_loopz, // Opcode loopz
    output logic               o_mopcode_loopnz, // Opcode loopnz
    output logic               o_mopcode_lsl, // Opcode lsl
    output logic               o_mopcode_lss, // Opcode lss
    output logic               o_mopcode_ltr, // Opcode ltr
    output logic               o_mopcode_mov_reg_to_reg_mem, // Opcode mov register to register memory
    output logic               o_mopcode_mov_reg_mem_to_reg, // Opcode mov register memory to register
    output logic               o_mopcode_mov_imm_to_reg_mem, // Opcode mov immediate to register memory
    output logic               o_mopcode_mov_imm_to_reg, // Opcode mov immediate to register
    output logic               o_mopcode_mov_mem_to_acc, // Opcode mov memory to accumulator
    output logic               o_mopcode_mov_acc_to_mem, // Opcode mov accumulator to memory
    output logic               o_mopcode_mov_cr_from_reg, // Opcode mov control register from register
    output logic               o_mopcode_mov_reg_from_cr, // Opcode mov register from control register
    output logic               o_mopcode_mov_dr_from_reg, // Opcode mov debug register from register
    output logic               o_mopcode_mov_reg_from_dr, // Opcode mov register from debug register
    output logic               o_mopcode_mov_tr_from_reg, // Opcode mov tr from register
    output logic               o_mopcode_mov_reg_from_tr, // Opcode mov register from tr
    output logic               o_mopcode_mov_reg_mem_to_sreg, // Opcode mov register memory to segment register
    output logic               o_mopcode_mov_sreg_to_reg_mem, // Opcode mov segment register to register memory
    output logic               o_mopcode_movbe_mem_reg, // Opcode movbe memory register
    output logic               o_mopcode_movbe_reg_mem, // Opcode movbe register memory
    output logic               o_mopcode_movs, // Opcode movs
    output logic               o_mopcode_movsx, // Opcode movsx
    output logic               o_mopcode_movzx, // Opcode movzx
    output logic               o_mopcode_mul, // Opcode multiplication
    output logic               o_mopcode_neg, // Opcode neg
    output logic               o_mopcode_nop, // Opcode nop
    output logic               o_mopcode_nop_multibyte, // Opcode nop multibyte
    output logic               o_mopcode_not, // Opcode not
    output logic               o_mopcode_or_reg_to_reg_mem, // Opcode or register to register memory
    output logic               o_mopcode_or_reg_mem_to_reg, // Opcode or register memory to register
    output logic               o_mopcode_or_imm_to_reg_mem, // Opcode or immediate to register memory
    output logic               o_mopcode_or_imm_to_acc, // Opcode or immediate to accumulator
    output logic               o_mopcode_out_fixed, // Opcode out fixed
    output logic               o_mopcode_out_var, // Opcode out var
    output logic               o_mopcode_outs, // Opcode outs
    output logic               o_mopcode_pop_reg_mem, // Opcode pop register memory
    output logic               o_mopcode_pop_reg, // Opcode pop register
    output logic               o_mopcode_pop_sreg_2, // Opcode pop segment register 2
    output logic               o_mopcode_pop_sreg_3, // Opcode pop segment register 3
    output logic               o_mopcode_popa, // Opcode popa
    output logic               o_mopcode_popf, // Opcode popf
    output logic               o_mopcode_push_reg_mem, // Opcode push register memory
    output logic               o_mopcode_push_reg, // Opcode push register
    output logic               o_mopcode_push_sreg_2, // Opcode push segment register 2
    output logic               o_mopcode_push_sreg_3, // Opcode push segment register 3
    output logic               o_mopcode_push_imm, // Opcode push immediate
    output logic               o_mopcode_pusha, // Opcode pusha
    output logic               o_mopcode_pushf, // Opcode pushf
    output logic               o_mopcode_rcl_1, // Opcode rcl 1
    output logic               o_mopcode_rcl_cl, // Opcode rcl count low
    output logic               o_mopcode_rcl_imm, // Opcode rcl immediate
    output logic               o_mopcode_rcr_1, // Opcode rcr 1
    output logic               o_mopcode_rcr_cl, // Opcode rcr count low
    output logic               o_mopcode_rcr_imm, // Opcode rcr immediate
    output logic               o_mopcode_rdmsr, // Opcode rdmsr
    output logic               o_mopcode_rdpmc, // Opcode rdpmc
    output logic               o_mopcode_rdtsc, // Opcode rdtsc
    output logic               o_mopcode_rdtscp, // Opcode rdtscp
    output logic               o_mopcode_ret_near, // Opcode return near
    output logic               o_mopcode_ret_near_imm, // Opcode return near immediate
    output logic               o_mopcode_ret_far, // Opcode return far
    output logic               o_mopcode_ret_far_imm, // Opcode return far immediate
    output logic               o_mopcode_rol_1, // Opcode rol 1
    output logic               o_mopcode_rol_cl, // Opcode rol count low
    output logic               o_mopcode_rol_imm, // Opcode rol immediate
    output logic               o_mopcode_ror_1, // Opcode ror 1
    output logic               o_mopcode_ror_cl, // Opcode ror count low
    output logic               o_mopcode_ror_imm, // Opcode ror immediate
    output logic               o_mopcode_rsm, // Opcode rsm
    output logic               o_mopcode_sahf, // Opcode sahf
    output logic               o_mopcode_sar_1, // Opcode sar 1
    output logic               o_mopcode_sar_cl, // Opcode sar count low
    output logic               o_mopcode_sar_imm, // Opcode sar immediate
    output logic               o_mopcode_sbb_reg_to_reg_mem, // Opcode sbb register to register memory
    output logic               o_mopcode_sbb_reg_mem_to_reg, // Opcode sbb register memory to register
    output logic               o_mopcode_sbb_imm_to_reg_mem, // Opcode sbb immediate to register memory
    output logic               o_mopcode_sbb_imm_to_acc, // Opcode sbb immediate to accumulator
    output logic               o_mopcode_scas, // Opcode scas
    output logic               o_mopcode_setcc, // Opcode setcc
    output logic               o_mopcode_sgdt, // Opcode sgdt
    output logic               o_mopcode_shl_1, // Opcode shl 1
    output logic               o_mopcode_shl_cl, // Opcode shl count low
    output logic               o_mopcode_shl_imm, // Opcode shl immediate
    output logic               o_mopcode_shld_imm, // Opcode shld immediate
    output logic               o_mopcode_shld_cl, // Opcode shld count low
    output logic               o_mopcode_shr_1, // Opcode shr 1
    output logic               o_mopcode_shr_cl, // Opcode shr count low
    output logic               o_mopcode_shr_imm, // Opcode shr immediate
    output logic               o_mopcode_shrd_imm, // Opcode shrd immediate
    output logic               o_mopcode_shrd_cl, // Opcode shrd count low
    output logic               o_mopcode_sidt, // Opcode sidt
    output logic               o_mopcode_sldt, // Opcode sldt
    output logic               o_mopcode_smsw, // Opcode smsw
    output logic               o_mopcode_stc, // Opcode stc
    output logic               o_mopcode_std, // Opcode std
    output logic               o_mopcode_sti, // Opcode STI
    output logic               o_mopcode_stos, // Opcode stos
    output logic               o_mopcode_str, // Opcode str
    output logic               o_mopcode_sub_reg_to_reg_mem, // Opcode subtraction register to register memory
    output logic               o_mopcode_sub_reg_mem_to_reg, // Opcode subtraction register memory to register
    output logic               o_mopcode_sub_imm_to_reg_mem, // Opcode subtraction immediate to register memory
    output logic               o_mopcode_sub_imm_to_acc, // Opcode subtraction immediate to accumulator
    output logic               o_mopcode_test_reg_mem, // Opcode test register memory
    output logic               o_mopcode_test_imm_reg_mem, // Opcode test immediate register memory
    output logic               o_mopcode_test_imm_acc, // Opcode test immediate accumulator
    output logic               o_mopcode_ud0, // Opcode ud0
    output logic               o_mopcode_ud1, // Opcode ud1
    output logic               o_mopcode_ud2, // Opcode ud2
    output logic               o_mopcode_verr, // Opcode verr
    output logic               o_mopcode_verw, // Opcode verw
    output logic               o_mopcode_wait, // Opcode wait
    output logic               o_mopcode_wbinvd, // Opcode wbinvd
    output logic               o_mopcode_wrmsr, // Opcode wrmsr
    output logic               o_mopcode_xadd, // Opcode xadd
    output logic               o_mopcode_xchg_reg_mem, // Opcode xchg register memory
    output logic               o_mopcode_xchg_acc, // Opcode xchg accumulator
    output logic               o_mopcode_xlat, // Opcode xlat
    output logic               o_mopcode_xor_reg_to_reg_mem, // Opcode xor register to register memory
    output logic               o_mopcode_xor_reg_mem_to_reg, // Opcode xor register memory to register
    output logic               o_mopcode_xor_imm_to_reg_mem, // Opcode xor immediate to register memory
    output logic               o_mopcode_xor_imm_to_acc, // Opcode xor immediate to accumulator
    output logic               o_mopcode_x87_esc, // Opcode x87 esc
    output logic [5: 0]        o_x87_exe_subop, // X87 exe subop
    output logic [2: 0]        o_x87_sti, // X87 STI
    output logic               o_x87_mem_access, // X87 memory access
    output logic               o_x87_is_store, // X87 is store
    output logic               o_x87_mem64, // X87 mem64
    output logic [10: 0]       o_x87_opcode, // X87 opcode
    output logic [1: 0]        o_x87_int_mem, // X87 interrupt memory
    output logic               o_mopcode_mmx_any, // Opcode MMX any
    output logic               o_mopcode_mmx_emms, // Opcode MMX emms
    output logic               o_mopcode_mmx_MOVQ,             // move_64_bit
    output logic               o_mopcode_mmx_MOVD,             // move_32_bit
    output logic               o_mopcode_mmx_PADDB,            // add_packed_8_bit
    output logic               o_mopcode_mmx_PADDW,            // add_packed_16_bit
    output logic               o_mopcode_mmx_PADDD,            // add_packed_32_bit
    output logic               o_mopcode_mmx_PADDQ,            // add_packed_64_bit
    output logic               o_mopcode_mmx_PSUBB,            // subtract_packed_8_bit
    output logic               o_mopcode_mmx_PSUBW,            // subtract_packed_16_bit
    output logic               o_mopcode_mmx_PSUBD,            // subtract_packed_32_bit
    output logic               o_mopcode_mmx_PSUBQ,            // subtract_packed_64_bit
    output logic               o_mopcode_mmx_PADDSB,           // add_packed_8_bit_signed_saturation
    output logic               o_mopcode_mmx_PADDSW,           // add_packed_16_bit_signed_saturation
    output logic               o_mopcode_mmx_PADDUSB,          // add_packed_8_bit_unsigned_saturation
    output logic               o_mopcode_mmx_PADDUSW,          // add_packed_16_bit_unsigned_saturation
    output logic               o_mopcode_mmx_PSUBSB,           // subtract_packed_8_bit_signed_saturation
    output logic               o_mopcode_mmx_PSUBSW,           // subtract_packed_16_bit_signed_saturation
    output logic               o_mopcode_mmx_PSUBUSB,          // subtract_packed_8_bit_unsigned_saturation
    output logic               o_mopcode_mmx_PSUBUSW,          // subtract_packed_16_bit_unsigned_saturation
    output logic               o_mopcode_mmx_PMULLW,           // multiply_packed_16_bit_low
    output logic               o_mopcode_mmx_PMULHW,           // multiply_packed_16_bit_high
    output logic               o_mopcode_mmx_PMADDWD,          // multiply_and_add_packed_16_bit
    output logic               o_mopcode_mmx_PCMPEQB,          // compare_packed_8_bit_equal
    output logic               o_mopcode_mmx_PCMPEQW,          // compare_packed_16_bit_equal
    output logic               o_mopcode_mmx_PCMPEQD,          // compare_packed_32_bit_equal
    output logic               o_mopcode_mmx_PCMPGTB,          // compare_packed_8_bit_greater
    output logic               o_mopcode_mmx_PCMPGTW,          // compare_packed_16_bit_greater
    output logic               o_mopcode_mmx_PCMPGTD,          // compare_packed_32_bit_greater
    output logic               o_mopcode_mmx_PAND,             // bitwise_and
    output logic               o_mopcode_mmx_PANDN,            // bitwise_and_not
    output logic               o_mopcode_mmx_POR,              // bitwise_or
    output logic               o_mopcode_mmx_PXOR,             // bitwise_xor
    output logic               o_mopcode_mmx_PSLLW,            // shift_left_logical_packed_16_bit
    output logic               o_mopcode_mmx_PSLLD,            // shift_left_logical_packed_32_bit
    output logic               o_mopcode_mmx_PSLLQ,            // shift_left_logical_packed_64_bit
    output logic               o_mopcode_mmx_PSRLW,            // shift_right_logical_packed_16_bit
    output logic               o_mopcode_mmx_PSRLD,            // shift_right_logical_packed_32_bit
    output logic               o_mopcode_mmx_PSRLQ,            // shift_right_logical_packed_64_bit
    output logic               o_mopcode_mmx_PSRAW,            // shift_right_arithmetic_packed_16_bit
    output logic               o_mopcode_mmx_PSRAD,            // shift_right_arithmetic_packed_32_bit
    output logic               o_mopcode_mmx_PSLLW_imm,        // shift_left_logical_packed_16_bit
    output logic               o_mopcode_mmx_PSLLD_imm,        // shift_left_logical_packed_32_bit
    output logic               o_mopcode_mmx_PSLLQ_imm,        // shift_left_logical_packed_64_bit
    output logic               o_mopcode_mmx_PSRLW_imm,        // shift_right_logical_packed_16_bit
    output logic               o_mopcode_mmx_PSRLD_imm,        // shift_right_logical_packed_32_bit
    output logic               o_mopcode_mmx_PSRLQ_imm,        // shift_right_logical_packed_64_bit
    output logic               o_mopcode_mmx_PSRAW_imm,        // shift_right_arithmetic_packed_16_bit
    output logic               o_mopcode_mmx_PSRAD_imm,        // shift_right_arithmetic_packed_32_bit
    output logic               o_mopcode_mmx_PACKSSWB,         // pack_signed_saturate_16_to_8
    output logic               o_mopcode_mmx_PACKSSDW,         // pack_signed_saturate_32_to_16
    output logic               o_mopcode_mmx_PACKUSWB,         // pack_unsigned_saturate_16_to_8
    output logic               o_mopcode_mmx_PUNPCKHBW,        // unpack_high_packed_8_to_16
    output logic               o_mopcode_mmx_PUNPCKHWD,        // unpack_high_packed_16_to_32
    output logic               o_mopcode_mmx_PUNPCKHDQ,        // unpack_high_packed_32_to_64
    output logic               o_mopcode_mmx_PUNPCKLBW,        // unpack_low_packed_8_to_16
    output logic               o_mopcode_mmx_PUNPCKLWD,        // unpack_low_packed_16_to_32
    output logic               o_mopcode_mmx_PUNPCKLDQ,        // unpack_low_packed_32_to_64
    output logic               o_mopcode_x86_CMOVcc,           // conditional_move
    output logic               o_mopcode_x86_CMPXCHG8B,        // compare_and_exchange_8_bytes
    output logic               o_mopcode_x86_SYSENTER,         // fast_system_call
    output logic               o_mopcode_x86_SYSEXIT,          // fast_system_return
    output logic               o_mopcode_x86_FXSAVE,           // save_FPU_MMX_state
    output logic               o_mopcode_x86_FXRSTOR,          // restore_FPU_MMX_state
    output logic [5: 0]        o_mmx_subop, // MMX subop
    output logic               o_mmx_mem_store, // MMX memory store
    output logic [3: 0]        o_tttn, // Tttn
    output logic [2: 0]        o_eee, // Eee

    // =========================
    // Decoded operand outputs (to uop)
    // =========================
    output logic [31: 0]       o_dec_displacement, // Displacement
    output logic [31: 0]       o_dec_immediate, // Immediate
    output logic               o_dec_base_reg_is_present, // Base register is present
    output logic [2: 0]        o_dec_base_reg_index, // Base register index
    output logic               o_dec_index_reg_is_present, // Index register is present
    output logic [2: 0]        o_dec_index_reg_index, // Index register index
    output logic [2: 0]        o_dec_segment_reg_index, // Segment register index
    output logic [2: 0]        o_dec_target_sreg_index, // Target segment register index
    output logic [1: 0]        o_dec_sib_scale_factor, // Sib scale factor
    output logic [1: 0]        o_dec_modrm_mod, // Modrm mod
    output logic [2: 0]        o_gpr_bit_width, // General-purpose register bit width
    output logic               o_dec_rep, // Rep
    output logic               o_dec_repne, // Repne
    output logic               o_dec_lock, // Lock
    output logic               o_dec_opsz_32, // Opsz 32
    output logic               o_dec_addrsz_32, // Addrsz 32

    // =========================
    // Clock and reset
    // =========================
    input  logic               clk, // Module clock
    input  logic               rst_n // Active-low reset
);

    wire logic        can_fire_to_uop = i_ifu_instruction_valid & i_uop_stage2_ready &
                             ~i_uop_flush & ~i_dec_stall;

    // ============================================================
    // Prefix module outputs
    // ============================================================
    logic         prefix_group_1_lock_bus;
    logic         prefix_group_1_repeat_not_equal;
    logic         prefix_group_1_repeat_equal;
    logic         prefix_group_1_bound;
    logic         prefix_group_2_segment_override;
    logic         prefix_group_2_hint_branch_not_taken;
    logic         prefix_group_2_hint_branch_taken;
    logic         prefix_group_3_operand_size;
    logic         prefix_group_4_address_size;
    logic         prefix_group_1_is_present;
    logic         prefix_group_2_is_present;
    logic         prefix_group_3_is_present;
    logic         prefix_group_4_is_present;
    logic [ 2: 0] prefix_segment_override_index;
    logic         prefix_consume_bytes_prefix_1;
    logic         prefix_consume_bytes_prefix_2;
    logic         prefix_consume_bytes_prefix_3;
    logic         prefix_consume_bytes_prefix_4;
    logic         prefix_error;

    // ============================================================
    // Opcode module outputs (selected subset)
    // ============================================================
    logic         mopcode_aaa;
    logic         mopcode_aad;
    logic         mopcode_aam;
    logic         mopcode_aas;
    logic         mopcode_adc_reg_to_reg_mem;
    logic         mopcode_adc_reg_mem_to_reg;
    logic         mopcode_adc_imm_to_reg_mem;
    logic         mopcode_adc_imm_to_acc;
    logic         mopcode_add_reg_to_reg_mem;
    logic         mopcode_add_reg_mem_to_reg;
    logic         mopcode_add_imm_to_reg_mem;
    logic         mopcode_add_imm_to_acc;
    logic         mopcode_and_reg_to_reg_mem;
    logic         mopcode_and_reg_mem_to_reg;
    logic         mopcode_and_imm_to_reg_mem;
    logic         mopcode_and_imm_to_acc;
    logic         mopcode_arpl;
    logic         mopcode_bound;
    logic         mopcode_bsf;
    logic         mopcode_bsr;
    logic         mopcode_bswap;
    logic         mopcode_bt_imm;
    logic         mopcode_bt_reg;
    logic         mopcode_btc_imm;
    logic         mopcode_btc_reg;
    logic         mopcode_btr_imm;
    logic         mopcode_btr_reg;
    logic         mopcode_bts_imm;
    logic         mopcode_bts_reg;
    logic         mopcode_call_near_direct;
    logic         mopcode_call_near_indirect;
    logic         mopcode_call_far_direct;
    logic         mopcode_call_far_indirect;
    logic         mopcode_cbw;
    logic         mopcode_cdq;
    logic         mopcode_clc;
    logic         mopcode_cld;
    logic         mopcode_cli;
    logic         mopcode_clts;
    logic         mopcode_cmc;
    logic         mopcode_cmp_mem_reg;
    logic         mopcode_cmp_reg_mem;
    logic         mopcode_cmp_imm_reg_mem;
    logic         mopcode_cmp_imm_acc;
    logic         mopcode_cmps;
    logic         mopcode_cmpxchg;
    logic         mopcode_cpuid;
    logic         mopcode_cwd;
    logic         mopcode_cwde;
    logic         mopcode_daa;
    logic         mopcode_das;
    logic         mopcode_dec_reg_mem;
    logic         mopcode_dec_reg;
    logic         mopcode_div;
    logic         mopcode_hlt;
    logic         mopcode_idiv;
    logic         mopcode_imul_acc;
    logic         mopcode_imul_reg;
    logic         mopcode_imul_imm;
    logic         mopcode_in_fixed;
    logic         mopcode_in_var;
    logic         mopcode_inc_reg_mem;
    logic         mopcode_inc_reg;
    logic         mopcode_ins;
    logic         mopcode_str_w;
    logic         mopcode_int_n;
    logic         mopcode_int_3;
    logic         mopcode_int_4;
    logic         mopcode_invd;
    logic         mopcode_invlpg;
    logic         mopcode_invpcid;
    logic         mopcode_iret;
    logic         mopcode_jcc_short;
    logic         mopcode_jcc_near;
    logic         mopcode_jcxz;
    logic         mopcode_jmp_short;
    logic         mopcode_jmp_near_direct;
    logic         mopcode_jmp_near_indirect;
    logic         mopcode_jmp_far_direct;
    logic         mopcode_jmp_far_indirect;
    logic         mopcode_lahf;
    logic         mopcode_lar;
    logic         mopcode_lds;
    logic         mopcode_lea;
    logic         mopcode_enter;
    logic         mopcode_leave;
    logic         mopcode_les;
    logic         mopcode_lfs;
    logic         mopcode_lgdt;
    logic         mopcode_lgs;
    logic         mopcode_lidt;
    logic         mopcode_lldt;
    logic         mopcode_lmsw;
    logic         mopcode_lods;
    logic         mopcode_loop;
    logic         mopcode_loopz;
    logic         mopcode_loopnz;
    logic         mopcode_lsl;
    logic         mopcode_lss;
    logic         mopcode_ltr;
    logic         mopcode_mov_reg_to_reg_mem;
    logic         mopcode_mov_reg_mem_to_reg;
    logic         mopcode_mov_imm_to_reg_mem;
    logic         mopcode_mov_imm_to_reg;
    logic         mopcode_mov_mem_to_acc;
    logic         mopcode_mov_acc_to_mem;
    logic         mopcode_mov_cr_from_reg;
    logic         mopcode_mov_reg_from_cr;
    logic         mopcode_mov_dr_from_reg;
    logic         mopcode_mov_reg_from_dr;
    logic         mopcode_mov_tr_from_reg;
    logic         mopcode_mov_reg_from_tr;
    logic         mopcode_mov_reg_mem_to_sreg;
    logic         mopcode_mov_sreg_to_reg_mem;
    logic         mopcode_movbe_mem_reg;
    logic         mopcode_movbe_reg_mem;
    logic         mopcode_movs;
    logic         mopcode_movsx;
    logic         mopcode_movzx;
    logic         mopcode_mul;
    logic         mopcode_neg;
    logic         mopcode_nop;
    logic         mopcode_nop_multibyte;
    logic         mopcode_not;
    logic         mopcode_or_reg_to_reg_mem;
    logic         mopcode_or_reg_mem_to_reg;
    logic         mopcode_or_imm_to_reg_mem;
    logic         mopcode_or_imm_to_acc;
    logic         mopcode_out_fixed;
    logic         mopcode_out_var;
    logic         mopcode_outs;
    logic         mopcode_pop_reg_mem;
    logic         mopcode_pop_reg;
    logic         mopcode_pop_sreg_2;
    logic         mopcode_pop_sreg_3;
    logic         mopcode_popa;
    logic         mopcode_popf;
    logic         mopcode_push_reg_mem;
    logic         mopcode_push_reg;
    logic         mopcode_push_sreg_2;
    logic         mopcode_push_sreg_3;
    logic         mopcode_push_imm;
    logic         mopcode_pusha;
    logic         mopcode_pushf;
    logic         mopcode_rcl_1;
    logic         mopcode_rcl_cl;
    logic         mopcode_rcl_imm;
    logic         mopcode_rcr_1;
    logic         mopcode_rcr_cl;
    logic         mopcode_rcr_imm;
    logic         mopcode_rdmsr;
    logic         mopcode_rdpmc;
    logic         mopcode_rdtsc;
    logic         mopcode_rdtscp;
    logic         mopcode_ret_near;
    logic         mopcode_ret_near_imm;
    logic         mopcode_ret_far;
    logic         mopcode_ret_far_imm;
    logic         mopcode_rol_1;
    logic         mopcode_rol_cl;
    logic         mopcode_rol_imm;
    logic         mopcode_ror_1;
    logic         mopcode_ror_cl;
    logic         mopcode_ror_imm;
    logic         mopcode_rsm;
    logic         mopcode_sahf;
    logic         mopcode_sar_1;
    logic         mopcode_sar_cl;
    logic         mopcode_sar_imm;
    logic         mopcode_sbb_reg_to_reg_mem;
    logic         mopcode_sbb_reg_mem_to_reg;
    logic         mopcode_sbb_imm_to_reg_mem;
    logic         mopcode_sbb_imm_to_acc;
    logic         mopcode_scas;
    logic         mopcode_setcc;
    logic         mopcode_sgdt;
    logic         mopcode_shl_1;
    logic         mopcode_shl_cl;
    logic         mopcode_shl_imm;
    logic         mopcode_shld_imm;
    logic         mopcode_shld_cl;
    logic         mopcode_shr_1;
    logic         mopcode_shr_cl;
    logic         mopcode_shr_imm;
    logic         mopcode_shrd_imm;
    logic         mopcode_shrd_cl;
    logic         mopcode_sidt;
    logic         mopcode_sldt;
    logic         mopcode_smsw;
    logic         mopcode_stc;
    logic         mopcode_std;
    logic         mopcode_sti;
    logic         mopcode_stos;
    logic         mopcode_str;
    logic         mopcode_sub_reg_to_reg_mem;
    logic         mopcode_sub_reg_mem_to_reg;
    logic         mopcode_sub_imm_to_reg_mem;
    logic         mopcode_sub_imm_to_acc;
    logic         mopcode_test_reg_mem;
    logic         mopcode_test_imm_reg_mem;
    logic         mopcode_test_imm_acc;
    logic         mopcode_ud0;
    logic         mopcode_ud1;
    logic         mopcode_ud2;
    logic         mopcode_verr;
    logic         mopcode_verw;
    logic         mopcode_wait;
    logic         mopcode_wbinvd;
    logic         mopcode_wrmsr;
    logic         mopcode_xadd;
    logic         mopcode_xchg_reg_mem;
    logic         mopcode_xchg_acc;
    logic         mopcode_xlat;
    logic         mopcode_xor_reg_to_reg_mem;
    logic         mopcode_xor_reg_mem_to_reg;
    logic         mopcode_xor_imm_to_reg_mem;
    logic         mopcode_xor_imm_to_acc;
    logic         mopcode_x87_esc;
    logic         x87_op_FLD_load_real;
    logic         x87_op_FST_store_real;
    logic         x87_op_FSTP_store_pop_real;
    logic         x87_op_FILD_load_int;
    logic         x87_op_FIST_store_int;
    logic         x87_op_FISTP_store_pop_int;
    logic         x87_op_FADD;
    logic         x87_op_FMUL;
    logic         x87_op_FCOM;
    logic         x87_op_FCOMP;
    logic         x87_op_FINIT;
    logic         x87_op_FCLEX;
    logic         x87_op_FSUB;
    logic         x87_op_FSUBR;
    logic         x87_op_FDIV;
    logic         x87_op_FDIVR;
    logic         x87_op_FLD_STi;
    logic         x87_op_FXCH;
    logic         x87_op_FST_STi;
    logic         x87_op_is_memory;
    logic         x87_any;
    logic [ 5: 0] x87_exe_subop;
    logic [ 2: 0] x87_sti;
    logic         x87_mem_access;
    logic         x87_is_store;
    logic         opcode_mmx_any_raw;
    logic         mopcode_mmx_emms;
    logic         opcode_ext_2byte;
    logic         opcode_ext_modrm;
    logic         opcode_ext_imm8;
    logic         mopcode_mmx_MOVQ; // move_64_bit
    logic         mopcode_mmx_MOVD; // move_32_bit
    logic         mopcode_mmx_PADDB; // add_packed_8_bit
    logic         mopcode_mmx_PADDW; // add_packed_16_bit
    logic         mopcode_mmx_PADDD; // add_packed_32_bit
    logic         mopcode_mmx_PADDQ; // add_packed_64_bit
    logic         mopcode_mmx_PSUBB; // subtract_packed_8_bit
    logic         mopcode_mmx_PSUBW; // subtract_packed_16_bit
    logic         mopcode_mmx_PSUBD; // subtract_packed_32_bit
    logic         mopcode_mmx_PSUBQ; // subtract_packed_64_bit
    logic         mopcode_mmx_PADDSB; // add_packed_8_bit_signed_saturation
    logic         mopcode_mmx_PADDSW; // add_packed_16_bit_signed_saturation
    logic         mopcode_mmx_PADDUSB; // add_packed_8_bit_unsigned_saturation
    logic         mopcode_mmx_PADDUSW; // add_packed_16_bit_unsigned_saturation
    logic         mopcode_mmx_PSUBSB; // subtract_packed_8_bit_signed_saturation
    logic         mopcode_mmx_PSUBSW; // subtract_packed_16_bit_signed_saturation
    logic         mopcode_mmx_PSUBUSB; // subtract_packed_8_bit_unsigned_saturation
    logic         mopcode_mmx_PSUBUSW; // subtract_packed_16_bit_unsigned_saturation
    logic         mopcode_mmx_PMULLW; // multiply_packed_16_bit_low
    logic         mopcode_mmx_PMULHW; // multiply_packed_16_bit_high
    logic         mopcode_mmx_PMADDWD; // multiply_and_add_packed_16_bit
    logic         mopcode_mmx_PCMPEQB; // compare_packed_8_bit_equal
    logic         mopcode_mmx_PCMPEQW; // compare_packed_16_bit_equal
    logic         mopcode_mmx_PCMPEQD; // compare_packed_32_bit_equal
    logic         mopcode_mmx_PCMPGTB; // compare_packed_8_bit_greater
    logic         mopcode_mmx_PCMPGTW; // compare_packed_16_bit_greater
    logic         mopcode_mmx_PCMPGTD; // compare_packed_32_bit_greater
    logic         mopcode_mmx_PAND; // bitwise_and
    logic         mopcode_mmx_PANDN; // bitwise_and_not
    logic         mopcode_mmx_POR; // bitwise_or
    logic         mopcode_mmx_PXOR; // bitwise_xor
    logic         mopcode_mmx_PSLLW; // shift_left_logical_packed_16_bit
    logic         mopcode_mmx_PSLLD; // shift_left_logical_packed_32_bit
    logic         mopcode_mmx_PSLLQ; // shift_left_logical_packed_64_bit
    logic         mopcode_mmx_PSRLW; // shift_right_logical_packed_16_bit
    logic         mopcode_mmx_PSRLD; // shift_right_logical_packed_32_bit
    logic         mopcode_mmx_PSRLQ; // shift_right_logical_packed_64_bit
    logic         mopcode_mmx_PSRAW; // shift_right_arithmetic_packed_16_bit
    logic         mopcode_mmx_PSRAD; // shift_right_arithmetic_packed_32_bit
    logic         mopcode_mmx_PSLLW_imm; // shift_left_logical_packed_16_bit
    logic         mopcode_mmx_PSLLD_imm; // shift_left_logical_packed_32_bit
    logic         mopcode_mmx_PSLLQ_imm; // shift_left_logical_packed_64_bit
    logic         mopcode_mmx_PSRLW_imm; // shift_right_logical_packed_16_bit
    logic         mopcode_mmx_PSRLD_imm; // shift_right_logical_packed_32_bit
    logic         mopcode_mmx_PSRLQ_imm; // shift_right_logical_packed_64_bit
    logic         mopcode_mmx_PSRAW_imm; // shift_right_arithmetic_packed_16_bit
    logic         mopcode_mmx_PSRAD_imm; // shift_right_arithmetic_packed_32_bit
    logic         mopcode_mmx_PACKSSWB; // pack_signed_saturate_16_to_8
    logic         mopcode_mmx_PACKSSDW; // pack_signed_saturate_32_to_16
    logic         mopcode_mmx_PACKUSWB; // pack_unsigned_saturate_16_to_8
    logic         mopcode_mmx_PUNPCKHBW; // unpack_high_packed_8_to_16
    logic         mopcode_mmx_PUNPCKHWD; // unpack_high_packed_16_to_32
    logic         mopcode_mmx_PUNPCKHDQ; // unpack_high_packed_32_to_64
    logic         mopcode_mmx_PUNPCKLBW; // unpack_low_packed_8_to_16
    logic         mopcode_mmx_PUNPCKLWD; // unpack_low_packed_16_to_32
    logic         mopcode_mmx_PUNPCKLDQ; // unpack_low_packed_32_to_64
    logic         mopcode_x86_CMOVcc; // conditional_move
    logic         mopcode_x86_CMPXCHG8B; // compare_and_exchange_8_bytes
    logic         mopcode_x86_SYSENTER; // fast_system_call
    logic         mopcode_x86_SYSEXIT; // fast_system_return
    logic         mopcode_x86_FXSAVE; // save_FPU_MMX_state
    logic         mopcode_x86_FXRSTOR; // restore_FPU_MMX_state

    // ============================================================
    // Operand module outputs
    // ============================================================
    logic [ 3: 0] operand_tttn;
    logic [ 2: 0] operand_eee;
    logic         operand_base_reg_valid;
    logic [ 2: 0] operand_base_reg_index;
    logic         operand_index_reg_valid;
    logic [ 2: 0] operand_index_reg_index;
    logic [ 2: 0] operand_rm;
    logic         operand_modrm_present;
    logic         operand_field_gpr_valid;
    logic [ 2: 0] operand_field_gpr_index;
    logic [ 2: 0] operand_seg_reg_index_addr;
    logic [ 2: 0] operand_target_sreg_index;
    logic [ 1: 0] operand_scale;
    logic [ 1: 0] operand_mod;
    logic [ 2: 0] operand_gpr_bit_width;
    logic [31: 0] operand_disp_value;
    logic [31: 0] operand_imm_value;
    logic [ 3: 0] operand_consume_byte_count;
    logic         operand_decode_error;
    logic         operand_opcode_byte_1;
    logic         operand_opcode_byte_2;
    logic         operand_opcode_byte_3;

    // ============================================================
    // Internal control signals
    // ============================================================

    // ============================================================
    // Prefix byte count calculation
    // ============================================================
    wire logic [ 3: 0] prefix_byte_count =
        prefix_consume_bytes_prefix_1 ? 4'd1 :
        prefix_consume_bytes_prefix_2 ? 4'd2 :
        prefix_consume_bytes_prefix_3 ? 4'd3 :
        prefix_consume_bytes_prefix_4 ? 4'd4 :
        4'd0;

    // ============================================================
    // Opcode byte count (1/2/3 from operand field classification)
    // ============================================================
    wire logic [ 3: 0] opcode_byte_count = operand_opcode_byte_3 ? 4'd3 :
                                           operand_opcode_byte_2 ? 4'd2 :
                                                                   4'd1;

    // ============================================================
    // Total byte count calculation
    // ============================================================
    wire logic [ 3: 0] total_byte_count = prefix_byte_count + opcode_byte_count + operand_consume_byte_count;

    // ============================================================
    // Decode the current fetch window without storing intermediate stages.
    // The fetch window remains owned by IFU until the operation is accepted.
    wire logic [3: 0] decoded_total_bytes = total_byte_count;

    // ============================================================
    // Prefix module outputs to stage 1 registers
    // ============================================================

    // ============================================================
    // IFU handshake outputs
    // ============================================================
    assign o_ifu_dec_ready         = i_uop_stage2_ready & ~i_dec_stall;
    assign o_ifu_dec_fire          = can_fire_to_uop;
    assign o_ifu_dec_consume_bytes = decoded_total_bytes;
    assign o_ifu_dec_error         = i_ifu_instruction_valid & (prefix_error | operand_decode_error);

    // ============================================================
    // UOP handshake outputs
    // ============================================================
    assign o_uop_stage2_valid = i_ifu_instruction_valid;

    // ============================================================
    // Opcode outputs to UOP stage
    // ============================================================
    assign o_mopcode_aaa                 = mopcode_aaa;
    assign o_mopcode_aad                 = mopcode_aad;
    assign o_mopcode_aam                 = mopcode_aam;
    assign o_mopcode_aas                 = mopcode_aas;
    assign o_mopcode_adc_reg_to_reg_mem  = mopcode_adc_reg_to_reg_mem;
    assign o_mopcode_adc_reg_mem_to_reg  = mopcode_adc_reg_mem_to_reg;
    assign o_mopcode_adc_imm_to_reg_mem  = mopcode_adc_imm_to_reg_mem;
    assign o_mopcode_adc_imm_to_acc      = mopcode_adc_imm_to_acc;
    assign o_mopcode_add_reg_to_reg_mem  = mopcode_add_reg_to_reg_mem;
    assign o_mopcode_add_reg_mem_to_reg  = mopcode_add_reg_mem_to_reg;
    assign o_mopcode_add_imm_to_reg_mem  = mopcode_add_imm_to_reg_mem;
    assign o_mopcode_add_imm_to_acc      = mopcode_add_imm_to_acc;
    assign o_mopcode_and_reg_to_reg_mem  = mopcode_and_reg_to_reg_mem;
    assign o_mopcode_and_reg_mem_to_reg  = mopcode_and_reg_mem_to_reg;
    assign o_mopcode_and_imm_to_reg_mem  = mopcode_and_imm_to_reg_mem;
    assign o_mopcode_and_imm_to_acc      = mopcode_and_imm_to_acc;
    assign o_mopcode_arpl                = mopcode_arpl;
    assign o_mopcode_bound               = mopcode_bound;
    assign o_mopcode_bsf                 = mopcode_bsf;
    assign o_mopcode_bsr                 = mopcode_bsr;
    assign o_mopcode_bswap               = mopcode_bswap;
    assign o_mopcode_bt_imm              = mopcode_bt_imm;
    assign o_mopcode_bt_reg              = mopcode_bt_reg;
    assign o_mopcode_btc_imm             = mopcode_btc_imm;
    assign o_mopcode_btc_reg             = mopcode_btc_reg;
    assign o_mopcode_btr_imm             = mopcode_btr_imm;
    assign o_mopcode_btr_reg             = mopcode_btr_reg;
    assign o_mopcode_bts_imm             = mopcode_bts_imm;
    assign o_mopcode_bts_reg             = mopcode_bts_reg;
    assign o_mopcode_call_near_direct    = mopcode_call_near_direct;
    assign o_mopcode_call_near_indirect  = mopcode_call_near_indirect;
    assign o_mopcode_call_far_direct     = mopcode_call_far_direct;
    assign o_mopcode_call_far_indirect   = mopcode_call_far_indirect;
    assign o_mopcode_cbw                 = mopcode_cbw;
    assign o_mopcode_cdq                 = mopcode_cdq;
    assign o_mopcode_clc                 = mopcode_clc;
    assign o_mopcode_cld                 = mopcode_cld;
    assign o_mopcode_cli                 = mopcode_cli;
    assign o_mopcode_clts                = mopcode_clts;
    assign o_mopcode_cmc                 = mopcode_cmc;
    assign o_mopcode_cmp_mem_reg         = mopcode_cmp_mem_reg;
    assign o_mopcode_cmp_reg_mem         = mopcode_cmp_reg_mem;
    assign o_mopcode_cmp_imm_reg_mem     = mopcode_cmp_imm_reg_mem;
    assign o_mopcode_cmp_imm_acc         = mopcode_cmp_imm_acc;
    assign o_mopcode_cmps                = mopcode_cmps;
    assign o_mopcode_cmpxchg             = mopcode_cmpxchg;
    assign o_mopcode_cpuid               = mopcode_cpuid;
    assign o_mopcode_cwd                 = mopcode_cwd;
    assign o_mopcode_cwde                = mopcode_cwde;
    assign o_mopcode_daa                 = mopcode_daa;
    assign o_mopcode_das                 = mopcode_das;
    assign o_mopcode_dec_reg_mem         = mopcode_dec_reg_mem;
    assign o_mopcode_dec_reg             = mopcode_dec_reg;
    assign o_mopcode_div                 = mopcode_div;
    assign o_mopcode_hlt                 = mopcode_hlt;
    assign o_mopcode_idiv                = mopcode_idiv;
    assign o_mopcode_imul_acc            = mopcode_imul_acc;
    assign o_mopcode_imul_reg            = mopcode_imul_reg;
    assign o_mopcode_imul_imm            = mopcode_imul_imm;
    assign o_mopcode_in_fixed            = mopcode_in_fixed;
    assign o_mopcode_in_var              = mopcode_in_var;
    assign o_mopcode_inc_reg_mem         = mopcode_inc_reg_mem;
    assign o_mopcode_inc_reg             = mopcode_inc_reg;
    assign o_mopcode_ins                 = mopcode_ins;
    assign o_mopcode_str_w               = mopcode_str_w;
    assign o_mopcode_int_n               = mopcode_int_n;
    assign o_mopcode_int_3               = mopcode_int_3;
    assign o_mopcode_int_4               = mopcode_int_4;
    assign o_mopcode_invd                = mopcode_invd;
    assign o_mopcode_invlpg              = mopcode_invlpg;
    assign o_mopcode_invpcid             = mopcode_invpcid;
    assign o_mopcode_iret                = mopcode_iret;
    assign o_mopcode_jcc_short           = mopcode_jcc_short;
    assign o_mopcode_jcc_near            = mopcode_jcc_near;
    assign o_mopcode_jcxz                = mopcode_jcxz;
    assign o_mopcode_jmp_short           = mopcode_jmp_short;
    assign o_mopcode_jmp_near_direct     = mopcode_jmp_near_direct;
    assign o_mopcode_jmp_near_indirect   = mopcode_jmp_near_indirect;
    assign o_mopcode_jmp_far_direct      = mopcode_jmp_far_direct;
    assign o_mopcode_jmp_far_indirect    = mopcode_jmp_far_indirect;
    assign o_mopcode_lahf                = mopcode_lahf;
    assign o_mopcode_lar                 = mopcode_lar;
    assign o_mopcode_lds                 = mopcode_lds;
    assign o_mopcode_lea                 = mopcode_lea;
    assign o_mopcode_enter               = mopcode_enter;
    assign o_mopcode_leave               = mopcode_leave;
    assign o_mopcode_les                 = mopcode_les;
    assign o_mopcode_lfs                 = mopcode_lfs;
    assign o_mopcode_lgdt                = mopcode_lgdt;
    assign o_mopcode_lgs                 = mopcode_lgs;
    assign o_mopcode_lidt                = mopcode_lidt;
    assign o_mopcode_lldt                = mopcode_lldt;
    assign o_mopcode_lmsw                = mopcode_lmsw;
    assign o_mopcode_lods                = mopcode_lods;
    assign o_mopcode_loop                = mopcode_loop;
    assign o_mopcode_loopz               = mopcode_loopz;
    assign o_mopcode_loopnz              = mopcode_loopnz;
    assign o_mopcode_lsl                 = mopcode_lsl;
    assign o_mopcode_lss                 = mopcode_lss;
    assign o_mopcode_ltr                 = mopcode_ltr;
    assign o_mopcode_mov_reg_to_reg_mem  = mopcode_mov_reg_to_reg_mem;
    assign o_mopcode_mov_reg_mem_to_reg  = mopcode_mov_reg_mem_to_reg;
    assign o_mopcode_mov_imm_to_reg_mem  = mopcode_mov_imm_to_reg_mem;
    assign o_mopcode_mov_imm_to_reg      = mopcode_mov_imm_to_reg;
    assign o_mopcode_mov_mem_to_acc      = mopcode_mov_mem_to_acc;
    assign o_mopcode_mov_acc_to_mem      = mopcode_mov_acc_to_mem;
    assign o_mopcode_mov_cr_from_reg     = mopcode_mov_cr_from_reg;
    assign o_mopcode_mov_reg_from_cr     = mopcode_mov_reg_from_cr;
    assign o_mopcode_mov_dr_from_reg     = mopcode_mov_dr_from_reg;
    assign o_mopcode_mov_reg_from_dr     = mopcode_mov_reg_from_dr;
    assign o_mopcode_mov_tr_from_reg     = mopcode_mov_tr_from_reg;
    assign o_mopcode_mov_reg_from_tr     = mopcode_mov_reg_from_tr;
    assign o_mopcode_mov_reg_mem_to_sreg = mopcode_mov_reg_mem_to_sreg;
    assign o_mopcode_mov_sreg_to_reg_mem = mopcode_mov_sreg_to_reg_mem;
    assign o_mopcode_movbe_mem_reg       = mopcode_movbe_mem_reg;
    assign o_mopcode_movbe_reg_mem       = mopcode_movbe_reg_mem;
    assign o_mopcode_movs                = mopcode_movs;
    assign o_mopcode_movsx               = mopcode_movsx;
    assign o_mopcode_movzx               = mopcode_movzx;
    assign o_mopcode_mul                 = mopcode_mul;
    assign o_mopcode_neg                 = mopcode_neg;
    assign o_mopcode_nop                 = mopcode_nop;
    assign o_mopcode_nop_multibyte       = mopcode_nop_multibyte;
    assign o_mopcode_not                 = mopcode_not;
    assign o_mopcode_or_reg_to_reg_mem   = mopcode_or_reg_to_reg_mem;
    assign o_mopcode_or_reg_mem_to_reg   = mopcode_or_reg_mem_to_reg;
    assign o_mopcode_or_imm_to_reg_mem   = mopcode_or_imm_to_reg_mem;
    assign o_mopcode_or_imm_to_acc       = mopcode_or_imm_to_acc;
    assign o_mopcode_out_fixed           = mopcode_out_fixed;
    assign o_mopcode_out_var             = mopcode_out_var;
    assign o_mopcode_outs                = mopcode_outs;
    assign o_mopcode_pop_reg_mem         = mopcode_pop_reg_mem;
    assign o_mopcode_pop_reg             = mopcode_pop_reg;
    assign o_mopcode_pop_sreg_2          = mopcode_pop_sreg_2;
    assign o_mopcode_pop_sreg_3          = mopcode_pop_sreg_3;
    assign o_mopcode_popa                = mopcode_popa;
    assign o_mopcode_popf                = mopcode_popf;
    assign o_mopcode_push_reg_mem        = mopcode_push_reg_mem;
    assign o_mopcode_push_reg            = mopcode_push_reg;
    assign o_mopcode_push_sreg_2         = mopcode_push_sreg_2;
    assign o_mopcode_push_sreg_3         = mopcode_push_sreg_3;
    assign o_mopcode_push_imm            = mopcode_push_imm;
    assign o_mopcode_pusha               = mopcode_pusha;
    assign o_mopcode_pushf               = mopcode_pushf;
    assign o_mopcode_rcl_1               = mopcode_rcl_1;
    assign o_mopcode_rcl_cl              = mopcode_rcl_cl;
    assign o_mopcode_rcl_imm             = mopcode_rcl_imm;
    assign o_mopcode_rcr_1               = mopcode_rcr_1;
    assign o_mopcode_rcr_cl              = mopcode_rcr_cl;
    assign o_mopcode_rcr_imm             = mopcode_rcr_imm;
    assign o_mopcode_rdmsr               = mopcode_rdmsr;
    assign o_mopcode_rdpmc               = mopcode_rdpmc;
    assign o_mopcode_rdtsc               = mopcode_rdtsc;
    assign o_mopcode_rdtscp              = mopcode_rdtscp;
    assign o_mopcode_ret_near            = mopcode_ret_near;
    assign o_mopcode_ret_near_imm        = mopcode_ret_near_imm;
    assign o_mopcode_ret_far             = mopcode_ret_far;
    assign o_mopcode_ret_far_imm         = mopcode_ret_far_imm;
    assign o_mopcode_rol_1               = mopcode_rol_1;
    assign o_mopcode_rol_cl              = mopcode_rol_cl;
    assign o_mopcode_rol_imm             = mopcode_rol_imm;
    assign o_mopcode_ror_1               = mopcode_ror_1;
    assign o_mopcode_ror_cl              = mopcode_ror_cl;
    assign o_mopcode_ror_imm             = mopcode_ror_imm;
    assign o_mopcode_rsm                 = mopcode_rsm;
    assign o_mopcode_sahf                = mopcode_sahf;
    assign o_mopcode_sar_1               = mopcode_sar_1;
    assign o_mopcode_sar_cl              = mopcode_sar_cl;
    assign o_mopcode_sar_imm             = mopcode_sar_imm;
    assign o_mopcode_sbb_reg_to_reg_mem  = mopcode_sbb_reg_to_reg_mem;
    assign o_mopcode_sbb_reg_mem_to_reg  = mopcode_sbb_reg_mem_to_reg;
    assign o_mopcode_sbb_imm_to_reg_mem  = mopcode_sbb_imm_to_reg_mem;
    assign o_mopcode_sbb_imm_to_acc      = mopcode_sbb_imm_to_acc;
    assign o_mopcode_scas                = mopcode_scas;
    assign o_mopcode_setcc               = mopcode_setcc;
    assign o_mopcode_sgdt                = mopcode_sgdt;
    assign o_mopcode_shl_1               = mopcode_shl_1;
    assign o_mopcode_shl_cl              = mopcode_shl_cl;
    assign o_mopcode_shl_imm             = mopcode_shl_imm;
    assign o_mopcode_shld_imm            = mopcode_shld_imm;
    assign o_mopcode_shld_cl             = mopcode_shld_cl;
    assign o_mopcode_shr_1               = mopcode_shr_1;
    assign o_mopcode_shr_cl              = mopcode_shr_cl;
    assign o_mopcode_shr_imm             = mopcode_shr_imm;
    assign o_mopcode_shrd_imm            = mopcode_shrd_imm;
    assign o_mopcode_shrd_cl             = mopcode_shrd_cl;
    assign o_mopcode_sidt                = mopcode_sidt;
    assign o_mopcode_sldt                = mopcode_sldt;
    assign o_mopcode_smsw                = mopcode_smsw;
    assign o_mopcode_stc                 = mopcode_stc;
    assign o_mopcode_std                 = mopcode_std;
    assign o_mopcode_sti                 = mopcode_sti;
    assign o_mopcode_stos                = mopcode_stos;
    assign o_mopcode_str                 = mopcode_str;
    assign o_mopcode_sub_reg_to_reg_mem  = mopcode_sub_reg_to_reg_mem;
    assign o_mopcode_sub_reg_mem_to_reg  = mopcode_sub_reg_mem_to_reg;
    assign o_mopcode_sub_imm_to_reg_mem  = mopcode_sub_imm_to_reg_mem;
    assign o_mopcode_sub_imm_to_acc      = mopcode_sub_imm_to_acc;
    assign o_mopcode_test_reg_mem        = mopcode_test_reg_mem;
    assign o_mopcode_test_imm_reg_mem    = mopcode_test_imm_reg_mem;
    assign o_mopcode_test_imm_acc        = mopcode_test_imm_acc;
    assign o_mopcode_ud0                 = mopcode_ud0;
    assign o_mopcode_ud1                 = mopcode_ud1;
    assign o_mopcode_ud2                 = mopcode_ud2;
    assign o_mopcode_verr                = mopcode_verr;
    assign o_mopcode_verw                = mopcode_verw;
    assign o_mopcode_wait                = mopcode_wait;
    assign o_mopcode_wbinvd              = mopcode_wbinvd;
    assign o_mopcode_wrmsr               = mopcode_wrmsr;
    assign o_mopcode_xadd                = mopcode_xadd;
    assign o_mopcode_xchg_reg_mem        = mopcode_xchg_reg_mem;
    assign o_mopcode_xchg_acc            = mopcode_xchg_acc;
    assign o_mopcode_xlat                = mopcode_xlat;
    assign o_mopcode_xor_reg_to_reg_mem  = mopcode_xor_reg_to_reg_mem;
    assign o_mopcode_xor_reg_mem_to_reg  = mopcode_xor_reg_mem_to_reg;
    assign o_mopcode_xor_imm_to_reg_mem  = mopcode_xor_imm_to_reg_mem;
    assign o_mopcode_xor_imm_to_acc      = mopcode_xor_imm_to_acc;
    assign o_mopcode_x87_esc             = mopcode_x87_esc;
    logic [ 3: 0][ 7: 0] opcode_instruction_bytes;
    dec_x87_subop u_x87_subop (
        .i_instruction        (opcode_instruction_bytes),
        .i_encoded_subop      (x87_exe_subop),
        .i_encoded_mem_access (x87_mem_access),
        .i_encoded_is_store   (x87_is_store),
        .o_x87_exe_subop      (o_x87_exe_subop),
        .o_x87_mem64          (o_x87_mem64),
        .o_x87_int_mem        (o_x87_int_mem),
        .o_x87_opcode         (o_x87_opcode),
        .o_x87_mem_access     (o_x87_mem_access),
        .o_x87_is_store       (o_x87_is_store)
    );
    assign o_x87_sti = x87_sti;
    // 66/F2/F3 prefixes select unsupported vector encodings of overlapping opcodes.
    wire logic mopcode_mmx_any = opcode_mmx_any_raw && !prefix_group_3_operand_size &&
                            !prefix_group_1_repeat_equal && !prefix_group_1_repeat_not_equal &&
                            !prefix_group_1_lock_bus;
    assign o_mopcode_mmx_any   = mopcode_mmx_any;
    assign o_mopcode_mmx_emms  = mopcode_mmx_emms;

    // Extension opcode geometry: all MMX/P6 encodings are 0F two-byte forms.
    assign opcode_ext_2byte       = mopcode_sgdt | mopcode_mmx_any |
                              mopcode_x86_CMOVcc |
                              mopcode_x86_CMPXCHG8B |
                              mopcode_x86_SYSENTER |
                              mopcode_x86_SYSEXIT |
                              mopcode_x86_FXSAVE |
                              mopcode_x86_FXRSTOR;
    assign opcode_ext_modrm       = mopcode_x87_esc | mopcode_sgdt | (mopcode_mmx_any & ~mopcode_mmx_emms) |
                              mopcode_x86_CMOVcc |
                              mopcode_x86_CMPXCHG8B |
                              mopcode_x86_FXSAVE |
                              mopcode_x86_FXRSTOR;
    assign opcode_ext_imm8        = mopcode_mmx_PSLLW_imm |
                              mopcode_mmx_PSLLD_imm |
                              mopcode_mmx_PSLLQ_imm |
                              mopcode_mmx_PSRLW_imm |
                              mopcode_mmx_PSRLD_imm |
                              mopcode_mmx_PSRLQ_imm |
                              mopcode_mmx_PSRAW_imm |
                              mopcode_mmx_PSRAD_imm;
    assign o_mopcode_mmx_MOVQ      = mopcode_mmx_MOVQ; // move_64_bit
    assign o_mopcode_mmx_MOVD      = mopcode_mmx_MOVD; // move_32_bit
    assign o_mopcode_mmx_PADDB     = mopcode_mmx_PADDB; // add_packed_8_bit
    assign o_mopcode_mmx_PADDW     = mopcode_mmx_PADDW; // add_packed_16_bit
    assign o_mopcode_mmx_PADDD     = mopcode_mmx_PADDD; // add_packed_32_bit
    assign o_mopcode_mmx_PADDQ     = mopcode_mmx_PADDQ; // add_packed_64_bit
    assign o_mopcode_mmx_PSUBB     = mopcode_mmx_PSUBB; // subtract_packed_8_bit
    assign o_mopcode_mmx_PSUBW     = mopcode_mmx_PSUBW; // subtract_packed_16_bit
    assign o_mopcode_mmx_PSUBD     = mopcode_mmx_PSUBD; // subtract_packed_32_bit
    assign o_mopcode_mmx_PSUBQ     = mopcode_mmx_PSUBQ; // subtract_packed_64_bit
    assign o_mopcode_mmx_PADDSB    = mopcode_mmx_PADDSB; // add_packed_8_bit_signed_saturation
    assign o_mopcode_mmx_PADDSW    = mopcode_mmx_PADDSW; // add_packed_16_bit_signed_saturation
    assign o_mopcode_mmx_PADDUSB   = mopcode_mmx_PADDUSB; // add_packed_8_bit_unsigned_saturation
    assign o_mopcode_mmx_PADDUSW   = mopcode_mmx_PADDUSW; // add_packed_16_bit_unsigned_saturation
    assign o_mopcode_mmx_PSUBSB    = mopcode_mmx_PSUBSB; // subtract_packed_8_bit_signed_saturation
    assign o_mopcode_mmx_PSUBSW    = mopcode_mmx_PSUBSW; // subtract_packed_16_bit_signed_saturation
    assign o_mopcode_mmx_PSUBUSB   = mopcode_mmx_PSUBUSB; // subtract_packed_8_bit_unsigned_saturation
    assign o_mopcode_mmx_PSUBUSW   = mopcode_mmx_PSUBUSW; // subtract_packed_16_bit_unsigned_saturation
    assign o_mopcode_mmx_PMULLW    = mopcode_mmx_PMULLW; // multiply_packed_16_bit_low
    assign o_mopcode_mmx_PMULHW    = mopcode_mmx_PMULHW; // multiply_packed_16_bit_high
    assign o_mopcode_mmx_PMADDWD   = mopcode_mmx_PMADDWD; // multiply_and_add_packed_16_bit
    assign o_mopcode_mmx_PCMPEQB   = mopcode_mmx_PCMPEQB; // compare_packed_8_bit_equal
    assign o_mopcode_mmx_PCMPEQW   = mopcode_mmx_PCMPEQW; // compare_packed_16_bit_equal
    assign o_mopcode_mmx_PCMPEQD   = mopcode_mmx_PCMPEQD; // compare_packed_32_bit_equal
    assign o_mopcode_mmx_PCMPGTB   = mopcode_mmx_PCMPGTB; // compare_packed_8_bit_greater
    assign o_mopcode_mmx_PCMPGTW   = mopcode_mmx_PCMPGTW; // compare_packed_16_bit_greater
    assign o_mopcode_mmx_PCMPGTD   = mopcode_mmx_PCMPGTD; // compare_packed_32_bit_greater
    assign o_mopcode_mmx_PAND      = mopcode_mmx_PAND; // bitwise_and
    assign o_mopcode_mmx_PANDN     = mopcode_mmx_PANDN; // bitwise_and_not
    assign o_mopcode_mmx_POR       = mopcode_mmx_POR; // bitwise_or
    assign o_mopcode_mmx_PXOR      = mopcode_mmx_PXOR; // bitwise_xor
    assign o_mopcode_mmx_PSLLW     = mopcode_mmx_PSLLW; // shift_left_logical_packed_16_bit
    assign o_mopcode_mmx_PSLLD     = mopcode_mmx_PSLLD; // shift_left_logical_packed_32_bit
    assign o_mopcode_mmx_PSLLQ     = mopcode_mmx_PSLLQ; // shift_left_logical_packed_64_bit
    assign o_mopcode_mmx_PSRLW     = mopcode_mmx_PSRLW; // shift_right_logical_packed_16_bit
    assign o_mopcode_mmx_PSRLD     = mopcode_mmx_PSRLD; // shift_right_logical_packed_32_bit
    assign o_mopcode_mmx_PSRLQ     = mopcode_mmx_PSRLQ; // shift_right_logical_packed_64_bit
    assign o_mopcode_mmx_PSRAW     = mopcode_mmx_PSRAW; // shift_right_arithmetic_packed_16_bit
    assign o_mopcode_mmx_PSRAD     = mopcode_mmx_PSRAD; // shift_right_arithmetic_packed_32_bit
    assign o_mopcode_mmx_PSLLW_imm = mopcode_mmx_PSLLW_imm; // shift_left_logical_packed_16_bit
    assign o_mopcode_mmx_PSLLD_imm = mopcode_mmx_PSLLD_imm; // shift_left_logical_packed_32_bit
    assign o_mopcode_mmx_PSLLQ_imm = mopcode_mmx_PSLLQ_imm; // shift_left_logical_packed_64_bit
    assign o_mopcode_mmx_PSRLW_imm = mopcode_mmx_PSRLW_imm; // shift_right_logical_packed_16_bit
    assign o_mopcode_mmx_PSRLD_imm = mopcode_mmx_PSRLD_imm; // shift_right_logical_packed_32_bit
    assign o_mopcode_mmx_PSRLQ_imm = mopcode_mmx_PSRLQ_imm; // shift_right_logical_packed_64_bit
    assign o_mopcode_mmx_PSRAW_imm = mopcode_mmx_PSRAW_imm; // shift_right_arithmetic_packed_16_bit
    assign o_mopcode_mmx_PSRAD_imm = mopcode_mmx_PSRAD_imm; // shift_right_arithmetic_packed_32_bit
    assign o_mopcode_mmx_PACKSSWB  = mopcode_mmx_PACKSSWB; // pack_signed_saturate_16_to_8
    assign o_mopcode_mmx_PACKSSDW  = mopcode_mmx_PACKSSDW; // pack_signed_saturate_32_to_16
    assign o_mopcode_mmx_PACKUSWB  = mopcode_mmx_PACKUSWB; // pack_unsigned_saturate_16_to_8
    assign o_mopcode_mmx_PUNPCKHBW = mopcode_mmx_PUNPCKHBW; // unpack_high_packed_8_to_16
    assign o_mopcode_mmx_PUNPCKHWD = mopcode_mmx_PUNPCKHWD; // unpack_high_packed_16_to_32
    assign o_mopcode_mmx_PUNPCKHDQ = mopcode_mmx_PUNPCKHDQ; // unpack_high_packed_32_to_64
    assign o_mopcode_mmx_PUNPCKLBW = mopcode_mmx_PUNPCKLBW; // unpack_low_packed_8_to_16
    assign o_mopcode_mmx_PUNPCKLWD = mopcode_mmx_PUNPCKLWD; // unpack_low_packed_16_to_32
    assign o_mopcode_mmx_PUNPCKLDQ = mopcode_mmx_PUNPCKLDQ; // unpack_low_packed_32_to_64
    assign o_mopcode_x86_CMOVcc    = mopcode_x86_CMOVcc; // conditional_move
    assign o_mopcode_x86_CMPXCHG8B = mopcode_x86_CMPXCHG8B; // compare_and_exchange_8_bytes
    assign o_mopcode_x86_SYSENTER  = mopcode_x86_SYSENTER; // fast_system_call
    assign o_mopcode_x86_SYSEXIT   = mopcode_x86_SYSEXIT; // fast_system_return
    assign o_mopcode_x86_FXSAVE    = mopcode_x86_FXSAVE; // save_FPU_MMX_state
    assign o_mopcode_x86_FXRSTOR   = mopcode_x86_FXRSTOR; // restore_FPU_MMX_state
    assign o_tttn                 = operand_tttn;
    assign o_eee                  = operand_eee;

    // ============================================================
    // Operand outputs to UOP stage
    // ============================================================
    assign o_dec_displacement = operand_disp_value;
    assign o_dec_immediate    = operand_imm_value;
    // mod=11: r/m encodes a GPR; opcode forms (B8+r etc.) use field gpr.
    // For memory forms (mod != 11) the EA base takes priority over the reg field - the field_gpr_valid signal of ADD/AND/TEST etc.
    // would otherwise mistake ModRM.reg for the AGU base (register operands go through i_eee).
    // mod/rm/base are stale values on instructions without ModRM and must be gated by modrm_present.
    assign o_dec_base_reg_is_present  = operand_modrm_present ?
                                        (operand_base_reg_valid || operand_mod == 2'b11) :
                                        operand_field_gpr_valid;
    assign o_dec_base_reg_index       = operand_modrm_present ?
                                        (operand_mod == 2'b11 ? operand_rm : operand_base_reg_index) :
                                        operand_field_gpr_index;
    assign o_dec_index_reg_is_present = operand_modrm_present && operand_index_reg_valid;
    assign o_dec_index_reg_index      = operand_index_reg_index;
    // Segment override prefix (2E/36/...) wins over ModRM default DS/SS.
    assign o_dec_segment_reg_index = prefix_group_2_segment_override
                                           ? prefix_segment_override_index
                                           : (operand_modrm_present ? operand_seg_reg_index_addr :
                                                                      `index_reg_seg__DS);
    assign o_dec_target_sreg_index = operand_target_sreg_index;
    assign o_dec_sib_scale_factor  = operand_scale;
    assign o_dec_modrm_mod         = operand_mod;
    assign o_gpr_bit_width         = operand_gpr_bit_width;
    assign o_dec_rep               = prefix_group_1_repeat_equal;
    assign o_dec_repne             = prefix_group_1_repeat_not_equal;
    assign o_dec_lock              = prefix_group_1_lock_bus;
    assign o_dec_opsz_32           = i_default_size_32 ^ prefix_group_3_operand_size;
    assign o_dec_addrsz_32         = i_default_size_32 ^ prefix_group_4_address_size;

    // ============================================================
    // Prefix module instantiation (bytes[0:3])
    // ============================================================
    logic [ 3: 0][ 7: 0] prefix_instruction_bytes;
    generate
        genvar gen_prefix_bytes_index;
        for (gen_prefix_bytes_index = 0; gen_prefix_bytes_index < 4; gen_prefix_bytes_index++) begin : gen_prefix_bytes
            assign prefix_instruction_bytes[gen_prefix_bytes_index] = i_ifu_instruction[4'(gen_prefix_bytes_index)];
        end
    endgenerate

    dec_x86_prefix u_prefix (
        .i_instruction                   (prefix_instruction_bytes),
        .o_group_1_lock_bus              (prefix_group_1_lock_bus),
        .o_group_1_repeat_not_equal      (prefix_group_1_repeat_not_equal),
        .o_group_1_repeat_equal          (prefix_group_1_repeat_equal),
        .o_group_1_bound                 (prefix_group_1_bound),
        .o_group_2_segment_override      (prefix_group_2_segment_override),
        .o_group_2_hint_branch_not_taken (prefix_group_2_hint_branch_not_taken),
        .o_group_2_hint_branch_taken     (prefix_group_2_hint_branch_taken),
        .o_group_3_operand_size          (prefix_group_3_operand_size),
        .o_group_4_address_size          (prefix_group_4_address_size),
        .o_group_1_is_present            (prefix_group_1_is_present),
        .o_group_2_is_present            (prefix_group_2_is_present),
        .o_group_3_is_present            (prefix_group_3_is_present),
        .o_group_4_is_present            (prefix_group_4_is_present),
        .o_segment_override_index        (prefix_segment_override_index),
        .o_consume_bytes_prefix_1        (prefix_consume_bytes_prefix_1),
        .o_consume_bytes_prefix_2        (prefix_consume_bytes_prefix_2),
        .o_consume_bytes_prefix_3        (prefix_consume_bytes_prefix_3),
        .o_consume_bytes_prefix_4        (prefix_consume_bytes_prefix_4),
        .o_error                         (prefix_error)
    );

    // ============================================================
    // Opcode module instantiation (bytes[prefix_count:prefix_count+3])
    // ============================================================
    // 4-byte window starting after prefixes (not a single zero-extended byte)
    // Use the live prefix count while sampling the opcode size.
    generate
        genvar gen_opcode_bytes_index;
        for (gen_opcode_bytes_index = 0; gen_opcode_bytes_index < 4; gen_opcode_bytes_index++) begin : gen_opcode_bytes
            assign opcode_instruction_bytes[gen_opcode_bytes_index] = i_ifu_instruction[prefix_byte_count + 4'(gen_opcode_bytes_index)];
        end
    endgenerate

    /* verilator lint_off PINMISSING */
    dec_x86_opcode u_opcode (
        .i_instruction                               (opcode_instruction_bytes),
        .o_opcode_x86_AAA                            (mopcode_aaa),
        .o_opcode_x86_AAD                            (mopcode_aad),
        .o_opcode_x86_AAM                            (mopcode_aam),
        .o_opcode_x86_AAS                            (mopcode_aas),
        .o_opcode_x86_ADC_reg_to_reg_mem             (mopcode_adc_reg_to_reg_mem),
        .o_opcode_x86_ADC_reg_mem_to_reg             (mopcode_adc_reg_mem_to_reg),
        .o_opcode_x86_ADC_imm_to_reg_mem             (mopcode_adc_imm_to_reg_mem),
        .o_opcode_x86_ADC_imm_to_acc                 (mopcode_adc_imm_to_acc),
        .o_opcode_x86_ADD_reg_to_reg_mem             (mopcode_add_reg_to_reg_mem),
        .o_opcode_x86_ADD_reg_mem_to_reg             (mopcode_add_reg_mem_to_reg),
        .o_opcode_x86_ADD_imm_to_reg_mem             (mopcode_add_imm_to_reg_mem),
        .o_opcode_x86_ADD_imm_to_acc                 (mopcode_add_imm_to_acc),
        .o_opcode_x86_AND_reg_to_reg_mem             (mopcode_and_reg_to_reg_mem),
        .o_opcode_x86_AND_reg_mem_to_reg             (mopcode_and_reg_mem_to_reg),
        .o_opcode_x86_AND_imm_to_reg_mem             (mopcode_and_imm_to_reg_mem),
        .o_opcode_x86_AND_imm_to_acc                 (mopcode_and_imm_to_acc),
        .o_opcode_x86_ARPL                           (mopcode_arpl),
        .o_opcode_x86_BOUND                          (mopcode_bound),
        .o_opcode_x86_BSF                            (mopcode_bsf),
        .o_opcode_x86_BSR                            (mopcode_bsr),
        .o_opcode_x86_BSWAP                          (mopcode_bswap),
        .o_opcode_x86_BT_reg_mem_with_imm            (mopcode_bt_imm),
        .o_opcode_x86_BT_reg_mem_with_reg            (mopcode_bt_reg),
        .o_opcode_x86_BTC_reg_mem_with_imm           (mopcode_btc_imm),
        .o_opcode_x86_BTC_reg_mem_with_reg           (mopcode_btc_reg),
        .o_opcode_x86_BTR_reg_mem_with_imm           (mopcode_btr_imm),
        .o_opcode_x86_BTR_reg_mem_with_reg           (mopcode_btr_reg),
        .o_opcode_x86_BTS_reg_mem_with_imm           (mopcode_bts_imm),
        .o_opcode_x86_BTS_reg_mem_with_reg           (mopcode_bts_reg),
        .o_opcode_x86_CALL_in_same_segment_direct    (mopcode_call_near_direct),
        .o_opcode_x86_CALL_in_same_segment_indirect  (mopcode_call_near_indirect),
        .o_opcode_x86_CALL_in_other_segment_direct   (mopcode_call_far_direct),
        .o_opcode_x86_CALL_in_other_segment_indirect (mopcode_call_far_indirect),
        .o_opcode_x86_CBW                            (mopcode_cbw),
        .o_opcode_x86_CDQ                            (mopcode_cdq),
        .o_opcode_x86_CLC                            (mopcode_clc),
        .o_opcode_x86_CLD                            (mopcode_cld),
        .o_opcode_x86_CLI                            (mopcode_cli),
        .o_opcode_x86_CLTS                           (mopcode_clts),
        .o_opcode_x86_CMC                            (mopcode_cmc),
        .o_opcode_x86_CMP_mem_with_reg               (mopcode_cmp_mem_reg),
        .o_opcode_x86_CMP_reg_with_mem               (mopcode_cmp_reg_mem),
        .o_opcode_x86_CMP_imm_with_reg_mem           (mopcode_cmp_imm_reg_mem),
        .o_opcode_x86_CMP_imm_to_acc                 (mopcode_cmp_imm_acc),
        .o_opcode_x86_CMPS                           (mopcode_cmps),
        .o_opcode_x86_CMPXCHG                        (mopcode_cmpxchg),
        .o_opcode_x86_CPUID                          (mopcode_cpuid),
        .o_opcode_x86_CWD                            (mopcode_cwd),
        .o_opcode_x86_CWDE                           (mopcode_cwde),
        .o_opcode_x86_DAA                            (mopcode_daa),
        .o_opcode_x86_DAS                            (mopcode_das),
        .o_opcode_x86_DEC_reg_mem                    (mopcode_dec_reg_mem),
        .o_opcode_x86_DEC_reg                        (mopcode_dec_reg),
        .o_opcode_x86_DIV_acc_by_reg_mem             (mopcode_div),
        .o_opcode_x86_HLT                            (mopcode_hlt),
        .o_opcode_x86_IDIV_acc_by_reg_mem            (mopcode_idiv),
        .o_opcode_x86_IMUL_acc_with_reg_mem          (mopcode_imul_acc),
        .o_opcode_x86_IMUL_reg_with_reg_mem          (mopcode_imul_reg),
        .o_opcode_x86_IMUL_reg_mem_with_imm_to_reg   (mopcode_imul_imm),
        .o_opcode_x86_IN_port_fixed                  (mopcode_in_fixed),
        .o_opcode_x86_IN_port_variable               (mopcode_in_var),
        .o_opcode_x86_INC_reg_mem                    (mopcode_inc_reg_mem),
        .o_opcode_x86_INC_reg                        (mopcode_inc_reg),
        .o_opcode_x86_INS                            (mopcode_ins),
        .o_opcode_str_w                              (mopcode_str_w),
        .o_opcode_x86_INT_n                          (mopcode_int_n),
        .o_opcode_x86_INT_3                          (mopcode_int_3),
        .o_opcode_x86_INT_4                          (mopcode_int_4),
        .o_opcode_x86_INVD                           (mopcode_invd),
        .o_opcode_x86_INVLPG                         (mopcode_invlpg),
        .o_opcode_x86_INVPCID                        (mopcode_invpcid),
        .o_opcode_x86_IRET                           (mopcode_iret),
        .o_opcode_x86_Jcc_short                      (mopcode_jcc_short),
        .o_opcode_x86_Jcc_near                       (mopcode_jcc_near),
        .o_opcode_x86_JCXZ                           (mopcode_jcxz),
        .o_opcode_x86_JMP_to_same_segment_short      (mopcode_jmp_short),
        .o_opcode_x86_JMP_to_same_segment_direct     (mopcode_jmp_near_direct),
        .o_opcode_x86_JMP_to_same_segment_indirect   (mopcode_jmp_near_indirect),
        .o_opcode_x86_JMP_to_other_segment_direct    (mopcode_jmp_far_direct),
        .o_opcode_x86_JMP_to_other_segment_indirect  (mopcode_jmp_far_indirect),
        .o_opcode_x86_LAHF                           (mopcode_lahf),
        .o_opcode_x86_LAR                            (mopcode_lar),
        .o_opcode_x86_LDS                            (mopcode_lds),
        .o_opcode_x86_LEA                            (mopcode_lea),
        .o_opcode_x86_ENTER                          (mopcode_enter),
        .o_opcode_x86_LEAVE                          (mopcode_leave),
        .o_opcode_x86_LES                            (mopcode_les),
        .o_opcode_x86_LFS                            (mopcode_lfs),
        .o_opcode_x86_LGDT                           (mopcode_lgdt),
        .o_opcode_x86_LGS                            (mopcode_lgs),
        .o_opcode_x86_LIDT                           (mopcode_lidt),
        .o_opcode_x86_LLDT                           (mopcode_lldt),
        .o_opcode_x86_LMSW                           (mopcode_lmsw),
        .o_opcode_x86_LODS                           (mopcode_lods),
        .o_opcode_x86_LOOP                           (mopcode_loop),
        .o_opcode_x86_LOOPZ                          (mopcode_loopz),
        .o_opcode_x86_LOOPNZ                         (mopcode_loopnz),
        .o_opcode_x86_LSL                            (mopcode_lsl),
        .o_opcode_x86_LSS                            (mopcode_lss),
        .o_opcode_x86_LTR                            (mopcode_ltr),
        .o_opcode_x86_MOV_reg_to_reg_mem             (mopcode_mov_reg_to_reg_mem),
        .o_opcode_x86_MOV_reg_mem_to_reg             (mopcode_mov_reg_mem_to_reg),
        .o_opcode_x86_MOV_imm_to_reg_mem             (mopcode_mov_imm_to_reg_mem),
        .o_opcode_x86_MOV_imm_to_reg                 (mopcode_mov_imm_to_reg),
        .o_opcode_x86_MOV_mem_to_acc                 (mopcode_mov_mem_to_acc),
        .o_opcode_x86_MOV_acc_to_mem                 (mopcode_mov_acc_to_mem),
        .o_opcode_x86_MOV_CR_from_reg                (mopcode_mov_cr_from_reg),
        .o_opcode_x86_MOV_reg_from_CR                (mopcode_mov_reg_from_cr),
        .o_opcode_x86_MOV_DR_from_reg                (mopcode_mov_dr_from_reg),
        .o_opcode_x86_MOV_reg_from_DR                (mopcode_mov_reg_from_dr),
        .o_opcode_x86_MOV_TR_from_reg                (mopcode_mov_tr_from_reg),
        .o_opcode_x86_MOV_reg_from_TR                (mopcode_mov_reg_from_tr),
        .o_opcode_x86_MOV_reg_mem_to_sreg            (mopcode_mov_reg_mem_to_sreg),
        .o_opcode_x86_MOV_sreg_to_reg_mem            (mopcode_mov_sreg_to_reg_mem),
        .o_opcode_x86_MOVBE_reg_mem_to_reg           (mopcode_movbe_mem_reg),
        .o_opcode_x86_MOVBE_reg_to_reg_mem           (mopcode_movbe_reg_mem),
        .o_opcode_x86_MOVS                           (mopcode_movs),
        .o_opcode_x86_MOVSX_reg_mem_to_reg           (mopcode_movsx),
        .o_opcode_x86_MOVZX_reg_mem_to_reg           (mopcode_movzx),
        .o_opcode_x86_MUL_acc_with_reg_mem           (mopcode_mul),
        .o_opcode_x86_NEG                            (mopcode_neg),
        .o_opcode_x86_NOP                            (mopcode_nop),
        .o_opcode_x86_NOP_multibyte                  (mopcode_nop_multibyte),
        .o_opcode_x86_NOT                            (mopcode_not),
        .o_opcode_x86_OR_reg_to_reg_mem              (mopcode_or_reg_to_reg_mem),
        .o_opcode_x86_OR_reg_mem_to_reg              (mopcode_or_reg_mem_to_reg),
        .o_opcode_x86_OR_imm_to_reg_mem              (mopcode_or_imm_to_reg_mem),
        .o_opcode_x86_OR_imm_to_acc                  (mopcode_or_imm_to_acc),
        .o_opcode_x86_OUT_port_fixed                 (mopcode_out_fixed),
        .o_opcode_x86_OUT_port_variable              (mopcode_out_var),
        .o_opcode_x86_OUTS                           (mopcode_outs),
        .o_opcode_x86_POP_reg_mem                    (mopcode_pop_reg_mem),
        .o_opcode_x86_POP_reg                        (mopcode_pop_reg),
        .o_opcode_x86_POP_sreg_2                     (mopcode_pop_sreg_2),
        .o_opcode_x86_POP_sreg_3                     (mopcode_pop_sreg_3),
        .o_opcode_x86_POPA                           (mopcode_popa),
        .o_opcode_x86_POPF                           (mopcode_popf),
        .o_opcode_x86_PUSH_reg_mem                   (mopcode_push_reg_mem),
        .o_opcode_x86_PUSH_reg                       (mopcode_push_reg),
        .o_opcode_x86_PUSH_sreg_2                    (mopcode_push_sreg_2),
        .o_opcode_x86_PUSH_sreg_3                    (mopcode_push_sreg_3),
        .o_opcode_x86_PUSH_imm                       (mopcode_push_imm),
        .o_opcode_x86_PUSHA                          (mopcode_pusha),
        .o_opcode_x86_PUSHF                          (mopcode_pushf),
        .o_opcode_x86_RCL_reg_mem_by_1               (mopcode_rcl_1),
        .o_opcode_x86_RCL_reg_mem_by_CL              (mopcode_rcl_cl),
        .o_opcode_x86_RCL_reg_mem_by_imm             (mopcode_rcl_imm),
        .o_opcode_x86_RCR_reg_mem_by_1               (mopcode_rcr_1),
        .o_opcode_x86_RCR_reg_mem_by_CL              (mopcode_rcr_cl),
        .o_opcode_x86_RCR_reg_mem_by_imm             (mopcode_rcr_imm),
        .o_opcode_x86_RDMSR                          (mopcode_rdmsr),
        .o_opcode_x86_RDPMC                          (mopcode_rdpmc),
        .o_opcode_x86_RDTSC                          (mopcode_rdtsc),
        .o_opcode_x86_RDTSCP                         (mopcode_rdtscp),
        .o_opcode_x86_RET_near                       (mopcode_ret_near),
        .o_opcode_x86_RET_near_imm                   (mopcode_ret_near_imm),
        .o_opcode_x86_RET_far                        (mopcode_ret_far),
        .o_opcode_x86_RET_far_imm                    (mopcode_ret_far_imm),
        .o_opcode_x86_ROL_reg_mem_by_1               (mopcode_rol_1),
        .o_opcode_x86_ROL_reg_mem_by_CL              (mopcode_rol_cl),
        .o_opcode_x86_ROL_reg_mem_by_imm             (mopcode_rol_imm),
        .o_opcode_x86_ROR_reg_mem_by_1               (mopcode_ror_1),
        .o_opcode_x86_ROR_reg_mem_by_CL              (mopcode_ror_cl),
        .o_opcode_x86_ROR_reg_mem_by_imm             (mopcode_ror_imm),
        .o_opcode_x86_RSM                            (mopcode_rsm),
        .o_opcode_x86_SAHF                           (mopcode_sahf),
        .o_opcode_x86_SAR_reg_mem_by_1               (mopcode_sar_1),
        .o_opcode_x86_SAR_reg_mem_by_CL              (mopcode_sar_cl),
        .o_opcode_x86_SAR_reg_mem_by_imm             (mopcode_sar_imm),
        .o_opcode_x86_SBB_reg_to_reg_mem             (mopcode_sbb_reg_to_reg_mem),
        .o_opcode_x86_SBB_reg_mem_to_reg             (mopcode_sbb_reg_mem_to_reg),
        .o_opcode_x86_SBB_imm_to_reg_mem             (mopcode_sbb_imm_to_reg_mem),
        .o_opcode_x86_SBB_imm_to_acc                 (mopcode_sbb_imm_to_acc),
        .o_opcode_x86_SCAS                           (mopcode_scas),
        .o_opcode_x86_SETcc                          (mopcode_setcc),
        .o_opcode_x86_SGDT                           (mopcode_sgdt),
        .o_opcode_x86_SHL_reg_mem_by_1               (mopcode_shl_1),
        .o_opcode_x86_SHL_reg_mem_by_CL              (mopcode_shl_cl),
        .o_opcode_x86_SHL_reg_mem_by_imm             (mopcode_shl_imm),
        .o_opcode_x86_SHLD_reg_mem_by_imm            (mopcode_shld_imm),
        .o_opcode_x86_SHLD_reg_mem_by_CL             (mopcode_shld_cl),
        .o_opcode_x86_SHR_reg_mem_by_1               (mopcode_shr_1),
        .o_opcode_x86_SHR_reg_mem_by_CL              (mopcode_shr_cl),
        .o_opcode_x86_SHR_reg_mem_by_imm             (mopcode_shr_imm),
        .o_opcode_x86_SHRD_reg_mem_by_imm            (mopcode_shrd_imm),
        .o_opcode_x86_SHRD_reg_mem_by_CL             (mopcode_shrd_cl),
        .o_opcode_x86_SIDT                           (mopcode_sidt),
        .o_opcode_x86_SLDT                           (mopcode_sldt),
        .o_opcode_x86_SMSW                           (mopcode_smsw),
        .o_opcode_x86_STC                            (mopcode_stc),
        .o_opcode_x86_STD                            (mopcode_std),
        .o_opcode_x86_STI                            (mopcode_sti),
        .o_opcode_x86_STOS                           (mopcode_stos),
        .o_opcode_x86_STR                            (mopcode_str),
        .o_opcode_x86_SUB_reg_to_reg_mem             (mopcode_sub_reg_to_reg_mem),
        .o_opcode_x86_SUB_reg_mem_to_reg             (mopcode_sub_reg_mem_to_reg),
        .o_opcode_x86_SUB_imm_to_reg_mem             (mopcode_sub_imm_to_reg_mem),
        .o_opcode_x86_SUB_imm_to_acc                 (mopcode_sub_imm_to_acc),
        .o_opcode_x86_TEST_reg_mem_and_reg           (mopcode_test_reg_mem),
        .o_opcode_x86_TEST_imm_and_reg_mem           (mopcode_test_imm_reg_mem),
        .o_opcode_x86_TEST_imm_to_acc                (mopcode_test_imm_acc),
        .o_opcode_x86_UD0                            (mopcode_ud0),
        .o_opcode_x86_UD1                            (mopcode_ud1),
        .o_opcode_x86_UD2                            (mopcode_ud2),
        .o_opcode_x86_VERR                           (mopcode_verr),
        .o_opcode_x86_VERW                           (mopcode_verw),
        .o_opcode_x86_WAIT                           (mopcode_wait),
        .o_opcode_x86_WBINVD                         (mopcode_wbinvd),
        .o_opcode_x86_WRMSR                          (mopcode_wrmsr),
        .o_opcode_x86_XADD                           (mopcode_xadd),
        .o_opcode_x86_XCHG_reg_mem_with_reg          (mopcode_xchg_reg_mem),
        .o_opcode_x86_XCHG_reg_with_acc_short        (mopcode_xchg_acc),
        .o_opcode_x86_XLAT                           (mopcode_xlat),
        .o_opcode_x86_XOR_reg_to_reg_mem             (mopcode_xor_reg_to_reg_mem),
        .o_opcode_x86_XOR_reg_mem_to_reg             (mopcode_xor_reg_mem_to_reg),
        .o_opcode_x86_XOR_imm_to_reg_mem             (mopcode_xor_imm_to_reg_mem),
        .o_opcode_x86_XOR_imm_to_acc                 (mopcode_xor_imm_to_acc),
        .o_opcode_x86_CMOVcc                         (mopcode_x86_CMOVcc),
        .o_opcode_x86_CMPXCHG8B                      (mopcode_x86_CMPXCHG8B),
        .o_opcode_x86_SYSENTER                       (mopcode_x86_SYSENTER),
        .o_opcode_x86_SYSEXIT                        (mopcode_x86_SYSEXIT),
        .o_opcode_x86_FXSAVE                         (mopcode_x86_FXSAVE),
        .o_opcode_x86_FXRSTOR                        (mopcode_x86_FXRSTOR)
    );
    /* verilator lint_on PINMISSING */

    // x87 ESC opcodes: fine-grained decode via dec_x87_opcode/operand/encode
    dec_x87_opcode u_x87_opcode (
        .i_instruction        (opcode_instruction_bytes),
        .o_opcode_x87_FLD     (x87_op_FLD_load_real),
        .o_opcode_x87_FST     (x87_op_FST_store_real),
        .o_opcode_x87_FSTP    (x87_op_FSTP_store_pop_real),
        .o_opcode_x87_FILD    (x87_op_FILD_load_int),
        .o_opcode_x87_FIST    (x87_op_FIST_store_int),
        .o_opcode_x87_FISTP   (x87_op_FISTP_store_pop_int),
        .o_opcode_x87_FADD    (x87_op_FADD),
        .o_opcode_x87_FMUL    (x87_op_FMUL),
        .o_opcode_x87_FCOM    (x87_op_FCOM),
        .o_opcode_x87_FCOMP   (x87_op_FCOMP),
        .o_opcode_x87_FSUB    (x87_op_FSUB),
        .o_opcode_x87_FSUBR   (x87_op_FSUBR),
        .o_opcode_x87_FDIV    (x87_op_FDIV),
        .o_opcode_x87_FDIVR   (x87_op_FDIVR),
        .o_opcode_x87_FLD_STi (x87_op_FLD_STi),
        .o_opcode_x87_FXCH    (x87_op_FXCH),
        .o_opcode_x87_FFREE   (),
        .o_opcode_x87_FST_STi (x87_op_FST_STi),
        .o_opcode_x87_FINCSTP (),
        .o_opcode_x87_FDECSTP (),
        .o_opcode_x87_FINIT   (x87_op_FINIT),
        .o_opcode_x87_FCLEX   (x87_op_FCLEX),
        .o_opcode_x87_FNSTSW  ()
    );

    dec_x87_operand u_x87_operand (
        .o_op_x87_is_memory    (x87_op_is_memory),
        .o_op_x87_is_reg_stack (),
        .o_op_x87_sti          (x87_sti),
        .o_op_x87_use_st0      (),
        .o_op_x87_use_sti      (),
        .o_op_x87_mem_real32   (),
        .o_op_x87_mem_real64   (),
        .o_op_x87_mem_int16    (),
        .o_op_x87_mem_int32    (),
        .o_op_x87_mem_int64    (),
        .o_op_x87_mem_bcd      (),
        .i_opcode_x87_FLD      (x87_op_FLD_load_real),
        .i_opcode_x87_FST      (x87_op_FST_store_real),
        .i_opcode_x87_FSTP     (x87_op_FSTP_store_pop_real),
        .i_opcode_x87_FILD     (x87_op_FILD_load_int),
        .i_opcode_x87_FIST     (x87_op_FIST_store_int),
        .i_opcode_x87_FISTP    (x87_op_FISTP_store_pop_int),
        .i_opcode_x87_FADD     (x87_op_FADD),
        .i_opcode_x87_FMUL     (x87_op_FMUL),
        .i_opcode_x87_FSUB     (x87_op_FSUB),
        .i_opcode_x87_FDIV     (x87_op_FDIV),
        .i_opcode_x87_FLD_STi  (x87_op_FLD_STi),
        .i_opcode_x87_FXCH     (x87_op_FXCH),
        .i_instruction         (opcode_instruction_bytes)
    );

    dec_x87_encode u_x87_encode (
        .o_x87_any            (x87_any),
        .o_x87_exe_subop      (x87_exe_subop),
        .o_x87_mem_access     (x87_mem_access),
        .o_x87_is_store       (x87_is_store),
        .i_opcode_x87_FLD     (x87_op_FLD_load_real),
        .i_opcode_x87_FST     (x87_op_FST_store_real),
        .i_opcode_x87_FSTP    (x87_op_FSTP_store_pop_real),
        .i_opcode_x87_FILD    (x87_op_FILD_load_int),
        .i_opcode_x87_FIST    (x87_op_FIST_store_int),
        .i_opcode_x87_FISTP   (x87_op_FISTP_store_pop_int),
        .i_opcode_x87_FADD    (x87_op_FADD),
        .i_opcode_x87_FMUL    (x87_op_FMUL),
        .i_opcode_x87_FCOM    (x87_op_FCOM),
        .i_opcode_x87_FCOMP   (x87_op_FCOMP),
        .i_opcode_x87_FSUB    (x87_op_FSUB),
        .i_opcode_x87_FSUBR   (x87_op_FSUBR),
        .i_opcode_x87_FDIV    (x87_op_FDIV),
        .i_opcode_x87_FDIVR   (x87_op_FDIVR),
        .i_opcode_x87_FLD_STi (x87_op_FLD_STi),
        .i_opcode_x87_FXCH    (x87_op_FXCH),
        .i_opcode_x87_FST_STi (x87_op_FST_STi),
        .i_opcode_x87_FINIT   (x87_op_FINIT),
        .i_opcode_x87_FCLEX   (x87_op_FCLEX),
        .i_op_x87_is_memory   (x87_op_is_memory)
    );

    assign mopcode_x87_esc = x87_any |
        ((opcode_instruction_bytes[0][ 7: 4] == 4'hD) &&
         (opcode_instruction_bytes[0][ 3: 0] >= 4'h8));

    dec_mmx_opcode u_mmx_opcode (
        .o_mmx_subop            (o_mmx_subop),
        .o_opcode_mmx_MOVQ      (mopcode_mmx_MOVQ),
        .o_opcode_mmx_MOVD      (mopcode_mmx_MOVD),
        .o_opcode_mmx_PADDB     (mopcode_mmx_PADDB),
        .o_opcode_mmx_PADDW     (mopcode_mmx_PADDW),
        .o_opcode_mmx_PADDD     (mopcode_mmx_PADDD),
        .o_opcode_mmx_PADDQ     (mopcode_mmx_PADDQ),
        .o_opcode_mmx_PSUBB     (mopcode_mmx_PSUBB),
        .o_opcode_mmx_PSUBW     (mopcode_mmx_PSUBW),
        .o_opcode_mmx_PSUBD     (mopcode_mmx_PSUBD),
        .o_opcode_mmx_PSUBQ     (mopcode_mmx_PSUBQ),
        .o_opcode_mmx_PADDSB    (mopcode_mmx_PADDSB),
        .o_opcode_mmx_PADDSW    (mopcode_mmx_PADDSW),
        .o_opcode_mmx_PADDUSB   (mopcode_mmx_PADDUSB),
        .o_opcode_mmx_PADDUSW   (mopcode_mmx_PADDUSW),
        .o_opcode_mmx_PSUBSB    (mopcode_mmx_PSUBSB),
        .o_opcode_mmx_PSUBSW    (mopcode_mmx_PSUBSW),
        .o_opcode_mmx_PSUBUSB   (mopcode_mmx_PSUBUSB),
        .o_opcode_mmx_PSUBUSW   (mopcode_mmx_PSUBUSW),
        .o_opcode_mmx_PMULLW    (mopcode_mmx_PMULLW),
        .o_opcode_mmx_PMULHW    (mopcode_mmx_PMULHW),
        .o_opcode_mmx_PMADDWD   (mopcode_mmx_PMADDWD),
        .o_opcode_mmx_PCMPEQB   (mopcode_mmx_PCMPEQB),
        .o_opcode_mmx_PCMPEQW   (mopcode_mmx_PCMPEQW),
        .o_opcode_mmx_PCMPEQD   (mopcode_mmx_PCMPEQD),
        .o_opcode_mmx_PCMPGTB   (mopcode_mmx_PCMPGTB),
        .o_opcode_mmx_PCMPGTW   (mopcode_mmx_PCMPGTW),
        .o_opcode_mmx_PCMPGTD   (mopcode_mmx_PCMPGTD),
        .o_opcode_mmx_PAND      (mopcode_mmx_PAND),
        .o_opcode_mmx_PANDN     (mopcode_mmx_PANDN),
        .o_opcode_mmx_POR       (mopcode_mmx_POR),
        .o_opcode_mmx_PXOR      (mopcode_mmx_PXOR),
        .o_opcode_mmx_PSLLW     (mopcode_mmx_PSLLW),
        .o_opcode_mmx_PSLLD     (mopcode_mmx_PSLLD),
        .o_opcode_mmx_PSLLQ     (mopcode_mmx_PSLLQ),
        .o_opcode_mmx_PSRLW     (mopcode_mmx_PSRLW),
        .o_opcode_mmx_PSRLD     (mopcode_mmx_PSRLD),
        .o_opcode_mmx_PSRLQ     (mopcode_mmx_PSRLQ),
        .o_opcode_mmx_PSRAW     (mopcode_mmx_PSRAW),
        .o_opcode_mmx_PSRAD     (mopcode_mmx_PSRAD),
        .o_opcode_mmx_PSLLW_imm (mopcode_mmx_PSLLW_imm),
        .o_opcode_mmx_PSLLD_imm (mopcode_mmx_PSLLD_imm),
        .o_opcode_mmx_PSLLQ_imm (mopcode_mmx_PSLLQ_imm),
        .o_opcode_mmx_PSRLW_imm (mopcode_mmx_PSRLW_imm),
        .o_opcode_mmx_PSRLD_imm (mopcode_mmx_PSRLD_imm),
        .o_opcode_mmx_PSRLQ_imm (mopcode_mmx_PSRLQ_imm),
        .o_opcode_mmx_PSRAW_imm (mopcode_mmx_PSRAW_imm),
        .o_opcode_mmx_PSRAD_imm (mopcode_mmx_PSRAD_imm),
        .o_opcode_mmx_PACKSSWB  (mopcode_mmx_PACKSSWB),
        .o_opcode_mmx_PACKSSDW  (mopcode_mmx_PACKSSDW),
        .o_opcode_mmx_PACKUSWB  (mopcode_mmx_PACKUSWB),
        .o_opcode_mmx_PUNPCKHBW (mopcode_mmx_PUNPCKHBW),
        .o_opcode_mmx_PUNPCKHWD (mopcode_mmx_PUNPCKHWD),
        .o_opcode_mmx_PUNPCKHDQ (mopcode_mmx_PUNPCKHDQ),
        .o_opcode_mmx_PUNPCKLBW (mopcode_mmx_PUNPCKLBW),
        .o_opcode_mmx_PUNPCKLWD (mopcode_mmx_PUNPCKLWD),
        .o_opcode_mmx_PUNPCKLDQ (mopcode_mmx_PUNPCKLDQ),
        .o_opcode_mmx_EMMS      (mopcode_mmx_emms),
        .o_opcode_mmx_any       (opcode_mmx_any_raw),
        .i_instruction          (opcode_instruction_bytes)
    );

    // ============================================================
    // Operand module instantiation (bytes[prefix_count ..] includes opcode)
    // Field expects opcode at [0]; disp/imm are sliced after opcode+modrm+sib.
    // ============================================================
    logic [15: 0][ 7: 0] operand_instruction_bytes;
    wire logic [ 3: 0] operand_byte_offset = prefix_byte_count;

    generate
        genvar gen_operand_bytes_index;
        for (gen_operand_bytes_index = 0; gen_operand_bytes_index < 16; gen_operand_bytes_index++) begin : gen_operand_bytes
            assign operand_instruction_bytes[gen_operand_bytes_index] = (int'(operand_byte_offset) + gen_operand_bytes_index < 16) ?
                                                 i_ifu_instruction[4'(int'(operand_byte_offset) + gen_operand_bytes_index)] : 8'h00;
        end
    endgenerate

    /* verilator lint_off PINMISSING */
    /* verilator lint_off PINCONNECTEMPTY */
    dec_x86_operand u_operand (
        .i_instruction_bytes                                                     (operand_instruction_bytes),
        // CS.D (and real-mode default 16): drives ModR/M 16/32 and operand size.
        .i_default_op_size                           ({2'b0, i_default_size_32}),
        .i_opsz_override                             (prefix_group_3_operand_size),
        .i_adsz_override                             (prefix_group_4_address_size),
        .i_opcode_x86_CMOVcc                         (mopcode_x86_CMOVcc),
        .i_opcode_ext_2byte                          (opcode_ext_2byte),
        .i_opcode_ext_modrm                          (opcode_ext_modrm),
        .i_opcode_ext_imm8                           (opcode_ext_imm8),
        .o_tttn                                      (operand_tttn),
        .o_gpr_reg_index_valid                       (operand_field_gpr_valid),
        .o_gpr_reg_index                             (operand_field_gpr_index),
        .o_seg_reg_index_valid                       (),
        .o_seg_reg_index                             (operand_target_sreg_index),
        .o_w_valid                                   (),
        .o_w                                         (),
        .o_s_valid                                   (),
        .o_s                                         (),
        .o_eee                                       (operand_eee),
        .o_modrm_present                             (operand_modrm_present),
        .o_mod                                       (operand_mod),
        .o_rm                                        (operand_rm),
        .o_imm_size_full                             (),
        .o_imm_size_16b                              (),
        .o_imm_size_8b                               (),
        .o_imm_present                               (),
        .o_disp_size_full                            (),
        .o_disp_size_8b                              (),
        .o_disp_present                              (),
        .o_opcode_byte_1                             (operand_opcode_byte_1),
        .o_opcode_byte_2                             (operand_opcode_byte_2),
        .o_opcode_byte_3                             (operand_opcode_byte_3),
        .o_seg_reg_index_addr                        (operand_seg_reg_index_addr),
        .o_base_reg_valid                            (operand_base_reg_valid),
        .o_base_reg_index                            (operand_base_reg_index),
        .o_index_reg_valid                           (operand_index_reg_valid),
        .o_index_reg_index                           (operand_index_reg_index),
        .o_gpr_reg_valid                             (),
        .o_gpr_reg_index_addr                        (),
        .o_gpr_reg_bit_width                         (operand_gpr_bit_width),
        .o_disp_present_addr                         (),
        .o_disp_size_8b_addr                         (),
        .o_disp_size_16b                             (),
        .o_disp_size_32b                             (),
        .o_sib_present                               (),
        .o_scale                                     (operand_scale),
        .o_index_reg_valid_sib                       (),
        .o_index_reg_index_sib                       (),
        .o_base_reg_valid_sib                        (),
        .o_base_reg_index_sib                        (),
        .o_disp_size_1b_sib                          (),
        .o_disp_size_4b_sib                          (),
        .o_ea_undefined                              (),
        .o_disp_value                                (operand_disp_value),
        .o_imm_value                                 (operand_imm_value),
        .o_consume_byte_count                        (operand_consume_byte_count),
        .o_decode_error                              (operand_decode_error),
        .i_opcode_x86_AAA                            (mopcode_aaa),
        .i_opcode_x86_AAD                            (mopcode_aad),
        .i_opcode_x86_AAM                            (mopcode_aam),
        .i_opcode_x86_AAS                            (mopcode_aas),
        .i_opcode_x86_ADC_reg_to_reg_mem             (mopcode_adc_reg_to_reg_mem),
        .i_opcode_x86_ADC_reg_mem_to_reg             (mopcode_adc_reg_mem_to_reg),
        .i_opcode_x86_ADC_imm_to_reg_mem             (mopcode_adc_imm_to_reg_mem),
        .i_opcode_x86_ADC_imm_to_acc                 (mopcode_adc_imm_to_acc),
        .i_opcode_x86_ADD_reg_to_reg_mem             (mopcode_add_reg_to_reg_mem),
        .i_opcode_x86_ADD_reg_mem_to_reg             (mopcode_add_reg_mem_to_reg),
        .i_opcode_x86_ADD_imm_to_reg_mem             (mopcode_add_imm_to_reg_mem),
        .i_opcode_x86_ADD_imm_to_acc                 (mopcode_add_imm_to_acc),
        .i_opcode_x86_AND_reg_to_reg_mem             (mopcode_and_reg_to_reg_mem),
        .i_opcode_x86_AND_reg_mem_to_reg             (mopcode_and_reg_mem_to_reg),
        .i_opcode_x86_AND_imm_to_reg_mem             (mopcode_and_imm_to_reg_mem),
        .i_opcode_x86_AND_imm_to_acc                 (mopcode_and_imm_to_acc),
        .i_opcode_x86_ARPL                           (mopcode_arpl),
        .i_opcode_x86_BOUND                          (mopcode_bound),
        .i_opcode_x86_BSF                            (mopcode_bsf),
        .i_opcode_x86_BSR                            (mopcode_bsr),
        .i_opcode_x86_BSWAP                          (mopcode_bswap),
        .i_opcode_x86_BT_reg_mem_with_imm            (mopcode_bt_imm),
        .i_opcode_x86_BT_reg_mem_with_reg            (mopcode_bt_reg),
        .i_opcode_x86_BTC_reg_mem_with_imm           (mopcode_btc_imm),
        .i_opcode_x86_BTC_reg_mem_with_reg           (mopcode_btc_reg),
        .i_opcode_x86_BTR_reg_mem_with_imm           (mopcode_btr_imm),
        .i_opcode_x86_BTR_reg_mem_with_reg           (mopcode_btr_reg),
        .i_opcode_x86_BTS_reg_mem_with_imm           (mopcode_bts_imm),
        .i_opcode_x86_BTS_reg_mem_with_reg           (mopcode_bts_reg),
        .i_opcode_x86_CALL_in_same_segment_direct    (mopcode_call_near_direct),
        .i_opcode_x86_CALL_in_same_segment_indirect  (mopcode_call_near_indirect),
        .i_opcode_x86_CALL_in_other_segment_direct   (mopcode_call_far_direct),
        .i_opcode_x86_CALL_in_other_segment_indirect (mopcode_call_far_indirect),
        .i_opcode_x86_CBW                            (mopcode_cbw),
        .i_opcode_x86_CDQ                            (mopcode_cdq),
        .i_opcode_x86_CLC                            (mopcode_clc),
        .i_opcode_x86_CLD                            (mopcode_cld),
        .i_opcode_x86_CLI                            (mopcode_cli),
        .i_opcode_x86_CLTS                           (mopcode_clts),
        .i_opcode_x86_CMC                            (mopcode_cmc),
        .i_opcode_x86_CMP_mem_with_reg               (mopcode_cmp_mem_reg),
        .i_opcode_x86_CMP_reg_with_mem               (mopcode_cmp_reg_mem),
        .i_opcode_x86_CMP_imm_with_reg_mem           (mopcode_cmp_imm_reg_mem),
        .i_opcode_x86_CMP                            (mopcode_cmp_imm_acc),
        .i_opcode_x86_CMPS                           (mopcode_cmps),
        .i_opcode_x86_CMPXCHG                        (mopcode_cmpxchg),
        .i_opcode_x86_CPUID                          (mopcode_cpuid),
        .i_opcode_x86_CWD                            (mopcode_cwd),
        .i_opcode_x86_CWDE                           (mopcode_cwde),
        .i_opcode_x86_DAA                            (mopcode_daa),
        .i_opcode_x86_DAS                            (mopcode_das),
        .i_opcode_x86_DEC_reg_mem                    (mopcode_dec_reg_mem),
        .i_opcode_x86_DEC_reg                        (mopcode_dec_reg),
        .i_opcode_x86_DIV_acc_by_reg_mem             (mopcode_div),
        .i_opcode_x86_ENTER                          (mopcode_enter),
        .i_opcode_x86_HLT                            (mopcode_hlt),
        .i_opcode_x86_IDIV_acc_by_reg_mem            (mopcode_idiv),
        .i_opcode_x86_IMUL_acc_with_reg_mem          (mopcode_imul_acc),
        .i_opcode_x86_IMUL_reg_with_reg_mem          (mopcode_imul_reg),
        .i_opcode_x86_IMUL_reg_mem_with_imm_to_reg   (mopcode_imul_imm),
        .i_opcode_x86_IN_port_fixed                  (mopcode_in_fixed),
        .i_opcode_x86_IN_port_variable               (mopcode_in_var),
        .i_opcode_x86_INC_reg_mem                    (mopcode_inc_reg_mem),
        .i_opcode_x86_INC_reg                        (mopcode_inc_reg),
        .i_opcode_x86_INS                            (mopcode_ins),
        .i_opcode_x86_INT_n                          (mopcode_int_n),
        .i_opcode_x86_INT_3                          (mopcode_int_3),
        .i_opcode_x86_INT_4                          (mopcode_int_4),
        .i_opcode_x86_INVD                           (mopcode_invd),
        .i_opcode_x86_INVLPG                         (mopcode_invlpg),
        .i_opcode_x86_INVPCID                        (mopcode_invpcid),
        .i_opcode_x86_IRET                           (mopcode_iret),
        .i_opcode_x86_Jcc_short                      (mopcode_jcc_short),
        .i_opcode_x86_Jcc_near                       (mopcode_jcc_near),
        .i_opcode_x86_JCXZ                           (mopcode_jcxz),
        .i_opcode_x86_JMP_to_same_segment_short      (mopcode_jmp_short),
        .i_opcode_x86_JMP_to_same_segment_direct     (mopcode_jmp_near_direct),
        .i_opcode_x86_JMP_to_same_segment_indirect   (mopcode_jmp_near_indirect),
        .i_opcode_x86_JMP_to_other_segment_direct    (mopcode_jmp_far_direct),
        .i_opcode_x86_JMP_to_other_segment_indirect  (mopcode_jmp_far_indirect),
        .i_opcode_x86_LAHF                           (mopcode_lahf),
        .i_opcode_x86_LAR                            (mopcode_lar),
        .i_opcode_x86_LDS                            (mopcode_lds),
        .i_opcode_x86_LEA                            (mopcode_lea),
        .i_opcode_x86_LEAVE                          (mopcode_leave),
        .i_opcode_x86_LES                            (mopcode_les),
        .i_opcode_x86_LFS                            (mopcode_lfs),
        .i_opcode_x86_LGDT                           (mopcode_lgdt),
        .i_opcode_x86_LGS                            (mopcode_lgs),
        .i_opcode_x86_LIDT                           (mopcode_lidt),
        .i_opcode_x86_LLDT                           (mopcode_lldt),
        .i_opcode_x86_LMSW                           (mopcode_lmsw),
        .i_opcode_x86_LODS                           (mopcode_lods),
        .i_opcode_x86_LOOP                           (mopcode_loop),
        .i_opcode_x86_LOOPZ                          (mopcode_loopz),
        .i_opcode_x86_LOOPNZ                         (mopcode_loopnz),
        .i_opcode_x86_LSL                            (mopcode_lsl),
        .i_opcode_x86_LSS                            (mopcode_lss),
        .i_opcode_x86_LTR                            (mopcode_ltr),
        .i_opcode_x86_MOV_reg_to_reg_mem             (mopcode_mov_reg_to_reg_mem),
        .i_opcode_x86_MOV_reg_mem_to_reg             (mopcode_mov_reg_mem_to_reg),
        .i_opcode_x86_MOV_imm_to_reg_mem             (mopcode_mov_imm_to_reg_mem),
        .i_opcode_x86_MOV_imm_to_reg                 (mopcode_mov_imm_to_reg),
        .i_opcode_x86_MOV_mem_to_acc                 (mopcode_mov_mem_to_acc),
        .i_opcode_x86_MOV_acc_to_mem                 (mopcode_mov_acc_to_mem),
        .i_opcode_x86_MOV_CR_from_reg                (mopcode_mov_cr_from_reg),
        .i_opcode_x86_MOV_reg_from_CR                (mopcode_mov_reg_from_cr),
        .i_opcode_x86_MOV_DR_from_reg                (mopcode_mov_dr_from_reg),
        .i_opcode_x86_MOV_reg_from_DR                (mopcode_mov_reg_from_dr),
        .i_opcode_x86_MOV_TR_from_reg                (mopcode_mov_tr_from_reg),
        .i_opcode_x86_MOV_reg_from_TR                (mopcode_mov_reg_from_tr),
        .i_opcode_x86_MOV_reg_mem_to_sreg            (mopcode_mov_reg_mem_to_sreg),
        .i_opcode_x86_MOV_sreg_to_reg_mem            (mopcode_mov_sreg_to_reg_mem),
        .i_opcode_x86_MOVBE_reg_mem_to_reg           (mopcode_movbe_mem_reg),
        .i_opcode_x86_MOVBE_reg_to_reg_mem           (mopcode_movbe_reg_mem),
        .i_opcode_x86_MOVS                           (mopcode_movs),
        .i_opcode_x86_MOVSX_reg_mem_to_reg           (mopcode_movsx),
        .i_opcode_x86_MOVZX_reg_mem_to_reg           (mopcode_movzx),
        .i_opcode_x86_MUL_acc_with_reg_mem           (mopcode_mul),
        .i_opcode_x86_NEG                            (mopcode_neg),
        .i_opcode_x86_NOP                            (mopcode_nop),
        .i_opcode_x86_NOP_multibyte                  (mopcode_nop_multibyte),
        .i_opcode_x86_NOT                            (mopcode_not),
        .i_opcode_x86_OR_reg_to_reg_mem              (mopcode_or_reg_to_reg_mem),
        .i_opcode_x86_OR_reg_mem_to_reg              (mopcode_or_reg_mem_to_reg),
        .i_opcode_x86_OR_imm_to_reg_mem              (mopcode_or_imm_to_reg_mem),
        .i_opcode_x86_OR_imm_to_acc                  (mopcode_or_imm_to_acc),
        .i_opcode_x86_OUT_port_fixed                 (mopcode_out_fixed),
        .i_opcode_x86_OUT_port_variable              (mopcode_out_var),
        .i_opcode_x86_POP_reg_mem                    (mopcode_pop_reg_mem),
        .i_opcode_x86_POP_reg                        (mopcode_pop_reg),
        .i_opcode_x86_POP_sreg_2                     (mopcode_pop_sreg_2),
        .i_opcode_x86_POP_sreg_3                     (mopcode_pop_sreg_3),
        .i_opcode_x86_POPA                           (mopcode_popa),
        .i_opcode_x86_POPF                           (mopcode_popf),
        .i_opcode_x86_PUSH_reg_mem                   (mopcode_push_reg_mem),
        .i_opcode_x86_PUSH_reg                       (mopcode_push_reg),
        .i_opcode_x86_PUSH_sreg_2                    (mopcode_push_sreg_2),
        .i_opcode_x86_PUSH_sreg_3                    (mopcode_push_sreg_3),
        .i_opcode_x86_PUSH_imm                       (mopcode_push_imm),
        .i_opcode_x86_PUSHA                          (mopcode_pusha),
        .i_opcode_x86_PUSHF                          (mopcode_pushf),
        .i_opcode_x86_RCL_reg_mem_by_1               (mopcode_rcl_1),
        .i_opcode_x86_RCL_reg_mem_by_CL              (mopcode_rcl_cl),
        .i_opcode_x86_RCL_reg_mem_by_imm             (mopcode_rcl_imm),
        .i_opcode_x86_RCR_reg_mem_by_1               (mopcode_rcr_1),
        .i_opcode_x86_RCR_reg_mem_by_CL              (mopcode_rcr_cl),
        .i_opcode_x86_RCR_reg_mem_by_imm             (mopcode_rcr_imm),
        .i_opcode_x86_RDMSR                          (mopcode_rdmsr),
        .i_opcode_x86_RDPMC                          (mopcode_rdpmc),
        .i_opcode_x86_RDTSC                          (mopcode_rdtsc),
        .i_opcode_x86_RDTSCP                         (mopcode_rdtscp),
        .i_opcode_x86_RET_near                       (mopcode_ret_near),
        .i_opcode_x86_RET_near_imm                   (mopcode_ret_near_imm),
        .i_opcode_x86_RET_far                        (mopcode_ret_far),
        .i_opcode_x86_RET_far_imm                    (mopcode_ret_far_imm),
        .i_opcode_x86_ROL_reg_mem_by_1               (mopcode_rol_1),
        .i_opcode_x86_ROL_reg_mem_by_CL              (mopcode_rol_cl),
        .i_opcode_x86_ROL_reg_mem_by_imm             (mopcode_rol_imm),
        .i_opcode_x86_ROR_reg_mem_by_1               (mopcode_ror_1),
        .i_opcode_x86_ROR_reg_mem_by_CL              (mopcode_ror_cl),
        .i_opcode_x86_ROR_reg_mem_by_imm             (mopcode_ror_imm),
        .i_opcode_x86_RSM                            (mopcode_rsm),
        .i_opcode_x86_SAHF                           (mopcode_sahf),
        .i_opcode_x86_SAR_reg_mem_by_1               (mopcode_sar_1),
        .i_opcode_x86_SAR_reg_mem_by_CL              (mopcode_sar_cl),
        .i_opcode_x86_SAR_reg_mem_by_imm             (mopcode_sar_imm),
        .i_opcode_x86_SBB_reg_to_reg_mem             (mopcode_sbb_reg_to_reg_mem),
        .i_opcode_x86_SBB_reg_mem_to_reg             (mopcode_sbb_reg_mem_to_reg),
        .i_opcode_x86_SBB_imm_to_reg_mem             (mopcode_sbb_imm_to_reg_mem),
        .i_opcode_x86_SBB_imm_to_acc                 (mopcode_sbb_imm_to_acc),
        .i_opcode_x86_SCAS                           (mopcode_scas),
        .i_opcode_x86_SETcc                          (mopcode_setcc),
        .i_opcode_x86_SHL_reg_mem_by_1               (mopcode_shl_1),
        .i_opcode_x86_SHL_reg_mem_by_CL              (mopcode_shl_cl),
        .i_opcode_x86_SHL_reg_mem_by_imm             (mopcode_shl_imm),
        .i_opcode_x86_SHLD_reg_mem_by_imm            (mopcode_shld_imm),
        .i_opcode_x86_SHLD_reg_mem_by_CL             (mopcode_shld_cl),
        .i_opcode_x86_SHR_reg_mem_by_1               (mopcode_shr_1),
        .i_opcode_x86_SHR_reg_mem_by_CL              (mopcode_shr_cl),
        .i_opcode_x86_SHR_reg_mem_by_imm             (mopcode_shr_imm),
        .i_opcode_x86_SHRD_reg_mem_by_imm            (mopcode_shrd_imm),
        .i_opcode_x86_SHRD_reg_mem_by_CL             (mopcode_shrd_cl),
        .i_opcode_x86_SIDT                           (mopcode_sidt),
        .i_opcode_x86_SLDT                           (mopcode_sldt),
        .i_opcode_x86_SMSW                           (mopcode_smsw),
        .i_opcode_x86_STC                            (mopcode_stc),
        .i_opcode_x86_STD                            (mopcode_std),
        .i_opcode_x86_STI                            (mopcode_sti),
        .i_opcode_x86_STOS                           (mopcode_stos),
        .i_opcode_x86_STR                            (mopcode_str),
        .i_opcode_x86_SUB_reg_to_reg_mem             (mopcode_sub_reg_to_reg_mem),
        .i_opcode_x86_SUB_reg_mem_to_reg             (mopcode_sub_reg_mem_to_reg),
        .i_opcode_x86_SUB_imm_to_reg_mem             (mopcode_sub_imm_to_reg_mem),
        .i_opcode_x86_SUB_imm_to_acc                 (mopcode_sub_imm_to_acc),
        .i_opcode_x86_TEST_reg_mem_and_reg           (mopcode_test_reg_mem),
        .i_opcode_x86_TEST_imm_and_reg_mem           (mopcode_test_imm_reg_mem),
        .i_opcode_x86_TEST                           (mopcode_test_imm_acc),
        .i_opcode_x86_UD0                            (mopcode_ud0),
        .i_opcode_x86_UD1                            (mopcode_ud1),
        .i_opcode_x86_UD2                            (mopcode_ud2),
        .i_opcode_x86_VERR                           (mopcode_verr),
        .i_opcode_x86_VERW                           (mopcode_verw),
        .i_opcode_x86_WAIT                           (mopcode_wait),
        .i_opcode_x86_WBINVD                         (mopcode_wbinvd),
        .i_opcode_x86_WRMSR                          (mopcode_wrmsr),
        .i_opcode_x86_XADD                           (mopcode_xadd),
        .i_opcode_x86_XCHG_reg_mem_with_reg          (mopcode_xchg_reg_mem),
        .i_opcode_x86_XCHG_reg_with_acc_short        (mopcode_xchg_acc),
        .i_opcode_x86_XLAT                           (mopcode_xlat),
        .i_opcode_x86_XOR_reg_to_reg_mem             (mopcode_xor_reg_to_reg_mem),
        .i_opcode_x86_XOR_reg_mem_to_reg             (mopcode_xor_reg_mem_to_reg),
        .i_opcode_x86_XOR_imm_to_reg_mem             (mopcode_xor_imm_to_reg_mem),
        .i_opcode_x86_XOR_imm_to_acc                 (mopcode_xor_imm_to_acc)
    );
    /* verilator lint_on PINCONNECTEMPTY */
    /* verilator lint_on PINMISSING */

    // ============================================================
    // MMX sub-opcode encoders and store-direction detection
    // ============================================================
    wire logic [ 7: 0] opcode_byte1      = opcode_instruction_bytes[1];
    wire logic         opcode_modrm_reg3 = (opcode_instruction_bytes[2][5: 3] == 3'b011);

    assign o_mmx_mem_store = (opcode_byte1 == 8'h7F) | (opcode_byte1 == 8'h7E);

endmodule
