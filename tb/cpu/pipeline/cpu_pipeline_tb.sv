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
//  File       : cpu_pipeline_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 19:08:29 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify instruction flow from fetch through writeback.
// ----------------------------------------------------------------------------
//  Description:
//  Feeds MOV AX,imm16 and NOP to the pipeline and checks the GPR word write.
// ============================================================================

`timescale 1ns/1ps
module cpu_pipeline_tb;
    logic clk, rst_n, ifu_valid, code_valid, data_valid;
    logic [31:0] ifu_address, code_address;
    logic [7:0] word_we;
    logic [7:0][15:0] word_data;
    logic [7:0] dword_we;
    logic [3:0] low_we, high_we;
    cpu_pipeline dut (
        .o_ifu_mmu_valid                (ifu_valid),
        .o_ifu_mmu_effective_address    (ifu_address),
        .i_ifu_mmu_ready                (ifu_valid),
        .i_ifu_mmu_physical_address     (ifu_address),
        .i_ifu_mmu_segment_fault        ('0),
        .i_ifu_mmu_segment_not_present  ('0),
        .i_ifu_mmu_stack_segment_fault  ('0),
        .i_ifu_mmu_page_fault           ('0),
        .i_ifu_mmu_fault_present        ('0),
        .i_ifu_mmu_fault_linear_address ('0),
        .o_lsu_mmu_start                (),
        .o_lsu_mmu_is_write             (),
        .o_lsu_mmu_effective_address    (),
        .o_lsu_mmu_segment_index        (),
        .i_lsu_mmu_done                 ('0),
        .i_lsu_mmu_busy                 ('0),
        .i_lsu_mmu_physical_address     ('0),
        .i_lsu_mmu_segment_fault        ('0),
        .i_lsu_mmu_segment_not_present  ('0),
        .i_lsu_mmu_stack_segment_fault  ('0),
        .i_lsu_mmu_page_fault           ('0),
        .i_lsu_mmu_fault_present        ('0),
        .i_lsu_mmu_fault_linear_address ('0),
        .o_tlb_invlpg_cmd               (),
        .o_tlb_invlpg_linear            (),
        .o_code_valid                   (code_valid),
        .i_code_ready                   (code_valid),
        .o_code_address                 (code_address),
        .i_code_data_read               (32'h901234B8),
        .o_data_valid                   (data_valid),
        .i_data_ready                   ('0),
        .o_data_write_enable            (),
        .o_data_io_access               (),
        .o_data_size                    (),
        .o_data_address                 (),
        .i_data_data_read               ('0),
        .o_data_data_write              (),
        .i_gpr_data                     ('0),
        .i_cf                           ('0),
        .i_pf                           ('0),
        .i_af                           ('0),
        .i_zf                           ('0),
        .i_sf                           ('0),
        .i_of                           ('0),
        .i_if_flag                      ('0),
        .i_df                           ('0),
        .i_protected_mode               ('0),
        .i_segment_selector             ('0),
        .i_segment_descriptor           ('0),
        .i_cpl                          ('0),
        .i_idtr_base                    ('0),
        .i_idtr_limit                   ('0),
        .i_gdtr_base                    ('0),
        .i_gdtr_limit                   ('0),
        .i_eip                          ('0),
        .i_cr0_data                     ('0),
        .i_cr2_data                     ('0),
        .i_cr3_data                     ('0),
        .i_cr4_data                     ('0),
        .i_vm                           ('0),
        .i_iopl                         ('0),
        .i_tss_base                     ('0),
        .o_gpr_write_enable_dword       (dword_we),
        .o_gpr_write_data_dword         (),
        .o_gpr_write_enable_word        (word_we),
        .o_gpr_write_data_word          (word_data),
        .o_gpr_write_enable_low         (low_we),
        .o_gpr_write_data_low           (),
        .o_gpr_write_enable_high        (high_we),
        .o_gpr_write_data_high          (),
        .o_wrb_FLAGS_write_enable       (),
        .o_wrb_FLAGS_write_data         (),
        .o_wrb_IP_write_enable          (),
        .o_wrb_IP_write_data            (),
        .o_wrb_cr0_write_enable         (),
        .o_wrb_cr2_write_enable         (),
        .o_wrb_cr3_write_enable         (),
        .o_wrb_cr4_write_enable         (),
        .o_wrb_cr_write_data            (),
        .o_wrb_seg_es_write_enable      (),
        .o_wrb_seg_cs_write_enable      (),
        .o_wrb_seg_ss_write_enable      (),
        .o_wrb_seg_ds_write_enable      (),
        .o_wrb_seg_fs_write_enable      (),
        .o_wrb_seg_gs_write_enable      (),
        .o_wrb_seg_write_selector       (),
        .o_wrb_seg_write_descriptor     (),
        .o_fast_seg_valid               (),
        .o_fast_seg_exit                (),
        .o_fast_seg_base                (),
        .i_intr                         ('0),
        .i_nmi                          ('0),
        .i_inta_vector                  ('0),
        .o_inta                         (),
        .o_wrb_gdtr_write_enable        (),
        .o_wrb_gdtr_write_limit         (),
        .o_wrb_gdtr_write_base          (),
        .o_wrb_idtr_write_enable        (),
        .o_wrb_idtr_write_limit         (),
        .o_wrb_idtr_write_base          (),
        .i_fpu_st_data                  ('0),        .i_fpu_fcw                      (16'h037F),
        .i_fpu_fsw                      ('0),
        .o_fpu_st_we                    (),
        .o_fpu_st_wdata                 (),        .o_fpu_fsw_we                   (),
        .o_fpu_fsw_wdata                (),
        .o_fpu_fcw_we                   (),
        .o_fpu_fcw_wdata                (),
        .i_sr_msr_tsc                 ('0),
        .i_sr_msr_pmc                 ('0),
        .i_sr_msr_event_select        ('0),
        .i_sr_msr_sysenter_cs         ('0),
        .i_sr_msr_sysenter_esp        ('0),
        .i_sr_msr_sysenter_eip        ('0),
        .i_sr_msr_pat                 ('0),
        .i_sr_msr_mtrrdef             ('0),
        .i_sr_msr_mtrr_base           ('0),
        .i_sr_msr_mtrr_mask           ('0),
        .i_sr_ldt_selector            ('0),
        .i_sr_tr_selector             ('0),
        .i_sr_dr_data                 ('0),
        .i_sr_testreg_data            ('0),
        .o_sr_msr_write_valid         (),
        .o_sr_msr_address             (),
        .o_sr_msr_wdata               (),
        .o_sr_pmc_user                (),
        .o_sr_ldt_we                  (),
        .o_sr_ldt_wdata               (),
        .o_sr_tr_sel_we               (),
        .o_sr_tr_sel_wdata            (),
        .o_sr_dr_we                   (),
        .o_sr_dr_widx                 (),
        .o_sr_dr_wdata                (),
        .o_sr_testreg_we              (),
        .o_sr_testreg_widx            (),
        .o_sr_testreg_wdata           (),
        .clk                            (clk),
        .rst_n                          (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;
    initial begin
        bit wrote_ax;
        rst_n = 1'b0;
        wrote_ax = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        repeat (500) begin
            @(negedge clk);
            if (data_valid)
                $fatal(1, "FAIL: register-immediate instruction issued a data access");
            if (word_we[0]) begin
                if (word_data[0] !== 16'h1234 || word_we !== 8'h01 || (|dword_we) || (|low_we) || (|high_we))
                    $fatal(1, "FAIL: incorrect MOV AX writeback");
                wrote_ax = 1'b1;
                break;
            end
        end
        if (!wrote_ax)
            $fatal(1, "FAIL: pipeline did not retire MOV AX");
        $display("cpu_pipeline_tb PASS");
        $finish;
    end
endmodule
