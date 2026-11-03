// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without tmp_restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : stage_5_exu.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Execute unit — receives micro_op_t and operand data from
//                stage_4_reg, decodes uop to sub-unit control signals,
//                dispatches to ALU/branch/muldiv/FPU/AGU/LSU
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module stage_5_exu (
    // =========================
    // Pipeline handshake
    // =========================
    input  logic                i_uop_valid,
    input  micro_op_t           i_uop,
    output logic                o_stage_ready,
    output logic                o_stage_valid,
    output logic                o_multicycle_stall,
    input  logic                i_wrb_ready,

    input  logic                i_mem_done,
    input  logic [31: 0]        i_mem_rdata,
    input  logic [31: 0]        i_gdtr_base,
    input  logic [15: 0]        i_gdtr_limit,
    input  logic [31: 0]        i_idtr_base,
    input  logic [15: 0]        i_idtr_limit,

    // =========================
    // Operand data from stage_4_reg
    // =========================
    input  logic [31: 0]        i_src1_data,
    input  logic [31: 0]        i_src2_data,
    input  logic [31: 0]        i_src3_data,
    input  logic [31: 0]        i_gpr_eax,
    input  logic [31: 0]        i_gpr_ebx,
    input  logic [31: 0]        i_gpr_edx,
    input  logic [31: 0]        i_gpr_esp,
    input  logic [31: 0]        i_gpr_ebp,
    input  logic [31: 0]        i_gpr_ecx,
    input  logic [31: 0]        i_gpr_esi,
    input  logic [31: 0]        i_gpr_edi,
    input  logic [31: 0]        i_cr0_data,
    input  logic [31: 0]        i_eip,
    input  logic [15: 0]        i_cs_selector,
    input  logic [ 5: 0][15: 0] i_segment_selector,
    input  logic                i_slu_ready,

    // =========================
    // Flag inputs from stage_4_reg
    // =========================
    input  logic                i_cf,
    input  logic                i_pf,
    input  logic                i_af,
    input  logic                i_zf,
    input  logic                i_sf,
    input  logic                i_of,
    input  logic                i_if_flag,
    input  logic                i_df,
    input  logic [ 1: 0]        i_iopl,

    // =========================
    // Write-back outputs to i486_cpu_core
    // =========================
    output logic                o_wrb_gpr_enable_EAX,
    output logic                o_wrb_gpr_enable_AX,
    output logic                o_wrb_gpr_enable_AL,
    output logic                o_wrb_gpr_enable_AH,
    output logic                o_wrb_gpr_enable_EBX,
    output logic                o_wrb_gpr_enable_BX,
    output logic                o_wrb_gpr_enable_BL,
    output logic                o_wrb_gpr_enable_BH,
    output logic                o_wrb_gpr_enable_ECX,
    output logic                o_wrb_gpr_enable_CX,
    output logic                o_wrb_gpr_enable_CL,
    output logic                o_wrb_gpr_enable_CH,
    output logic                o_wrb_gpr_enable_EDX,
    output logic                o_wrb_gpr_enable_DX,
    output logic                o_wrb_gpr_enable_DL,
    output logic                o_wrb_gpr_enable_DH,
    output logic                o_wrb_gpr_enable_ESP,
    output logic                o_wrb_gpr_enable_SP,
    output logic                o_wrb_gpr_enable_EBP,
    output logic                o_wrb_gpr_enable_BP,
    output logic                o_wrb_gpr_enable_ESI,
    output logic                o_wrb_gpr_enable_SI,
    output logic                o_wrb_gpr_enable_EDI,
    output logic                o_wrb_gpr_enable_DI,
    output logic [31: 0]        o_wrb_gpr_data_EAX,
    output logic [15: 0]        o_wrb_gpr_data_AX,
    output logic [ 7: 0]        o_wrb_gpr_data_AL,
    output logic [ 7: 0]        o_wrb_gpr_data_AH,
    output logic [31: 0]        o_wrb_gpr_data_EBX,
    output logic [15: 0]        o_wrb_gpr_data_BX,
    output logic [ 7: 0]        o_wrb_gpr_data_BL,
    output logic [ 7: 0]        o_wrb_gpr_data_BH,
    output logic [31: 0]        o_wrb_gpr_data_ECX,
    output logic [15: 0]        o_wrb_gpr_data_CX,
    output logic [ 7: 0]        o_wrb_gpr_data_CL,
    output logic [ 7: 0]        o_wrb_gpr_data_CH,
    output logic [31: 0]        o_wrb_gpr_data_EDX,
    output logic [15: 0]        o_wrb_gpr_data_DX,
    output logic [ 7: 0]        o_wrb_gpr_data_DL,
    output logic [ 7: 0]        o_wrb_gpr_data_DH,
    output logic [31: 0]        o_wrb_gpr_data_ESP,
    output logic [15: 0]        o_wrb_gpr_data_SP,
    output logic [31: 0]        o_wrb_gpr_data_EBP,
    output logic [15: 0]        o_wrb_gpr_data_BP,
    output logic [31: 0]        o_wrb_gpr_data_ESI,
    output logic [15: 0]        o_wrb_gpr_data_SI,
    output logic [31: 0]        o_wrb_gpr_data_EDI,
    output logic [15: 0]        o_wrb_gpr_data_DI,
    output logic                o_wrb_seg_enable_es,
    output logic                o_wrb_seg_enable_cs,
    output logic                o_wrb_seg_enable_ss,
    output logic                o_wrb_seg_enable_ds,
    output logic                o_wrb_seg_enable_fs,
    output logic                o_wrb_seg_enable_gs,
    output logic [15: 0]        o_wrb_seg_selector,
    output logic [63: 0]        o_wrb_seg_descriptor,

    output logic                o_seg_load_valid,
    output logic [ 1: 0]        o_seg_load_op_type,
    output logic [ 2: 0]        o_seg_load_target_index,
    output logic [15: 0]        o_seg_load_selector,
    output logic [31: 0]        o_seg_load_far_offset,
    output logic [15: 0]        o_seg_load_far_selector,

    output logic                o_exc_ud_valid,
    output logic                o_exc_de_valid,

    output logic                o_far_ret_new_esp_valid,
    output logic [31: 0]        o_far_ret_new_esp,
    output logic                o_wrb_flags_enable,
    output logic [31: 0]        o_wrb_flags_data,
    output logic                o_wrb_ip_enable,
    output logic [31: 0]        o_wrb_ip_data,

    output logic                o_gdtr_write_enable,
    output logic [15: 0]        o_gdtr_write_limit,
    output logic [31: 0]        o_gdtr_write_base,
    output logic                o_idtr_write_enable,
    output logic [15: 0]        o_idtr_write_limit,
    output logic [31: 0]        o_idtr_write_base,
    output logic                o_cr_write_enable,
    output logic [ 2: 0]        o_cr_write_index,
    output logic [31: 0]        o_cr_write_data,
    output logic                o_invalidate_cache,
    output logic                o_wbinvd,
    output logic                o_data_io_access,

    output logic                o_mem_valid,
    output logic                o_mem_write_enable,
    output logic [ 1: 0]        o_mem_size,
    output logic [31: 0]        o_mem_address,
    output logic [31: 0]        o_mem_write_data,
    // MOVS load phase forces DS while uop_seg_index stays ES for the store.
    output logic                o_lsu_seg_force,
    output logic [ 2: 0]        o_lsu_seg_index,

    input  logic [79: 0]        i_fpu_st0,
    input  logic [79: 0]        i_fpu_st1,
    input  logic [79: 0]        i_fpu_st2,
    input  logic [79: 0]        i_fpu_st3,
    input  logic [79: 0]        i_fpu_st4,
    input  logic [79: 0]        i_fpu_st5,
    input  logic [79: 0]        i_fpu_st6,
    input  logic [79: 0]        i_fpu_st7,
    input  logic [15: 0]        i_fpu_fcw,
    input  logic [15: 0]        i_fpu_fsw,
    output logic                o_fpu_st0_we,
    output logic [79: 0]        o_fpu_st0_wdata,
    output logic                o_fpu_st1_we,
    output logic [79: 0]        o_fpu_st1_wdata,
    output logic                o_fpu_st2_we,
    output logic [79: 0]        o_fpu_st2_wdata,
    output logic                o_fpu_st3_we,
    output logic [79: 0]        o_fpu_st3_wdata,
    output logic                o_fpu_st4_we,
    output logic [79: 0]        o_fpu_st4_wdata,
    output logic                o_fpu_st5_we,
    output logic [79: 0]        o_fpu_st5_wdata,
    output logic                o_fpu_st6_we,
    output logic [79: 0]        o_fpu_st6_wdata,
    output logic                o_fpu_st7_we,
    output logic [79: 0]        o_fpu_st7_wdata,
    output logic                o_fpu_fsw_we,
    output logic [15: 0]        o_fpu_fsw_wdata,
    output logic                o_fpu_exception,

    output logic                o_software_int_valid,
    output logic [ 7: 0]        o_software_int_vector,
    output logic [31: 0]        o_software_int_eip,
    output logic                o_iret_valid,

    // =========================
    // Clock and tmp_reset
    // =========================
    input  logic                clk,
    input  logic                rst_n
);

    logic [31: 0] src1_data;
    logic [31: 0] src2_data;
    logic [31: 0] src3_data;
    logic [31: 0] immediate;
    logic [31: 0] displacement;
    logic [ 2: 0] dest_reg;
    logic [ 3: 0] tttn;
    logic         has_imm;
    logic         has_disp;
    logic         mem_access;
    logic         is_store;
    logic [ 5: 0] uop_opcode;

    logic [31: 0] tmp_result;
    logic         new_cf;
    logic         new_pf;
    logic         new_af;
    logic         new_zf;
    logic         new_sf;
    logic         new_of;
    logic [31: 0] flags_data;
    logic [31: 0] eflags_base;
    // Preserve system flags across ALU flag writes (IF/DF/IOPL).
    assign eflags_base = {14'h0, 1'b0, 1'b0, 1'b0, 1'b0, i_iopl, 1'b0,
                          i_df, i_if_flag, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0,
                          1'b0, 1'b0, 1'b1, 1'b0};
    logic         write_gpr;
    logic         write_flags;
    logic         write_ip;
    logic [31: 0] ip_data;
    logic         mem_valid;
    logic         mem_write_enable;
    logic [31: 0] mem_address;
    logic [31: 0] mem_write_data;

    logic         load_pending_r;
    logic         seg_load_pending_r;
    logic         seg_load_complete_r;
    logic [ 2: 0] load_dest_r;
    logic         load_complete_we;
    logic [31: 0] load_complete_data;
    logic         mem_op_complete_r;
    logic [ 7: 0] mem_op_gen_r;
    logic [ 7: 0] mem_op_complete_gen_r;
    logic         alu_wb_done_r;
    logic         ret_redirect_r;
    logic         ret_redirect_bubble_r;
    logic         misc_load_pending_r;
    logic [ 7: 0] misc_subcode_r;
    logic         ret_pending_r;
    logic [ 1: 0] far_ind_step_r;
    // MOVS dual-pointer: phase0=load DS:SI, phase1=store ES:DI; may loop on REP.
    logic         movs_active_r;
    logic         movs_store_phase_r;
    logic [31: 0] movs_data_r;
    logic [31: 0] movs_si_r;
    logic [31: 0] movs_di_r;
    logic [31: 0] movs_cx_r;
    logic         movs_rep_r;
    logic [ 1: 0] movs_size_r;
    logic         movs_df_r;
    logic         movs_finish_r;
    logic         alu_rmw_store_r; // ADD/SUB imm → mem: load done, store pending
    logic [31: 0] alu_rmw_data_r;
    // PUSHA/POPA 多拍栈 FSM（60/61：8 寄存器压弹，ESP 槽跳过）
    logic         pusha_active_r;
    logic         pusha_is_popa_r;
    logic [ 3: 0] pusha_step_r;
    logic [31: 0] pusha_esp_base_r;
    logic [ 1: 0] pusha_size_r;
    logic [31: 0] pusha_size_bytes;
    logic [31: 0] pusha_push_data;
    logic         pusha_finish_r;
    // ENTER 多拍栈 FSM（C8：push EBP；level>0 复制高层帧指针；ESP -= alloc）
    logic         enter_active_r;
    logic [ 5: 0] enter_step_r;
    logic [ 5: 0] enter_level_r;
    logic [31: 0] enter_frame_r;
    logic [31: 0] enter_top_r;
    logic [31: 0] enter_alloc_r;
    logic [ 1: 0] enter_size_r;
    logic [31: 0] enter_size_bytes;
    logic [31: 0] enter_data_r;
    logic         enter_load_phase_r;
    logic [31: 0] far_ind_offset_r;
    logic [31: 0] far_ind_addr_r;
    // LGDT/LIDT beat2: set when beat0 is latched and addr+4 is issued; next mem_done
    // commits base[31:16]. Arm after one cycle so beat0's done/rdata cannot commit.
    // (Do not use rdata!=beat0: real-mode IDT base=0 makes beat1==0 while a stale
    //  beat0 replay of limit|base_lo can hang LIDT forever.)
    logic         far_ind_beat2_issued_r;
    logic         far_ind_beat2_arm_r;
    logic         far_ind_beat2_gap_r;
    logic [31: 0] far_ind_hi_r;
    logic         far_ind_gdtr_commit_r;
    logic         far_ind_beat2_ok;
    logic         seg_load_valid;
    logic [ 1: 0] seg_load_op_type;
    logic [ 2: 0] seg_load_target_index;
    logic [15: 0] seg_load_selector;
    logic [31: 0] seg_load_far_offset;
    logic [15: 0] seg_load_far_selector;
    logic         far_call_pending_r;
    logic [ 1: 0] far_call_step_r;
    logic [31: 0] far_call_esp_base_r;
    logic [31: 0] far_call_far_offset_r;
    logic [15: 0] far_call_far_selector_r;
    logic         far_ret_new_esp_valid;
    // Hold mem request while waiting for LSU/memory_stage (comb path clears when pending)
    logic         mem_hold_valid_r;
    logic         mem_hold_we_r;
    logic         mem_hold_io_r;
    logic [31: 0] mem_hold_addr_r;
    logic [31: 0] mem_hold_wdata_r;
    logic [31: 0] far_ret_new_esp;
    logic         exc_ud_valid;
    logic         exc_de_valid;

    // Sticky complete is tagged with mem_op_gen so a later uop (pipe always
    // valid) cannot inherit the previous op's complete and skip its own issue.
    // gen_eff bumps combinationally on uop change so the new op can issue
    // the same cycle it arrives (NBA alone would leave one dead cycle with
    // stale moc_eff=1).
    logic [63: 0] uop_fp;
    logic [63: 0] uop_fp_r;
    logic         uop_changed;
    logic [ 7: 0] mem_op_gen_eff;
    logic         mem_op_complete_eff;
    // Include src1/has_imm/EIP[7:0] so consecutive identical PUSH encodings at
    // different PCs stay distinct (SeaBIOS insert_e820 / function prologs).
    // Do NOT fingerprint live ESP: PUSH/PUSH_SEG write ESP on mem_done, which
    // looked like a new uop, cleared sticky complete, and re-issued forever
    // (irqentry_arg hung on `push ds` at F000:D884 while ESP drained).
    assign uop_fp = {13'b0, i_uop.uop_opcode, i_uop.uop_dest_reg,
                     i_uop.uop_src1_reg, i_uop.uop_has_imm,
                     i_eip[7: 0], i_uop.uop_immediate[23: 0]};
    assign uop_changed = i_uop_valid & (uop_fp != uop_fp_r);
    assign mem_op_gen_eff = mem_op_gen_r + (uop_changed ? 8'd1 : 8'd0);
    // ALU / register Jcc after IN/OUT must not inherit sticky complete.
    // Memory JMP/CALL (FF /4) still need sticky complete so the load is not
    // re-issued forever (SeaBIOS putc: jmp *(%eax) into BIOS ROM).
    // Mem-form ADD/SUB must KEEP sticky — excluding them left mem_valid=1 with
    // mem_op_complete_r=1 so load_pending never armed (FreeDOS ADD SI,[BP+disp]).
    assign mem_op_complete_eff = mem_op_complete_r &
                                 (mem_op_complete_gen_r == mem_op_gen_eff) &
                                 // 寄存器形式（~mem_access）不吃 sticky——历史上这些
                                 // 操作无内存形式；内存形式完成后必须靠 sticky 停止重发
                                 ~((uop_opcode == `UOP_NOT) & ~mem_access) &
                                 ~((uop_opcode == `UOP_TEST) & ~mem_access) &
                                 ~((uop_opcode == `UOP_BRANCH) & ~mem_access) &
                                 ~((uop_opcode == `UOP_AND) & ~mem_access) &
                                 ~((uop_opcode == `UOP_OR) & ~mem_access) &
                                 ~((uop_opcode == `UOP_XOR) & ~mem_access) &
                                 ~((uop_opcode == `UOP_ADD) & ~mem_access) &
                                 ~((uop_opcode == `UOP_SUB) & ~mem_access) &
                                 ~((uop_opcode == `UOP_INC) & ~mem_access) &
                                 ~((uop_opcode == `UOP_DEC) & ~mem_access);

    assign far_ind_beat2_ok =
        far_ind_beat2_issued_r &&
        far_ind_beat2_arm_r &&
        (far_ind_step_r != 2'd0) &&
        (mem_hold_addr_r == (far_ind_addr_r + 32'd4));

    logic         mov_seg_real_enable;
    logic [ 2: 0] mov_seg_real_index;
    logic [15: 0] mov_seg_real_selector;

    logic         gdtr_we;
    logic [15: 0] gdtr_limit;
    logic [31: 0] gdtr_base;
    logic         idtr_we;
    logic [15: 0] idtr_limit;
    logic [31: 0] idtr_base;
    logic         cr_we;
    logic [ 2: 0] cr_index;
    logic [31: 0] cr_data;
    logic         inv_cache;
    logic         wbinvd_cmd;
    logic         data_io_access;
    logic         software_int_valid;
    logic [ 7: 0] software_int_vector;
    logic [31: 0] software_int_eip;
    logic         iret_valid;

    logic         x87_valid;
    logic [79: 0] x87_st0_out;
    logic [79: 0] x87_st1_out;
    logic [79: 0] x87_st2_out;
    logic [79: 0] x87_st3_out;
    logic [79: 0] x87_st4_out;
    logic [79: 0] x87_st5_out;
    logic [79: 0] x87_st6_out;
    logic [79: 0] x87_st7_out;
    logic         x87_st0_we;
    logic         x87_st1_we;
    logic         x87_st2_we;
    logic         x87_st3_we;
    logic         x87_st4_we;
    logic         x87_st5_we;
    logic         x87_st6_we;
    logic         x87_st7_we;
    logic [15: 0] x87_fsw_out;
    logic         x87_fsw_we;
    exu_result_t  x87_result;

    logic [31: 0] cpuid_eax;
    logic [31: 0] cpuid_ebx;
    logic [31: 0] cpuid_ecx;
    logic [31: 0] cpuid_edx;

    assign src1_data = i_src1_data;
    assign src2_data = i_src2_data;
    assign src3_data = i_src3_data;
    assign immediate = i_uop.uop_immediate;
    assign displacement = i_uop.uop_displacement;
    assign dest_reg = i_uop.uop_dest_reg;
    assign tttn = i_uop.uop_tttn;
    assign has_imm = i_uop.uop_has_imm;
    assign has_disp = i_uop.uop_has_disp;
    assign mem_access = i_uop.uop_mem_access;
    assign is_store = i_uop.uop_is_store;
    assign uop_opcode = i_uop.uop_opcode;
    logic [ 1: 0] string_kind;
    logic         string_is_movs;
    logic [31: 0] string_elem_bytes;
    logic [31: 0] string_step;
    assign string_kind    = i_uop.uop_immediate[3: 2];
    assign string_is_movs = (uop_opcode == `UOP_STRING) &
                            (string_kind == `STRING_KIND_MOVS);
    always_comb begin
        unique case (i_uop.uop_mem_size)
            2'b00:   string_elem_bytes = 32'd1;
            2'b01:   string_elem_bytes = 32'd2;
            default: string_elem_bytes = 32'd4;
        endcase
    end
    assign string_step = i_df ? (~string_elem_bytes + 32'd1) : string_elem_bytes;
    // EA = base + (index << scale) + disp. Index-only SIB (e.g. jmp *disp(,%ecx,4))
    // uses agu_index + src2; plain [reg] uses agu_base + src1.
    logic [31: 0] agu_addr;
    logic [31: 0] agu_index_term;
    assign agu_index_term = i_uop.uop_agu_index ?
                            (src2_data << i_uop.uop_sib_scale) : 32'h0;
    assign agu_addr = (i_uop.uop_agu_base ? src1_data : 32'h0) +
                      agu_index_term +
                      (has_disp ? displacement : 32'h0);

    // Lane-select mem operand for MUL/DIV (cache returns aligned dword).
    logic [31: 0] muldiv_mem_lane;
    logic [31: 0] muldiv_mem_op;
    always_comb begin
        unique case (mem_hold_addr_r[1: 0])
            2'b00:   muldiv_mem_lane = i_mem_rdata;
            2'b01:   muldiv_mem_lane = { 8'h0, i_mem_rdata[31: 8]};
            2'b10:   muldiv_mem_lane = {16'h0, i_mem_rdata[31:16]};
            default: muldiv_mem_lane = {24'h0, i_mem_rdata[31:24]};
        endcase
        unique case (i_uop.uop_mem_size)
            2'b00:   muldiv_mem_op = {24'h0, muldiv_mem_lane[7: 0]};
            2'b01:   muldiv_mem_op = {16'h0, muldiv_mem_lane[15: 0]};
            default: muldiv_mem_op = muldiv_mem_lane;
        endcase
    end

    // ============================================================
    // ALU 统一操作数掩码 / 大小感知标志计算
    // dispatcher（寄存器形式）与内存完成路径共用：
    //   - 字节 op 提取 [7:0] 或（*H 寄存器）[15:8]；16 位取 [15:0]
    //   - ADD/ADC 与 SUB/SBB/CMP 的 CF/OF/ZF/SF/PF/AF 全部按宽度计算
    // ============================================================
    function automatic logic [31: 0] f_lane_extract (
        input logic [31: 0] val,
        input logic [ 1: 0] size,
        input logic         high
    );
        unique case (size)
            2'b00:   f_lane_extract = {24'h0, high ? val[15: 8] : val[7: 0]};
            2'b01:   f_lane_extract = {16'h0, val[15: 0]};
            default: f_lane_extract = val;
        endcase
    endfunction

    logic         alu_mask_en;
    logic [ 1: 0] alu_size;
    logic         alu_sign_bit;
    logic [31: 0] alu_a;
    logic [31: 0] alu_b;
    logic         alu_ci;
    logic [32: 0] alu_sum33;
    logic [32: 0] alu_diff33;
    logic [31: 0] alu_res;
    logic         alu_cf;
    logic         alu_of;
    logic         alu_af;
    logic         alu_zf;
    logic         alu_sf;
    logic         alu_pf;
    logic         alu_is_sub;   // 减法类（SUB/SBB/CMP/DEC/NEG）
    logic         alu_is_logic; // 逻辑类（AND/OR/XOR/TEST）
    logic         alu_no_flags; // NOT

    assign alu_mask_en = exu_opcode_is_alu(uop_opcode) | (uop_opcode == `UOP_MOV) |
                         ((uop_opcode == `UOP_MISC) & (immediate[7: 0] == `MISC_SUB_XLAT));
    assign alu_size    = i_uop.uop_mem_size;
    assign alu_sign_bit = (alu_size == 2'b00) ? 7 : (alu_size == 2'b01) ? 15 : 31;
    // 内存形式 ALU 完成拍：a/b 切到「内存操作数 vs 寄存器值」；其余拍用 RF 数据
    logic         alu_done_beat;
    logic         alu_load_dir;
    logic [31: 0] alu_mem_val;
    logic [31: 0] alu_reg_val;
    assign alu_done_beat = load_pending_r & i_mem_done & exu_opcode_is_alu(uop_opcode) &
                           mem_access;
    assign alu_load_dir  = ~has_imm & immediate[8];
    assign alu_mem_val   = f_lane_extract(muldiv_mem_op, alu_size, 1'b0);
    assign alu_reg_val   = has_imm ? f_lane_extract(immediate, alu_size, 1'b0) :
                           f_lane_extract(src3_data, alu_size, i_uop.uop_reg_high);
    // dispatcher（寄存器形式）输入：src1=r/m（dest），src2/imm=寄存器域
    assign alu_a = alu_done_beat ? (alu_load_dir ? alu_reg_val : alu_mem_val) :
                   f_lane_extract(src1_data, alu_size, i_uop.uop_rm_high);
    assign alu_b = alu_done_beat ? (alu_load_dir ? alu_mem_val : alu_reg_val) :
                   ((uop_opcode == `UOP_NEG) ? 32'h0 :
                    (has_imm ? f_lane_extract(immediate, alu_size, 1'b0) :
                     f_lane_extract(src2_data, alu_size, i_uop.uop_reg_high)));
    assign alu_ci = ((uop_opcode == `UOP_ADC) | (uop_opcode == `UOP_SBB)) ?
                    (alu_done_beat ? i_cf : i_cf) : 1'b0;
    assign alu_is_sub = (uop_opcode == `UOP_SUB) | (uop_opcode == `UOP_SBB) |
                        (uop_opcode == `UOP_CMP) | (uop_opcode == `UOP_DEC) |
                        (uop_opcode == `UOP_NEG);
    assign alu_is_logic = (uop_opcode == `UOP_AND) | (uop_opcode == `UOP_OR) |
                          (uop_opcode == `UOP_XOR) | (uop_opcode == `UOP_TEST);
    assign alu_no_flags = (uop_opcode == `UOP_NOT);

    assign alu_sum33  = {1'b0, alu_a} + {1'b0, alu_b} + {32'h0, alu_ci};
    assign alu_diff33 = {1'b0, alu_a} - {1'b0, alu_b} - {32'h0, alu_ci};

    always_comb begin
        alu_res = 32'd0;
        alu_cf  = 1'b0;
        alu_of  = 1'b0;
        alu_af  = 1'b0;
        alu_zf  = 1'b0;
        alu_sf  = 1'b0;
        alu_pf  = 1'b0;
        if (alu_mask_en) begin
            unique case (uop_opcode)
                `UOP_ADD, `UOP_ADC: begin
                    alu_res = alu_sum33[31: 0];
                    alu_cf  = (alu_size == 2'b00) ? alu_sum33[8] :
                              (alu_size == 2'b01) ? alu_sum33[16] : alu_sum33[32];
                    alu_of  = ((alu_a[alu_sign_bit] == alu_b[alu_sign_bit]) &
                               (alu_res[alu_sign_bit] != alu_a[alu_sign_bit]));
                    alu_af  = (alu_a[3: 0] + alu_b[3: 0] + {3'h0, alu_ci}) >> 4;
                end
                `UOP_SUB, `UOP_SBB, `UOP_CMP, `UOP_NEG: begin
                    alu_res = alu_diff33[31: 0];
                    alu_cf  = (alu_size == 2'b00) ? alu_diff33[8] :
                              (alu_size == 2'b01) ? alu_diff33[16] : alu_diff33[32];
                    // NEG: CF = (operand != 0)
                    if ((uop_opcode == `UOP_NEG) && (alu_size != 2'b01))
                        alu_cf = (alu_size == 2'b00) ? (alu_a[7: 0] != 8'h0) :
                                                        (alu_a != 32'h0);
                    alu_of  = ((alu_a[alu_sign_bit] != alu_b[alu_sign_bit]) &
                               (alu_res[alu_sign_bit] != alu_a[alu_sign_bit]));
                    alu_af  = (alu_a[3: 0] - alu_b[3: 0] - {3'h0, alu_ci}) >> 4;
                end
                `UOP_AND, `UOP_OR, `UOP_XOR, `UOP_TEST: begin
                    alu_res = (uop_opcode == `UOP_AND) ? (alu_a & alu_b) :
                              (uop_opcode == `UOP_OR)  ? (alu_a | alu_b) :
                              (uop_opcode == `UOP_XOR) ? (alu_a ^ alu_b) :
                                                         (alu_a & alu_b);
                    alu_cf  = 1'b0;
                    alu_of  = 1'b0;
                    alu_af  = 1'b0;
                end
                `UOP_INC, `UOP_DEC: begin
                    alu_res = alu_is_sub ? (alu_a - 32'd1) : (alu_a + 32'd1);
                    alu_cf  = i_cf; // INC/DEC 不改 CF
                    alu_of  = alu_is_sub ?
                              ((alu_a[alu_sign_bit] == 1'b0) &
                               (alu_res[alu_sign_bit] == 1'b1)) :
                              ((alu_a[alu_sign_bit] == 1'b1) &
                               (alu_res[alu_sign_bit] == 1'b0));
                    alu_af  = alu_is_sub ? ((alu_a[3: 0] - 4'd1) >> 4 == 4'hF) :
                                          ((alu_a[3: 0] + 4'd1) >> 4 == 4'h1);
                end
                `UOP_NOT: begin
                    alu_res = ~alu_a;
                end
                `UOP_MOV: begin
                    // MOV r/m, r/imm：结果 = 掩码后的源操作数（alu_b）
                    alu_res = alu_b;
                end
                default: alu_res = 32'd0;
            endcase
            alu_zf = ((alu_size == 2'b00) ? (alu_res[7: 0] == 8'h0) :
                      (alu_size == 2'b01) ? (alu_res[15: 0] == 16'h0) :
                      (alu_res == 32'h0));
            alu_sf = alu_res[alu_sign_bit];
            alu_pf = compute_pf(alu_res);
        end
    end
    // dispatcher 结果按宽度/通道放回（*H 写回端口取 [15:8]）
    logic         alu_dest_high;
    logic [31: 0] alu_disp_result;    assign alu_dest_high = (alu_size == 2'b00) &
                           (mem_access ? i_uop.uop_reg_high : i_uop.uop_rm_high);
    assign alu_disp_result = ~alu_mask_en ? 32'd0 :
                             (alu_size == 2'b00) ?
                             (alu_dest_high ? {16'h0, alu_res[7: 0], 8'h0}
                                            : {24'h0, alu_res[7: 0]}) :
                             (alu_size == 2'b01) ? {16'h0, alu_res[15: 0]} :
                             alu_res;
    // 内存完成拍结果：load 方向按 dest 通道放置；RMW 按低对齐 store 数据
    logic [31: 0] alu_done_result;
    assign alu_done_result = (alu_size == 2'b00) ?
                             ((alu_load_dir & alu_dest_high) ?
                              {16'h0, alu_res[7: 0], 8'h0} : {24'h0, alu_res[7: 0]}) :
                             (alu_size == 2'b01) ? {16'h0, alu_res[15: 0]} :
                             alu_res;

    // ============================================================
    // PUSHA/POPA/ENTER 栈 FSM 数据通路
    // ============================================================
    assign pusha_size_bytes = (pusha_size_r == 2'b01) ? 32'd2 : 32'd4;
    assign enter_size_bytes = (enter_size_r == 2'b01) ? 32'd2 : 32'd4;
    // 16 位栈操作：地址与 SP 在 64KB 内回绕
    function automatic logic [31: 0] f_stack_wrap (
        input logic [31: 0] val,
        input logic         is16
    );
        f_stack_wrap = is16 ? {16'h0, val[15: 0]} : val;
    endfunction
    // PUSHA 压栈顺序：EAX,ECX,EDX,EBX,原始ESP,EBP,ESI,EDI
    function automatic logic [31: 0] f_pusha_data (
        input logic [ 3: 0] step
    );
        unique case (step)
            4'd0:    f_pusha_data = i_gpr_eax;
            4'd1:    f_pusha_data = i_gpr_ecx;
            4'd2:    f_pusha_data = i_gpr_edx;
            4'd3:    f_pusha_data = i_gpr_ebx;
            4'd4:    f_pusha_data = pusha_esp_base_r;
            4'd5:    f_pusha_data = i_gpr_ebp;
            4'd6:    f_pusha_data = i_gpr_esi;
            default: f_pusha_data = i_gpr_edi;
        endcase
    endfunction
    assign pusha_push_data = f_pusha_data(pusha_step_r);

    logic         disp_handled;
    exu_dispatch_out_t disp_out;

    logic [63: 0] muldiv_dividend;
    logic [31: 0] muldiv_hi_r;
    logic [31: 0] muldiv_hi_wb;
    logic         muldiv_wb;

    // Byte DIV/MUL use AX only; word uses DX:AX; dword uses EDX:EAX.
    assign muldiv_dividend = (i_uop.uop_mem_size == 2'b00) ?
                             {48'h0, i_gpr_eax[15: 0]} :
                             (i_uop.uop_mem_size == 2'b01) ?
                             {32'h0, i_gpr_edx[15: 0], i_gpr_eax[15: 0]} :
                             {i_gpr_edx, i_gpr_eax};

    assign muldiv_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                       ((uop_opcode == `UOP_MUL) |
                        (uop_opcode == `UOP_DIV) | (uop_opcode == `UOP_IDIV));

    // High half for EDX/DX: dispatcher (reg form) or mem-completion path.
    // Byte MUL: product in AX only — leave DX unchanged (hi unused).
    logic [15: 0] muldiv_byte_rem;
    assign muldiv_byte_rem = muldiv_dividend[15: 0] % {8'h0, muldiv_mem_op[7: 0]};
    always_comb begin
        muldiv_hi_wb = muldiv_hi_r;
        if (load_pending_r & i_mem_done & mem_access) begin
            if (uop_opcode == `UOP_MUL) begin
                if (i_uop.uop_mem_size == 2'b00)
                    muldiv_hi_wb = 32'h0;
                else if (i_uop.uop_mem_size == 2'b01)
                    muldiv_hi_wb = {16'h0,
                        ({16'h0, i_gpr_eax[15: 0]} * muldiv_mem_op) >> 16};
                else
                    muldiv_hi_wb = ({{32{1'b0}}, i_gpr_eax} * {{32{1'b0}}, muldiv_mem_op}) >> 32;
            end else if ((uop_opcode == `UOP_DIV) | (uop_opcode == `UOP_IDIV)) begin
                if ((i_uop.uop_mem_size == 2'b00) && (muldiv_mem_op[7: 0] != 8'h0))
                    muldiv_hi_wb = {24'h0, muldiv_byte_rem[7: 0]};
                else if ((i_uop.uop_mem_size == 2'b01) && (muldiv_mem_op[15: 0] != 16'h0))
                    muldiv_hi_wb = {16'h0, muldiv_dividend[31: 0] % muldiv_mem_op[15: 0]};
                else if ((i_uop.uop_mem_size == 2'b10) && (muldiv_mem_op != 32'h0))
                    muldiv_hi_wb = muldiv_dividend % {{32{1'b0}}, muldiv_mem_op};
            end
        end
    end

    exu_dispatcher u_dispatcher (
        .i_valid         (i_uop_valid & ~load_pending_r),
        .i_uop_opcode    (uop_opcode),
        .i_src1_data     (alu_mask_en ? alu_a : src1_data),
        .i_src2_data     (alu_mask_en ? alu_b : src2_data),
        .i_immediate     (alu_mask_en ? f_lane_extract(immediate, alu_size, 1'b0) : immediate),
        .i_displacement  (displacement),
        .i_ecx           (i_gpr_ecx),
        .i_cf            (i_cf),
        .i_has_imm       (has_imm),
        .i_has_disp      (has_disp),
        .i_mem_access    (mem_access),
        .i_is_store      (is_store),
        .i_mem_size      (i_uop.uop_mem_size),
        .i_agu_base      (i_uop.uop_agu_base),
        .i_agu_index     (i_uop.uop_agu_index),
        .i_sib_scale     (i_uop.uop_sib_scale),
        .i_tttn          (tttn),
        .i_pf            (i_pf),
        .i_af            (i_af),
        .i_zf            (i_zf),
        .i_sf            (i_sf),
        .i_of            (i_of),
        .i_df            (i_df),
        .i_rep           (i_uop.uop_rep),
        .i_repne         (i_uop.uop_repne),
        .i_dividend      (muldiv_dividend),
        .i_cpuid_eax     (cpuid_eax),
        .o_handled       (disp_handled),
        .o_dispatch      (disp_out),
        .o_result_high   (muldiv_hi_r)
    );

    assign x87_valid = i_uop_valid & (uop_opcode == `UOP_X87) & ~load_pending_r;

    exu_x87 u_x87 (
        .i_valid         (x87_valid),
        .i_x87_subop     (i_uop.uop_eee),
        .i_sti_index     (i_uop.uop_src2_reg),
        .i_mem_data      (i_mem_rdata),
        .i_st0           (i_fpu_st0),
        .i_st1           (i_fpu_st1),
        .i_st2           (i_fpu_st2),
        .i_st3           (i_fpu_st3),
        .i_st4           (i_fpu_st4),
        .i_st5           (i_fpu_st5),
        .i_st6           (i_fpu_st6),
        .i_st7           (i_fpu_st7),
        .i_fcw           (i_fpu_fcw),
        .i_fsw           (i_fpu_fsw),
        .o_st0           (x87_st0_out),
        .o_st1           (x87_st1_out),
        .o_st2           (x87_st2_out),
        .o_st3           (x87_st3_out),
        .o_st4           (x87_st4_out),
        .o_st5           (x87_st5_out),
        .o_st6           (x87_st6_out),
        .o_st7           (x87_st7_out),
        .o_st0_we        (x87_st0_we),
        .o_st1_we        (x87_st1_we),
        .o_st2_we        (x87_st2_we),
        .o_st3_we        (x87_st3_we),
        .o_st4_we        (x87_st4_we),
        .o_st5_we        (x87_st5_we),
        .o_st6_we        (x87_st6_we),
        .o_st7_we        (x87_st7_we),
        .o_fsw           (x87_fsw_out),
        .o_fsw_we        (x87_fsw_we),
        .o_fpu_exception (o_fpu_exception),
        .o_result        (x87_result),
        .clk             (clk),
        .rst_n           (rst_n)
    );

    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            o_fpu_st0_we    <= 1'b0;
            o_fpu_st1_we    <= 1'b0;
            o_fpu_st2_we    <= 1'b0;
            o_fpu_st3_we    <= 1'b0;
            o_fpu_st4_we    <= 1'b0;
            o_fpu_st5_we    <= 1'b0;
            o_fpu_st6_we    <= 1'b0;
            o_fpu_st7_we    <= 1'b0;
            o_fpu_fsw_we    <= 1'b0;
            o_fpu_st0_wdata <= 80'h0;
            o_fpu_st1_wdata <= 80'h0;
            o_fpu_st2_wdata <= 80'h0;
            o_fpu_st3_wdata <= 80'h0;
            o_fpu_st4_wdata <= 80'h0;
            o_fpu_st5_wdata <= 80'h0;
            o_fpu_st6_wdata <= 80'h0;
            o_fpu_st7_wdata <= 80'h0;
            o_fpu_fsw_wdata <= 16'h0;
        end else begin
            o_fpu_st0_we    <= x87_st0_we;
            o_fpu_st1_we    <= x87_st1_we;
            o_fpu_st2_we    <= x87_st2_we;
            o_fpu_st3_we    <= x87_st3_we;
            o_fpu_st4_we    <= x87_st4_we;
            o_fpu_st5_we    <= x87_st5_we;
            o_fpu_st6_we    <= x87_st6_we;
            o_fpu_st7_we    <= x87_st7_we;
            o_fpu_fsw_we    <= x87_fsw_we;
            o_fpu_st0_wdata <= x87_st0_out;
            o_fpu_st1_wdata <= x87_st1_out;
            o_fpu_st2_wdata <= x87_st2_out;
            o_fpu_st3_wdata <= x87_st3_out;
            o_fpu_st4_wdata <= x87_st4_out;
            o_fpu_st5_wdata <= x87_st5_out;
            o_fpu_st6_wdata <= x87_st6_out;
            o_fpu_st7_wdata <= x87_st7_out;
            o_fpu_fsw_wdata <= x87_fsw_out;
        end
    end

    always_comb begin
        tmp_result = 32'd0;
        new_cf = i_cf;
        new_pf = i_pf;
        new_af = i_af;
        new_zf = i_zf;
        new_sf = i_sf;
        new_of = i_of;
        flags_data = pack_eflags_status(eflags_base, i_cf, i_pf, i_af, i_zf, i_sf, i_of);
        write_gpr = 1'b0;
        write_flags = 1'b0;
        write_ip = 1'b0;
        ip_data = 32'd0;
        mem_valid = 1'b0;
        mem_write_enable = 1'b0;
        mem_address = 32'd0;
        mem_write_data = 32'd0;
        gdtr_we          = 1'b0;
        gdtr_limit       = 16'd0;
        gdtr_base        = 32'd0;
        idtr_we          = 1'b0;
        idtr_limit       = 16'd0;
        idtr_base        = 32'd0;
        cr_we            = 1'b0;
        cr_index         = 3'd0;
        cr_data          = 32'd0;
        inv_cache        = 1'b0;
        wbinvd_cmd       = 1'b0;
        data_io_access   = 1'b0;
        software_int_valid  = 1'b0;
        software_int_vector = 8'h0;
        software_int_eip    = 32'h0;
        iret_valid          = 1'b0;
        seg_load_valid      = 1'b0;
        seg_load_op_type    = 2'b00;
        seg_load_target_index = 3'b0;
        seg_load_selector   = 16'h0;
        seg_load_far_offset = 32'h0;
        seg_load_far_selector = 16'h0;
        exc_ud_valid        = 1'b0;
        exc_de_valid        = 1'b0;
        far_ret_new_esp_valid = 1'b0;
        far_ret_new_esp     = 32'h0;
        mov_seg_real_enable = 1'b0;
        mov_seg_real_index  = 3'b0;
        mov_seg_real_selector = 16'h0;

        if (i_uop_valid && ~load_pending_r && ~mem_op_complete_eff) begin
            // Memory-form ALU/MUL/DIV: load operand first; finish on i_mem_done.
            if (mem_access && ~is_store &&
                (exu_opcode_is_alu(uop_opcode) |
                 (uop_opcode == `UOP_MUL) |
                 (uop_opcode == `UOP_DIV) |
                 (uop_opcode == `UOP_IDIV))) begin
                mem_address      = agu_addr;
                mem_valid        = 1'b1;
                mem_write_enable = 1'b0;
            end else if (disp_handled) begin
                tmp_result       = alu_mask_en ? alu_disp_result : disp_out.data.result;
                new_cf           = disp_out.data.cf;
                new_pf           = disp_out.data.pf;
                new_af           = disp_out.data.af;
                new_zf           = disp_out.data.zf;
                new_sf           = disp_out.data.sf;
                new_of           = disp_out.data.of;
                write_gpr        = disp_out.write_gpr;
                write_flags      = disp_out.write_flags;
                write_ip         = disp_out.write_ip;
                ip_data          = disp_out.ip_data;
                mem_address      = disp_out.data.mem_address;
                mem_write_data   = disp_out.data.mem_write_data;
                mem_write_enable = disp_out.data.mem_write_enable;
                // Keep mem_valid while load_pending so LSU completion can handshake
                // (mem_start needs exu_mem_valid & lsu_done). Gating with
                // ~load_pending dropped the request after the first cycle.
                mem_valid        = disp_out.data.mem_valid;
                // ALU 统一标志覆盖：dispatcher 单元按全宽计算，这里按操作数宽度修正
                if (exu_opcode_is_alu(uop_opcode) & ~alu_no_flags) begin
                    new_cf      = alu_cf;
                    new_pf      = alu_pf;
                    new_af      = alu_af;
                    new_zf      = alu_zf;
                    new_sf      = alu_sf;
                    new_of      = alu_of;
                    write_flags = 1'b1;
                    flags_data  = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                     new_zf, new_sf, new_of);
                end
                // PUSHA（UOP_TAG_PUSHA）：FSM 接管 8 拍压栈。首拍用 uop 现值发射
                // 第一个 store（mem_valid=1 阻止 uop 当拍退休），后续拍由
                // pusha_active_r FSM 经 mem_hold 推进。
                if ((uop_opcode == `UOP_PUSH) &&
                    (i_uop.uop_immediate[7: 0] == `UOP_TAG_PUSHA)) begin
                    mem_address      = f_stack_wrap(
                                         (pusha_active_r ? pusha_esp_base_r : i_gpr_esp) -
                                         (((pusha_active_r ? pusha_step_r : 4'd0) + 32'd1) *
                                          (pusha_active_r ? pusha_size_bytes :
                                           ((i_uop.uop_mem_size == 2'b01) ? 32'd2 : 32'd4))),
                                         (pusha_active_r ? pusha_size_r :
                                          i_uop.uop_mem_size) == 2'b01);
                    mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                    mem_write_enable = 1'b1;
                    mem_write_data   = pusha_active_r ? pusha_push_data : i_gpr_eax;
                end
                // PUSHF：压入 EFLAGS（status + IF/DF/IOPL；TF/NT 暂为 0）
                if ((uop_opcode == `UOP_PUSH) &&
                    (i_uop.uop_immediate[7: 0] == `UOP_TAG_PUSHF)) begin
                    mem_write_data = pack_eflags_status(eflags_base, i_cf, i_pf, i_af,
                                                        i_zf, i_sf, i_of);
                end
                // POPA（UOP_TAG_POPA）：FSM 接管 8 拍弹栈。首拍用 uop 现值发射
                // 第一个 load（[ESP]=DI），后续拍由 FSM 经 mem_hold 推进。
                if ((uop_opcode == `UOP_POP) &&
                    (i_uop.uop_immediate[7: 0] == `UOP_TAG_POPA)) begin
                    mem_address      = f_stack_wrap(
                                         (pusha_active_r ? pusha_esp_base_r : i_gpr_esp) +
                                         ((pusha_active_r ? pusha_step_r : 4'd0) *
                                          (pusha_active_r ? pusha_size_bytes :
                                           ((i_uop.uop_mem_size == 2'b01) ? 32'd2 : 32'd4))),
                                         (pusha_active_r ? pusha_size_r :
                                          i_uop.uop_mem_size) == 2'b01);
                    mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                    mem_write_enable = 1'b0;
                end
                // MOVS: replace STOS-like dispatcher with DS:SI load first.
                // REP CX=0 is a no-op. Internal FSM continues elements without
                // re-fetch (movs_active_r).
                if (string_is_movs) begin
                    write_gpr        = 1'b0;
                    write_flags      = 1'b0;
                    write_ip         = 1'b0;
                    begin
                        logic [31: 0] movs_cx_chk;
                        movs_cx_chk = (i_uop.uop_mem_size == 2'b10) ?
                                      i_gpr_ecx : {16'h0, i_gpr_ecx[15: 0]};
                        if (i_uop.uop_rep & (movs_cx_chk == 32'd0) & ~movs_active_r) begin
                            mem_valid        = 1'b0;
                            mem_write_enable = 1'b0;
                        end else if (~movs_active_r | ~movs_store_phase_r) begin
                            mem_address      = movs_active_r ? movs_si_r : src1_data;
                            mem_valid        = 1'b1;
                            mem_write_enable = 1'b0;
                            mem_write_data   = 32'd0;
                        end else begin
                            mem_address      = movs_di_r;
                            mem_valid        = 1'b1;
                            mem_write_enable = 1'b1;
                            mem_write_data   = movs_data_r;
                        end
                    end
                end
                // POP: mem data → dest on done; do not write new_esp to dest on issue
                if (uop_opcode == `UOP_POP) begin
                    write_gpr = 1'b0;
                end
                // FF /4 mem JMP: dispatcher branch_entry has mem_valid=0 and would
                // early-write IP to the AGU displacement (often 0). Load the
                // target dword and redirect only on mem_done.
                if ((uop_opcode == `UOP_BRANCH) && mem_access) begin
                    write_ip         = 1'b0;
                    ip_data          = 32'd0;
                    mem_address      = agu_addr;
                    mem_valid        = ~mem_op_complete_eff;
                    mem_write_enable = 1'b0;
                end
            end else begin
            case (uop_opcode)
                `UOP_MOV: begin
                    if (mem_access) begin
                        mem_address = agu_addr;
                        mem_valid   = ~load_pending_r & ~mem_op_complete_eff;
                        if (is_store) begin
                            mem_write_enable = 1'b1;
                            // reg-store 数据在 src3（imm-store 仍用 immediate；
                            // A2/A3 acc↔moffs 的 src3 缺省 0=EAX）
                            mem_write_data   = has_imm ? immediate : src3_data;
                        end else begin
                            mem_write_enable = 1'b0;
                        end
                    end
                end
                `UOP_MOVZX, `UOP_MOVSX: begin
                    if (mem_access) begin
                        mem_address      = src1_data + displacement;
                        mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                        mem_write_enable = 1'b0;
                    end
                end
                `UOP_BRANCH: begin
                    if (mem_access) begin
                        mem_address      = agu_addr;
                        mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                        mem_write_enable = 1'b0;
                        write_ip         = 1'b0;
                        ip_data          = 32'd0;
                    end
                end
                `UOP_LOAD: begin
                    mem_address      = src1_data + displacement;
                    mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                    mem_write_enable = 1'b0;
                end
                `UOP_STORE: begin
                    mem_address      = src1_data + displacement;
                    mem_write_data   = src2_data;
                    mem_valid        = 1'b1;
                    mem_write_enable = 1'b1;
                end
                `UOP_MISC: begin
                    unique case (immediate[7: 0])
                        `MISC_SUB_INVD: begin
                            inv_cache = 1'b1;
                        end
                        `MISC_SUB_WBINVD: begin
                            wbinvd_cmd = 1'b1;
                        end
                        `MISC_SUB_LGDT: begin
                            if (~misc_load_pending_r & ~mem_op_complete_eff) begin
                                mem_address      = displacement;
                                mem_valid        = 1'b1;
                                mem_write_enable = 1'b0;
                            end
                        end
                        `MISC_SUB_LIDT: begin
                            if (~misc_load_pending_r & ~mem_op_complete_eff) begin
                                mem_address      = displacement;
                                mem_valid        = 1'b1;
                                mem_write_enable = 1'b0;
                            end
                        end
                        `MISC_SUB_SGDT: begin
                            mem_address      = agu_addr;
                            mem_valid        = 1'b1;
                            mem_write_enable = 1'b1;
                            mem_write_data   = {i_gdtr_base[15: 0], i_gdtr_limit};
                        end
                        `MISC_SUB_SIDT: begin
                            mem_address      = agu_addr;
                            mem_valid        = 1'b1;
                            mem_write_enable = 1'b1;
                            mem_write_data   = {i_idtr_base[15: 0], i_idtr_limit};
                        end
                        `MISC_SUB_LMSW: begin
                            cr_we    = 1'b1;
                            cr_index = 3'd0;
                            cr_data  = {16'h0, src2_data[15: 0]};
                        end
                        `MISC_SUB_CLTS: begin
                            cr_we    = 1'b1;
                            cr_index = 3'd0;
                            cr_data  = i_cr0_data & ~32'h0000_0008;
                        end
                        `MISC_SUB_SMSW: begin
                            tmp_result = {16'h0, i_cr0_data[15: 0]};
                            write_gpr  = 1'b1;
                        end
                        `MISC_SUB_LEAVE: begin
                            // ESP := EBP; POP EBP（16 位弹 2 字节，32 位弹 4 字节）
                            tmp_result       = i_gpr_ebp +
                                               ((i_uop.uop_mem_size == 2'b01) ? 32'd2 : 32'd4);
                            write_gpr        = 1'b1;
                            mem_address      = i_gpr_ebp;
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b0;
                        end
                        `MISC_SUB_MOV_CR: begin
                            cr_we    = 1'b1;
                            cr_index = dest_reg;
                            cr_data  = src2_data;
                        end
                        `MISC_SUB_MOV_FROM_CR: begin
                            // eee selects CRn; only CR0 is wired in this core path.
                            tmp_result = (i_uop.uop_eee[2: 0] == 3'd0) ? i_cr0_data : 32'd0;
                            write_gpr  = 1'b1;
                        end
                        `MISC_SUB_IN: begin
                            data_io_access   = 1'b1;
                            // [31]=DX port via src1; else imm8 port in [15:8]
                            mem_address      = immediate[31] ?
                                               {16'h0, src1_data[15: 0]} :
                                               {24'h0, immediate[15: 8]};
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b0;
                        end
                        `MISC_SUB_OUT: begin
                            data_io_access   = 1'b1;
                            mem_address      = immediate[31] ?
                                               {16'h0, src1_data[15: 0]} :
                                               {24'h0, immediate[15: 8]};
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b1;
                            mem_write_data   = src2_data;
                        end
                        `MISC_SUB_INT: begin
                            software_int_valid  = 1'b1;
                            software_int_vector = immediate[15: 8];
                            // Return EIP from decode (insn_eip+len); fall back to i_eip
                            software_int_eip    = has_disp ? displacement : i_eip;
                        end
                        `MISC_SUB_IRET: begin
                            iret_valid = 1'b1;
                        end
                        `MISC_SUB_MOV_SEG: begin
                            seg_load_target_index = immediate[10: 8];
                            if (mem_access) begin
                                if (~misc_load_pending_r) begin
                                    mem_address      = src1_data + displacement;
                                    mem_valid        = 1'b1;
                                    mem_write_enable = 1'b0;
                                end
                            end else begin
                                seg_load_valid    = 1'b1;
                                seg_load_op_type  = 2'b00;
                                seg_load_selector = src2_data[15: 0];
                                mov_seg_real_enable = 1'b1;
                                mov_seg_real_index  = immediate[10: 8];
                                mov_seg_real_selector = src2_data[15: 0];
                            end
                        end
                        `MISC_SUB_STORE_SEG: begin
                            // 8C: store Sreg selector to r/m
                            unique case (immediate[10: 8])
                                `sreg_index_ES: mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__ES]};
                                `sreg_index_CS: mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__CS]};
                                `sreg_index_SS: mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__SS]};
                                `sreg_index_DS: mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__DS]};
                                `sreg_index_FS: mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__FS]};
                                default:        mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__GS]};
                            endcase
                            if (mem_access) begin
                                mem_address      = agu_addr;
                                mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                                mem_write_enable = 1'b1;
                            end else begin
                                tmp_result = mem_write_data;
                                write_gpr  = 1'b1;
                            end
                        end
                        `MISC_SUB_PUSH_SEG: begin
                            // 06/0E/16/1E: PUSH Sreg (16-bit stack in real mode)
                            unique case (immediate[10: 8])
                                `sreg_index_ES: mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__ES]};
                                `sreg_index_CS: mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__CS]};
                                `sreg_index_SS: mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__SS]};
                                `sreg_index_DS: mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__DS]};
                                `sreg_index_FS: mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__FS]};
                                default:        mem_write_data = {16'h0, i_segment_selector[`index_reg_seg__GS]};
                            endcase
                            mem_address      = (i_uop.uop_mem_size == 2'b01) ?
                                               {16'h0, 16'(i_gpr_esp - 32'd2)} :
                                               (i_gpr_esp - 32'd4);
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b1;
                            tmp_result       = mem_address;
                            write_gpr        = 1'b0; // ESP on mem_done
                        end
                        `MISC_SUB_POP_SEG: begin
                            // 07/17/1F: POP Sreg — same issue gating as UOP_POP
                            mem_address      = i_gpr_esp;
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b0;
                        end
                        `MISC_SUB_XLAT: begin
                            // D7: AL := [DS:BX+AL]
                            mem_address      = i_gpr_ebx + {24'h0, i_gpr_eax[7: 0]};
                            mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                            mem_write_enable = 1'b0;
                        end
                        `MISC_SUB_ENTER: begin
                            // C8 首拍：push EBP；后续拍由 always_ff FSM 推进
                            if (~enter_active_r) begin
                                mem_address      = (i_uop.uop_mem_size == 2'b01) ?
                                                   {16'h0, 16'(i_gpr_esp - 32'd2)} :
                                                   (i_gpr_esp - 32'd4);
                                mem_valid        = ~load_pending_r & ~mem_op_complete_eff;
                                mem_write_enable = 1'b1;
                                mem_write_data   = i_gpr_ebp;
                            end
                        end
                        `MISC_SUB_FAR_JMP: begin
                            seg_load_op_type = 2'b01;
                            if (mem_access) begin
                                if (~misc_load_pending_r) begin
                                    mem_address      = src1_data + displacement;
                                    mem_valid        = 1'b1;
                                    mem_write_enable = 1'b0;
                                end
                            end else begin
                                seg_load_valid        = 1'b1;
                                seg_load_far_offset   = displacement;
                                seg_load_far_selector = immediate[23: 8];
                                // Real-mode far JMP writes CS:EIP here. After PE=1 the
                                // segment_load_unit owns CS+EIP (descriptor load).
                                if (~i_cr0_data[0]) begin
                                    mov_seg_real_enable   = 1'b1;
                                    mov_seg_real_index    = `sreg_index_CS;
                                    mov_seg_real_selector = immediate[23: 8];
                                    write_ip              = 1'b1;
                                    ip_data               = displacement;
                                end
                            end
                        end
                        `MISC_SUB_FAR_CALL: begin
                            seg_load_op_type = 2'b10;
                            if (mem_access) begin
                                if (~misc_load_pending_r) begin
                                    mem_address      = src1_data + displacement;
                                    mem_valid        = 1'b1;
                                    mem_write_enable = 1'b0;
                                end
                            end else if (~far_call_pending_r) begin
                                mem_address      = i_gpr_esp - 32'd4;
                                mem_write_data   = {16'h0, i_cs_selector};
                                mem_valid        = 1'b1;
                                mem_write_enable = 1'b1;
                            end
                        end
                        `MISC_SUB_FAR_RET: begin
                            seg_load_valid      = 1'b1;
                            seg_load_op_type    = 2'b11;
                            seg_load_far_offset = i_gpr_esp + (has_disp ? displacement : 32'd0);
                            seg_load_far_selector = 16'h0;
                            far_ret_new_esp     = i_gpr_esp + (has_disp ? displacement : 32'd0) + 32'd8;
                            far_ret_new_esp_valid = 1'b1;
                        end
                        // LDS/LES/LFS/LGS/LSS: load far pointer (16:16 in 16-bit opsize).
                        `MISC_SUB_LDS, `MISC_SUB_LES, `MISC_SUB_LFS,
                        `MISC_SUB_LGS, `MISC_SUB_LSS: begin
                            if (~misc_load_pending_r) begin
                                mem_address      = agu_addr;
                                mem_valid        = 1'b1;
                                mem_write_enable = 1'b0;
                            end
                        end
                        `MISC_SUB_UD: begin
                            exc_ud_valid = 1'b1;
                        end
                        default: ;
                    endcase
                end
                `UOP_X87: begin
                    tmp_result = 32'd0;
                end
                `UOP_MMX: begin
                    tmp_result = src1_data + src2_data;
                    write_gpr = 1'b1;
                end
                `UOP_SSE: begin
                    tmp_result = src1_data + src2_data;
                    write_gpr = 1'b1;
                end
                `UOP_EMMS: begin
                    tmp_result = 32'd0;
                end
                `UOP_NOP: begin
                    tmp_result = 32'd0;
                end
                default: begin
                    tmp_result = 32'd0;
                end
            endcase
            end

            if (disp_handled &&
                ((uop_opcode == `UOP_DIV) | (uop_opcode == `UOP_IDIV))) begin
                // Divisor is src1 (r/m). Also #DE on quotient overflow.
                if (((i_uop.uop_mem_size == 2'b01) ? {16'h0, src1_data[15: 0]} : src1_data) == 32'd0)
                    exc_de_valid = 1'b1;
                else if ((i_uop.uop_mem_size == 2'b01) && (src1_data[15: 0] != 16'd0) &&
                         ((muldiv_dividend[31: 0] /
                           {16'h0, src1_data[15: 0]}) > 32'h0000_FFFF))
                    exc_de_valid = 1'b1;
                else if ((i_uop.uop_mem_size != 2'b01) &&
                         (i_gpr_edx >= src1_data) && (src1_data != 32'd0))
                    exc_de_valid = 1'b1;
            end

            flags_data = pack_eflags_status(eflags_base, new_cf, new_pf, new_af, new_zf, new_sf, new_of);
        end

        if (load_pending_r & i_mem_done) begin
            if (uop_opcode == `UOP_BRANCH) begin
                write_ip = 1'b1;
                ip_data  = i_mem_rdata;
            end else if (exu_opcode_is_alu(uop_opcode) & mem_access & ~alu_rmw_store_r) begin
                // 内存形式 ALU 完成拍：alu_a/alu_b 已切到「内存操作数 / 寄存器值」，
                // 标志与结果按操作数宽度计算（含 *H 通道）；RMW 方向随后武装 store 拍。
                tmp_result  = alu_done_result;
                write_gpr   = alu_load_dir & ~((uop_opcode == `UOP_CMP) |
                                               (uop_opcode == `UOP_TEST));
                write_flags = ~alu_no_flags;
                if (~alu_no_flags) begin
                    new_cf      = alu_cf;
                    new_pf      = alu_pf;
                    new_af      = alu_af;
                    new_zf      = alu_zf;
                    new_sf      = alu_sf;
                    new_of      = alu_of;
                    flags_data  = pack_eflags_status(eflags_base, new_cf, new_pf, new_af,
                                                     new_zf, new_sf, new_of);
                end
            end else if ((uop_opcode == `UOP_MUL) & mem_access) begin
                if (i_uop.uop_mem_size == 2'b00)
                    // Byte MUL: AX := AL * r/m8 (hi in AH).
                    tmp_result = {16'h0, i_gpr_eax[7: 0]} * muldiv_mem_op;
                else if (i_uop.uop_mem_size == 2'b01)
                    // Word MUL: DX:AX product; AX writeback takes [15:0].
                    tmp_result = ({16'h0, i_gpr_eax[15: 0]} * muldiv_mem_op);
                else
                    tmp_result = i_gpr_eax * muldiv_mem_op;
                write_gpr   = 1'b1;
                write_flags = 1'b1;
                if (i_uop.uop_mem_size == 2'b00)
                    new_cf = (tmp_result[15: 8] != 8'h0);
                else
                    new_cf = (muldiv_hi_wb != 32'h0);
                new_of      = new_cf;
                flags_data  = pack_eflags_status(eflags_base, new_cf, new_pf, new_af, new_zf, new_sf, new_of);
            end else if (((uop_opcode == `UOP_DIV) | (uop_opcode == `UOP_IDIV)) & mem_access) begin
                if (muldiv_mem_op == 32'd0) begin
                    exc_de_valid = 1'b1;
                end else if (i_uop.uop_mem_size == 2'b00) begin
                    // Byte DIV: AH:AL / r/m8 → AL=quot, AH=rem (pack in AX)
                    tmp_result = {16'h0, muldiv_hi_wb[7: 0],
                                  muldiv_dividend[15: 0] / muldiv_mem_op[7: 0]};
                    write_gpr  = 1'b1;
                end else if (i_uop.uop_mem_size == 2'b01) begin
                    tmp_result = {16'h0, muldiv_dividend[31: 0] / muldiv_mem_op};
                    write_gpr  = 1'b1;
                end else begin
                    tmp_result = muldiv_dividend / {{32{1'b0}}, muldiv_mem_op};
                    write_gpr  = 1'b1;
                end
            end else if ((uop_opcode == `UOP_STRING) & ~is_store & ~string_is_movs) begin
                // LODS: ESI already bumped on issue; write AL/AX/EAX from mem.
                begin
                    logic [31: 0] lods_lane;
                    unique case (mem_hold_addr_r[1: 0])
                        2'b00:   lods_lane = i_mem_rdata;
                        2'b01:   lods_lane = { 8'h0, i_mem_rdata[31: 8]};
                        2'b10:   lods_lane = {16'h0, i_mem_rdata[31:16]};
                        default: lods_lane = {24'h0, i_mem_rdata[31:24]};
                    endcase
                    unique case (i_uop.uop_mem_size)
                        2'b00:   tmp_result = {24'h0, lods_lane[7: 0]};
                        2'b01:   tmp_result = {16'h0, lods_lane[15: 0]};
                        default: tmp_result = lods_lane;
                    endcase
                    write_gpr = 1'b1;
                end
            end else if ((uop_opcode == `UOP_POP) &
                         (i_uop.uop_immediate[7: 0] == `UOP_TAG_POPF)) begin
                // POPF：弹出值写入 EFLAGS（bit1 恒 1；特权位掩码在批次3补全）
                write_gpr   = 1'b0;
                write_flags = 1'b1;
                if (i_uop.uop_mem_size == 2'b01)
                    flags_data = {16'h0, muldiv_mem_op[15: 0]} | 32'h0000_0002;
                else
                    flags_data = muldiv_mem_op | 32'h0000_0002;
            end else if (~((uop_opcode == `UOP_PUSH) | (uop_opcode == `UOP_CALL) |
                  (uop_opcode == `UOP_RET) |
                  (uop_opcode == `UOP_STORE) |
                  (uop_opcode == `UOP_BRANCH) |
                  (uop_opcode == `UOP_STRING) |
                  // 内存形式 ALU 在完成拍已写回（load 方向）；RMW store 拍不得
                  // 重复写 GPR（否则 store 拍把内存数据写进目标寄存器）
                  (exu_opcode_is_alu(uop_opcode) & mem_access) |
                  // POPF：弹出值写 EFLAGS 而非 GPR（专用分支处理）
                  ((uop_opcode == `UOP_POP) &
                   (i_uop.uop_immediate[7: 0] == `UOP_TAG_POPF)) |
                  ((uop_opcode == `UOP_MOV) & is_store) |
                  ((uop_opcode == `UOP_MISC) &
                   ((misc_subcode_r == `MISC_SUB_MOV_SEG) |
                    (misc_subcode_r == `MISC_SUB_FAR_JMP) |
                    (misc_subcode_r == `MISC_SUB_FAR_CALL) |
                    (misc_subcode_r == `MISC_SUB_LGDT) |
                    (misc_subcode_r == `MISC_SUB_LIDT) |
                    (misc_subcode_r == `MISC_SUB_LDS) |
                    (misc_subcode_r == `MISC_SUB_LES) |
                    (misc_subcode_r == `MISC_SUB_LFS) |
                    (misc_subcode_r == `MISC_SUB_LGS) |
                    (misc_subcode_r == `MISC_SUB_LSS) |
                    (misc_subcode_r == `MISC_SUB_PUSH_SEG) |
                    (misc_subcode_r == `MISC_SUB_POP_SEG) |
                    (misc_subcode_r == `MISC_SUB_OUT))))) begin
                // Cache returns aligned dword (lane-select), except:
                //  - spanning halfword EA[1:0]==11 (size-extracted to low 16)
                //  - unaligned dword EA[1:0]!=00 (size-extracted to low 32)
                // IO: BIU payload is already in low bits.
                begin
                    logic [31: 0] lane_data;
                    logic         sized_extract;
                    sized_extract = mem_hold_io_r |
                                    ((mem_hold_addr_r[1: 0] == 2'b11) &
                                     (i_uop.uop_mem_size == 2'b01)) |
                                    ((mem_hold_addr_r[1: 0] != 2'b00) &
                                     (i_uop.uop_mem_size == 2'b10));
                    if (sized_extract) begin
                        lane_data = i_mem_rdata;
                    end else begin
                        unique case (mem_hold_addr_r[1: 0])
                            2'b00: lane_data = i_mem_rdata;
                            2'b01: lane_data = { 8'h0, i_mem_rdata[31: 8]};
                            2'b10: lane_data = {16'h0, i_mem_rdata[31:16]};
                            2'b11: lane_data = {24'h0, i_mem_rdata[31:24]};
                        endcase
                    end
                    if (uop_opcode == `UOP_MOVZX) begin
                        if (immediate[0])
                            tmp_result = {16'h0, lane_data[15: 0]};
                        else
                            tmp_result = {24'h0, lane_data[7: 0]};
                    end else if (uop_opcode == `UOP_MOVSX) begin
                        if (immediate[0])
                            tmp_result = {{16{lane_data[15]}}, lane_data[15: 0]};
                        else
                            tmp_result = {{24{lane_data[7]}}, lane_data[7: 0]};
                    end else begin
                        unique case (i_uop.uop_mem_size)
                            2'b00:   tmp_result = {24'h0, lane_data[7: 0]};
                            2'b01:   tmp_result = {16'h0, lane_data[15: 0]};
                            default: tmp_result = lane_data;
                        endcase
                    end
                end
                write_gpr  = 1'b1;
            end
            // CALL: commit ESP and redirect only after return address is stored.
            if (uop_opcode == `UOP_CALL) begin
                tmp_result = (i_uop.uop_mem_size == 2'b01) ?
                             {16'h0, 16'(src2_data - 32'd2)} :
                             (src2_data - 32'd4);
                write_gpr  = 1'b1;
                write_ip   = 1'b1;
                // Match dispatcher call_target: direct uses disp; reg-indirect uses src1.
                // Do not use immediate here — that is the return EIP on the stack.
                ip_data    = has_disp ? displacement : src1_data;
            end
            // RET: commit ESP and redirect only after return address is loaded.
            // Cache returns the containing dword; SP is often 2-aligned in real
            // mode (FreeDOS call/print trick), so lane-select like UOP_POP/IDU.
            if (uop_opcode == `UOP_RET) begin
                tmp_result = has_imm ? (src1_data + immediate) :
                             (src1_data + ((i_uop.uop_mem_size == 2'b01) ? 32'd2 : 32'd4));
                write_gpr  = 1'b1;
                write_ip   = 1'b1;
                begin
                    logic [31: 0] ret_lane;
                    unique case (mem_hold_addr_r[1: 0])
                        2'b00:   ret_lane = i_mem_rdata;
                        2'b01:   ret_lane = { 8'h0, i_mem_rdata[31: 8]};
                        2'b10:   ret_lane = {16'h0, i_mem_rdata[31:16]};
                        default: ret_lane = {24'h0, i_mem_rdata[31:24]};
                    endcase
                    ip_data = (i_uop.uop_mem_size == 2'b01) ?
                              {16'h0, ret_lane[15: 0]} : ret_lane;
                end
            end
            if (ret_pending_r) begin
                begin
                    logic [31: 0] ret_lane;
                    unique case (mem_hold_addr_r[1: 0])
                        2'b00:   ret_lane = i_mem_rdata;
                        2'b01:   ret_lane = { 8'h0, i_mem_rdata[31: 8]};
                        2'b10:   ret_lane = {16'h0, i_mem_rdata[31:16]};
                        default: ret_lane = {24'h0, i_mem_rdata[31:24]};
                    endcase
                    ip_data = (i_uop.uop_mem_size == 2'b01) ?
                              {16'h0, ret_lane[15: 0]} : ret_lane;
                end
                write_ip = 1'b1;
            end
            if ((uop_opcode == `UOP_MISC) && (misc_subcode_r == `MISC_SUB_MOV_SEG)) begin
                seg_load_valid        = 1'b1;
                seg_load_op_type      = 2'b00;
                seg_load_target_index = immediate[10: 8];
                seg_load_selector     = i_mem_rdata[15: 0];
                mov_seg_real_enable   = 1'b1;
                mov_seg_real_index    = immediate[10: 8];
                mov_seg_real_selector = i_mem_rdata[15: 0];
            end else if ((uop_opcode == `UOP_MISC) && (misc_subcode_r == `MISC_SUB_POP_SEG)) begin
                // POP Sreg: 16-bit selector; lane-select like UOP_POP (SP often odd/2-aligned)
                begin
                    logic [31: 0] pop_seg_lane;
                    unique case (mem_hold_addr_r[1: 0])
                        2'b00:   pop_seg_lane = i_mem_rdata;
                        2'b01:   pop_seg_lane = { 8'h0, i_mem_rdata[31: 8]};
                        2'b10:   pop_seg_lane = {16'h0, i_mem_rdata[31:16]};
                        default: pop_seg_lane = {24'h0, i_mem_rdata[31:24]};
                    endcase
                    mov_seg_real_enable   = 1'b1;
                    mov_seg_real_index    = immediate[10: 8];
                    mov_seg_real_selector = pop_seg_lane[15: 0];
                end
                tmp_result = (i_uop.uop_mem_size == 2'b01) ?
                             {16'h0, 16'(i_gpr_esp + 32'd2)} :
                             (i_gpr_esp + 32'd4);
                write_gpr  = 1'b1;
            end else if ((uop_opcode == `UOP_MISC) && (misc_subcode_r == `MISC_SUB_PUSH_SEG)) begin
                tmp_result = (i_uop.uop_mem_size == 2'b01) ?
                             {16'h0, 16'(i_gpr_esp - 32'd2)} :
                             (i_gpr_esp - 32'd4);
                write_gpr  = 1'b1;
            end else if ((uop_opcode == `UOP_MISC) &&
                         ((misc_subcode_r == `MISC_SUB_LDS) |
                          (misc_subcode_r == `MISC_SUB_LES) |
                          (misc_subcode_r == `MISC_SUB_LFS) |
                          (misc_subcode_r == `MISC_SUB_LGS) |
                          (misc_subcode_r == `MISC_SUB_LSS))) begin
                // Far pointer: [15:0]=offset → GPR, [31:16]=selector → sreg
                tmp_result = {16'h0, i_mem_rdata[15: 0]};
                write_gpr  = 1'b1;
                mov_seg_real_enable   = 1'b1;
                mov_seg_real_selector = i_mem_rdata[31: 16];
                unique case (misc_subcode_r)
                    `MISC_SUB_LES: mov_seg_real_index = `sreg_index_ES;
                    `MISC_SUB_LDS: mov_seg_real_index = `sreg_index_DS;
                    `MISC_SUB_LFS: mov_seg_real_index = `sreg_index_FS;
                    `MISC_SUB_LGS: mov_seg_real_index = `sreg_index_GS;
                    default:       mov_seg_real_index = `sreg_index_SS;
                endcase
                seg_load_valid        = 1'b1;
                seg_load_op_type      = 2'b00;
                seg_load_target_index = mov_seg_real_index;
                seg_load_selector     = i_mem_rdata[31: 16];
            end else if ((uop_opcode == `UOP_MISC) &&
                         ((misc_subcode_r == `MISC_SUB_FAR_JMP) ||
                          (misc_subcode_r == `MISC_SUB_FAR_CALL))) begin
                if (far_ind_step_r == 2'd0) begin
                    mem_address      = far_ind_addr_r + 32'd4;
                    mem_valid        = 1'b1;
                    mem_write_enable = 1'b0;
                end else if (misc_subcode_r == `MISC_SUB_FAR_JMP) begin
                    seg_load_valid        = 1'b1;
                    seg_load_op_type      = 2'b01;
                    seg_load_far_offset   = far_ind_offset_r;
                    seg_load_far_selector = i_mem_rdata[15: 0];
                    if (~i_cr0_data[0]) begin
                        mov_seg_real_enable   = 1'b1;
                        mov_seg_real_index    = `sreg_index_CS;
                        mov_seg_real_selector = i_mem_rdata[15: 0];
                        write_ip              = 1'b1;
                        ip_data               = far_ind_offset_r;
                    end
                end else if (~far_call_pending_r) begin
                    mem_address      = i_gpr_esp - 32'd4;
                    mem_write_data   = {16'h0, i_cs_selector};
                    mem_valid        = 1'b1;
                    mem_write_enable = 1'b1;
                end
            end
        end else if (mem_op_complete_eff & (uop_opcode == `UOP_POP)) begin
            // Sticky POP retirement: dest write used latched mem rdata path via
            // load_pending&done; ESP adjust is enabled separately below.
            write_gpr = 1'b0;
        end else if (load_pending_r &
                     exu_opcode_is_alu(uop_opcode)) begin
            // Hold mem request until MMU+memory complete (one-cycle pulse is not enough).
            // Drop valid on the done beat so the cache cannot re-issue from IDLE.
            // ALU RMW store beat: write enable via hold.
            mem_address      = mem_hold_addr_r;
            mem_valid        = ~i_mem_done;
            mem_write_enable = alu_rmw_store_r;
            mem_write_data   = alu_rmw_data_r;
        end else if (load_pending_r &
                     (((uop_opcode == `UOP_MOV) & ~is_store) |
                      (uop_opcode == `UOP_MOVZX) |
                      (uop_opcode == `UOP_MOVSX) |
                      (uop_opcode == `UOP_BRANCH))) begin
            mem_address      = (uop_opcode == `UOP_BRANCH) ? mem_hold_addr_r : agu_addr;
            mem_valid        = ~i_mem_done;
            mem_write_enable = 1'b0;
        end else if (load_pending_r & (uop_opcode == `UOP_STRING)) begin
            // Hold LODS/STOS/MOVS request until LSU completes.
            if (string_is_movs | movs_active_r) begin
                mem_address      = movs_store_phase_r ? movs_di_r : movs_si_r;
                mem_valid        = ~i_mem_done;
                mem_write_enable = movs_store_phase_r;
                mem_write_data   = movs_data_r;
            end else begin
                mem_address      = mem_hold_addr_r;
                mem_valid        = ~i_mem_done;
                mem_write_enable = is_store;
                mem_write_data   = mem_hold_wdata_r;
            end
        end else if (load_pending_r & (uop_opcode == `UOP_MOV) & is_store) begin
            mem_address      = agu_addr;
            mem_valid        = ~i_mem_done;
            mem_write_enable = 1'b1;
            mem_write_data   = has_imm ? immediate : src3_data;
        end else if (load_pending_r & (uop_opcode == `UOP_MISC) &
                     ((misc_subcode_r == `MISC_SUB_LGDT) |
                      (misc_subcode_r == `MISC_SUB_LIDT))) begin
            // step0: original addr; step1+: addr+4 for base[31:16]
            mem_address      = (far_ind_step_r == 2'd0) ?
                               displacement :
                               (far_ind_addr_r + 32'd4);
            mem_valid        = ~i_mem_done;
            mem_write_enable = 1'b0;
        end else if (load_pending_r & (uop_opcode == `UOP_MISC) &
                     ((misc_subcode_r == `MISC_SUB_LDS) |
                      (misc_subcode_r == `MISC_SUB_LES) |
                      (misc_subcode_r == `MISC_SUB_LFS) |
                      (misc_subcode_r == `MISC_SUB_LGS) |
                      (misc_subcode_r == `MISC_SUB_LSS) |
                      (misc_subcode_r == `MISC_SUB_MOV_SEG) |
                      (misc_subcode_r == `MISC_SUB_PUSH_SEG) |
                      (misc_subcode_r == `MISC_SUB_POP_SEG))) begin
            mem_address      = mem_hold_addr_r;
            mem_valid        = ~i_mem_done;
            mem_write_enable = (misc_subcode_r == `MISC_SUB_PUSH_SEG);
            mem_write_data   = mem_hold_wdata_r;
        end else if (load_pending_r & (uop_opcode == `UOP_MISC) &
                     ((misc_subcode_r == `MISC_SUB_IN) |
                      (misc_subcode_r == `MISC_SUB_OUT))) begin
            // Hold IN/OUT until BIU completes — same one-cycle-pulse issue as CMP.
            // Deassert on done so IO is not written twice (UART THR duplicates).
            data_io_access   = 1'b1;
            mem_address      = immediate[31] ?
                               {16'h0, src1_data[15: 0]} :
                               {24'h0, immediate[15: 8]};
            mem_valid        = ~i_mem_done;
            mem_write_enable = (misc_subcode_r == `MISC_SUB_OUT);
            mem_write_data   = src2_data;
        end

        // LGDT/LIDT GDTR/IDTR write: one cycle after a fresh beat2 latch.
        if (far_ind_gdtr_commit_r) begin
            if (misc_subcode_r == `MISC_SUB_LGDT) begin
                gdtr_we    = 1'b1;
                gdtr_limit = far_ind_offset_r[15: 0];
                gdtr_base  = {far_ind_hi_r[15: 0], far_ind_offset_r[31:16]};
            end else if (misc_subcode_r == `MISC_SUB_LIDT) begin
                idtr_we    = 1'b1;
                idtr_limit = far_ind_offset_r[15: 0];
                idtr_base  = {far_ind_hi_r[15: 0], far_ind_offset_r[31:16]};
            end
        end

        if (far_call_pending_r & i_mem_done) begin
            if (far_call_step_r == 2'd0) begin
                mem_address      = far_call_esp_base_r - 32'd8;
                mem_write_data   = i_eip;
                mem_valid        = 1'b1;
                mem_write_enable = 1'b1;
            end else begin
                seg_load_valid        = 1'b1;
                seg_load_op_type      = 2'b10;
                seg_load_far_offset   = far_call_far_offset_r;
                seg_load_far_selector = far_call_far_selector_r;
                tmp_result            = far_call_esp_base_r - 32'd8;
                write_gpr             = 1'b1;
            end
        end
    end

    i486_cpuid u_cpuid (
        .i_eax_in (src1_data),
        .i_ecx_in (src2_data),
        .o_eax    (cpuid_eax),
        .o_ebx    (cpuid_ebx),
        .o_ecx    (cpuid_ecx),
        .o_edx    (cpuid_edx)
    );

    always_ff @(posedge clk or negedge rst_n) begin : ff_load_pending
        if (~rst_n) begin
            load_pending_r       <= 1'b0;
            seg_load_pending_r   <= 1'b0;
            seg_load_complete_r  <= 1'b0;
            load_dest_r          <= 3'b0;
            mem_op_complete_r    <= 1'b0;
            mem_op_gen_r         <= 8'h0;
            mem_op_complete_gen_r <= 8'h0;
            alu_wb_done_r          <= 1'b0;
            ret_redirect_r         <= 1'b0;
            ret_redirect_bubble_r  <= 1'b0;
            uop_fp_r               <= 64'h0;
            misc_load_pending_r  <= 1'b0;
            misc_subcode_r       <= 8'h0;
            ret_pending_r        <= 1'b0;
            far_ind_step_r       <= 2'd0;
            movs_active_r        <= 1'b0;
            movs_store_phase_r   <= 1'b0;
            movs_data_r          <= 32'd0;
            movs_si_r            <= 32'd0;
            movs_di_r            <= 32'd0;
            movs_cx_r            <= 32'd0;
            movs_rep_r           <= 1'b0;
            movs_size_r          <= 2'b00;
            movs_df_r            <= 1'b0;
            movs_finish_r        <= 1'b0;
            alu_rmw_store_r      <= 1'b0;
            alu_rmw_data_r       <= 32'd0;
            far_ind_offset_r     <= 32'd0;
            far_ind_addr_r       <= 32'd0;
            far_ind_beat2_issued_r <= 1'b0;
            far_ind_beat2_arm_r    <= 1'b0;
            far_ind_beat2_gap_r    <= 1'b0;
            far_ind_hi_r         <= 32'd0;
            far_ind_gdtr_commit_r <= 1'b0;
            far_call_pending_r   <= 1'b0;
            far_call_step_r      <= 2'd0;
            far_call_esp_base_r  <= 32'd0;
            far_call_far_offset_r <= 32'h0;
            far_call_far_selector_r <= 16'h0;
            mem_hold_valid_r     <= 1'b0;
            mem_hold_we_r        <= 1'b0;
            mem_hold_io_r        <= 1'b0;
            mem_hold_addr_r      <= 32'h0;
            mem_hold_wdata_r     <= 32'h0;
        end else begin
            if (movs_finish_r)
                movs_finish_r <= 1'b0;
            if (pusha_finish_r)
                pusha_finish_r <= 1'b0;
            // Keep mem_op_complete sticky across brief ~valid bubbles (IFU reload
            // after CALL write_ip). Clearing it here allowed the same CALL uop to
            // re-arm and push a second return address over the stack argument.
            // Near RET: after a redirect bubble, drop sticky complete so a second
            // consecutive RET (identical uop fingerprint) still pops the stack.
            if (load_pending_r & i_mem_done & ret_pending_r) begin
                ret_redirect_r        <= 1'b1;
                ret_redirect_bubble_r <= 1'b0;
            end else if (~i_uop_valid & ret_redirect_r) begin
                ret_redirect_bubble_r <= 1'b1;
                seg_load_complete_r   <= 1'b0;
            end else if (i_uop_valid & ret_redirect_r & ret_redirect_bubble_r) begin
                mem_op_complete_r     <= 1'b0;
                alu_wb_done_r         <= 1'b0;
                mem_op_gen_r          <= mem_op_gen_r + 8'd1;
                uop_fp_r              <= uop_fp;
                ret_redirect_r        <= 1'b0;
                ret_redirect_bubble_r <= 1'b0;
            end else if (~i_uop_valid) begin
                seg_load_complete_r  <= 1'b0;
            end else if (uop_changed) begin
                mem_op_complete_r    <= 1'b0;
                alu_wb_done_r        <= 1'b0;
                alu_rmw_store_r      <= 1'b0;
                mem_op_gen_r         <= mem_op_gen_eff;
                uop_fp_r             <= uop_fp;
            end
            // One-shot writeback only for pure ALU (NOT/TEST/ADD/…). Mem ops and
            // CALL/PUSH keep multi-cycle write_gpr behaviour unchanged.
            if (i_uop_valid & write_gpr & ~load_pending_r & ~far_call_pending_r &
                ~mem_op_complete_eff & exu_opcode_is_alu(uop_opcode) &
                (uop_opcode != `UOP_CMP) & (uop_changed | ~alu_wb_done_r)) begin
                alu_wb_done_r <= 1'b1;
            end
            // One-cycle GDTR/IDTR commit strobe from latched beat2 dword.
            if (far_ind_gdtr_commit_r) begin
                far_ind_gdtr_commit_r <= 1'b0;
            end
            // Arm beat2 one cycle after issue so beat0 done/rdata cannot commit.
            if (far_ind_beat2_issued_r & ~far_ind_beat2_arm_r) begin
                far_ind_beat2_arm_r <= 1'b1;
            end
            // LGDT/LIDT: one-cycle request gap after beat0 so BIU/cache drop
            // the old beat before addr+4 is issued (avoids base=limit<<16).
            if (far_ind_beat2_gap_r) begin
                far_ind_beat2_gap_r    <= 1'b0;
                mem_hold_addr_r        <= far_ind_addr_r + 32'd4;
                mem_hold_valid_r       <= 1'b1;
                mem_hold_we_r          <= 1'b0;
                mem_hold_io_r          <= 1'b0;
                far_ind_beat2_issued_r <= 1'b1;
                far_ind_beat2_arm_r    <= 1'b0;
            end
            // PUSHA/POPA 启动：uop 到达即进入 8 拍 FSM（抑制单拍 PUSH/POP 发射）
            if (i_uop_valid & i_wrb_ready & ~load_pending_r & ~far_call_pending_r &
                ~mem_op_complete_eff &
                (((uop_opcode == `UOP_PUSH) &
                  (i_uop.uop_immediate[7: 0] == `UOP_TAG_PUSHA)) |
                 ((uop_opcode == `UOP_POP) &
                  (i_uop.uop_immediate[7: 0] == `UOP_TAG_POPA))) &
                ~pusha_active_r) begin
                pusha_active_r   <= 1'b1;
                pusha_is_popa_r  <= (uop_opcode == `UOP_POP);
                pusha_step_r     <= 4'd0;
                pusha_esp_base_r <= i_gpr_esp;
                pusha_size_r     <= i_uop.uop_mem_size;
            end
            // Protected-mode segment loads: wait for SLU before retiring (avoids re-issue).
            if (i_uop_valid & i_wrb_ready & i_cr0_data[0] & ~load_pending_r &
                ~far_call_pending_r & ~seg_load_pending_r & ~seg_load_complete_r &
                seg_load_valid) begin
                seg_load_pending_r <= 1'b1;
            end else if (seg_load_pending_r & i_slu_ready) begin
                seg_load_pending_r  <= 1'b0;
                seg_load_complete_r <= 1'b1;
            end
            if (i_uop_valid & i_wrb_ready & ~load_pending_r & ~far_call_pending_r &
                ~seg_load_pending_r & ~mem_op_complete_eff & mem_valid) begin
                load_pending_r <= 1'b1;
                load_dest_r    <= dest_reg;
                mem_hold_valid_r <= 1'b1;
                mem_hold_we_r    <= mem_write_enable;
                mem_hold_io_r    <= data_io_access;
                mem_hold_addr_r  <= mem_address;
                mem_hold_wdata_r <= mem_write_data;
                if (string_is_movs) begin
                    movs_active_r      <= 1'b1;
                    movs_store_phase_r <= 1'b0;
                    movs_finish_r      <= 1'b0;
                    movs_si_r          <= src1_data;
                    movs_di_r          <= src2_data;
                    // REP count follows Address/Operand size: 16-bit uses CX only.
                    movs_cx_r          <= i_uop.uop_rep ?
                                         ((i_uop.uop_mem_size == 2'b10) ?
                                          i_gpr_ecx : {16'h0, i_gpr_ecx[15: 0]}) :
                                         32'd1;
                    movs_rep_r         <= i_uop.uop_rep;
                    movs_size_r        <= i_uop.uop_mem_size;
                    movs_df_r          <= i_df;
                end
                if (uop_opcode == `UOP_RET) begin
                    ret_pending_r <= 1'b1;
                end
                if (uop_opcode == `UOP_MISC) begin
                    misc_load_pending_r <= 1'b1;
                    misc_subcode_r      <= immediate[7: 0];
                    if (immediate[7: 0] == `MISC_SUB_LEAVE) begin
                        load_dest_r <= 3'd5; // POP into EBP
                    end
                    if ((immediate[7: 0] == `MISC_SUB_FAR_JMP) ||
                        (immediate[7: 0] == `MISC_SUB_FAR_CALL) ||
                        (immediate[7: 0] == `MISC_SUB_LGDT) ||
                        (immediate[7: 0] == `MISC_SUB_LIDT)) begin
                        far_ind_step_r         <= 2'd0;
                        far_ind_addr_r         <= mem_address;
                        far_ind_beat2_issued_r <= 1'b0;
                        far_ind_beat2_arm_r    <= 1'b0;
                        far_ind_beat2_gap_r    <= 1'b0;
                        far_ind_gdtr_commit_r  <= 1'b0;
                    end
                end else begin
                    // Non-MISC mem ops must not inherit a prior LGDT/LIDT/FAR_*
                    // misc_subcode: PUSH after LGDT would otherwise treat mem_done
                    // as LGDT beat0 and redirect the hold address to addr+4.
                    misc_load_pending_r    <= 1'b0;
                    misc_subcode_r         <= 8'h0;
                    far_ind_step_r         <= 2'd0;
                    far_ind_beat2_issued_r <= 1'b0;
                    far_ind_beat2_arm_r    <= 1'b0;
                end
            end else if (i_uop_valid & i_wrb_ready & ~load_pending_r & ~far_call_pending_r &
                         (uop_opcode == `UOP_MISC) &&
                         (immediate[7: 0] == `MISC_SUB_FAR_CALL) && ~mem_access) begin
                far_call_pending_r    <= 1'b1;
                far_call_step_r       <= 2'd0;
                far_call_esp_base_r   <= i_gpr_esp;
                far_call_far_offset_r <= displacement;
                far_call_far_selector_r <= immediate[23: 8];
            end else if (load_pending_r & i_mem_done) begin
                // MOVS: load → store → (next element | finish). Keep uop in EXU.
                if (movs_active_r | (string_is_movs & i_uop_valid)) begin
                    if (~movs_store_phase_r) begin
                        begin
                            logic [31: 0] movs_lane;
                            logic [31: 0] movs_elem;
                            unique case (mem_hold_addr_r[1: 0])
                                2'b00:   movs_lane = i_mem_rdata;
                                2'b01:   movs_lane = { 8'h0, i_mem_rdata[31: 8]};
                                2'b10:   movs_lane = {16'h0, i_mem_rdata[31:16]};
                                default: movs_lane = {24'h0, i_mem_rdata[31:24]};
                            endcase
                            unique case (movs_size_r)
                                2'b00:   movs_elem = {24'h0, movs_lane[7: 0]};
                                2'b01:   movs_elem = {16'h0, movs_lane[15: 0]};
                                default: movs_elem = movs_lane;
                            endcase
                            movs_data_r        <= movs_elem;
                            mem_hold_wdata_r   <= movs_elem;
                        end
                        movs_store_phase_r <= 1'b1;
                        load_pending_r     <= 1'b1;
                        mem_hold_valid_r   <= 1'b1;
                        mem_hold_we_r      <= 1'b1;
                        mem_hold_io_r      <= 1'b0;
                        mem_hold_addr_r    <= movs_di_r;
                    end else begin
                        begin
                            logic [31: 0] step_c;
                            logic [31: 0] si_n;
                            logic [31: 0] di_n;
                            logic [31: 0] cx_n;
                            step_c = movs_df_r ? (~((movs_size_r == 2'b00) ? 32'd1 :
                                                   (movs_size_r == 2'b01) ? 32'd2 : 32'd4) + 32'd1) :
                                                 ((movs_size_r == 2'b00) ? 32'd1 :
                                                  (movs_size_r == 2'b01) ? 32'd2 : 32'd4);
                            if (movs_size_r == 2'b10) begin
                                si_n = movs_si_r + step_c;
                                di_n = movs_di_r + step_c;
                            end else begin
                                si_n = {16'h0, movs_si_r[15: 0] + step_c[15: 0]};
                                di_n = {16'h0, movs_di_r[15: 0] + step_c[15: 0]};
                            end
                            cx_n = movs_cx_r - 32'd1;
                            movs_si_r <= si_n;
                            movs_di_r <= di_n;
                            movs_cx_r <= cx_n;
                            if (movs_rep_r & (cx_n != 32'd0)) begin
                                movs_store_phase_r <= 1'b0;
                                load_pending_r     <= 1'b1;
                                mem_hold_valid_r   <= 1'b1;
                                mem_hold_we_r      <= 1'b0;
                                mem_hold_io_r      <= 1'b0;
                                mem_hold_addr_r    <= si_n;
                            end else begin
                                movs_active_r      <= 1'b0;
                                movs_store_phase_r <= 1'b0;
                                movs_finish_r      <= 1'b1;
                                load_pending_r     <= 1'b0;
                                mem_hold_valid_r   <= 1'b0;
                                mem_op_complete_r  <= 1'b1;
                                mem_op_complete_gen_r <= mem_op_gen_eff;
                            end
                        end
                    end
                end else if (exu_opcode_is_alu(uop_opcode) & mem_access & ~alu_load_dir &
                             ~((uop_opcode == `UOP_CMP) | (uop_opcode == `UOP_TEST)) &
                             ~alu_rmw_store_r) begin
                    // 内存形式 ALU RMW：load 完成 — 提交标志/结果，武装 store 拍
                    // （imm 与寄存器值操作数统一；CMP/TEST 只读不写；load 方向无需 store）
                    alu_rmw_store_r    <= 1'b1;
                    alu_rmw_data_r     <= tmp_result;
                    load_pending_r     <= 1'b1;
                    mem_hold_valid_r   <= 1'b1;
                    mem_hold_we_r      <= 1'b1;
                    mem_hold_wdata_r   <= tmp_result;
                    mem_hold_io_r      <= 1'b0;
                end else if (alu_rmw_store_r) begin
                    alu_rmw_store_r       <= 1'b0;
                    load_pending_r        <= 1'b0;
                    mem_hold_valid_r      <= 1'b0;
                    mem_op_complete_r     <= 1'b1;
                    mem_op_complete_gen_r <= mem_op_gen_eff;
                end else if ((uop_opcode == `UOP_PUSH) &
                             (i_uop.uop_immediate[7: 0] == `UOP_TAG_PUSHA)) begin
                    // PUSHA store 拍推进：最后一步收尾并提交 ESP
                    if (pusha_step_r == 4'd7) begin
                        pusha_active_r        <= 1'b0;
                        pusha_finish_r        <= 1'b1;
                        load_pending_r        <= 1'b0;
                        mem_hold_valid_r      <= 1'b0;
                        mem_op_complete_r     <= 1'b1;
                        mem_op_complete_gen_r <= mem_op_gen_eff;
                    end else begin
                        pusha_step_r     <= pusha_step_r + 4'd1;
                        load_pending_r   <= 1'b1;
                        mem_hold_valid_r <= 1'b1;
                        mem_hold_we_r    <= 1'b1;
                        mem_hold_addr_r  <= f_stack_wrap(
                                             pusha_esp_base_r -
                                             (({28'h0, pusha_step_r} + 32'd2) *
                                              pusha_size_bytes),
                                             pusha_size_r == 2'b01);
                        mem_hold_wdata_r <= f_pusha_data(pusha_step_r + 4'd1);
                    end
                end else if ((uop_opcode == `UOP_POP) &
                             (i_uop.uop_immediate[7: 0] == `UOP_TAG_POPA)) begin
                    // POPA load 拍推进：最后一步收尾并提交 ESP
                    if (pusha_step_r == 4'd7) begin
                        pusha_active_r        <= 1'b0;
                        pusha_finish_r        <= 1'b1;
                        load_pending_r        <= 1'b0;
                        mem_hold_valid_r      <= 1'b0;
                        mem_op_complete_r     <= 1'b1;
                        mem_op_complete_gen_r <= mem_op_gen_eff;
                    end else begin
                        pusha_step_r     <= pusha_step_r + 4'd1;
                        load_pending_r   <= 1'b1;
                        mem_hold_valid_r <= 1'b1;
                        mem_hold_we_r    <= 1'b0;
                        mem_hold_addr_r  <= f_stack_wrap(
                                             pusha_esp_base_r +
                                             (({28'h0, pusha_step_r} + 32'd1) *
                                              pusha_size_bytes),
                                             pusha_size_r == 2'b01);
                    end
                end else if ((uop_opcode == `UOP_MISC) &
                             (immediate[7: 0] == `MISC_SUB_ENTER) & ~enter_active_r) begin
                    // ENTER 首拍（push EBP）完成：初始化 FSM
                    enter_active_r   <= 1'b1;
                    enter_step_r     <= 6'd0;
                    enter_level_r    <= {1'b0, immediate[12: 8]};
                    enter_frame_r    <= (i_uop.uop_mem_size == 2'b01) ?
                                        {16'h0, mem_hold_addr_r[15: 0]} : mem_hold_addr_r;
                    enter_top_r      <= (i_uop.uop_mem_size == 2'b01) ?
                                        {16'h0, mem_hold_addr_r[15: 0]} : mem_hold_addr_r;
                    enter_alloc_r    <= i_uop.uop_displacement;
                    enter_size_r     <= i_uop.uop_mem_size;
                    if (immediate[12: 8] == 8'd0) begin
                        // level=0：直接结束（ESP=frame-alloc，EBP=frame）
                        enter_active_r        <= 1'b0;
                        enter_load_phase_r    <= 1'b0;
                        load_pending_r        <= 1'b0;
                        mem_hold_valid_r      <= 1'b0;
                        mem_op_complete_r     <= 1'b1;
                        mem_op_complete_gen_r <= mem_op_gen_eff;
                    end else begin
                        enter_load_phase_r <= 1'b1;
                        load_pending_r     <= 1'b1;
                        mem_hold_valid_r   <= 1'b1;
                        mem_hold_we_r      <= 1'b0;
                        mem_hold_addr_r    <= f_stack_wrap(
                                             mem_hold_addr_r -
                                             ((i_uop.uop_mem_size == 2'b01) ? 32'd2 : 32'd4),
                                             i_uop.uop_mem_size == 2'b01);
                    end
                end else if (enter_active_r) begin
                    if (enter_load_phase_r) begin
                        // 复制循环 load 完成 → 存到 top-size
                        logic [31: 0] enter_lane;
                        unique case (mem_hold_addr_r[1: 0])
                            2'b00:   enter_lane = i_mem_rdata;
                            2'b01:   enter_lane = { 8'h0, i_mem_rdata[31: 8]};
                            2'b10:   enter_lane = {16'h0, i_mem_rdata[31:16]};
                            default: enter_lane = {24'h0, i_mem_rdata[31:24]};
                        endcase
                        unique case (enter_size_r)
                            2'b00:   enter_data_r = {24'h0, enter_lane[7: 0]};
                            2'b01:   enter_data_r = {16'h0, enter_lane[15: 0]};
                            default: enter_data_r = enter_lane;
                        endcase
                        enter_load_phase_r <= 1'b0;
                        load_pending_r     <= 1'b1;
                        mem_hold_valid_r   <= 1'b1;
                        mem_hold_we_r      <= 1'b1;
                        mem_hold_addr_r    <= f_stack_wrap(enter_top_r - enter_size_bytes,
                                                           enter_size_r == 2'b01);
                        mem_hold_wdata_r   <= enter_data_r;
                    end else begin
                        // 复制循环 store 完成 → 下一层或结束
                        enter_top_r <= enter_top_r - enter_size_bytes;
                        if (enter_step_r == enter_level_r) begin
                            enter_active_r        <= 1'b0;
                            load_pending_r        <= 1'b0;
                            mem_hold_valid_r      <= 1'b0;
                            mem_op_complete_r     <= 1'b1;
                            mem_op_complete_gen_r <= mem_op_gen_eff;
                        end else begin
                            enter_step_r     <= enter_step_r + 6'd1;
                            enter_load_phase_r <= 1'b1;
                            load_pending_r   <= 1'b1;
                            mem_hold_valid_r <= 1'b1;
                            mem_hold_we_r    <= 1'b0;
                            mem_hold_addr_r  <= f_stack_wrap(
                                                enter_frame_r -
                                                (({26'h0, enter_step_r} + 32'd1) *
                                                 enter_size_bytes),
                                                enter_size_r == 2'b01);
                        end
                    end
                end else begin
                load_pending_r      <= 1'b0;
                mem_hold_valid_r    <= 1'b0;
                if ((uop_opcode == `UOP_CMP) ||
                    ((uop_opcode == `UOP_MISC) &&
                     ((misc_subcode_r == `MISC_SUB_IN) ||
                      (misc_subcode_r == `MISC_SUB_OUT)))) begin
                    // Sticky complete prevents IN/OUT from re-asserting mem_valid
                    // (decode path uses ~load_pending) and double-issuing IO.
                    mem_op_complete_r     <= 1'b1;
                    mem_op_complete_gen_r <= mem_op_gen_eff;
                end
                // Multi-beat continuation only applies to the active UOP_MISC that
                // started the pending sequence — never to PUSH/POP/etc.
                if ((uop_opcode == `UOP_MISC) &&
                    ((misc_subcode_r == `MISC_SUB_FAR_JMP) ||
                     (misc_subcode_r == `MISC_SUB_FAR_CALL) ||
                     (misc_subcode_r == `MISC_SUB_LGDT) ||
                     (misc_subcode_r == `MISC_SUB_LIDT))) begin
                    if (far_ind_step_r == 2'd0) begin
                        far_ind_offset_r    <= i_mem_rdata;
                        load_pending_r      <= 1'b1;
                        misc_load_pending_r <= 1'b1;
                        far_ind_step_r      <= 2'd1;
                        if ((misc_subcode_r == `MISC_SUB_LGDT) ||
                            (misc_subcode_r == `MISC_SUB_LIDT)) begin
                            // Drop request for one cycle, then issue addr+4.
                            mem_hold_valid_r       <= 1'b0;
                            far_ind_beat2_gap_r    <= 1'b1;
                            far_ind_beat2_issued_r <= 1'b0;
                            far_ind_beat2_arm_r    <= 1'b0;
                        end else begin
                            mem_hold_addr_r        <= far_ind_addr_r + 32'd4;
                            mem_hold_valid_r       <= 1'b1;
                            mem_hold_we_r          <= 1'b0;
                            mem_hold_io_r          <= 1'b0;
                            far_ind_beat2_issued_r <= 1'b0;
                            far_ind_beat2_arm_r    <= 1'b0;
                        end
                    end else if (misc_subcode_r == `MISC_SUB_FAR_CALL) begin
                        misc_load_pending_r   <= 1'b0;
                        far_ind_step_r        <= 2'd0;
                        far_ind_beat2_issued_r <= 1'b0;
                        far_ind_beat2_arm_r    <= 1'b0;
                        far_call_pending_r    <= 1'b1;
                        far_call_step_r       <= 2'd0;
                        far_call_esp_base_r   <= i_gpr_esp;
                        far_call_far_offset_r <= far_ind_offset_r;
                        far_call_far_selector_r <= i_mem_rdata[15: 0];
                    end else if ((misc_subcode_r == `MISC_SUB_LGDT) ||
                                 (misc_subcode_r == `MISC_SUB_LIDT)) begin
                        if (far_ind_beat2_ok) begin
                            far_ind_hi_r           <= i_mem_rdata;
                            far_ind_gdtr_commit_r  <= 1'b1;
                            misc_load_pending_r    <= 1'b0;
                            far_ind_step_r         <= 2'd0;
                            far_ind_beat2_issued_r <= 1'b0;
                            far_ind_beat2_arm_r    <= 1'b0;
                            far_ind_beat2_gap_r    <= 1'b0;
                            mem_op_complete_r      <= 1'b1;
                            mem_op_complete_gen_r  <= mem_op_gen_eff;
                        end else begin
                            // Wait for armed beat2 done (or re-issue addr+4)
                            load_pending_r         <= 1'b1;
                            misc_load_pending_r    <= 1'b1;
                            mem_hold_addr_r        <= far_ind_addr_r + 32'd4;
                            mem_hold_valid_r       <= 1'b1;
                            mem_hold_we_r          <= 1'b0;
                            far_ind_step_r         <= 2'd1;
                            far_ind_beat2_issued_r <= 1'b1;
                            far_ind_beat2_arm_r    <= 1'b0;
                        end
                    end else begin
                        // FAR_JMP beat1
                        misc_load_pending_r    <= 1'b0;
                        far_ind_step_r         <= 2'd0;
                        far_ind_beat2_issued_r <= 1'b0;
                        far_ind_beat2_arm_r    <= 1'b0;
                        mem_op_complete_r      <= 1'b1;
                        mem_op_complete_gen_r  <= mem_op_gen_eff;
                    end
                end else begin
                    // PUSH/POP/LOAD/STORE/etc: sticky complete so mem_valid stays
                    // low after done (access_memory would otherwise re-start while
                    // load_pending still holds the request high for one cycle).
                    misc_load_pending_r   <= 1'b0;
                    mem_op_complete_r     <= 1'b1;
                    // Tag with stable gen_r (not gen_eff): on the done beat the next
                    // uop may already be combinationally visible and bump gen_eff.
                    mem_op_complete_gen_r <= mem_op_gen_eff;
                end
                ret_pending_r <= 1'b0;
                end // ~movs
            end else if (far_call_pending_r & i_mem_done) begin
                if (far_call_step_r == 2'd0) begin
                    far_call_step_r <= 2'd1;
                end else begin
                    far_call_pending_r <= 1'b0;
                    far_call_step_r    <= 2'd0;
                end
            end
        end
    end

    // All memory ops (loads, stores, IO) wait for mem_done. Stores previously
    // retired while LSU was still translating; after retire exu_mem_* dropped
    // and the store never committed (and LSU saw wrong seg/addr).
    logic mem_needs_wait;
    logic multi_beat_mid;
    assign mem_needs_wait = mem_valid;
    // Keep multi-beat uops in EXU until the final data beat retires.
    // LGDT/LIDT: retire on beat2 done (far_ind_beat2_ok).
    // Far-ind JMP/CALL: retire only after selector beat (step!=0 + done).
    // MOVS REP: keep uop until all elements finish.
    assign multi_beat_mid =
        (movs_active_r & ~movs_finish_r) |
        (alu_rmw_store_r) |
        (pusha_active_r) |
        (enter_active_r) |
        (load_pending_r & (uop_opcode == `UOP_MISC) &
        (((misc_subcode_r == `MISC_SUB_LGDT) | (misc_subcode_r == `MISC_SUB_LIDT)) ?
         ~(far_ind_beat2_ok & i_mem_done) :
         (((misc_subcode_r == `MISC_SUB_FAR_JMP) | (misc_subcode_r == `MISC_SUB_FAR_CALL)) &
          (far_ind_step_r == 2'd0))));

    // Allow ready on the mem_done beat even while load_pending is still set,
    // otherwise IN/OUT never handshake and re-issue forever after each done pulse.
    // Block ready on multi-beat mid so the uop (and CS override) stays in EXU.
    assign o_stage_ready       = i_wrb_ready & ~far_call_pending_r & ~multi_beat_mid &
                                 (~seg_load_pending_r | i_slu_ready) &
                                 (~load_pending_r | i_mem_done) &
                                 ~(mem_needs_wait & ~load_pending_r);
    assign o_multicycle_stall  = (load_pending_r & ~i_mem_done) | far_call_pending_r |
                                 multi_beat_mid |
                                 (seg_load_pending_r & ~i_slu_ready) |
                                 (mem_needs_wait & ~load_pending_r);
    assign o_stage_valid       = (i_uop_valid & mem_op_complete_eff) |
                                 (movs_finish_r) |
                                 ((load_pending_r | far_call_pending_r) & i_mem_done &
                                  ~multi_beat_mid) |
                                 (seg_load_pending_r & i_slu_ready) |
                                 (i_uop_valid & seg_load_complete_r) |
                                 (i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                                  ~seg_load_pending_r & ~seg_load_complete_r & ~mem_needs_wait &
                                  ~movs_active_r &
                                  ~(i_cr0_data[0] & seg_load_valid));

    always_comb begin
        logic [2:0] active_dest;
        active_dest = (far_call_pending_r & i_mem_done) ? 3'd4 :
                      (load_pending_r & i_mem_done &
                       (uop_opcode == `UOP_STRING) & ~is_store & ~string_is_movs) ? 3'd0 :
                      (load_pending_r & i_mem_done) ? load_dest_r : dest_reg;

        o_wrb_gpr_enable_EAX = 1'b0;
        o_wrb_gpr_enable_AX  = 1'b0;
        o_wrb_gpr_enable_AL  = 1'b0;
        o_wrb_gpr_enable_AH  = 1'b0;
        o_wrb_gpr_enable_EBX = 1'b0;
        o_wrb_gpr_enable_BX  = 1'b0;
        o_wrb_gpr_enable_BL  = 1'b0;
        o_wrb_gpr_enable_BH  = 1'b0;
        o_wrb_gpr_enable_ECX = 1'b0;
        o_wrb_gpr_enable_CX  = 1'b0;
        o_wrb_gpr_enable_CL  = 1'b0;
        o_wrb_gpr_enable_CH  = 1'b0;
        o_wrb_gpr_enable_EDX = 1'b0;
        o_wrb_gpr_enable_DX  = 1'b0;
        o_wrb_gpr_enable_DL  = 1'b0;
        o_wrb_gpr_enable_DH  = 1'b0;
        o_wrb_gpr_enable_ESP = 1'b0;
        o_wrb_gpr_enable_SP  = 1'b0;
        o_wrb_gpr_enable_EBP = 1'b0;
        o_wrb_gpr_enable_BP  = 1'b0;
        o_wrb_gpr_enable_ESI = 1'b0;
        o_wrb_gpr_enable_SI  = 1'b0;
        o_wrb_gpr_enable_EDI = 1'b0;
        o_wrb_gpr_enable_DI  = 1'b0;

        // Do not arm RF writes on sticky mem_op_complete alone — that re-applied
        // the prior IN's AL=LSR value after NOT had already written ~LSR, so
        // TEST/JZ never saw the inverted result (SeaBIOS serial wait spin).
        // alu_wb_done_r: one write per ALU uop while it remains in EXU.
        if (((i_uop_valid & ~load_pending_r & ~far_call_pending_r & ~mem_op_complete_eff &
              (~exu_opcode_is_alu(uop_opcode) | (uop_opcode == `UOP_CMP) |
               uop_changed | ~alu_wb_done_r)) |
             (load_pending_r & i_mem_done) |
             (far_call_pending_r & i_mem_done & (far_call_step_r == 2'd1))) && write_gpr) begin
            case (active_dest)
                3'd0: begin
                    o_wrb_gpr_enable_EAX = 1'b1;
                    o_wrb_gpr_enable_AX  = 1'b1;
                    o_wrb_gpr_enable_AL  = 1'b1;
                    o_wrb_gpr_enable_AH  = 1'b1;
                end
                3'd1: begin
                    o_wrb_gpr_enable_ECX = 1'b1;
                    o_wrb_gpr_enable_CX  = 1'b1;
                    o_wrb_gpr_enable_CL  = 1'b1;
                    o_wrb_gpr_enable_CH  = 1'b1;
                end
                3'd2: begin
                    o_wrb_gpr_enable_EDX = 1'b1;
                    o_wrb_gpr_enable_DX  = 1'b1;
                    o_wrb_gpr_enable_DL  = 1'b1;
                    o_wrb_gpr_enable_DH  = 1'b1;
                end
                3'd3: begin
                    o_wrb_gpr_enable_EBX = 1'b1;
                    o_wrb_gpr_enable_BX  = 1'b1;
                    o_wrb_gpr_enable_BL  = 1'b1;
                    o_wrb_gpr_enable_BH  = 1'b1;
                end
                3'd4: begin
                    o_wrb_gpr_enable_ESP = 1'b1;
                    o_wrb_gpr_enable_SP  = 1'b1;
                end
                3'd5: begin
                    o_wrb_gpr_enable_EBP = 1'b1;
                    o_wrb_gpr_enable_BP  = 1'b1;
                end
                3'd6: begin
                    o_wrb_gpr_enable_ESI = 1'b1;
                    o_wrb_gpr_enable_SI  = 1'b1;
                end
                3'd7: begin
                    o_wrb_gpr_enable_EDI = 1'b1;
                    o_wrb_gpr_enable_DI  = 1'b1;
                end
            endcase
        end
        // Byte MOV r8,imm: only AL/*L or AH/*H (eee[0]), never full EAX/ESP.
        if (i_uop_valid & ~load_pending_r & ~far_call_pending_r & ~mem_op_complete_eff &
            (uop_opcode == `UOP_MOV) & ~mem_access & has_imm &
            (i_uop.uop_mem_size == 2'b00) & write_gpr) begin
            o_wrb_gpr_enable_EAX = 1'b0;
            o_wrb_gpr_enable_AX  = 1'b0;
            o_wrb_gpr_enable_AL  = 1'b0;
            o_wrb_gpr_enable_AH  = 1'b0;
            o_wrb_gpr_enable_ECX = 1'b0;
            o_wrb_gpr_enable_CX  = 1'b0;
            o_wrb_gpr_enable_CL  = 1'b0;
            o_wrb_gpr_enable_CH  = 1'b0;
            o_wrb_gpr_enable_EDX = 1'b0;
            o_wrb_gpr_enable_DX  = 1'b0;
            o_wrb_gpr_enable_DL  = 1'b0;
            o_wrb_gpr_enable_DH  = 1'b0;
            o_wrb_gpr_enable_EBX = 1'b0;
            o_wrb_gpr_enable_BX  = 1'b0;
            o_wrb_gpr_enable_BL  = 1'b0;
            o_wrb_gpr_enable_BH  = 1'b0;
            o_wrb_gpr_enable_ESP = 1'b0;
            o_wrb_gpr_enable_SP  = 1'b0;
            if (i_uop.uop_eee[0]) begin
                unique case (active_dest)
                    3'd0: o_wrb_gpr_enable_AH = 1'b1;
                    3'd1: o_wrb_gpr_enable_CH = 1'b1;
                    3'd2: o_wrb_gpr_enable_DH = 1'b1;
                    3'd3: o_wrb_gpr_enable_BH = 1'b1;
                    default: ;
                endcase
            end else begin
                unique case (active_dest)
                    3'd0: o_wrb_gpr_enable_AL = 1'b1;
                    3'd1: o_wrb_gpr_enable_CL = 1'b1;
                    3'd2: o_wrb_gpr_enable_DL = 1'b1;
                    3'd3: o_wrb_gpr_enable_BL = 1'b1;
                    default: ;
                endcase
            end
        end
        // Byte shift/rotate (ROR CL, SHR AL, …): only the selected *L/*H lane.
        // Full ECX/CX/CH enables were clearing CH during FreeDOS LBA→CHS (ROR CL).
        if (i_uop_valid & ~load_pending_r & ~far_call_pending_r & ~mem_op_complete_eff &
            write_gpr & (i_uop.uop_mem_size == 2'b00) & ~mem_access &
            exu_opcode_is_shift(uop_opcode)) begin
            o_wrb_gpr_enable_EAX = 1'b0;
            o_wrb_gpr_enable_AX  = 1'b0;
            o_wrb_gpr_enable_AL  = 1'b0;
            o_wrb_gpr_enable_AH  = 1'b0;
            o_wrb_gpr_enable_ECX = 1'b0;
            o_wrb_gpr_enable_CX  = 1'b0;
            o_wrb_gpr_enable_CL  = 1'b0;
            o_wrb_gpr_enable_CH  = 1'b0;
            o_wrb_gpr_enable_EDX = 1'b0;
            o_wrb_gpr_enable_DX  = 1'b0;
            o_wrb_gpr_enable_DL  = 1'b0;
            o_wrb_gpr_enable_DH  = 1'b0;
            o_wrb_gpr_enable_EBX = 1'b0;
            o_wrb_gpr_enable_BX  = 1'b0;
            o_wrb_gpr_enable_BL  = 1'b0;
            o_wrb_gpr_enable_BH  = 1'b0;
            o_wrb_gpr_enable_ESP = 1'b0;
            o_wrb_gpr_enable_SP  = 1'b0;
            o_wrb_gpr_enable_EBP = 1'b0;
            o_wrb_gpr_enable_BP  = 1'b0;
            o_wrb_gpr_enable_ESI = 1'b0;
            o_wrb_gpr_enable_SI  = 1'b0;
            o_wrb_gpr_enable_EDI = 1'b0;
            o_wrb_gpr_enable_DI  = 1'b0;
            if (i_uop.uop_eee[0]) begin
                unique case (active_dest)
                    3'd0: o_wrb_gpr_enable_AH = 1'b1;
                    3'd1: o_wrb_gpr_enable_CH = 1'b1;
                    3'd2: o_wrb_gpr_enable_DH = 1'b1;
                    3'd3: o_wrb_gpr_enable_BH = 1'b1;
                    default: ;
                endcase
            end else begin
                unique case (active_dest)
                    3'd0: o_wrb_gpr_enable_AL = 1'b1;
                    3'd1: o_wrb_gpr_enable_CL = 1'b1;
                    3'd2: o_wrb_gpr_enable_DL = 1'b1;
                    3'd3: o_wrb_gpr_enable_BL = 1'b1;
                    default: ;
                endcase
            end
        end
        // ALU/MOV 字节与 16 位写回窄化：只写目标寄存器的 *L/*H 或 AX 通道，
        // 防止全宽结果破坏父寄存器高位（ADD AL,1 曾把 EAX 写成 32 位和）。
        // dest 通道：寄存器形式 = r/m（rm_high）；内存 load 方向 = eee（reg_high）。
        if (write_gpr & alu_mask_en & ~exu_opcode_is_shift(uop_opcode) &
            (i_uop.uop_mem_size != 2'b10)) begin
            o_wrb_gpr_enable_EAX = 1'b0;
            o_wrb_gpr_enable_AX  = 1'b0;
            o_wrb_gpr_enable_AL  = 1'b0;
            o_wrb_gpr_enable_AH  = 1'b0;
            o_wrb_gpr_enable_ECX = 1'b0;
            o_wrb_gpr_enable_CX  = 1'b0;
            o_wrb_gpr_enable_CL  = 1'b0;
            o_wrb_gpr_enable_CH  = 1'b0;
            o_wrb_gpr_enable_EDX = 1'b0;
            o_wrb_gpr_enable_DX  = 1'b0;
            o_wrb_gpr_enable_DL  = 1'b0;
            o_wrb_gpr_enable_DH  = 1'b0;
            o_wrb_gpr_enable_EBX = 1'b0;
            o_wrb_gpr_enable_BX  = 1'b0;
            o_wrb_gpr_enable_BL  = 1'b0;
            o_wrb_gpr_enable_BH  = 1'b0;
            o_wrb_gpr_enable_ESP = 1'b0;
            o_wrb_gpr_enable_SP  = 1'b0;
            o_wrb_gpr_enable_EBP = 1'b0;
            o_wrb_gpr_enable_BP  = 1'b0;
            o_wrb_gpr_enable_ESI = 1'b0;
            o_wrb_gpr_enable_SI  = 1'b0;
            o_wrb_gpr_enable_EDI = 1'b0;
            o_wrb_gpr_enable_DI  = 1'b0;
            if (i_uop.uop_mem_size == 2'b00) begin
                if (alu_dest_high) begin
                    unique case (active_dest)
                        3'd0: o_wrb_gpr_enable_AH = 1'b1;
                        3'd1: o_wrb_gpr_enable_CH = 1'b1;
                        3'd2: o_wrb_gpr_enable_DH = 1'b1;
                        3'd3: o_wrb_gpr_enable_BH = 1'b1;
                        default: ;
                    endcase
                end else begin
                    unique case (active_dest)
                        3'd0: o_wrb_gpr_enable_AL = 1'b1;
                        3'd1: o_wrb_gpr_enable_CL = 1'b1;
                        3'd2: o_wrb_gpr_enable_DL = 1'b1;
                        3'd3: o_wrb_gpr_enable_BL = 1'b1;
                        default: ;
                    endcase
                end
            end else begin
                unique case (active_dest)
                    3'd0: o_wrb_gpr_enable_AX = 1'b1;
                    3'd1: o_wrb_gpr_enable_CX = 1'b1;
                    3'd2: o_wrb_gpr_enable_DX = 1'b1;
                    3'd3: o_wrb_gpr_enable_BX = 1'b1;
                    3'd4: o_wrb_gpr_enable_SP = 1'b1;
                    3'd5: o_wrb_gpr_enable_BP = 1'b1;
                    3'd6: o_wrb_gpr_enable_SI = 1'b1;
                    3'd7: o_wrb_gpr_enable_DI = 1'b1;
                    default: ;
                endcase
            end
        end
        // LODSB/LODSW: only touch AL or AX; do not clear AH via full EAX enable.
        if (load_pending_r & i_mem_done & (uop_opcode == `UOP_STRING) & ~is_store &
            ~string_is_movs & write_gpr) begin
            o_wrb_gpr_enable_EAX = (i_uop.uop_mem_size == 2'b10);
            o_wrb_gpr_enable_AX  = (i_uop.uop_mem_size != 2'b00);
            o_wrb_gpr_enable_AL  = 1'b1;
            o_wrb_gpr_enable_AH  = (i_uop.uop_mem_size != 2'b00);
        end
        // MOVS: write final SI/DI/CX after the last element.
        if (movs_finish_r) begin
            o_wrb_gpr_enable_ESI = 1'b1;
            o_wrb_gpr_enable_SI  = 1'b1;
            o_wrb_gpr_enable_EDI = 1'b1;
            o_wrb_gpr_enable_DI  = 1'b1;
            o_wrb_gpr_enable_ECX = 1'b1;
            o_wrb_gpr_enable_CX  = 1'b1;
            o_wrb_gpr_enable_CL  = 1'b1;
            o_wrb_gpr_enable_CH  = 1'b1;
        end
        // LEAVE: also write ESP := EBP+4 on issue cycle
        if (i_uop_valid & ~load_pending_r & ~far_call_pending_r &
            (uop_opcode == `UOP_MISC) & (immediate[7: 0] == `MISC_SUB_LEAVE)) begin
            o_wrb_gpr_enable_ESP = 1'b1;
            o_wrb_gpr_enable_SP  = 1'b1;
        end
        // POP/RET: update ESP only on the mem_done cycle (not while
        // mem_op_complete is sticky — RF may already hold ESP+4 and src1 may
        // have been refreshed, which would add 4 again).
        if (load_pending_r & i_mem_done &
            ((uop_opcode == `UOP_POP) | (uop_opcode == `UOP_RET) |
             ((uop_opcode == `UOP_MISC) &
              ((misc_subcode_r == `MISC_SUB_POP_SEG) |
               (misc_subcode_r == `MISC_SUB_PUSH_SEG))))) begin
            o_wrb_gpr_enable_ESP = 1'b1;
            o_wrb_gpr_enable_SP  = 1'b1;
        end
        // POPA：每步写目标寄存器（step3 为原始 ESP 槽，跳过）；最终 ESP 单独提交
        if (load_pending_r & i_mem_done & pusha_active_r & pusha_is_popa_r) begin
            o_wrb_gpr_enable_EAX = 1'b0;
            o_wrb_gpr_enable_AX  = 1'b0;
            o_wrb_gpr_enable_AL  = 1'b0;
            o_wrb_gpr_enable_AH  = 1'b0;
            o_wrb_gpr_enable_ESP = 1'b0;
            o_wrb_gpr_enable_SP  = 1'b0;
            if (pusha_step_r != 4'd3) begin
                if (i_uop.uop_mem_size == 2'b01) begin
                    unique case (pusha_step_r)
                        4'd0: o_wrb_gpr_enable_DI = 1'b1;
                        4'd1: o_wrb_gpr_enable_SI = 1'b1;
                        4'd2: o_wrb_gpr_enable_BP = 1'b1;
                        4'd4: o_wrb_gpr_enable_BX = 1'b1;
                        4'd5: o_wrb_gpr_enable_DX = 1'b1;
                        4'd6: o_wrb_gpr_enable_CX = 1'b1;
                        4'd7: o_wrb_gpr_enable_AX = 1'b1;
                        default: ;
                    endcase
                end else begin
                    unique case (pusha_step_r)
                        4'd0: o_wrb_gpr_enable_EDI = 1'b1;
                        4'd1: o_wrb_gpr_enable_ESI = 1'b1;
                        4'd2: o_wrb_gpr_enable_EBP = 1'b1;
                        4'd4: o_wrb_gpr_enable_EBX = 1'b1;
                        4'd5: o_wrb_gpr_enable_EDX = 1'b1;
                        4'd6: o_wrb_gpr_enable_ECX = 1'b1;
                        4'd7: o_wrb_gpr_enable_EAX = 1'b1;
                        default: ;
                    endcase
                end
            end
        end
        // PUSHA/POPA 结束：提交最终 ESP
        if (pusha_finish_r) begin
            o_wrb_gpr_enable_ESP = 1'b1;
            o_wrb_gpr_enable_SP  = 1'b1;
        end
        // ENTER 结束：提交 ESP（=top-alloc）与 EBP（=frame）。
        // level=0 时 active_r 在同一拍被清零，故以 uop 匹配而非 active 门控；
        // 首拍 frame/top 取当前 store 地址（寄存器尚未更新）。
        if (load_pending_r & i_mem_done &
            (uop_opcode == `UOP_MISC) & (immediate[7: 0] == `MISC_SUB_ENTER) &
            (enter_step_r == enter_level_r) & ~enter_load_phase_r) begin
            o_wrb_gpr_enable_ESP = 1'b1;
            o_wrb_gpr_enable_SP  = 1'b1;
            o_wrb_gpr_enable_EBP = 1'b1;
            o_wrb_gpr_enable_BP  = 1'b1;
        end
        // CPUID: write EAX/EBX/ECX/EDX together
        if (i_uop_valid & ~load_pending_r & ~far_call_pending_r &
            (uop_opcode == `UOP_MISC) & (immediate[7: 0] == `MISC_SUB_CPUID)) begin
            o_wrb_gpr_enable_EAX = 1'b1;
            o_wrb_gpr_enable_AX  = 1'b1;
            o_wrb_gpr_enable_AL  = 1'b1;
            o_wrb_gpr_enable_AH  = 1'b1;
            o_wrb_gpr_enable_EBX = 1'b1;
            o_wrb_gpr_enable_BX  = 1'b1;
            o_wrb_gpr_enable_BL  = 1'b1;
            o_wrb_gpr_enable_BH  = 1'b1;
            o_wrb_gpr_enable_ECX = 1'b1;
            o_wrb_gpr_enable_CX  = 1'b1;
            o_wrb_gpr_enable_CL  = 1'b1;
            o_wrb_gpr_enable_CH  = 1'b1;
            o_wrb_gpr_enable_EDX = 1'b1;
            o_wrb_gpr_enable_DX  = 1'b1;
            o_wrb_gpr_enable_DL  = 1'b1;
            o_wrb_gpr_enable_DH  = 1'b1;
        end
        // CDQ/CWD: write EDX with sign-extended high half (tmp_result)
        if (i_uop_valid & ~load_pending_r & ~far_call_pending_r &
            (uop_opcode == `UOP_MISC) & (immediate[7: 0] == `MISC_SUB_CDQ)) begin
            o_wrb_gpr_enable_EDX = 1'b1;
            o_wrb_gpr_enable_DX  = 1'b1;
            o_wrb_gpr_enable_DL  = 1'b1;
            o_wrb_gpr_enable_DH  = 1'b1;
        end
        // MUL/DIV: write EAX/AX; EDX/DX only for word/dword forms
        if ((muldiv_wb | (load_pending_r & i_mem_done & mem_access &
             ((uop_opcode == `UOP_MUL) | (uop_opcode == `UOP_DIV) |
              (uop_opcode == `UOP_IDIV)))) & ~exc_de_valid) begin
            o_wrb_gpr_enable_EAX = 1'b1;
            o_wrb_gpr_enable_AX  = 1'b1;
            o_wrb_gpr_enable_AL  = 1'b1;
            o_wrb_gpr_enable_AH  = 1'b1;
            if (i_uop.uop_mem_size != 2'b00) begin
                o_wrb_gpr_enable_EDX = 1'b1;
                o_wrb_gpr_enable_DX  = 1'b1;
                o_wrb_gpr_enable_DL  = 1'b1;
                o_wrb_gpr_enable_DH  = 1'b1;
            end
        end
        // XCHG r,acc: also write EAX := old r (src2)
        if (i_uop_valid & ~load_pending_r & ~far_call_pending_r &
            (uop_opcode == `UOP_XCHG) & (dest_reg != 3'd0)) begin
            o_wrb_gpr_enable_EAX = 1'b1;
            o_wrb_gpr_enable_AX  = 1'b1;
            o_wrb_gpr_enable_AL  = 1'b1;
            o_wrb_gpr_enable_AH  = 1'b1;
        end
    end

    logic         cpuid_wb;
    assign cpuid_wb = i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                      (uop_opcode == `UOP_MISC) & (immediate[7: 0] == `MISC_SUB_CPUID);

    assign o_wrb_gpr_data_EAX = cpuid_wb ? cpuid_eax :
                                ((i_uop_valid & ~load_pending_r &
                                  (uop_opcode == `UOP_XCHG) & (dest_reg != 3'd0)) ?
                                 src2_data : tmp_result);
    assign o_wrb_gpr_data_AX  = cpuid_wb ? cpuid_eax[15: 0] :
                                ((i_uop_valid & ~load_pending_r &
                                  (uop_opcode == `UOP_XCHG) & (dest_reg != 3'd0)) ?
                                 src2_data[15: 0] : tmp_result[15: 0]);
    assign o_wrb_gpr_data_AL  = cpuid_wb ? cpuid_eax[ 7: 0] :
                                ((i_uop_valid & ~load_pending_r &
                                  (uop_opcode == `UOP_XCHG) & (dest_reg != 3'd0)) ?
                                 src2_data[ 7: 0] : tmp_result[ 7: 0]);
    assign o_wrb_gpr_data_AH  = cpuid_wb ? cpuid_eax[15: 8] :
                                ((i_uop_valid & ~load_pending_r &
                                  (uop_opcode == `UOP_XCHG) & (dest_reg != 3'd0)) ?
                                 src2_data[15: 8] : tmp_result[15: 8]);
    assign o_wrb_gpr_data_EBX = cpuid_wb ? cpuid_ebx : tmp_result;
    assign o_wrb_gpr_data_BX  = cpuid_wb ? cpuid_ebx[15: 0] : tmp_result[15: 0];
    assign o_wrb_gpr_data_BL  = cpuid_wb ? cpuid_ebx[ 7: 0] : tmp_result[ 7: 0];
    assign o_wrb_gpr_data_BH  = cpuid_wb ? cpuid_ebx[15: 8] : tmp_result[15: 8];
    assign o_wrb_gpr_data_ECX = cpuid_wb ? cpuid_ecx :
                                movs_finish_r ? movs_cx_r : tmp_result;
    assign o_wrb_gpr_data_CX  = cpuid_wb ? cpuid_ecx[15: 0] :
                                movs_finish_r ? movs_cx_r[15: 0] : tmp_result[15: 0];
    assign o_wrb_gpr_data_CL  = cpuid_wb ? cpuid_ecx[ 7: 0] :
                                movs_finish_r ? movs_cx_r[ 7: 0] : tmp_result[ 7: 0];
    assign o_wrb_gpr_data_CH  = cpuid_wb ? cpuid_ecx[15: 8] :
                                movs_finish_r ? movs_cx_r[15: 8] : tmp_result[15: 8];
    assign o_wrb_gpr_data_EDX = cpuid_wb ? cpuid_edx :
                                ((muldiv_wb | (load_pending_r & i_mem_done & mem_access &
                                  ((uop_opcode == `UOP_MUL) | (uop_opcode == `UOP_DIV) |
                                   (uop_opcode == `UOP_IDIV)))) ? muldiv_hi_wb : tmp_result);
    assign o_wrb_gpr_data_DX  = o_wrb_gpr_data_EDX[15: 0];
    assign o_wrb_gpr_data_DL  = o_wrb_gpr_data_EDX[ 7: 0];
    assign o_wrb_gpr_data_DH  = o_wrb_gpr_data_EDX[15: 8];
    assign o_wrb_gpr_data_ESP = pusha_finish_r ?
                                (pusha_is_popa_r ?
                                 f_stack_wrap(pusha_esp_base_r +
                                              (32'd8 * pusha_size_bytes),
                                              pusha_size_r == 2'b01) :
                                 f_stack_wrap(pusha_esp_base_r -
                                              (32'd8 * pusha_size_bytes),
                                              pusha_size_r == 2'b01)) :
                                (load_pending_r & i_mem_done &
                                 (uop_opcode == `UOP_MISC) &
                                 (immediate[7: 0] == `MISC_SUB_ENTER) &
                                 (enter_step_r == enter_level_r) &
                                 ~enter_load_phase_r) ?
                                f_stack_wrap(((enter_step_r == 6'd0) ?
                                              mem_hold_addr_r :
                                              (enter_top_r - enter_size_bytes)) -
                                             enter_alloc_r,
                                             (enter_step_r == 6'd0) ?
                                             (i_uop.uop_mem_size == 2'b01) :
                                             (enter_size_r == 2'b01)) :
                                (load_pending_r & i_mem_done &
                                 ((uop_opcode == `UOP_POP) | (uop_opcode == `UOP_RET) |
                                  ((uop_opcode == `UOP_MISC) &
                                   ((misc_subcode_r == `MISC_SUB_POP_SEG) |
                                    (misc_subcode_r == `MISC_SUB_PUSH_SEG))))) ?
                                ((uop_opcode == `UOP_MISC) &
                                 (misc_subcode_r == `MISC_SUB_PUSH_SEG)) ?
                                ((i_uop.uop_mem_size == 2'b01) ?
                                 {16'h0, 16'(i_gpr_esp - 32'd2)} :
                                 (i_gpr_esp - 32'd4)) :
                                (has_imm && (uop_opcode == `UOP_RET) ?
                                 ((i_uop.uop_mem_size == 2'b01) ?
                                  {16'h0, 16'(src1_data + immediate)} :
                                  (src1_data + immediate)) :
                                 ((i_uop.uop_mem_size == 2'b01) ?
                                  {16'h0, 16'(src1_data + 32'd2)} :
                                  (src1_data + 32'd4))) :
                                tmp_result;
    assign o_wrb_gpr_data_EBP = (load_pending_r & i_mem_done &
                                 (uop_opcode == `UOP_MISC) &
                                 (immediate[7: 0] == `MISC_SUB_ENTER) &
                                 (enter_step_r == enter_level_r) &
                                 ~enter_load_phase_r) ?
                                ((enter_step_r == 6'd0) ? mem_hold_addr_r :
                                                         enter_frame_r) :
                                tmp_result;
    assign o_wrb_gpr_data_SP  = o_wrb_gpr_data_ESP[15: 0];
    assign o_wrb_gpr_data_BP  = o_wrb_gpr_data_EBP[15: 0];
    assign o_wrb_gpr_data_ESI = movs_finish_r ? movs_si_r : tmp_result;
    assign o_wrb_gpr_data_SI  = movs_finish_r ? movs_si_r[15: 0] : tmp_result[15: 0];
    assign o_wrb_gpr_data_EDI = movs_finish_r ? movs_di_r : tmp_result;
    assign o_wrb_gpr_data_DI  = movs_finish_r ? movs_di_r[15: 0] : tmp_result[15: 0];

    assign o_wrb_seg_enable_es = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_ES);
    assign o_wrb_seg_enable_cs = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_CS);
    assign o_wrb_seg_enable_ss = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_SS);
    assign o_wrb_seg_enable_ds = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_DS);
    assign o_wrb_seg_enable_fs = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_FS);
    assign o_wrb_seg_enable_gs = mov_seg_real_enable & (mov_seg_real_index == `sreg_index_GS);
    assign o_wrb_seg_selector   = mov_seg_real_selector;
    // Real-mode MOV/JMP to Sreg must fill hidden cache (base=sel<<4, limit=FFFF).
    // SLU is PE-only; writing descriptor 0 causes #GP on fetch after PE=1.
    assign o_wrb_seg_descriptor = {
        {mov_seg_real_selector[11: 0], 4'h0},
        16'hFFFF,
        8'h00,
        8'h00,
        (mov_seg_real_index == `sreg_index_CS) ? 8'h9B : 8'h93,
        {4'h0, mov_seg_real_selector[15: 12]}
    };

    // Start SLU once; hold off while pending/complete so ready→idle does not re-pulse.
    assign o_seg_load_valid       = seg_load_valid & ~seg_load_complete_r &
                                    ((i_uop_valid & ~load_pending_r & ~far_call_pending_r &
                                      ~seg_load_pending_r) |
                                     (load_pending_r & i_mem_done) |
                                     (far_call_pending_r & i_mem_done & (far_call_step_r == 2'd1)));
    assign o_seg_load_op_type     = seg_load_op_type;
    assign o_seg_load_target_index = seg_load_target_index;
    assign o_seg_load_selector    = seg_load_selector;
    assign o_seg_load_far_offset  = seg_load_far_offset;
    assign o_seg_load_far_selector = seg_load_far_selector;
    assign o_exc_ud_valid         = exc_ud_valid & i_uop_valid & ~load_pending_r & ~far_call_pending_r;
    assign o_exc_de_valid         = exc_de_valid & i_uop_valid & ~load_pending_r & ~far_call_pending_r;
    assign o_far_ret_new_esp_valid = far_ret_new_esp_valid & i_uop_valid & ~load_pending_r & ~far_call_pending_r;
    assign o_far_ret_new_esp       = far_ret_new_esp;

    assign o_wrb_flags_enable = ((i_uop_valid && ~load_pending_r) | (load_pending_r & i_mem_done)) && write_flags;
    assign o_wrb_flags_data   = flags_data;

    assign o_wrb_ip_enable = ((i_uop_valid && ~load_pending_r) | (load_pending_r & i_mem_done)) && write_ip;
    assign o_wrb_ip_data   = ip_data;

    // While load_pending: non-IO keeps request for LSU→mem_start handshake; IO was a
    // one-cycle pulse (holding it high re-fires memory_stage forever).
    // Drop valid on mem_done / mem_op_complete so access_memory cannot re-enter
    // S_WAIT from S_IDLE while EXU still has load_pending set.
    assign o_mem_valid        = mem_op_complete_eff ? 1'b0 :
                                load_pending_r ?
                                (mem_hold_io_r ? 1'b0 : (mem_hold_valid_r & ~i_mem_done)) :
                                ((i_uop_valid | far_call_pending_r) && mem_valid);
    assign o_mem_write_enable = load_pending_r ? mem_hold_we_r :
                                (i_uop_valid && mem_write_enable);
    assign o_mem_size         = (movs_active_r | movs_finish_r) ? movs_size_r :
                                i_uop.uop_mem_size;
    assign o_mem_address      = load_pending_r ? mem_hold_addr_r : mem_address;
    assign o_mem_write_data   = load_pending_r ? mem_hold_wdata_r : mem_write_data;
    assign o_data_io_access   = load_pending_r ? mem_hold_io_r : data_io_access;
    // MOVS load uses DS; store uses ES from uop_seg_index.
    assign o_lsu_seg_force    = (movs_active_r | string_is_movs) & ~movs_store_phase_r &
                                (load_pending_r | mem_valid);
    assign o_lsu_seg_index    = `index_reg_seg__DS;

    assign o_gdtr_write_enable = gdtr_we;
    assign o_gdtr_write_limit  = gdtr_limit;
    assign o_gdtr_write_base   = gdtr_base;
    assign o_idtr_write_enable = idtr_we;
    assign o_idtr_write_limit  = idtr_limit;
    assign o_idtr_write_base   = idtr_base;
    assign o_cr_write_enable   = cr_we;
    assign o_cr_write_index    = cr_index;
    assign o_cr_write_data     = cr_data;
    assign o_invalidate_cache     = inv_cache;
    assign o_wbinvd               = wbinvd_cmd;
    assign o_software_int_valid   = software_int_valid & i_uop_valid & ~load_pending_r;
    assign o_software_int_vector  = software_int_vector;
    assign o_software_int_eip     = software_int_eip;
    assign o_iret_valid           = iret_valid & i_uop_valid & ~load_pending_r;

endmodule
