`ifndef EXU_FLATTEN_TEST_ADAPTERS_SVH
`define EXU_FLATTEN_TEST_ADAPTERS_SVH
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
//  File        : exu_flatten_test_adapters.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Test access to flattened EXU paths — receives micro_op_t and operand data from
//                reg, decodes uop to sub-unit control signals,
//                dispatches to ALU/branch/muldiv/FPU/AGU/LSU
// ----------------------------------------------------------------------------
//  Module Overview:
//  Top-level execute stage that receives micro-ops and operands, dispatches
//  them to parallel EXU units, sequences multi-cycle
//  memory/string/stack/MMX/x87 operations and produces write-back and
//  flag results.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"
`include "exu_string_req.h.sv"
`include "exu_misc_system_effect.h.sv"

// Test-only access to the former unit boundaries in the integrated EXU.
// Forces isolate each combinational path from unrelated pipeline inputs.

module exu_test_access (
    input  logic [31: 0] i_gdtr_base,
    input  logic [15: 0] i_gdtr_limit,
    input  logic [31: 0] i_idtr_base,
    input  logic [15: 0] i_idtr_limit,
    input  logic [31: 0] i_gpr_eax,
    input  logic [31: 0] i_gpr_ebx,
    input  logic [31: 0] i_gpr_esp,
    input  logic [31: 0] i_gpr_ebp,
    input  logic [31: 0] i_cr0_data,
    input  logic [31: 0] i_cr2_data,
    input  logic [31: 0] i_cr3_data,
    input  logic [31: 0] i_cr4_data,
    input  logic [31: 0] i_eip,
    input  logic         i_cf,
    input  logic         i_pf,
    input  logic         i_af,
    input  logic         i_zf,
    input  logic         i_sf,
    input  logic         i_of,
    input  logic         i_df,
    input  logic         clk,
    input  logic         rst_n
);
    exu dut (
        .i_uop_valid             ('0),
        .i_uop                   ('0),
        .o_stage_ready           (),
        .o_stage_valid           (),
        .o_multicycle_stall      (),
        .i_wrb_ready             ('0),
        .i_mem_done              ('0),
        .i_mem_rdata             ('0),
        .i_gdtr_base             (i_gdtr_base),
        .i_gdtr_limit            (i_gdtr_limit),
        .i_idtr_base             (i_idtr_base),
        .i_idtr_limit            (i_idtr_limit),
        .i_src1_data             ('0),
        .i_src2_data             ('0),
        .i_src3_data             ('0),
        .i_gpr_eax               (i_gpr_eax),
        .i_gpr_ebx               (i_gpr_ebx),
        .i_gpr_edx               ('0),
        .i_gpr_esp               (i_gpr_esp),
        .i_stack_addr_32         ('0),
        .i_gpr_ebp               (i_gpr_ebp),
        .i_gpr_ecx               ('0),
        .i_gpr_esi               ('0),
        .i_gpr_edi               ('0),
        .i_cr0_data              (i_cr0_data),
        .i_cpl                   ('0),
        .i_vm                    ('0),
        .i_cr2_data              (i_cr2_data),
        .i_cr3_data              (i_cr3_data),
        .i_cr4_data              (i_cr4_data),
        .i_eip                   (i_eip),
        .i_cs_selector           ('0),
        .i_segment_selector      ('0),
        .i_slu_ready             ('0),
        .i_cf                    (i_cf),
        .i_pf                    (i_pf),
        .i_af                    (i_af),
        .i_zf                    (i_zf),
        .i_sf                    (i_sf),
        .i_of                    (i_of),
        .i_if_flag               ('0),
        .i_df                    (i_df),
        .i_iopl                  ('0),
        .o_wrb_gpr_enable_EAX    (),
        .o_wrb_gpr_enable_AX     (),
        .o_wrb_gpr_enable_AL     (),
        .o_wrb_gpr_enable_AH     (),
        .o_wrb_gpr_enable_EBX    (),
        .o_wrb_gpr_enable_BX     (),
        .o_wrb_gpr_enable_BL     (),
        .o_wrb_gpr_enable_BH     (),
        .o_wrb_gpr_enable_ECX    (),
        .o_wrb_gpr_enable_CX     (),
        .o_wrb_gpr_enable_CL     (),
        .o_wrb_gpr_enable_CH     (),
        .o_wrb_gpr_enable_EDX    (),
        .o_wrb_gpr_enable_DX     (),
        .o_wrb_gpr_enable_DL     (),
        .o_wrb_gpr_enable_DH     (),
        .o_wrb_gpr_enable_ESP    (),
        .o_wrb_gpr_enable_SP     (),
        .o_wrb_gpr_enable_EBP    (),
        .o_wrb_gpr_enable_BP     (),
        .o_wrb_gpr_enable_ESI    (),
        .o_wrb_gpr_enable_SI     (),
        .o_wrb_gpr_enable_EDI    (),
        .o_wrb_gpr_enable_DI     (),
        .o_wrb_gpr_data_EAX      (),
        .o_wrb_gpr_data_AX       (),
        .o_wrb_gpr_data_AL       (),
        .o_wrb_gpr_data_AH       (),
        .o_wrb_gpr_data_EBX      (),
        .o_wrb_gpr_data_BX       (),
        .o_wrb_gpr_data_BL       (),
        .o_wrb_gpr_data_BH       (),
        .o_wrb_gpr_data_ECX      (),
        .o_wrb_gpr_data_CX       (),
        .o_wrb_gpr_data_CL       (),
        .o_wrb_gpr_data_CH       (),
        .o_wrb_gpr_data_EDX      (),
        .o_wrb_gpr_data_DX       (),
        .o_wrb_gpr_data_DL       (),
        .o_wrb_gpr_data_DH       (),
        .o_wrb_gpr_data_ESP      (),
        .o_wrb_gpr_data_SP       (),
        .o_wrb_gpr_data_EBP      (),
        .o_wrb_gpr_data_BP       (),
        .o_wrb_gpr_data_ESI      (),
        .o_wrb_gpr_data_SI       (),
        .o_wrb_gpr_data_EDI      (),
        .o_wrb_gpr_data_DI       (),
        .o_wrb_seg_enable_es     (),
        .o_wrb_seg_enable_cs     (),
        .o_wrb_seg_enable_ss     (),
        .o_wrb_seg_enable_ds     (),
        .o_wrb_seg_enable_fs     (),
        .o_wrb_seg_enable_gs     (),
        .o_wrb_seg_selector      (),
        .o_wrb_seg_descriptor    (),
        .o_seg_load_valid        (),
        .o_seg_load_op_type      (),
        .o_seg_load_target_index (),
        .o_seg_load_selector     (),
        .o_seg_load_far_offset   (),
        .o_seg_load_far_selector (),
        .o_fast_seg_valid        (),
        .o_fast_seg_exit         (),
        .o_fast_seg_base         (),
        .o_exc_ud_valid          (),
        .o_exc_de_valid          (),
        .o_exc_gp_valid          (),
        .o_exc_br_valid          (),
        .o_far_ret_new_esp_valid (),
        .o_far_ret_new_esp       (),
        .o_wrb_flags_enable      (),
        .o_wrb_flags_data        (),
        .o_wrb_ip_enable         (),
        .o_wrb_ip_data           (),
        .o_gdtr_write_enable     (),
        .o_gdtr_write_limit      (),
        .o_gdtr_write_base       (),
        .o_idtr_write_enable     (),
        .o_idtr_write_limit      (),
        .o_idtr_write_base       (),
        .o_cr_write_enable       (),
        .o_cr_write_index        (),
        .o_cr_write_data         (),
        .o_invlpg_cmd            (),
        .o_invlpg_linear         (),
        .o_data_io_access        (),
        .o_mem_valid             (),
        .o_mem_write_enable      (),
        .o_mem_size              (),
        .o_mem_address           (),
        .o_mem_write_data        (),
        .o_lsu_seg_force         (),
        .o_lsu_seg_index         (),
        .i_fpu_st0               ('0),
        .i_fpu_st1               ('0),
        .i_fpu_st2               ('0),
        .i_fpu_st3               ('0),
        .i_fpu_st4               ('0),
        .i_fpu_st5               ('0),
        .i_fpu_st6               ('0),
        .i_fpu_st7               ('0),
        .i_fpu_fcw               ('0),
        .i_fpu_fsw               ('0),
        .o_fpu_st0_we            (),
        .o_fpu_st0_wdata         (),
        .o_fpu_st1_we            (),
        .o_fpu_st1_wdata         (),
        .o_fpu_st2_we            (),
        .o_fpu_st2_wdata         (),
        .o_fpu_st3_we            (),
        .o_fpu_st3_wdata         (),
        .o_fpu_st4_we            (),
        .o_fpu_st4_wdata         (),
        .o_fpu_st5_we            (),
        .o_fpu_st5_wdata         (),
        .o_fpu_st6_we            (),
        .o_fpu_st6_wdata         (),
        .o_fpu_st7_we            (),
        .o_fpu_st7_wdata         (),
        .o_fpu_fsw_we            (),
        .o_fpu_fsw_wdata         (),
        .o_fpu_fcw_we            (),
        .o_fpu_fcw_wdata         (),
        .o_fpu_exception         (),
        .o_software_int_valid    (),
        .o_software_int_vector   (),
        .o_software_int_eip      (),
        .o_iret_valid            (),
        .clk                     (clk),
        .rst_n                   (rst_n)
    );
endmodule

module exu_dispatcher_test_adapter (
    input  logic                      i_valid,
    input  logic              [5: 0]  i_uop_opcode,
    input  logic              [31: 0] i_src1_data,
    input  logic              [31: 0] i_src2_data,
    input  logic              [31: 0] i_immediate,
    input  logic              [31: 0] i_displacement,
    input  logic              [31: 0] i_ecx,
    input  logic                      i_cf,
    input  logic                      i_has_imm,
    input  logic                      i_has_disp,
    input  logic                      i_mem_access,
    input  logic                      i_is_store,
    input  logic              [1: 0]  i_mem_size,
    input  logic                      i_agu_base,
    input  logic                      i_agu_index,
    input  logic              [1: 0]  i_sib_scale,
    input  logic              [3: 0]  i_tttn,
    input  logic                      i_pf,
    input  logic                      i_af,
    input  logic                      i_zf,
    input  logic                      i_sf,
    input  logic                      i_of,
    input  logic                      i_df,
    input  logic                      i_rep,
    input  logic                      i_repne,
    input  logic              [63: 0] i_dividend,
    input  logic              [31: 0] i_cpuid_eax,
    output logic                      o_handled,
    output exu_dispatch_out_t         o_dispatch,
    output logic              [31: 0] o_result_high,
    output logic                      o_divide_error
);
    exu_test_access access (
        .i_gdtr_base  ('0),
        .i_gdtr_limit ('0),
        .i_idtr_base  ('0),
        .i_idtr_limit ('0),
        .i_gpr_eax    ('0),
        .i_gpr_ebx    ('0),
        .i_gpr_esp    ('0),
        .i_gpr_ebp    ('0),
        .i_cr0_data   ('0),
        .i_cr2_data   ('0),
        .i_cr3_data   ('0),
        .i_cr4_data   ('0),
        .i_eip        ('0),
        .i_cf         (i_cf),
        .i_pf         (i_pf),
        .i_af         (i_af),
        .i_zf         (i_zf),
        .i_sf         (i_sf),
        .i_of         (i_of),
        .i_df         (i_df),
        .clk          (1'b0),
        .rst_n        (1'b0)
    );
    assign o_handled = access.dut.disp_handled;
    assign o_dispatch = access.dut.disp_out;
    assign o_result_high = access.dut.muldiv_hi_r;
    assign o_divide_error = access.dut.divide_error;
    always @* begin
        force access.dut.int_exec_i_valid = i_valid;
        force access.dut.uop_opcode = i_uop_opcode;
        force access.dut.dispatch_src1_data = i_src1_data;
        force access.dut.dispatch_src2_data = i_src2_data;
        force access.dut.int_exec_i_immediate = i_immediate;
        force access.dut.displacement = i_displacement;
        force access.dut.has_imm = i_has_imm;
        force access.dut.has_disp = i_has_disp;
        force access.dut.mem_access = i_mem_access;
        force access.dut.is_store = i_is_store;
        force access.dut.int_exec_i_mem_size = i_mem_size;
        force access.dut.int_exec_i_agu_base = i_agu_base;
        force access.dut.int_exec_i_agu_index = i_agu_index;
        force access.dut.int_exec_i_sib_scale = i_sib_scale;
        force access.dut.tttn = i_tttn;
        force access.dut.int_exec_i_rep = i_rep;
        force access.dut.int_exec_i_repne = i_repne;
        force access.dut.muldiv_dividend = i_dividend;
        force access.dut.cpuid_eax = i_cpuid_eax;
    end
endmodule

module exu_x87_core_test_adapter (
    input  logic         i_valid,
    input  logic [5: 0]  i_x87_subop,
    input  logic [10: 0] i_x87_opcode,
    input  logic [2: 0]  i_sti_index,
    input  logic         i_cf,
    input  logic         i_pf,
    input  logic         i_zf,
    input  logic [79: 0] i_mem_data,
    input  logic         i_mem_access,
    input  logic         i_mem64,
    input  logic         i_integer_mem,
    input  logic [7: 0]  i_tags,
    input  logic [79: 0] i_st0,
    input  logic [79: 0] i_st1,
    input  logic [79: 0] i_st2,
    input  logic [79: 0] i_st3,
    input  logic [79: 0] i_st4,
    input  logic [79: 0] i_st5,
    input  logic [79: 0] i_st6,
    input  logic [79: 0] i_st7,
    input  logic [15: 0] i_fcw,
    input  logic [15: 0] i_fsw,
    input  logic [79: 0] i_trans_result,
    input  logic [79: 0] i_trans_aux,
    input  logic [5: 0]  i_trans_exceptions,
    input  logic         i_trans_range,
    input  logic         i_trans_rounded,
    output logic [79: 0] o_st0,
    output logic [79: 0] o_st1,
    output logic [79: 0] o_st2,
    output logic [79: 0] o_st3,
    output logic [79: 0] o_st4,
    output logic [79: 0] o_st5,
    output logic [79: 0] o_st6,
    output logic [79: 0] o_st7,
    output logic         o_st0_we,
    output logic         o_st1_we,
    output logic         o_st2_we,
    output logic         o_st3_we,
    output logic         o_st4_we,
    output logic         o_st5_we,
    output logic         o_st6_we,
    output logic         o_st7_we,
    output logic [15: 0] o_fsw,
    output logic         o_fsw_we,
    output logic [15: 0] o_fcw,
    output logic         o_fcw_we,
    output logic         o_stack_push,
    output logic         o_stack_pop,
    output logic         o_mem_valid,
    output logic         o_mem_write_enable,
    output logic [79: 0] o_mem_wdata,
    output logic         o_fpu_exception,
    output logic         o_stack_fault_unmasked,
    output logic         o_store_fault_unmasked,
    output logic         o_compare_flags_we,
    output logic [2: 0]  o_compare_flags,
    input  logic         clk,
    input  logic         rst_n
);
    exu_test_access access (
        .i_gdtr_base  ('0),
        .i_gdtr_limit ('0),
        .i_idtr_base  ('0),
        .i_idtr_limit ('0),
        .i_gpr_eax    ('0),
        .i_gpr_ebx    ('0),
        .i_gpr_esp    ('0),
        .i_gpr_ebp    ('0),
        .i_cr0_data   ('0),
        .i_cr2_data   ('0),
        .i_cr3_data   ('0),
        .i_cr4_data   ('0),
        .i_eip        ('0),
        .i_cf         (i_cf),
        .i_pf         (i_pf),
        .i_af         ('0),
        .i_zf         (i_zf),
        .i_sf         ('0),
        .i_of         ('0),
        .i_df         ('0),
        .clk          (clk),
        .rst_n        (rst_n)
    );
    assign o_st0 = access.dut.x87_st0_out;
    assign o_st1 = access.dut.x87_st1_out;
    assign o_st2 = access.dut.x87_st2_out;
    assign o_st3 = access.dut.x87_st3_out;
    assign o_st4 = access.dut.x87_st4_out;
    assign o_st5 = access.dut.x87_st5_out;
    assign o_st6 = access.dut.x87_st6_out;
    assign o_st7 = access.dut.x87_st7_out;
    assign o_st0_we = access.dut.x87_st0_we;
    assign o_st1_we = access.dut.x87_st1_we;
    assign o_st2_we = access.dut.x87_st2_we;
    assign o_st3_we = access.dut.x87_st3_we;
    assign o_st4_we = access.dut.x87_st4_we;
    assign o_st5_we = access.dut.x87_st5_we;
    assign o_st6_we = access.dut.x87_st6_we;
    assign o_st7_we = access.dut.x87_st7_we;
    assign o_fsw = access.dut.x87_fsw_out;
    assign o_fsw_we = access.dut.x87_fsw_we;
    assign o_fcw = access.dut.x87_fcw_out;
    assign o_fcw_we = access.dut.x87_fcw_we;
    assign o_stack_push = access.dut.fpu_stack_o_stack_push;
    assign o_stack_pop = access.dut.fpu_stack_o_stack_pop;
    assign o_mem_valid = access.dut.fpu_exec_mem_valid;
    assign o_mem_write_enable = access.dut.fpu_exec_mem_we;
    assign o_mem_wdata = access.dut.fpu_exec_mem_wdata;
    assign o_fpu_exception = access.dut.o_fpu_exception;
    assign o_stack_fault_unmasked = access.dut.x87_stack_fault_unmasked;
    assign o_store_fault_unmasked = access.dut.x87_store_fault_unmasked;
    assign o_compare_flags_we = access.dut.x87_compare_flags_we;
    assign o_compare_flags = access.dut.fpu_exec_compare_flags;
    always @* begin
        force access.dut.x87_valid = i_valid;
        force access.dut.fpu_exec_i_x87_subop = i_x87_subop;
        force access.dut.fpu_exec_i_x87_opcode = i_x87_opcode;
        force access.dut.fpu_exec_i_sti_index = i_sti_index;
        force access.dut.fpu_exec_i_mem_data = i_mem_data;
        force access.dut.mem_access = i_mem_access;
        force access.dut.x87_mem64 = i_mem64;
        force access.dut.fpu_exec_i_integer_mem = i_integer_mem;
        force access.dut.fx_tags_r = i_tags;
        force access.dut.fpu_exec_i_st0 = i_st0;
        force access.dut.fpu_exec_i_st1 = i_st1;
        force access.dut.fpu_exec_i_st2 = i_st2;
        force access.dut.fpu_exec_i_st3 = i_st3;
        force access.dut.fpu_exec_i_st4 = i_st4;
        force access.dut.fpu_exec_i_st5 = i_st5;
        force access.dut.fpu_exec_i_st6 = i_st6;
        force access.dut.fpu_exec_i_st7 = i_st7;
        force access.dut.fpu_exec_i_fcw = i_fcw;
        force access.dut.fpu_exec_i_fsw = i_fsw;
        force access.dut.trans_result = i_trans_result;
        force access.dut.trans_aux = i_trans_aux;
        force access.dut.trans_exceptions = i_trans_exceptions;
        force access.dut.trans_range = i_trans_range;
        force access.dut.trans_rounded = i_trans_rounded;
    end
endmodule

module exu_mmx_test_adapter (
    input  logic [7: 0]  i_subop,
    input  logic [63: 0] i_src1,
    input  logic [63: 0] i_src2,
    input  logic [7: 0]  i_imm8,
    output logic [63: 0] o_result
);
    exu_test_access access (
        .i_gdtr_base  ('0),
        .i_gdtr_limit ('0),
        .i_idtr_base  ('0),
        .i_idtr_limit ('0),
        .i_gpr_eax    ('0),
        .i_gpr_ebx    ('0),
        .i_gpr_esp    ('0),
        .i_gpr_ebp    ('0),
        .i_cr0_data   ('0),
        .i_cr2_data   ('0),
        .i_cr3_data   ('0),
        .i_cr4_data   ('0),
        .i_eip        ('0),
        .i_cf         ('0),
        .i_pf         ('0),
        .i_af         ('0),
        .i_zf         ('0),
        .i_sf         ('0),
        .i_of         ('0),
        .i_df         ('0),
        .clk          (1'b0),
        .rst_n        (1'b0)
    );
    assign o_result = access.dut.mmx_result;
    always @* begin
        force access.dut.mmx_subop = i_subop;
        force access.dut.mmx_dest_val = i_src1;
        force access.dut.mmx_src_val = i_src2;
        force access.dut.mmx_imm8 = i_imm8;
    end
endmodule

module exu_x87_arith_dispatch_test_adapter (
    input  logic               [5: 0]  i_subop,
    input  logic               [10: 0] i_opcode,
    input  logic               [79: 0] i_st0,
    input  logic               [79: 0] i_sti,
    input  logic               [79: 0] i_st1,
    input  logic               [79: 0] i_mem,
    input  logic                       i_mem_access,
    output exu_x87_arith_req_t         o_req
);
    exu_test_access access (
        .i_gdtr_base  ('0),
        .i_gdtr_limit ('0),
        .i_idtr_base  ('0),
        .i_idtr_limit ('0),
        .i_gpr_eax    ('0),
        .i_gpr_ebx    ('0),
        .i_gpr_esp    ('0),
        .i_gpr_ebp    ('0),
        .i_cr0_data   ('0),
        .i_cr2_data   ('0),
        .i_cr3_data   ('0),
        .i_cr4_data   ('0),
        .i_eip        ('0),
        .i_cf         ('0),
        .i_pf         ('0),
        .i_af         ('0),
        .i_zf         ('0),
        .i_sf         ('0),
        .i_of         ('0),
        .i_df         ('0),
        .clk          (1'b0),
        .rst_n        (1'b0)
    );
    assign o_req = access.dut.fpu_stack_arith_req;
    always @* begin
        force access.dut.fpu_exec_i_x87_subop = i_subop;
        force access.dut.fpu_exec_i_x87_opcode = i_opcode;
        force access.dut.fpu_stack_st0_val = i_st0;
        force access.dut.fpu_stack_sti_val = i_sti;
        force access.dut.fpu_arith_req_i_st1 = i_st1;
        force access.dut.fpu_stack_ls_result = i_mem;
        force access.dut.mem_access = i_mem_access;
    end
endmodule

module exu_x87_compare_dispatch_test_adapter (
    input  logic                 [5: 0]  i_subop,
    input  logic                 [79: 0] i_sti,
    input  logic                 [79: 0] i_mem,
    input  logic                         i_mem_access,
    output exu_x87_compare_req_t         o_req
);
    exu_test_access access (
        .i_gdtr_base  ('0),
        .i_gdtr_limit ('0),
        .i_idtr_base  ('0),
        .i_idtr_limit ('0),
        .i_gpr_eax    ('0),
        .i_gpr_ebx    ('0),
        .i_gpr_esp    ('0),
        .i_gpr_ebp    ('0),
        .i_cr0_data   ('0),
        .i_cr2_data   ('0),
        .i_cr3_data   ('0),
        .i_cr4_data   ('0),
        .i_eip        ('0),
        .i_cf         ('0),
        .i_pf         ('0),
        .i_af         ('0),
        .i_zf         ('0),
        .i_sf         ('0),
        .i_of         ('0),
        .i_df         ('0),
        .clk          (1'b0),
        .rst_n        (1'b0)
    );
    assign o_req = access.dut.fpu_stack_compare_req;
    always @* begin
        force access.dut.fpu_exec_i_x87_subop = i_subop;
        force access.dut.fpu_stack_sti_val = i_sti;
        force access.dut.fpu_stack_ls_result = i_mem;
        force access.dut.mem_access = i_mem_access;
    end
endmodule

module exu_x87_mem_dispatch_test_adapter (
    input  logic             [5: 0]  i_subop,
    input  logic             [10: 0] i_opcode,
    input  logic             [79: 0] i_sti,
    output exu_x87_mem_req_t         o_req
);
    exu_test_access access (
        .i_gdtr_base  ('0),
        .i_gdtr_limit ('0),
        .i_idtr_base  ('0),
        .i_idtr_limit ('0),
        .i_gpr_eax    ('0),
        .i_gpr_ebx    ('0),
        .i_gpr_esp    ('0),
        .i_gpr_ebp    ('0),
        .i_cr0_data   ('0),
        .i_cr2_data   ('0),
        .i_cr3_data   ('0),
        .i_cr4_data   ('0),
        .i_eip        ('0),
        .i_cf         ('0),
        .i_pf         ('0),
        .i_af         ('0),
        .i_zf         ('0),
        .i_sf         ('0),
        .i_of         ('0),
        .i_df         ('0),
        .clk          (1'b0),
        .rst_n        (1'b0)
    );
    assign o_req = access.dut.fpu_stack_mem_req;
    always @* begin
        force access.dut.fpu_exec_i_x87_subop = i_subop;
        force access.dut.fpu_exec_i_x87_opcode = i_opcode;
        force access.dut.fpu_stack_sti_val = i_sti;
    end
endmodule

module exu_x87_trans_special_dispatch_test_adapter (
    input  logic [3: 0]  i_op,
    input  logic [79: 0] i_a,
    input  logic [79: 0] i_b,
    input  logic signed            [31: 0] i_exp,
    input  logic                   [63: 0] i_sig,
    input  logic                   [1: 0]  i_round,
    output exu_x87_trans_special_t         o_special
);
    exu_test_access access (
        .i_gdtr_base  ('0),
        .i_gdtr_limit ('0),
        .i_idtr_base  ('0),
        .i_idtr_limit ('0),
        .i_gpr_eax    ('0),
        .i_gpr_ebx    ('0),
        .i_gpr_esp    ('0),
        .i_gpr_ebp    ('0),
        .i_cr0_data   ('0),
        .i_cr2_data   ('0),
        .i_cr3_data   ('0),
        .i_cr4_data   ('0),
        .i_eip        ('0),
        .i_cf         ('0),
        .i_pf         ('0),
        .i_af         ('0),
        .i_zf         ('0),
        .i_sf         ('0),
        .i_of         ('0),
        .i_df         ('0),
        .clk          (1'b0),
        .rst_n        (1'b0)
    );
    assign o_special = access.dut.trans_special;
    always @* begin
        force access.dut.trans_special_op = i_op;
        force access.dut.trans_special_a = i_a;
        force access.dut.trans_special_b = i_b;
        force access.dut.trans_special_exp = i_exp;
        force access.dut.trans_special_sig = i_sig;
        force access.dut.trans_special_round = i_round;
    end
endmodule

module exu_string_dispatch_test_adapter (
    input  logic            [2: 0]  i_kind,
    input  logic                    i_hold,
    input  logic                    i_phase,
    input  logic                    i_suppress,
    input  logic                    i_done,
    input  logic            [31: 0] i_src_addr,
    input  logic            [31: 0] i_si,
    input  logic            [31: 0] i_di,
    input  logic            [15: 0] i_port,
    input  logic            [31: 0] i_data,
    input  logic            [31: 0] i_src1,
    input  logic            [31: 0] i_src2,
    input  logic            [1: 0]  i_size,
    output exu_string_req_t         o_req
);
    exu_test_access access (
        .i_gdtr_base  ('0),
        .i_gdtr_limit ('0),
        .i_idtr_base  ('0),
        .i_idtr_limit ('0),
        .i_gpr_eax    ('0),
        .i_gpr_ebx    ('0),
        .i_gpr_esp    ('0),
        .i_gpr_ebp    ('0),
        .i_cr0_data   ('0),
        .i_cr2_data   ('0),
        .i_cr3_data   ('0),
        .i_cr4_data   ('0),
        .i_eip        ('0),
        .i_cf         ('0),
        .i_pf         ('0),
        .i_af         ('0),
        .i_zf         ('0),
        .i_sf         ('0),
        .i_of         ('0),
        .i_df         ('0),
        .clk          (1'b0),
        .rst_n        (1'b0)
    );
    assign o_req = access.dut.string_req;
    always @* begin
        force access.dut.string_req_i_kind = i_kind;
        force access.dut.string_req_i_hold = i_hold;
        force access.dut.movs_store_phase_r = i_phase;
        force access.dut.string_req_i_suppress = i_suppress;
        force access.dut.str_src1_addr = i_src_addr;
        force access.dut.movs_si_r = i_si;
        force access.dut.movs_di_r = i_di;
        force access.dut.movs_port_r = i_port;
        force access.dut.movs_data_r = i_data;
        force access.dut.src1_data = i_src1;
        force access.dut.src2_data = i_src2;
        force access.dut.string_req_i_size = i_size;
    end
endmodule

module exu_branch_count_dispatch_test_adapter (
    input  logic [2: 0]  i_kind,
    input  logic         i_count_zero,
    input  logic         i_dec_zero,
    input  logic         i_zf,
    input  logic [31: 0] i_dec,
    output logic         o_valid,
    output logic         o_taken,
    output logic         o_count_we,
    output logic [31: 0] o_count
);
    exu_test_access access (
        .i_gdtr_base  ('0),
        .i_gdtr_limit ('0),
        .i_idtr_base  ('0),
        .i_idtr_limit ('0),
        .i_gpr_eax    ('0),
        .i_gpr_ebx    ('0),
        .i_gpr_esp    ('0),
        .i_gpr_ebp    ('0),
        .i_cr0_data   ('0),
        .i_cr2_data   ('0),
        .i_cr3_data   ('0),
        .i_cr4_data   ('0),
        .i_eip        ('0),
        .i_cf         ('0),
        .i_pf         ('0),
        .i_af         ('0),
        .i_zf         (i_zf),
        .i_sf         ('0),
        .i_of         ('0),
        .i_df         ('0),
        .clk          (1'b0),
        .rst_n        (1'b0)
    );
    assign o_valid = access.dut.branch_count_valid;
    assign o_taken = access.dut.branch_count_taken;
    assign o_count_we = access.dut.branch_count_we;
    assign o_count = access.dut.branch_count_value;
    always @* begin
        force access.dut.branch_count_i_kind = i_kind;
        force access.dut.branch_count_zero = i_count_zero;
        force access.dut.branch_count_dec_zero = i_dec_zero;
        force access.dut.branch_count_dec = i_dec;
    end
endmodule

module exu_bit_mem_dispatch_test_adapter (
    input  logic [5: 0]  i_opcode,
    input  logic [31: 0] i_operand,
    input  logic [4: 0]  i_index,
    output logic [31: 0] o_result,
    output logic         o_cf
);
    exu_test_access access (
        .i_gdtr_base  ('0),
        .i_gdtr_limit ('0),
        .i_idtr_base  ('0),
        .i_idtr_limit ('0),
        .i_gpr_eax    ('0),
        .i_gpr_ebx    ('0),
        .i_gpr_esp    ('0),
        .i_gpr_ebp    ('0),
        .i_cr0_data   ('0),
        .i_cr2_data   ('0),
        .i_cr3_data   ('0),
        .i_cr4_data   ('0),
        .i_eip        ('0),
        .i_cf         ('0),
        .i_pf         ('0),
        .i_af         ('0),
        .i_zf         ('0),
        .i_sf         ('0),
        .i_of         ('0),
        .i_df         ('0),
        .clk          (1'b0),
        .rst_n        (1'b0)
    );
    assign o_result = access.dut.bit_mem_result;
    assign o_cf = access.dut.bit_mem_cf;
    always @* begin
        force access.dut.uop_opcode = i_opcode;
        force access.dut.mem_operand = i_operand;
        force access.dut.bit_mem_i_index = i_index;
    end
endmodule

module exu_misc_system_dispatch_test_adapter (
    input  logic                    [31: 0] i_agu_addr,
    input  logic                    [31: 0] i_desc_lar_result,
    input  logic                    [31: 0] i_desc_lsl_result,
    input  logic                            i_desc_match,
    input  logic                            i_desc_verr_ok,
    input  logic                            i_desc_verw_ok,
    input  logic                    [2: 0]  i_dest_reg,
    input  logic                    [31: 0] i_displacement,
    input  logic                            i_enter_active_r,
    input  logic                            i_far_call_pending_r,
    input  logic                    [31: 0] i_far_ret_disp_adjust,
    input  logic                            i_far_ret_real,
    input  logic                            i_fast_seg_allowed,
    input  logic                            i_fx_restore,
    input  logic                            i_has_disp,
    input  logic                    [31: 0] i_cr0_data,
    input  logic                    [31: 0] i_cr2_data,
    input  logic                    [31: 0] i_cr3_data,
    input  logic                    [31: 0] i_cr4_data,
    input  logic                    [31: 0] i_eip,
    input  logic                    [31: 0] i_gdtr_base,
    input  logic                    [15: 0] i_gdtr_limit,
    input  logic                    [31: 0] i_gpr_eax,
    input  logic                    [31: 0] i_gpr_ebp,
    input  logic                    [31: 0] i_gpr_ebx,
    input  logic                    [31: 0] i_gpr_esp,
    input  logic                    [31: 0] i_idtr_base,
    input  logic                    [15: 0] i_idtr_limit,
    input  logic                            i_of,
    input  logic                    [31: 0] i_immediate,
    input  logic                    [15: 0] i_ldt_selector_r,
    input  logic                            i_load_pending_r,
    input  logic                            i_mem_access,
    input  logic                            i_mem_op_complete_eff,
    input  logic                            i_mem_size_is_word,
    input  logic                            i_misc_load_pending_r,
    input  logic                            i_msr_access_fault,
    input  logic                    [31: 0] i_msr_eax,
    input  logic                    [31: 0] i_msr_sysenter_eip,
    input  logic                    [31: 0] i_msr_sysenter_esp,
    input  logic                    [63: 0] i_pmc_data,
    input  logic                            i_rdpmc_access_fault,
    input  logic                            i_rdtsc_access_fault,
    input  logic                    [31: 0] i_src1_data,
    input  logic                    [31: 0] i_src2_data,
    input  logic                    [15: 0] i_tr_selector_r,
    input  logic                    [63: 0] i_tsc_value,
    input  logic                    [31: 0] i_segment_word,
    input  logic                    [31: 0] i_dr_read_data,
    input  logic                    [31: 0] i_testreg_read_data,
    input  logic                    [2: 0]  i_eee,
    input  logic                    [31: 0] i_fx_save_word,
    input  logic                            i_zf,
    output exu_misc_system_effect_t         o_effect
);
    exu_test_access access (
        .i_gdtr_base  (i_gdtr_base),
        .i_gdtr_limit (i_gdtr_limit),
        .i_idtr_base  (i_idtr_base),
        .i_idtr_limit (i_idtr_limit),
        .i_gpr_eax    (i_gpr_eax),
        .i_gpr_ebx    (i_gpr_ebx),
        .i_gpr_esp    (i_gpr_esp),
        .i_gpr_ebp    (i_gpr_ebp),
        .i_cr0_data   (i_cr0_data),
        .i_cr2_data   (i_cr2_data),
        .i_cr3_data   (i_cr3_data),
        .i_cr4_data   (i_cr4_data),
        .i_eip        (i_eip),
        .i_cf         ('0),
        .i_pf         ('0),
        .i_af         ('0),
        .i_zf         (i_zf),
        .i_sf         ('0),
        .i_of         (i_of),
        .i_df         ('0),
        .clk          (1'b0),
        .rst_n        (1'b0)
    );
    assign o_effect = access.dut.misc_system_effect;
    always @* begin
        force access.dut.agu_addr = i_agu_addr;
        force access.dut.desc_lar_result = i_desc_lar_result;
        force access.dut.desc_lsl_result = i_desc_lsl_result;
        force access.dut.desc_match = i_desc_match;
        force access.dut.desc_verr_ok = i_desc_verr_ok;
        force access.dut.desc_verw_ok = i_desc_verw_ok;
        force access.dut.dest_reg = i_dest_reg;
        force access.dut.displacement = i_displacement;
        force access.dut.enter_active_r = i_enter_active_r;
        force access.dut.far_call_pending_r = i_far_call_pending_r;
        force access.dut.far_ret_disp_adjust = i_far_ret_disp_adjust;
        force access.dut.far_ret_real = i_far_ret_real;
        force access.dut.fast_seg_allowed = i_fast_seg_allowed;
        force access.dut.fx_restore = i_fx_restore;
        force access.dut.has_disp = i_has_disp;
        force access.dut.immediate = i_immediate;
        force access.dut.i_sr_ldt_selector = i_ldt_selector_r;
        force access.dut.load_pending_r = i_load_pending_r;
        force access.dut.mem_access = i_mem_access;
        force access.dut.mem_op_complete_eff = i_mem_op_complete_eff;
        force access.dut.mem_size_is_word = i_mem_size_is_word;
        force access.dut.misc_load_pending_r = i_misc_load_pending_r;
        force access.dut.msr_access_fault = i_msr_access_fault;
        force access.dut.msr_eax = i_msr_eax;
        force access.dut.msr_sysenter_eip = i_msr_sysenter_eip;
        force access.dut.msr_sysenter_esp = i_msr_sysenter_esp;
        force access.dut.pmc_data = i_pmc_data;
        force access.dut.rdpmc_access_fault = i_rdpmc_access_fault;
        force access.dut.rdtsc_access_fault = i_rdtsc_access_fault;
        force access.dut.src1_data = i_src1_data;
        force access.dut.src2_data = i_src2_data;
        force access.dut.i_sr_tr_selector = i_tr_selector_r;
        force access.dut.tsc_value = i_tsc_value;
        force access.dut.system_exec_i_segment_word = i_segment_word;
        force access.dut.system_exec_i_dr_read_data = i_dr_read_data;
        force access.dut.system_exec_i_testreg_read_data = i_testreg_read_data;
        force access.dut.system_exec_i_eee = i_eee;
        force access.dut.system_exec_i_fx_save_word = i_fx_save_word;
    end
endmodule

module exu_int_integration_test_adapter (
    input  logic                      i_alu_mask_en,
    input  logic              [1: 0]  i_alu_size,
    input  logic              [31: 0] i_cpuid_eax,
    input  logic              [31: 0] i_dispatch_src1_data,
    input  logic              [31: 0] i_dispatch_src2_data,
    input  logic              [31: 0] i_displacement,
    input  logic                      i_has_disp,
    input  logic                      i_has_imm,
    input  logic                      i_af,
    input  logic                      i_cf,
    input  logic                      i_df,
    input  logic              [31: 0] i_gpr_ecx,
    input  logic                      i_of,
    input  logic                      i_pf,
    input  logic                      i_sf,
    input  micro_op_t                 i_uop,
    input  logic                      i_uop_valid,
    input  logic                      i_zf,
    input  logic              [31: 0] i_immediate,
    input  logic                      i_is_store,
    input  logic                      i_load_pending_r,
    input  logic                      i_mem_access,
    input  logic              [63: 0] i_muldiv_dividend,
    input  logic              [3: 0]  i_tttn,
    input  logic              [5: 0]  i_uop_opcode,
    output logic                      o_disp_handled,
    output exu_dispatch_out_t         o_disp_out,
    output logic                      o_divide_error,
    output logic              [31: 0] o_muldiv_hi_r
);
    exu_test_access access (
        .i_gdtr_base     ('0),
        .i_gdtr_limit    ('0),
        .i_idtr_base     ('0),
        .i_idtr_limit    ('0),
        .i_gpr_eax       ('0),
        .i_gpr_ebx       ('0),
        .i_gpr_esp       ('0),
        .i_gpr_ebp       ('0),
        .i_cr0_data      ('0),
        .i_cr2_data      ('0),
        .i_cr3_data      ('0),
        .i_cr4_data      ('0),
        .i_eip           ('0),
        .i_cf            (i_cf),
        .i_pf            (i_pf),
        .i_af            (i_af),
        .i_zf            (i_zf),
        .i_sf            (i_sf),
        .i_of            (i_of),
        .i_df            (i_df),
        .clk             (1'b0),
        .rst_n           (1'b0)
    );
    assign o_disp_handled = access.dut.disp_handled;
    assign o_disp_out = access.dut.disp_out;
    assign o_divide_error = access.dut.divide_error;
    assign o_muldiv_hi_r = access.dut.muldiv_hi_r;
    always @* begin
        force access.dut.alu_mask_en = i_alu_mask_en;
        force access.dut.alu_size = i_alu_size;
        force access.dut.cpuid_eax = i_cpuid_eax;
        force access.dut.dispatch_src1_data = i_dispatch_src1_data;
        force access.dut.dispatch_src2_data = i_dispatch_src2_data;
        force access.dut.displacement = i_displacement;
        force access.dut.has_disp = i_has_disp;
        force access.dut.has_imm = i_has_imm;
        force access.dut.i_gpr_ecx = i_gpr_ecx;
        force access.dut.i_uop = i_uop;
        force access.dut.i_uop_valid = i_uop_valid;
        force access.dut.immediate = i_immediate;
        force access.dut.is_store = i_is_store;
        force access.dut.load_pending_r = i_load_pending_r;
        force access.dut.mem_access = i_mem_access;
        force access.dut.muldiv_dividend = i_muldiv_dividend;
        force access.dut.tttn = i_tttn;
        force access.dut.uop_opcode = i_uop_opcode;
    end
endmodule

module exu_mmx_integration_test_adapter (
    input  logic [63: 0] i_mmx_dest_val,
    input  logic [7: 0]  i_mmx_imm8,
    input  logic [63: 0] i_mmx_src_val,
    input  logic [7: 0]  i_mmx_subop,
    output logic [63: 0] o_mmx_result
);
    exu_test_access access (
        .i_gdtr_base     ('0),
        .i_gdtr_limit    ('0),
        .i_idtr_base     ('0),
        .i_idtr_limit    ('0),
        .i_gpr_eax       ('0),
        .i_gpr_ebx       ('0),
        .i_gpr_esp       ('0),
        .i_gpr_ebp       ('0),
        .i_cr0_data      ('0),
        .i_cr2_data      ('0),
        .i_cr3_data      ('0),
        .i_cr4_data      ('0),
        .i_eip           ('0),
        .i_cf            ('0),
        .i_pf            ('0),
        .i_af            ('0),
        .i_zf            ('0),
        .i_sf            ('0),
        .i_of            ('0),
        .i_df            ('0),
        .clk             (1'b0),
        .rst_n           (1'b0)
    );
    assign o_mmx_result = access.dut.mmx_result;
    always @* begin
        force access.dut.mmx_dest_val = i_mmx_dest_val;
        force access.dut.mmx_imm8 = i_mmx_imm8;
        force access.dut.mmx_src_val = i_mmx_src_val;
        force access.dut.mmx_subop = i_mmx_subop;
    end
endmodule

module exu_system_integration_test_adapter (
    input  logic                    [31: 0] i_agu_addr,
    input  logic                    [31: 0] i_desc_lar_result,
    input  logic                    [31: 0] i_desc_lsl_result,
    input  logic                            i_desc_match,
    input  logic                            i_desc_verr_ok,
    input  logic                            i_desc_verw_ok,
    input  logic                    [2: 0]  i_dest_reg,
    input  logic                    [31: 0] i_displacement,
    input  logic                            i_enter_active_r,
    input  logic                            i_far_call_pending_r,
    input  logic                    [31: 0] i_far_ret_disp_adjust,
    input  logic                            i_far_ret_real,
    input  logic                            i_fast_seg_allowed,
    input  logic                            i_fx_restore,
    input  logic                            i_has_disp,
    input  logic                    [31: 0] i_cr0_data,
    input  logic                    [31: 0] i_cr2_data,
    input  logic                    [31: 0] i_cr3_data,
    input  logic                    [31: 0] i_cr4_data,
    input  logic                    [31: 0] i_eip,
    input  logic                    [31: 0] i_gdtr_base,
    input  logic                    [15: 0] i_gdtr_limit,
    input  logic                    [31: 0] i_gpr_eax,
    input  logic                    [31: 0] i_gpr_ebp,
    input  logic                    [31: 0] i_gpr_ebx,
    input  logic                    [31: 0] i_gpr_esp,
    input  logic                    [31: 0] i_idtr_base,
    input  logic                    [15: 0] i_idtr_limit,
    input  logic                            i_of,
    input  logic                            i_zf,
    input  logic                    [31: 0] i_immediate,
    input  logic                    [15: 0] i_ldt_selector_r,
    input  logic                            i_load_pending_r,
    input  logic                            i_mem_access,
    input  logic                            i_mem_op_complete_eff,
    input  logic                            i_mem_size_is_word,
    input  logic                            i_misc_load_pending_r,
    input  logic                            i_msr_access_fault,
    input  logic                    [31: 0] i_msr_eax,
    input  logic                    [31: 0] i_msr_sysenter_eip,
    input  logic                    [31: 0] i_msr_sysenter_esp,
    input  logic                    [63: 0] i_pmc_data,
    input  logic                            i_rdpmc_access_fault,
    input  logic                            i_rdtsc_access_fault,
    input  logic                    [31: 0] i_src1_data,
    input  logic                    [31: 0] i_src2_data,
    input  logic                    [31: 0] i_system_exec_i_dr_read_data,
    input  logic                    [2: 0]  i_system_exec_i_eee,
    input  logic                    [31: 0] i_system_exec_i_fx_save_word,
    input  logic                    [31: 0] i_system_exec_i_segment_word,
    input  logic                    [31: 0] i_system_exec_i_testreg_read_data,
    input  logic                    [15: 0] i_tr_selector_r,
    input  logic                    [63: 0] i_tsc_value,
    output exu_misc_system_effect_t         o_misc_system_effect
);
    exu_test_access access (
        .i_gdtr_base     (i_gdtr_base),
        .i_gdtr_limit    (i_gdtr_limit),
        .i_idtr_base     (i_idtr_base),
        .i_idtr_limit    (i_idtr_limit),
        .i_gpr_eax       (i_gpr_eax),
        .i_gpr_ebx       (i_gpr_ebx),
        .i_gpr_esp       (i_gpr_esp),
        .i_gpr_ebp       (i_gpr_ebp),
        .i_cr0_data      (i_cr0_data),
        .i_cr2_data      (i_cr2_data),
        .i_cr3_data      (i_cr3_data),
        .i_cr4_data      (i_cr4_data),
        .i_eip           (i_eip),
        .i_cf            ('0),
        .i_pf            ('0),
        .i_af            ('0),
        .i_zf            (i_zf),
        .i_sf            ('0),
        .i_of            (i_of),
        .i_df            ('0),
        .clk             (1'b0),
        .rst_n           (1'b0)
    );
    assign o_misc_system_effect = access.dut.misc_system_effect;
    always @* begin
        force access.dut.agu_addr = i_agu_addr;
        force access.dut.desc_lar_result = i_desc_lar_result;
        force access.dut.desc_lsl_result = i_desc_lsl_result;
        force access.dut.desc_match = i_desc_match;
        force access.dut.desc_verr_ok = i_desc_verr_ok;
        force access.dut.desc_verw_ok = i_desc_verw_ok;
        force access.dut.dest_reg = i_dest_reg;
        force access.dut.displacement = i_displacement;
        force access.dut.enter_active_r = i_enter_active_r;
        force access.dut.far_call_pending_r = i_far_call_pending_r;
        force access.dut.far_ret_disp_adjust = i_far_ret_disp_adjust;
        force access.dut.far_ret_real = i_far_ret_real;
        force access.dut.fast_seg_allowed = i_fast_seg_allowed;
        force access.dut.fx_restore = i_fx_restore;
        force access.dut.has_disp = i_has_disp;
        force access.dut.immediate = i_immediate;
        force access.dut.i_sr_ldt_selector = i_ldt_selector_r;
        force access.dut.load_pending_r = i_load_pending_r;
        force access.dut.mem_access = i_mem_access;
        force access.dut.mem_op_complete_eff = i_mem_op_complete_eff;
        force access.dut.mem_size_is_word = i_mem_size_is_word;
        force access.dut.misc_load_pending_r = i_misc_load_pending_r;
        force access.dut.msr_access_fault = i_msr_access_fault;
        force access.dut.msr_eax = i_msr_eax;
        force access.dut.msr_sysenter_eip = i_msr_sysenter_eip;
        force access.dut.msr_sysenter_esp = i_msr_sysenter_esp;
        force access.dut.pmc_data = i_pmc_data;
        force access.dut.rdpmc_access_fault = i_rdpmc_access_fault;
        force access.dut.rdtsc_access_fault = i_rdtsc_access_fault;
        force access.dut.src1_data = i_src1_data;
        force access.dut.src2_data = i_src2_data;
        force access.dut.system_exec_i_dr_read_data = i_system_exec_i_dr_read_data;
        force access.dut.system_exec_i_eee = i_system_exec_i_eee;
        force access.dut.system_exec_i_fx_save_word = i_system_exec_i_fx_save_word;
        force access.dut.system_exec_i_segment_word = i_system_exec_i_segment_word;
        force access.dut.system_exec_i_testreg_read_data = i_system_exec_i_testreg_read_data;
        force access.dut.i_sr_tr_selector = i_tr_selector_r;
        force access.dut.tsc_value = i_tsc_value;
    end
endmodule
`endif
