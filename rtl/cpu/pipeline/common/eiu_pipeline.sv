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
//  File       : eiu_pipeline.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Coordinate exception delivery and architectural instruction boundaries.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_exu_exc_br_valid, i_exu_exc_de_valid,
//  i_exu_exc_gp_valid, i_exu_exc_ud_valid, i_exu_flags_enable,
//  i_exu_gpr_esp_we, i_exu_ip_data, among others.
//
//  The output interface includes o_eflags_if_cleared, o_eiu_clear_if,
//  o_eiu_cs_selector, o_eiu_cs_valid, o_eiu_eflags_data, o_eiu_eflags_we,
//  o_eiu_esp_data, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates retired_next_eip.
//
//  Continuous assignments include o_page_fault_event = i_ifu_page_fault |
//  i_lsu_mmu_page_fault; o_pf_cr2_addr = pf_from_ifu ? i_ifu_fault_linear :
//  i_lsu_mmu_fault_linear_address; o_eflags_if_cleared = current_eflags &
//  ~32'h0000_0200; o_inta = eiu_inta_req; seg_np_event =
//  i_ifu_mmu_segment_not_present | i_lsu_mmu_segment_not_present |
//  i_slu_seg_np_fault.
//
//  Clocked updates include retired_next_eip <= i_wbu_ip_data; retired_next_eip
//  <= sequential_next_eip.
//
//  The module instantiates eiu_exception_interrupt_unit (u_eiu).
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module eiu_pipeline (
    input  logic                    i_exu_exc_br_valid,
    input  logic                    i_exu_exc_de_valid,
    input  logic                    i_exu_exc_gp_valid,
    input  logic                    i_exu_exc_ud_valid,
    input  logic                    i_exu_flags_enable,
    input  logic                    i_exu_gpr_esp_we,
    input  logic      [31: 0]       i_exu_ip_data,
    input  logic                    i_exu_iret_valid,
    input  logic                    i_exu_mem_valid,
    input  logic                    i_exu_mem_we,
    input  logic      [31: 0]       i_exu_software_int_eip,
    input  logic                    i_exu_software_int_valid,
    input  logic      [7: 0]        i_exu_software_int_vector,
    input  logic                    i_exu_valid,
    input  logic                    i_af,
    input  logic                    i_cf,
    input  logic      [1: 0]        i_cpl,
    input  logic      [31: 0]       i_cr0_data,
    input  logic      [31: 0]       i_data_data_read,
    input  logic                    i_data_ready,
    input  logic                    i_df,
    input  logic      [15: 0]       i_fpu_fsw,
    input  logic      [31: 0]       i_gpr_esp,
    input  logic      [31: 0]       i_idtr_base,
    input  logic      [15: 0]       i_idtr_limit,
    input  logic                    i_if_flag,
    input  logic                    i_ifu_mmu_fault_present,
    input  logic                    i_ifu_mmu_segment_fault,
    input  logic                    i_ifu_mmu_segment_not_present,
    input  logic                    i_ifu_mmu_stack_segment_fault,
    input  logic      [7: 0]        i_inta_vector,
    input  logic                    i_intr,
    input  logic      [1: 0]        i_iopl,
    input  logic      [31: 0]       i_lsu_mmu_fault_linear_address,
    input  logic                    i_lsu_mmu_fault_present,
    input  logic                    i_lsu_mmu_page_fault,
    input  logic                    i_lsu_mmu_segment_fault,
    input  logic                    i_lsu_mmu_segment_not_present,
    input  logic                    i_lsu_mmu_stack_segment_fault,
    input  logic                    i_nmi,
    input  logic                    i_of,
    input  logic                    i_pf,
    input  logic                    i_protected_mode,
    input  logic      [5: 0][63: 0] i_segment_descriptor,
    input  logic      [5: 0][15: 0] i_segment_selector,
    input  logic                    i_sf,
    input  logic      [31: 0]       i_tss_base,
    input  logic                    i_vm,
    input  logic                    i_zf,
    input  logic                    i_ifu_dec_error,
    input  logic      [31: 0]       i_ifu_fault_linear,
    input  logic                    i_ifu_page_fault,
    input  logic                    i_mem_busy,
    input  logic                    i_mmx_nm,
    input  logic                    i_mmx_ud,
    input  logic                    i_multicycle_stall,
    input  logic      [15: 0]       i_fpu_fsw_wdata,
    input  logic                    i_fpu_fsw_we,
    input  micro_op_t               i_reg_uop,
    input  logic                    i_slu_busy,
    input  logic                    i_slu_seg_gp_fault,
    input  logic                    i_slu_seg_np_fault,
    input  logic                    i_slu_seg_ss_fault,
    input  logic                    i_stall_exu,
    input  logic                    i_v86_trap_gp,
    input  logic      [31: 0]       i_wbu_ip_data,
    input  logic                    i_wbu_ip_enable,
    input  logic                    i_x87_nm,
    input  logic                    i_x87_pending,
    output logic      [31: 0]       o_eflags_if_cleared,
    output logic                    o_eiu_clear_if,
    output logic      [15: 0]       o_eiu_cs_selector,
    output logic                    o_eiu_cs_valid,
    output logic      [31: 0]       o_eiu_eflags_data,
    output logic                    o_eiu_eflags_we,
    output logic      [31: 0]       o_eiu_esp_data,
    output logic                    o_eiu_esp_we,
    output logic                    o_eiu_flush,
    output logic                    o_eiu_ip_valid,
    output logic      [31: 0]       o_eiu_mem_addr,
    output logic      [1: 0]        o_eiu_mem_size,
    output logic                    o_eiu_mem_valid,
    output logic      [31: 0]       o_eiu_mem_wdata,
    output logic                    o_eiu_mem_we,
    output logic      [31: 0]       o_eiu_new_eip,
    output logic                    o_idu_busy,
    output logic                    o_ferr_n,
    output logic                    o_inta,
    output logic                    o_page_fault_event,
    output logic      [31: 0]       o_pf_cr2_addr,
    input  logic                    clk,
    input  logic                    rst_n
);

    logic [31: 0]             current_eflags;
    logic                     eiu_inta_req;
    logic [31: 0]             eiu_ss_base;
    logic [31: 0]             exc_error_code;
    logic                     exc_has_ec;
    logic                     exc_valid;
    logic [ 7: 0]             exc_vector;
    logic [31: 0]             external_resume_eip;
    logic [ 7: 0]             inta_vector_mux;
    logic                     inta_vector_valid;
    logic [31: 0]             pf_error_code;
    logic                     pf_from_ifu;
    logic                     pf_present;
    logic                     pf_write;
    logic [31: 0]             retired_next_eip;
    logic                     seg_fault_event;
    logic                     seg_gp_fault_event;
    logic                     seg_np_event;
    logic                     seg_ss_fault_event;
    logic [31: 0]             sequential_next_eip;

    // SS.base from descriptor cache: {base31:24, base23:16, base15:0}
    assign eiu_ss_base        = {
        i_segment_descriptor[`index_reg_seg__SS][31: 24],
        i_segment_descriptor[`index_reg_seg__SS][ 7: 0],
        i_segment_descriptor[`index_reg_seg__SS][63: 48]
    };
    assign seg_np_event       = i_ifu_mmu_segment_not_present |
                                i_lsu_mmu_segment_not_present |
                                i_slu_seg_np_fault;
    assign seg_ss_fault_event = i_ifu_mmu_stack_segment_fault |
                                i_lsu_mmu_stack_segment_fault |
                                i_slu_seg_ss_fault;
    assign seg_gp_fault_event = i_ifu_mmu_segment_fault |
                                i_lsu_mmu_segment_fault |
                                i_slu_seg_gp_fault;
    assign seg_fault_event    = seg_np_event | seg_ss_fault_event | seg_gp_fault_event;
    assign o_page_fault_event = i_ifu_page_fault | i_lsu_mmu_page_fault;
    assign pf_from_ifu        = i_ifu_page_fault;
    assign o_pf_cr2_addr      = pf_from_ifu ? i_ifu_fault_linear :
                                              i_lsu_mmu_fault_linear_address;
    assign pf_present         = pf_from_ifu ? i_ifu_mmu_fault_present :
                                              i_lsu_mmu_fault_present;
    assign pf_write           = ~pf_from_ifu & i_lsu_mmu_page_fault & i_exu_mem_we;
    assign pf_error_code      = {29'h0, i_cpl[0], pf_write, pf_present};

    assign exc_valid      = seg_fault_event | o_page_fault_event |
                            i_exu_exc_ud_valid | i_exu_exc_de_valid | i_exu_exc_gp_valid | i_exu_exc_br_valid |
                            i_ifu_dec_error | i_x87_pending |
                            i_v86_trap_gp | i_x87_nm | i_mmx_ud | i_mmx_nm;
    assign exc_vector     = i_exu_exc_de_valid ? 8'd0 :
                            i_exu_exc_br_valid ? 8'd5 :
                            (i_x87_nm || i_mmx_nm) ? 8'd7 :
                            (i_exu_exc_ud_valid || i_mmx_ud) ? 8'd6 :
                            i_ifu_dec_error ? 8'd6 :
                            i_x87_pending ? 8'd16 :
                            seg_np_event ? 8'd11 :
                            seg_ss_fault_event ? 8'd12 :
                            (seg_gp_fault_event | i_v86_trap_gp | i_exu_exc_gp_valid) ? 8'd13 :
                            o_page_fault_event ? 8'd14 : 8'd13;
    assign exc_has_ec     = o_page_fault_event | (i_protected_mode & i_exu_exc_gp_valid) |
                            (i_protected_mode & seg_fault_event);
    assign exc_error_code = o_page_fault_event ? pf_error_code : 32'h0;

    assign current_eflags      = pack_eflags_status(
        {14'h0, i_vm, 1'b0, 1'b0, 1'b0, i_iopl, 1'b0, i_df, i_if_flag, 1'b0,
         1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b1, 1'b0},
        i_cf, i_pf, i_af, i_zf, i_sf, i_of);
    assign o_eflags_if_cleared = current_eflags & ~32'h0000_0200;
    assign inta_vector_mux     = (i_inta_vector != 8'h00) ? i_inta_vector : 8'h20;
    assign inta_vector_valid   = eiu_inta_req;
    assign o_inta              = eiu_inta_req;
    // A sequential instruction does not drive the EXU branch target. Track
    // the architectural boundary separately so IRQ delivery can resume it.
    assign sequential_next_eip = (!i_protected_mode ||
                                  !i_segment_descriptor[`index_reg_seg__CS][22]) ?
                                 {16'h0, i_reg_uop.uop_next_eip[15:0]} : i_reg_uop.uop_next_eip;
    assign external_resume_eip = i_exu_valid ? sequential_next_eip : retired_next_eip;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            retired_next_eip <= 32'h0000_FFF0;
        else if (i_wbu_ip_enable)
            retired_next_eip <= i_wbu_ip_data;
        else if (i_exu_valid && !o_eiu_flush && !i_stall_exu)
            retired_next_eip <= sequential_next_eip;
    end

    eiu_exception_interrupt_unit u_eiu (
        .i_exception_valid  (exc_valid),
        .i_exception_vector (exc_vector),
        .i_has_error_code   (exc_has_ec),
        .i_error_code       (exc_error_code),
        .i_external_intr    (i_intr && !i_mem_busy && !i_exu_mem_valid && !i_slu_busy &&
                                 !i_multicycle_stall && !i_exu_gpr_esp_we && !i_exu_flags_enable &&
                                 !i_exu_software_int_valid && !i_exu_iret_valid),
        .i_reload_in_flight    (i_wbu_ip_enable),
        .i_nmi                 (i_nmi),
        .i_if_flag             (i_if_flag),
        .i_software_int_valid  (i_exu_software_int_valid),
        .i_software_int_vector (i_exu_software_int_vector),
        .i_software_int_eip    (i_exu_software_int_eip),
        .i_iret_valid          (i_exu_iret_valid),
        .i_idtr_base           (i_idtr_base),
        .i_idtr_limit          (i_idtr_limit),
        .i_protected_mode      (i_protected_mode),
        .i_ss_base             (eiu_ss_base),
        .i_current_eip         ((i_exu_exc_br_valid | i_exu_exc_ud_valid | i_exu_exc_de_valid |
                                 i_exu_exc_gp_valid | i_x87_nm | i_x87_pending | i_mmx_ud | i_mmx_nm) ?
                                 i_reg_uop.uop_insn_eip : i_exu_ip_data),
        .i_external_eip        (external_resume_eip),
        .i_current_cs_selector (i_segment_selector[`index_reg_seg__CS]),
        .i_current_ss_selector (i_segment_selector[`index_reg_seg__SS]),
        .i_current_eflags      (current_eflags),
        .i_current_esp         (i_gpr_esp),
        .i_cpl                 (i_cpl),
        .i_tss_base            (i_tss_base),
        .i_inta_vector_valid   (inta_vector_valid),
        .i_inta_vector         (inta_vector_mux),
        .o_flush_pipeline      (o_eiu_flush),
        .o_clear_if            (o_eiu_clear_if),
        .o_new_eip_valid       (o_eiu_ip_valid),
        .o_new_eip             (o_eiu_new_eip),
        .o_new_cs_valid        (o_eiu_cs_valid),
        .o_new_cs_selector     (o_eiu_cs_selector),
        .o_esp_write_enable    (o_eiu_esp_we),
        .o_esp_write_data      (o_eiu_esp_data),
        .o_eflags_write_enable (o_eiu_eflags_we),
        .o_eflags_write_data   (o_eiu_eflags_data),
        .o_vector              (),
        .o_error_code_valid    (),
        .o_error_code          (),
        .o_inta_req            (eiu_inta_req),
        .o_idu_busy            (o_idu_busy),
        .o_mem_valid           (o_eiu_mem_valid),
        .i_mem_ready           (i_data_ready & o_idu_busy),
        .o_mem_write_enable    (o_eiu_mem_we),
        .o_mem_size            (o_eiu_mem_size),
        .o_mem_address         (o_eiu_mem_addr),
        .o_mem_write_data      (o_eiu_mem_wdata),
        .i_mem_rdata           (i_data_data_read),
        .o_ferr_n              (o_ferr_n),
        .i_fpu_exception       ((i_fpu_fsw_we ? i_fpu_fsw_wdata[7] : i_fpu_fsw[7]) & ~i_cr0_data[5]),
        .clk                   (clk),
        .rst_n                 (rst_n)
    );

endmodule
