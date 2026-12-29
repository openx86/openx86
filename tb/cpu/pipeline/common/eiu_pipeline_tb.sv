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
//  File       : eiu_pipeline_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 06:50:30 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify eiu_pipeline behavior
// ----------------------------------------------------------------------------
//  Description:
//  Verify eiu_pipeline behavior
// ============================================================================

`timescale 1ns/1ps
`include "openx86_defs.h.sv"

module eiu_pipeline_tb;

    logic                               i_exu_exc_br_valid;
    logic                               i_exu_exc_de_valid;
    logic                               i_exu_exc_gp_valid;
    logic                               i_exu_exc_ud_valid;
    logic                               i_exu_flags_enable;
    logic                               i_exu_gpr_esp_we;
    logic        [31: 0]                i_exu_ip_data;
    logic                               i_exu_iret_valid;
    logic                               i_exu_mem_valid;
    logic                               i_exu_mem_we;
    logic        [31: 0]                i_exu_software_int_eip;
    logic                               i_exu_software_int_valid;
    logic        [ 7: 0]                i_exu_software_int_vector;
    logic                               i_exu_valid;
    logic                               i_af;
    logic                               i_cf;
    logic        [ 1: 0]                i_cpl;
    logic        [31: 0]                i_cr0_data;
    logic        [31: 0]                i_data_data_read;
    logic                               i_data_ready;
    logic                               i_df;
    logic        [15: 0]                i_fpu_fsw;
    logic        [31: 0]                i_gpr_esp;
    logic        [31: 0]                i_idtr_base;
    logic        [15: 0]                i_idtr_limit;
    logic                               i_if_flag;
    logic                               i_ifu_mmu_fault_present;
    logic                               i_ifu_mmu_segment_fault;
    logic                               i_ifu_mmu_segment_not_present;
    logic                               i_ifu_mmu_stack_segment_fault;
    logic        [ 7: 0]                i_inta_vector;
    logic                               i_intr;
    logic        [ 1: 0]                i_iopl;
    logic        [31: 0]                i_lsu_mmu_fault_linear_address;
    logic                               i_lsu_mmu_fault_present;
    logic                               i_lsu_mmu_page_fault;
    logic                               i_lsu_mmu_segment_fault;
    logic                               i_lsu_mmu_segment_not_present;
    logic                               i_lsu_mmu_stack_segment_fault;
    logic                               i_nmi;
    logic                               i_of;
    logic                               i_pf;
    logic                               i_protected_mode;
    logic        [ 5: 0][63: 0]         i_segment_descriptor;
    logic        [ 5: 0][15: 0]         i_segment_selector;
    logic                               i_sf;
    logic        [31: 0]                i_tss_base;
    logic                               i_vm;
    logic                               i_zf;
    logic                               i_ifu_dec_error;
    logic        [31: 0]                i_ifu_fault_linear;
    logic                               i_ifu_page_fault;
    logic                               i_mem_busy;
    logic                               i_mmx_nm;
    logic                               i_mmx_ud;
    logic                               i_multicycle_stall;
    logic        [15: 0]                i_fpu_fsw_wdata;
    logic                               i_fpu_fsw_we;
    micro_op_t                          i_reg_uop;
    logic                               i_slu_busy;
    logic                               i_slu_seg_gp_fault;
    logic                               i_slu_seg_np_fault;
    logic                               i_slu_seg_ss_fault;
    logic                               i_stall_exu;
    logic                               i_v86_trap_gp;
    logic        [31: 0]                i_wbu_ip_data;
    logic                               i_wbu_ip_enable;
    logic                               i_x87_nm;
    logic                               i_x87_pending;
    logic        [31: 0]                o_eflags_if_cleared;
    logic                               o_eiu_clear_if;
    logic        [15: 0]                o_eiu_cs_selector;
    logic                               o_eiu_cs_valid;
    logic        [31: 0]                o_eiu_eflags_data;
    logic                               o_eiu_eflags_we;
    logic        [31: 0]                o_eiu_esp_data;
    logic                               o_eiu_esp_we;
    logic                               o_eiu_flush;
    logic                               o_eiu_ip_valid;
    logic        [31: 0]                o_eiu_mem_addr;
    logic        [ 1: 0]                o_eiu_mem_size;
    logic                               o_eiu_mem_valid;
    logic        [31: 0]                o_eiu_mem_wdata;
    logic                               o_eiu_mem_we;
    logic        [31: 0]                o_eiu_new_eip;
    logic                               o_idu_busy;
    logic                               o_ferr_n;
    logic                               o_inta;
    logic                               o_page_fault_event;
    logic        [31: 0]                o_pf_cr2_addr;
    logic                               clk;
    logic                               rst_n;

    eiu_pipeline dut (
        .i_exu_exc_br_valid             (i_exu_exc_br_valid),
        .i_exu_exc_de_valid             (i_exu_exc_de_valid),
        .i_exu_exc_gp_valid             (i_exu_exc_gp_valid),
        .i_exu_exc_ud_valid             (i_exu_exc_ud_valid),
        .i_exu_flags_enable             (i_exu_flags_enable),
        .i_exu_gpr_esp_we               (i_exu_gpr_esp_we),
        .i_exu_ip_data                  (i_exu_ip_data),
        .i_exu_iret_valid               (i_exu_iret_valid),
        .i_exu_mem_valid                (i_exu_mem_valid),
        .i_exu_mem_we                   (i_exu_mem_we),
        .i_exu_software_int_eip         (i_exu_software_int_eip),
        .i_exu_software_int_valid       (i_exu_software_int_valid),
        .i_exu_software_int_vector      (i_exu_software_int_vector),
        .i_exu_valid                    (i_exu_valid),
        .i_af                           (i_af),
        .i_cf                           (i_cf),
        .i_cpl                          (i_cpl),
        .i_cr0_data                     (i_cr0_data),
        .i_data_data_read               (i_data_data_read),
        .i_data_ready                   (i_data_ready),
        .i_df                           (i_df),
        .i_fpu_fsw                      (i_fpu_fsw),
        .i_gpr_esp                      (i_gpr_esp),
        .i_idtr_base                    (i_idtr_base),
        .i_idtr_limit                   (i_idtr_limit),
        .i_if_flag                      (i_if_flag),
        .i_ifu_mmu_fault_present        (i_ifu_mmu_fault_present),
        .i_ifu_mmu_segment_fault        (i_ifu_mmu_segment_fault),
        .i_ifu_mmu_segment_not_present  (i_ifu_mmu_segment_not_present),
        .i_ifu_mmu_stack_segment_fault  (i_ifu_mmu_stack_segment_fault),
        .i_inta_vector                  (i_inta_vector),
        .i_intr                         (i_intr),
        .i_iopl                         (i_iopl),
        .i_lsu_mmu_fault_linear_address (i_lsu_mmu_fault_linear_address),
        .i_lsu_mmu_fault_present        (i_lsu_mmu_fault_present),
        .i_lsu_mmu_page_fault           (i_lsu_mmu_page_fault),
        .i_lsu_mmu_segment_fault        (i_lsu_mmu_segment_fault),
        .i_lsu_mmu_segment_not_present  (i_lsu_mmu_segment_not_present),
        .i_lsu_mmu_stack_segment_fault  (i_lsu_mmu_stack_segment_fault),
        .i_nmi                          (i_nmi),
        .i_of                           (i_of),
        .i_pf                           (i_pf),
        .i_protected_mode               (i_protected_mode),
        .i_segment_descriptor           (i_segment_descriptor),
        .i_segment_selector             (i_segment_selector),
        .i_sf                           (i_sf),
        .i_tss_base                     (i_tss_base),
        .i_vm                           (i_vm),
        .i_zf                           (i_zf),
        .i_ifu_dec_error                (i_ifu_dec_error),
        .i_ifu_fault_linear             (i_ifu_fault_linear),
        .i_ifu_page_fault               (i_ifu_page_fault),
        .i_mem_busy                     (i_mem_busy),
        .i_mmx_nm                       (i_mmx_nm),
        .i_mmx_ud                       (i_mmx_ud),
        .i_multicycle_stall             (i_multicycle_stall),
        .i_fpu_fsw_wdata                (i_fpu_fsw_wdata),
        .i_fpu_fsw_we                   (i_fpu_fsw_we),
        .i_reg_uop                      (i_reg_uop),
        .i_slu_busy                     (i_slu_busy),
        .i_slu_seg_gp_fault             (i_slu_seg_gp_fault),
        .i_slu_seg_np_fault             (i_slu_seg_np_fault),
        .i_slu_seg_ss_fault             (i_slu_seg_ss_fault),
        .i_stall_exu                    (i_stall_exu),
        .i_v86_trap_gp                  (i_v86_trap_gp),
        .i_wbu_ip_data                  (i_wbu_ip_data),
        .i_wbu_ip_enable                (i_wbu_ip_enable),
        .i_x87_nm                       (i_x87_nm),
        .i_x87_pending                  (i_x87_pending),
        .o_eflags_if_cleared            (o_eflags_if_cleared),
        .o_eiu_clear_if                 (o_eiu_clear_if),
        .o_eiu_cs_selector              (o_eiu_cs_selector),
        .o_eiu_cs_valid                 (o_eiu_cs_valid),
        .o_eiu_eflags_data              (o_eiu_eflags_data),
        .o_eiu_eflags_we                (o_eiu_eflags_we),
        .o_eiu_esp_data                 (o_eiu_esp_data),
        .o_eiu_esp_we                   (o_eiu_esp_we),
        .o_eiu_flush                    (o_eiu_flush),
        .o_eiu_ip_valid                 (o_eiu_ip_valid),
        .o_eiu_mem_addr                 (o_eiu_mem_addr),
        .o_eiu_mem_size                 (o_eiu_mem_size),
        .o_eiu_mem_valid                (o_eiu_mem_valid),
        .o_eiu_mem_wdata                (o_eiu_mem_wdata),
        .o_eiu_mem_we                   (o_eiu_mem_we),
        .o_eiu_new_eip                  (o_eiu_new_eip),
        .o_idu_busy                     (o_idu_busy),
        .o_ferr_n                       (o_ferr_n),
        .o_inta                         (o_inta),
        .o_page_fault_event             (o_page_fault_event),
        .o_pf_cr2_addr                  (o_pf_cr2_addr),
        .clk                            (clk),
        .rst_n                          (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        i_exu_exc_br_valid = '0;
        i_exu_exc_de_valid = '0;
        i_exu_exc_gp_valid = '0;
        i_exu_exc_ud_valid = '0;
        i_exu_flags_enable = '0;
        i_exu_gpr_esp_we = '0;
        i_exu_ip_data = '0;
        i_exu_iret_valid = '0;
        i_exu_mem_valid = '0;
        i_exu_mem_we = '0;
        i_exu_software_int_eip = '0;
        i_exu_software_int_valid = '0;
        i_exu_software_int_vector = '0;
        i_exu_valid = '0;
        i_af = '0;
        i_cf = '0;
        i_cpl = '0;
        i_cr0_data = '0;
        i_data_data_read = '0;
        i_data_ready = '0;
        i_df = '0;
        i_fpu_fsw = '0;
        i_gpr_esp = '0;
        i_idtr_base = '0;
        i_idtr_limit = '0;
        i_if_flag = '0;
        i_ifu_mmu_fault_present = '0;
        i_ifu_mmu_segment_fault = '0;
        i_ifu_mmu_segment_not_present = '0;
        i_ifu_mmu_stack_segment_fault = '0;
        i_inta_vector = '0;
        i_intr = '0;
        i_iopl = '0;
        i_lsu_mmu_fault_linear_address = '0;
        i_lsu_mmu_fault_present = '0;
        i_lsu_mmu_page_fault = '0;
        i_lsu_mmu_segment_fault = '0;
        i_lsu_mmu_segment_not_present = '0;
        i_lsu_mmu_stack_segment_fault = '0;
        i_nmi = '0;
        i_of = '0;
        i_pf = '0;
        i_protected_mode = '0;
        i_segment_descriptor = '0;
        i_segment_selector = '0;
        i_sf = '0;
        i_tss_base = '0;
        i_vm = '0;
        i_zf = '0;
        i_ifu_dec_error = '0;
        i_ifu_fault_linear = '0;
        i_ifu_page_fault = '0;
        i_mem_busy = '0;
        i_mmx_nm = '0;
        i_mmx_ud = '0;
        i_multicycle_stall = '0;
        i_fpu_fsw_wdata = '0;
        i_fpu_fsw_we = '0;
        i_reg_uop = '0;
        i_slu_busy = '0;
        i_slu_seg_gp_fault = '0;
        i_slu_seg_np_fault = '0;
        i_slu_seg_ss_fault = '0;
        i_stall_exu = '0;
        i_v86_trap_gp = '0;
        i_wbu_ip_data = '0;
        i_wbu_ip_enable = '0;
        i_x87_nm = '0;
        i_x87_pending = '0;
        rst_n = '0;
        repeat (2) @(negedge clk);
        #1;
        rst_n = 1'b1;
        i_lsu_mmu_page_fault = 1'b1;
        i_lsu_mmu_fault_linear_address = 32'h12345678;
        i_lsu_mmu_fault_present = 1'b1;
        #1;
        if (!o_page_fault_event || o_pf_cr2_addr != 32'h12345678 || dut.exc_vector != 8'd14)
            $fatal(1, "FAIL data page fault");
        i_ifu_page_fault = 1'b1;
        i_ifu_fault_linear = 32'h87654321;
        #1;
        if (o_pf_cr2_addr != 32'h87654321)
            $fatal(1, "FAIL instruction fault priority");
        i_exu_exc_de_valid = 1'b1;
        #1;
        if (!dut.exc_valid || dut.exc_vector != 8'd0)
            $fatal(1, "FAIL divide exception priority");
        $display("PASS eiu_pipeline_tb");
        $finish;
    end

endmodule
