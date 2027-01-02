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
//  File        : exu_pipeline_cases.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Unforced EXU pipeline behavior checks
// ============================================================================

`ifndef EXU_PIPELINE_CASES_SVH
`define EXU_PIPELINE_CASES_SVH

module exu_pipeline_cases (output logic done);
    logic clk;
    logic rst_n;
    logic valid;
    logic wrb_ready;
    logic mem_done;
    logic [31: 0] mem_data;
    logic [31: 0] src1;
    logic [31: 0] src2;
    logic [31: 0] eax;
    logic [31: 0] edx;
    logic [79: 0] st0;
    logic [79: 0] st1;
    micro_op_t uop;

    always #5 clk = ~clk;

    exu dut (
        .i_uop_valid             (valid),
        .i_uop                   (uop),
        .o_stage_ready           (),
        .o_stage_valid           (),
        .o_multicycle_stall      (),
        .i_wrb_ready             (wrb_ready),
        .i_mem_done              (mem_done),
        .i_mem_rdata             (mem_data),
        .i_gdtr_base             ('0),
        .i_gdtr_limit            ('0),
        .i_idtr_base             ('0),
        .i_idtr_limit            ('0),
        .i_src1_data             (src1),
        .i_src2_data             (src2),
        .i_src3_data             ('0),
        .i_gpr_eax               (eax),
        .i_gpr_ebx               ('0),
        .i_gpr_edx               (edx),
        .i_gpr_esp               ('0),
        .i_stack_addr_32         ('0),
        .i_gpr_ebp               ('0),
        .i_gpr_ecx               ('0),
        .i_gpr_esi               ('0),
        .i_gpr_edi               ('0),
        .i_cr0_data              ('0),
        .i_cpl                   ('0),
        .i_vm                    ('0),
        .i_cr2_data              ('0),
        .i_cr3_data              ('0),
        .i_cr4_data              ('0),
        .i_eip                   ('0),
        .i_cs_selector           ('0),
        .i_segment_selector      ('0),
        .i_slu_ready             ('0),
        .i_cf                    ('0),
        .i_pf                    ('0),
        .i_af                    ('0),
        .i_zf                    ('0),
        .i_sf                    ('0),
        .i_of                    ('0),
        .i_if_flag               ('0),
        .i_df                    ('0),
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
        .i_fpu_st0               (st0),
        .i_fpu_st1               (st1),
        .i_fpu_st2               ('0),
        .i_fpu_st3               ('0),
        .i_fpu_st4               ('0),
        .i_fpu_st5               ('0),
        .i_fpu_st6               ('0),
        .i_fpu_st7               ('0),
        .i_fpu_fcw               (16'h037f),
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

    task automatic idle_cycle;
        @(negedge clk);
        valid = 1'b0;
        @(negedge clk);
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        valid = 1'b0;
        wrb_ready = 1'b1;
        mem_done = 1'b0;
        mem_data = 32'd0;
        src1 = 32'd0;
        src2 = 32'd0;
        eax = 32'd0;
        edx = 32'd0;
        st0 = 80'd0;
        st1 = 80'd0;
        uop = '0;
        done = 1'b0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);
        uop.uop_opcode = `UOP_ADD;
        uop.uop_mem_size = 2'b10;
        uop.uop_valid = 1'b1;
        src1 = 32'd10;
        src2 = 32'd32;
        valid = 1'b1;
        #1;
        if (!dut.o_stage_valid || !dut.o_stage_ready || !dut.o_wrb_gpr_enable_EAX ||
            dut.o_wrb_gpr_data_EAX != 32'd42 || !dut.o_wrb_flags_enable)
            $fatal(1, "ADD writeback mismatch");
        wrb_ready = 1'b0;
        #1;
        if (dut.o_stage_ready) $fatal(1, "Writeback backpressure mismatch");
        wrb_ready = 1'b1;
        idle_cycle();
        uop.uop_opcode = `UOP_SUB;
        #1;
        valid = 1'b1;
        #1;
        if (!dut.o_stage_valid || dut.o_wrb_gpr_data_EAX != 32'hffff_ffea)
            $fatal(1, "SUB writeback mismatch");
        idle_cycle();
        uop.uop_opcode = `UOP_DIV;
        src1 = 32'd0;
        eax = 32'd100;
        valid = 1'b1;
        #1;
        if (!dut.o_exc_de_valid) $fatal(1, "Divide error missing");
        idle_cycle();
        uop.uop_opcode = `UOP_MOV;
        uop.uop_mem_access = 1'b1;
        uop.uop_is_store = 1'b0;
        src1 = 32'h0000_1000;
        valid = 1'b1;
        #1;
        if (!dut.o_mem_valid || !dut.o_multicycle_stall || dut.o_stage_valid)
            $fatal(1, "Memory request mismatch");
        @(negedge clk);
        mem_data = 32'h1234_5678;
        mem_done = 1'b1;
        #1;
        if (!dut.o_stage_valid || !dut.o_stage_ready || dut.o_wrb_gpr_data_EAX != mem_data)
            $fatal(1, "Memory completion mismatch");
        @(negedge clk);
        valid = 1'b0;
        mem_done = 1'b0;
        @(negedge clk);
        uop = '0;
        uop.uop_opcode = `UOP_MMX;
        uop.uop_mem_size = 2'b10;
        uop.uop_immediate[7:0] = `MMX_OP_PADDB;
        uop.uop_dest_reg = 3'd0;
        uop.uop_src1_reg = 3'd1;
        st0 = 80'hffff_0102_0304_0506_0708;
        st1 = 80'hffff_1010_1010_1010_1010;
        valid = 1'b1;
        #1;
        if (dut.mmx_result != 64'h1112_1314_1516_1718)
            $fatal(1, "MMX pipeline result mismatch");
        if (!dut.o_fpu_st0_we || dut.o_fpu_st0_wdata[63:0] != 64'h1112_1314_1516_1718)
            $fatal(1, "MMX writeback mismatch");
        @(negedge clk);
        if (dut.o_fpu_st0_we)
            $fatal(1, "MMX writeback repeated");
        valid = 1'b0;
        uop.uop_src2_reg = 3'd1;
        #1;
        if (dut.fpu_stack_exchange_st0 != dut.fpu_stack_sti_val ||
            dut.fpu_stack_exchange_sti != dut.fpu_stack_st0_val)
            $fatal(1, "x87 exchange wiring mismatch");
        @(negedge clk);
        done = 1'b1;
    end
endmodule
`endif
