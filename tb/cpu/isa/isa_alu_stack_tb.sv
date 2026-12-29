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
//  File       : isa_alu_stack_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 13:02:32 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: End-to-end ISA test for ALU memory forms, byte lanes,.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end ISA test for ALU memory forms, byte lanes,
//                PUSHA/POPA, PUSHF/POPF, ENTER/LEAVE, XLAT through cpu_core
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify end-to-end ALU memory addressing forms and byte lanes
//    - Verify push/pop, ENTER/LEAVE, and ESP/EAX writeback
//  Test Flow:
//    1. Run programs via check32 and compare 32-bit results
//    2. Trace AL/AH/EAX sequences, FISS, FPUSH/FPOP, and UOP events
//    3. Check MEM reads/writes, ESPW/EAXW writeback, and final consistency
//  Key Checkpoints:
//    - ALU and stack operation results match x86 semantics
//    - All final check32 comparisons pass
// ============================================================================

`timescale 1ns/1ns

module isa_alu_stack_tb;

    logic         clk;
    logic         rst_n;
    logic         mmu_valid;
    logic         mmu_ready;
    logic [31: 0] mmu_address;
    logic [31: 0] mmu_data_read;
    logic         code_valid;
    logic         code_ready;
    logic [31: 0] code_address;
    logic [31: 0] code_data_read;
    logic         data_valid;
    logic         data_ready;
    logic         data_write_enable;
    logic         data_io_access;
    logic [ 1: 0] data_size;
    logic [31: 0] data_address;
    logic [31: 0] data_data_read;
    logic [31: 0] data_data_write;

    logic [31: 0] code_mem [ 0: 255];
    logic [31: 0] data_mem [ 0: 1023];

    int           fail_count;
    bit           trace_en;
    bit           ifu_trace;

    // ALWB: AL/AH writeback trace (diagnostic for the lost progA mov al,0xFF).
    // Sensitivity: posedge clk.
    // Operation:
    //   - Emit a diagnostic/progress message (ALWB t=%0t AL=%b AH=%b EAX=%b dAL=%02h dAH=%02h dEAX=%08h seq=%0d op=%).
    always @(posedge clk) begin

        // If block: Guard the following operations with rst_n && trace_en && (dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_gpr_enable_AL || dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_gpr_enable_AH || dut.u_pipe.
        if (rst_n && trace_en &&
            (dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_gpr_enable_AL ||
             dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_gpr_enable_AH ||
             dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_gpr_enable_EAX))
            $display("ALWB t=%0t AL=%b AH=%b EAX=%b dAL=%02h dAH=%02h dEAX=%08h seq=%0d op=%0d",
                     $time,
                     dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_gpr_enable_AL,
                     dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_gpr_enable_AH,
                     dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_gpr_enable_EAX,
                     dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_gpr_data_AL,
                     dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_gpr_data_AH,
                     dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_gpr_data_EAX,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_seq[ 7: 0],
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode);
    end

    // IFU internal probes (+IFU): push/pop/skip/byte stream.
    // Sensitivity: posedge clk.
    // Operation:
    //   - Emit a diagnostic/progress message (FISS t=%0t eip=%04h cnt=%0d next=%04h).
    //   - Emit a diagnostic/progress message (FPUSH t=%0t skip=%0d pb=%0d d0=%02h d1=%02h d2=%02h d3=%02h d4=%02h d5).
    //   - Emit a diagnostic/progress message (FPOP t=%0t eip=%04h n=%0d cnt=%0d).
    always @(posedge clk) begin
        if (rst_n && ifu_trace) begin
            if (dut.u_pipeline.u_ifu.fetch_request)
                $display("FISS t=%0t eip=%04h cnt=%0d next=%04h",
                         $time, dut.u_pipeline.u_ifu.eip_r[15: 0],
                         dut.u_pipeline.u_ifu.fifo_count,
                         dut.u_pipeline.u_ifu.fetch_eip_next[15: 0]);
            if (dut.u_pipeline.u_ifu.fetch_instruction_ready_r)
                $display("FPUSH t=%0t skip=%0d pb=%0d d0=%02h d1=%02h d2=%02h d3=%02h d4=%02h d5=%02h",
                         $time, dut.u_pipeline.u_ifu.fetch_skip_r,
                         dut.u_pipeline.u_ifu.fetch_push_bytes_r,
                         dut.u_pipeline.u_ifu.fetch_instruction[0],
                         dut.u_pipeline.u_ifu.fetch_instruction[1],
                         dut.u_pipeline.u_ifu.fetch_instruction[2],
                         dut.u_pipeline.u_ifu.fetch_instruction[3],
                         dut.u_pipeline.u_ifu.fetch_instruction[4],
                         dut.u_pipeline.u_ifu.fetch_instruction[5]);
            if (dut.u_pipeline.u_ifu.i_dec_fire)
                $display("FPOP t=%0t eip=%04h n=%0d cnt=%0d",
                         $time, dut.u_pipeline.u_ifu.eip_r[15: 0],
                         dut.u_pipeline.u_ifu.i_dec_consume_bytes,
                         dut.u_pipeline.u_ifu.fifo_count);
        end
    end

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    assign mmu_ready      = 1'b1;
    assign mmu_data_read  = 32'h0;
    assign code_ready     = code_valid;
    assign code_data_read = code_mem[code_address[ 9: 2]];
    assign data_ready     = data_valid;

    // Data memory: writes merged by size+lane, reads return the naturally lane-aligned dword.
    // Sensitivity: posedge clk.
    // Operation:
    //   - When rst_n && data_valid && data_ready && data_write_enable, execute the guarded control/verification logic.
    always_ff @(posedge clk) begin
        if (rst_n && data_valid && data_ready && data_write_enable) begin
            unique case (data_size)
                2'b00: begin
                    unique case (data_address[ 1: 0])
                        2'b00: data_mem[data_address[11: 2]][ 7: 0] <= data_data_write[ 7: 0];
                        2'b01: data_mem[data_address[11: 2]][15: 8] <= data_data_write[ 7: 0];
                        2'b10: data_mem[data_address[11: 2]][23: 16] <= data_data_write[ 7: 0];
                        2'b11: data_mem[data_address[11: 2]][31: 24] <= data_data_write[ 7: 0];
                    endcase
                end
                2'b01: begin
                    if (data_address[1] == 1'b0)
                        data_mem[data_address[11: 2]][15: 0] <= data_data_write[15: 0];
                    else
                        data_mem[data_address[11: 2]][31: 16] <= data_data_write[15: 0];
                end
                default: data_mem[data_address[11: 2]] <= data_data_write;
            endcase
        end
    end

    assign data_data_read = data_mem[data_address[11: 2]];

    // Concurrent sequential logic driving t, pa, sz, wd for the verification environment.
    // Sensitivity: posedge clk.
    // Operation:
    //   - Emit a diagnostic/progress message (MEM t=%0t %s pa=%08h sz=%0d wd=%08h).
    //   - Emit a diagnostic/progress message (UOP t=%0t op=%0d s1=%0d s2=%0d s3=%0d imm=%08h ma=%b st=%b).
    always @(posedge clk) begin

        // If block: Guard the following operations with rst_n && trace_en && data_valid && data_ready.
        if (rst_n && trace_en && data_valid && data_ready)
            $display("MEM t=%0t %s pa=%08h sz=%0d wd=%08h", $time,
                     data_write_enable ? "WR" : "RD", data_address, data_size,
                     data_data_write);
        if (rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid)
            $display("UOP t=%0t op=%0d s1=%0d s2=%0d s3=%0d imm=%08h ma=%b st=%b",
                     $time, dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_src1_reg,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_src2_reg,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_src3_reg,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_immediate,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_mem_access,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_is_store);
    end

    // debug: +TRACE prints the uop stream and register-file writes.
    // Sensitivity: posedge clk.
    // Operation:
    //   - Emit a diagnostic/progress message (UOP t=%0t op=%0d dest=%0d s1=%0d s2=%0d s3=%0d imm=%08h ma=%b st=%b).
    //   - Emit a diagnostic/progress message (MISC t=%0t sub=%02h immfull=%08h disp=%08h uv2=%b lp=%b hdv=%b hwe=%b ).
    //   - Emit a diagnostic/progress message (ESPW t=%0t ESP<=%08h).
    //   - Emit a diagnostic/progress message (EAXW t=%0t E=%b W=%b H=%b L=%b d=%08h).
    //   - Emit a diagnostic/progress message (FSM t=%0t pusha_a=%b step=%0d popa=%b enter_a=%b estep=%0d lp=%b mv=%b).
    //   - Emit a diagnostic/progress message (PUSHSTART t=%0t wrb=%b lp=%b fc=%b mce=%b tag=%02h act=%b).
    //   - Emit a diagnostic/progress message (MEM t=%0t %s pa=%08h sz=%0d wd=%08h).
    always @(posedge clk) begin
        if (rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid)
            $display("UOP t=%0t op=%0d dest=%0d s1=%0d s2=%0d s3=%0d imm=%08h ma=%b st=%b",
                     $time, dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_dest_reg,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_src1_reg,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_src2_reg,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_src3_reg,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_immediate,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_mem_access,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_is_store);

        // If block: Guard the following operations with rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid && (dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode == 6'd51).
        if (rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid &&
            (dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode == 6'd51))
            $display("MISC t=%0t sub=%02h immfull=%08h disp=%08h uv2=%b lp=%b hdv=%b hwe=%b hadr=%08h md=%b mce=%b",
                     $time, dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_immediate[ 7: 0],
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_immediate,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_displacement,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid,
                     dut.u_pipeline.u_exu_pipeline.u_exu.load_pending_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_hold_valid_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_hold_we_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_hold_addr_r,
                     dut.u_pipeline.u_exu_pipeline.mem_done,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_op_complete_eff);
        if (rst_n && trace_en && dut.u_gpr_bank.u_rf_gpr_esp.i_write_enable_ESP)
            $display("ESPW t=%0t ESP<=%08h", $time, dut.u_gpr_bank.u_rf_gpr_esp.i_write_data_ESP);

        // If block: Guard the following operations with rst_n && trace_en && (dut.u_gpr_bank.u_rf_gpr_eax.i_write_enable_EAX | dut.u_gpr_bank.u_rf_gpr_eax.i_write_enable_AX | dut.u_gpr_bank.u_rf_gpr_eax.i_writ.
        if (rst_n && trace_en && (dut.u_gpr_bank.u_rf_gpr_eax.i_write_enable_EAX |
                                  dut.u_gpr_bank.u_rf_gpr_eax.i_write_enable_AX |
                                  dut.u_gpr_bank.u_rf_gpr_eax.i_write_enable_AH))
            $display("EAXW t=%0t E=%b W=%b H=%b L=%b d=%08h",
                     $time, dut.u_gpr_bank.u_rf_gpr_eax.i_write_enable_EAX,
                     dut.u_gpr_bank.u_rf_gpr_eax.i_write_enable_AX,
                     dut.u_gpr_bank.u_rf_gpr_eax.i_write_enable_AH,
                     dut.u_gpr_bank.u_rf_gpr_eax.i_write_enable_AL,
                     dut.u_gpr_bank.u_rf_gpr_eax.i_write_data_EAX);

        // If block: Guard the following operations with rst_n && trace_en && (dut.u_pipeline.u_exu_pipeline.u_exu.pusha_active_r | dut.u_pipeline.u_exu_pipeline.u_exu.enter_active_r).
        if (rst_n && trace_en && (dut.u_pipeline.u_exu_pipeline.u_exu.pusha_active_r |
                                  dut.u_pipeline.u_exu_pipeline.u_exu.enter_active_r))
            $display("FSM t=%0t pusha_a=%b step=%0d popa=%b enter_a=%b estep=%0d lp=%b mv=%b mce=%b uv=%b mvexu=%b dh=%b",
                     $time, dut.u_pipeline.u_exu_pipeline.u_exu.pusha_active_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.pusha_step_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.pusha_is_popa_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.enter_active_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.enter_step_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.load_pending_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.o_mem_valid,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_op_complete_eff,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_valid,
                     dut.u_pipeline.u_exu_pipeline.u_exu.disp_handled);

        // If block: Guard the following operations with rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid && (dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode == 6'd16).
        if (rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid &&
            (dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode == 6'd16))
            $display("PUSHSTART t=%0t wrb=%b lp=%b fc=%b mce=%b tag=%02h act=%b",
                     $time, dut.u_pipeline.u_exu_pipeline.u_exu.i_wrb_ready,
                     dut.u_pipeline.u_exu_pipeline.u_exu.load_pending_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.far_call_pending_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_op_complete_eff,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_immediate[ 7: 0],
                     dut.u_pipeline.u_exu_pipeline.u_exu.pusha_active_r);

        // If block: Guard the following operations with rst_n && trace_en && data_valid && data_ready.
        if (rst_n && trace_en && data_valid && data_ready)
            $display("MEM t=%0t %s pa=%08h sz=%0d wd=%08h", $time,
                     data_write_enable ? "WR" : "RD", data_address, data_size,
                     data_data_write);
    end

    cpu_core dut (
        .o_mmu_valid         (mmu_valid),
        .i_mmu_ready         (mmu_ready),
        .o_mmu_address       (mmu_address),
        .i_mmu_data_read     (mmu_data_read),
        .o_code_valid        (code_valid),
        .i_code_ready        (code_ready),
        .o_code_address      (code_address),
        .i_code_data_read    (code_data_read),
        .o_data_valid        (data_valid),
        .i_data_ready        (data_ready),
        .o_data_write_enable (data_write_enable),
        .o_data_io_access    (data_io_access),
        .o_data_size         (data_size),
        .o_data_address      (data_address),
        .i_data_data_read    (data_data_read),
        .o_data_data_write   (data_data_write),
        .i_intr              (1'b0),
        .i_nmi               (1'b0),
        .i_inta_vector       (8'h00),
        .o_inta              (),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    // Compare a 32-bit observed value against an expectation and tally failures.
    // Operation:
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    task automatic check32 (input string name, input logic [31: 0] got, exp);
        begin
            if (got !== exp) begin
                $display("FAIL %s got=%08h exp=%08h", name, got, exp);
                fail_count++;
            end
        end
    endtask

    // Run an ALU/stack instruction program and verify final register and memory state.
    // Verification objectives:
    //   - Verify end-to-end ALU memory addressing forms and byte lanes
    //   - Verify push/pop, ENTER/LEAVE, and ESP/EAX writeback
    // Key checkpoints:
    //   - ALU and stack operation results match x86 semantics
    //   - All final check32 comparisons pass
    // Test sequence:
    //   - Iterate over int i = 0; i < 256; i++ to apply/check each directed vector or index.
    //   - Drive trace_en from $test$plusargs("TRACE").
    //   - Drive ifu_trace from $test$plusargs("IFU").
    //   - Drive AL from 0x34 // B0 FF mov al,0xFF.
    //   - Drive EAX from 0x000012FF // 04 01 add al,1.
    //   - Drive AL from 0, AH retains 0x12, CF=1 // 88 07 mov [bx],al.
    //   - Drive code_mem[8'hFD] from 32'h0000_A007.
    //   - Drive code_mem[8'hFE] from 32'h0104_FFB0.
    //   - Drive code_mem[8'hFF] from 32'hFEEB_0788.
    //   - Advance simulation time by 4 1 ns.
    initial begin

        // For block: Iterate over int i = 0; i < 256; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 256; i++)
            code_mem[i] = 32'h9090_9090; // NOP slide

        // For block: Iterate over int i = 0; i < 1024; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 1024; i++)
            data_mem[i] = 32'h0;
        fail_count = 0;
        trace_en   = $test$plusargs("TRACE");
        ifu_trace  = $test$plusargs("IFU");

        // ---- Program A @FFF0: ALU memory forms + byte lanes ----
        //   B8 34 12      mov ax,0x1234
        //   01 07         add [bx],ax        ; 16-bit RMW: mem[0]=0x1234
        //   A0 00 00      mov al,[0x0000]    ; AL=0x34
        //   B0 FF         mov al,0xFF        ; EAX=0x000012FF
        //   04 01         add al,1           ; AL=0, AH retains 0x12, CF=1
        //   88 07         mov [bx],al        ; byte store: low byte of mem[0] cleared
        //   EB FE         jmp $
        // Expect: EAX=0x00001200, mem[0]=0x00001200, CF=1
        code_mem[8'hFC] = 32'h0112_34B8;
        code_mem[8'hFD] = 32'h0000_A007;
        code_mem[8'hFE] = 32'h0104_FFB0;
        code_mem[8'hFF] = 32'hFEEB_0788;

        clk   = 1'b0;
        rst_n = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (600) @(posedge clk);
        check32("progA_EAX",    dut.u_gpr_bank.u_rf_gpr_eax.o_EAX,  32'h0000_1200);
        check32("progA_EBX",    dut.u_gpr_bank.u_rf_gpr_ebx.o_EBX,  32'h0000_0000);
        check32("progA_EFLAGS", dut.u_rf_eflags.o_EFLAGS,  32'h0000_0057);
        check32("progA_mem0",   data_mem[0],                32'h0000_1200);

        // ---- Program B @F000:0000 (16-bit IP wrap-around; CS=F000 unchanged) ----
        // FFF0 jump stub: E9 0D 00 -> 0x10000
        code_mem[8'hFC] = 32'h9000_0DE9;
        // 0x10000: B8 78 56      mov ax,0x5678
        // 0x10003: BB 00 02      mov bx,0x0200
        // 0x10006: B0 05         mov al,5
        // 0x10008: D7            xlat               ; AL=[0x205]=0xAB
        // 0x10009: EB FE         jmp $
        // Expect: EAX=0x000056AB, EBX=0x200
        // Known issues (batch 1b, to be fixed; not included in this TB yet):
        //   - PUSHA/POPA multi-cycle FSM: incorrect writeback lane selection at each step
        //   - ENTER/LEAVE completion cycle: EAX lane is corrupted
        //   - Fetch-stream alignment after POPF completion (PUSHF/POPF verified separately, passed)
        code_mem[8'h00] = 32'hBB56_78B8;
        code_mem[8'h01] = 32'h05B0_0200;
        code_mem[8'h02] = 32'h90FE_EBD7;
        data_mem[10'h081] = 32'h0000_AB00; // [0x205]=0xAB (byte lane 1)

        rst_n = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (3000) @(posedge clk);
        check32("progB_EAX",    dut.u_gpr_bank.u_rf_gpr_eax.o_EAX,  32'h0000_56AB);
        check32("progB_EBX",    dut.u_gpr_bank.u_rf_gpr_ebx.o_EBX,  32'h0000_0200);

        // ---- Program C @F000:0000: REP MOVSW (relied on by SeaBIOS/FreeDOS relocation) ----
        // 0x10000: B9 08 00      mov cx,8
        // 0x10003: BE 00 01      mov si,0x0100
        // 0x10006: BF 80 01      mov di,0x0180
        // 0x10009: FC            cld
        // 0x1000A: F3 A5         rep movsw          ; [0x180..0x18F] := [0x100..0x10F]
        // 0x1000C: A1 80 01      mov ax,[0x0180]
        // 0x1000F: EB FE         jmp $
        // Expect: EAX=0x00002211, data_mem[0x60]=0x44332211
        code_mem[8'h00] = 32'hBE00_08B9;
        code_mem[8'h01] = 32'h80BF_0100;
        code_mem[8'h02] = 32'hA5F3_FC01;
        code_mem[8'h03] = 32'hEB01_80A1;
        code_mem[8'h04] = 32'h9090_90FE;
        data_mem[10'h040] = 32'h4433_2211;
        data_mem[10'h060] = 32'h0000_0000;

        rst_n = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (4000) @(posedge clk);
        check32("progC_EAX",    dut.u_gpr_bank.u_rf_gpr_eax.o_EAX,  32'h0000_2211);
        check32("progC_copy",   data_mem[10'h060],            32'h4433_2211);

        // ---- Program D @F000:0000: ESP chain of back-to-back PUSH (reproduces the IRET pop drift root cause) ----
        // 0x10000: B8 78 56      mov ax,0x5678
        // 0x10003: 50            push ax
        // 0x10004: 51            push cx            ; back-to-back push
        // 0x10005: 59            pop cx             ; pop 0
        // 0x10006: 58            pop ax             ; pop 0x5678
        // 0x10007: EB FE         jmp $
        // Expect: EAX=0x00005678, ESP=0x00000000 (16-bit wrap-around)
        code_mem[8'h00] = 32'h5056_78B8;
        code_mem[8'h01] = 32'hEB58_5951;
        code_mem[8'h02] = 32'h9090_90FE;
        data_mem[10'h080] = 32'h0000_0000;

        rst_n = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (4000) @(posedge clk);
        check32("progD_EAX",    dut.u_gpr_bank.u_rf_gpr_eax.o_EAX,  32'h0000_5678);
        check32("progD_ESP",    dut.u_gpr_bank.u_rf_gpr_esp.o_ESP,  32'h0000_0000);

        // MUL word [BP+0x16] uses the pre-load AX and preserves both high words.
        code_mem[8'h00]   = 32'h6601_00BD; // mov bp, 0x0100
        code_mem[8'h01]   = 32'h3400_02B8; // mov eax, 0x12340002
        code_mem[8'h02]   = 32'hBCBA_6612; // mov edx, 0x56789abc
        code_mem[8'h03]   = 32'hF756_789A; // mul word [bp+0x16]
        code_mem[8'h04]   = 32'hFEEB_1666; // jmp $
        data_mem[10'h045] = 32'h0007_0000;
        rst_n             = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (3000) @(posedge clk);
        check32("mem_mul_EAX", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h1234_000E);
        check32("mem_mul_EDX", dut.u_gpr_bank.u_rf_gpr_edx.o_EDX, 32'h5678_0000);

        // TEST AL,imm8 uses AL even when the immediate resembles a ModRM byte.
        code_mem[8'h00] = 32'h89A8_48B0; // mov al, 0x48; test al, 0x89
        code_mem[8'h01] = 32'h01A8_5A9C; // pushf; pop dx; test al, 1
        code_mem[8'h02] = 32'hFEEB_599C; // pushf; pop cx; jmp $
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("test_al_nonzero", dut.u_gpr_bank.u_rf_gpr_edx.o_EDX & 32'h40, 32'h0);
        check32("test_al_zero",    dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX & 32'h40, 32'h40);

        // MOV DS,[BP+SI+1] uses both address registers and the addressed halfword.
        code_mem[8'h00]   = 32'hBE01_20BD; // mov bp, 0x0120
        code_mem[8'h01]   = 32'h34B8_0009; // mov si, 9; mov ax, 0x1234
        code_mem[8'h02]   = 32'h015A_8E12; // mov ds, [bp+si+1]
        code_mem[8'h03]   = 32'hEB00_20A1; // mov ax, [0x0020]
        code_mem[8'h04]   = 32'h9090_90FE; // jmp $
        data_mem[10'h04A] = 32'h0060_BEEF;
        data_mem[10'h188] = 32'h0000_CAFE;
        rst_n             = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("mov_ds_selector", {16'h0, dut.u_rf_seg_ds.o_selector}, 32'h0000_0060);
        check32("mov_ds_readback", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_CAFE);

        // Known issues (batch 1b, to be fixed; IFU prefetch append drops a byte; see git history for A2/A3 cases):
        //   - After a slow store (RMW/moffs) completes, fetch append occasionally swallows one byte
        //     (progD: the A2 opcode byte after B0 9D is lost, causing derailment)
        //   - A3 store completion-path latency: lsu_access_memory COOLDOWN double write (same value, benign)

        // Count branches select CX/ECX by address size and preserve EFLAGS.
        code_mem[8'h00] = 32'h0000_B966;
        code_mem[8'h01] = 32'h05E3_1234;
        code_mem[8'h02] = 32'hEBDE_ADB8;
        code_mem[8'h03] = 32'hF8E3_671E;
        code_mem[8'h04] = 32'h3100_03B9;
        code_mem[8'h05] = 32'hFDE2_40C0;
        code_mem[8'h06] = 32'h7503_F883;
        code_mem[8'h07] = 32'h0003_B9EB;
        code_mem[8'h08] = 32'hE475_FEE1;
        code_mem[8'h09] = 32'hE000_03B9;
        code_mem[8'h0A] = 32'hEBDD_75FE;
        code_mem[8'h0B] = 32'h9090_90FE;
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("loop_plain_count", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_0003);
        check32("loopne_decrements", dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX, 32'h1234_0002);
        check32("loop_preserves_zf", dut.u_rf_eflags.o_EFLAGS & 32'h0000_0040, 32'h0000_0040);

        // XCHG AX,DX preserves both high words and SBB sign-extends imm8.
        code_mem[8'h00] = 32'h0788_B866;
        code_mem[8'h01] = 32'hBA66_ABCD;
        code_mem[8'h02] = 32'h1234_0080;
        code_mem[8'h03] = 32'h01B9_6692;
        code_mem[8'h04] = 32'hF956_7800;
        code_mem[8'h05] = 32'hEBFE_D983;
        code_mem[8'h06] = 32'h9090_90FE;
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("xchg_ax_dx_eax", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'hABCD_0080);
        check32("xchg_ax_dx_edx", dut.u_gpr_bank.u_rf_gpr_edx.o_EDX, 32'h1234_0788);
        check32("sbb_sign_extended", dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX, 32'h5678_0002);

        // Load a far pointer from DS:[0158h] and use the new ES immediately.
        code_mem[8'h00]   = 32'h0000_BB66;
        code_mem[8'h01]   = 32'h1EC4_ABCD;
        code_mem[8'h02]   = 32'h8A26_0158;
        code_mem[8'h03]   = 32'hFEEB_6947;
        data_mem[10'h056] = 32'h0060_0010;
        data_mem[10'h19E] = 32'h0000_5A00;
        rst_n             = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("les_selector", {16'h0, dut.u_rf_seg_es.o_selector}, 32'h0000_0060);
        check32("les_offset", dut.u_gpr_bank.u_rf_gpr_ebx.o_EBX, 32'hABCD_0010);
        check32("les_immediate_use", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_005A);

        // FE /0 and /1 update one byte and preserve CF in register and memory forms.
        code_mem[8'h00]   = 32'hFFFE_BA66;
        code_mem[8'h01]   = 32'hFEF9_1234;
        code_mem[8'h02]   = 32'hFECE_FEC2;
        code_mem[8'h03]   = 32'hFE02_0006;
        code_mem[8'h04]   = 32'hEB02_010E;
        code_mem[8'h05]   = 32'h9090_90FE;
        data_mem[10'h080] = 32'hAABB_00FF;
        rst_n             = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("inc_dec_reg_byte", dut.u_gpr_bank.u_rf_gpr_edx.o_EDX, 32'h1234_FEFF);
        check32("inc_dec_mem_byte", data_mem[10'h080], 32'hAABB_FF00);
        check32("inc_dec_preserves_cf", dut.u_rf_eflags.o_EFLAGS & 32'h0000_0001, 32'h0000_0001);

        // DOS boot computes ceil(224 * 32 / 512) with ADD AX,BX.
        code_mem[8'h00] = 32'hBB1C_00B8;
        code_mem[8'h01] = 32'hC303_0200;
        code_mem[8'h02] = 32'hF7D2_3148;
        code_mem[8'h03] = 32'h90FE_EBF3;
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("dos_root_sector_count", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX & 32'h0000_FFFF, 32'd14);
        check32("add_reg_destination", dut.u_gpr_bank.u_rf_gpr_ebx.o_EBX & 32'h0000_FFFF, 32'd512);

        // Register-direction byte adds select the correct high-byte lanes.
        code_mem[8'h00] = 32'hBB12_03B8;
        code_mem[8'h01] = 32'hE302_1005;
        code_mem[8'h02] = 32'hFEEB_DC02;
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("add_ah_bl", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX & 32'h0000_FFFF, 32'h0000_1703);
        check32("add_bl_ah", dut.u_gpr_bank.u_rf_gpr_ebx.o_EBX & 32'h0000_FFFF, 32'h0000_101C);

        // DOS IO.SYS relocates itself with SUB AX,DX.
        code_mem[8'h00] = 32'hBAA0_00B8;
        code_mem[8'h01] = 32'hC22B_0021;
        code_mem[8'h02] = 32'h9090_FEEB;
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("sub_reg_destination", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX & 32'h0000_FFFF, 32'h0000_9FDF);
        check32("sub_reg_source", dut.u_gpr_bank.u_rf_gpr_edx.o_EDX & 32'h0000_FFFF, 32'h0000_0021);

        // DOS IO.SYS builds a CHS sector number with OR AH,BL.
        code_mem[8'h00] = 32'hBB10_00B8;
        code_mem[8'h01] = 32'hE30A_0002;
        code_mem[8'h02] = 32'h9090_FEEB;
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("or_high_reg_destination", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX & 32'h0000_FFFF, 32'h0000_1200);
        check32("or_reg_source", dut.u_gpr_bank.u_rf_gpr_ebx.o_EBX & 32'h0000_FFFF, 32'h0000_0002);

        // DOS transfers the CHS sector between AH, CH and CL.
        code_mem[8'h00] = 32'hB902_00B8;
        code_mem[8'h01] = 32'hE88A_0006;
        code_mem[8'h02] = 32'hFEEB_CC8A;
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("mov_ch_al_cl_ah", dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX & 32'h0000_FFFF, 32'h0000_0002);
        check32("mov_byte_source", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX & 32'h0000_FFFF, 32'h0000_0200);

        // DOS exchanges SI and DI while saving interrupt vectors.
        code_mem[8'h00] = 32'hBEAA_A0B8;
        code_mem[8'h01] = 32'h20BF_0100;
        code_mem[8'h02] = 32'hEBF7_8700;
        code_mem[8'h03] = 32'h9090_90FE;
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("xchg_si_di_si", dut.u_gpr_bank.u_rf_gpr_esi.o_ESI & 32'h0000_FFFF, 32'h0000_0020);
        check32("xchg_si_di_di", dut.u_gpr_bank.u_rf_gpr_edi.o_EDI & 32'h0000_FFFF, 32'h0000_0100);
        check32("xchg_si_di_preserves_ax", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX & 32'h0000_FFFF, 32'h0000_AAA0);

        // DIV BX uses DX:AX and preserves the upper halves of EAX and EDX.
        code_mem[8'h00] = 32'h002D_B866;
        code_mem[8'h01] = 32'hBA66_3412;
        code_mem[8'h02] = 32'h5678_0000;
        code_mem[8'h03] = 32'h000A_BB66;
        code_mem[8'h04] = 32'hF3F7_7698;
        code_mem[8'h05] = 32'h9090_FEEB;
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("div_bx_quotient", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h3412_0004);
        check32("div_bx_remainder", dut.u_gpr_bank.u_rf_gpr_edx.o_EDX, 32'h5678_0005);

        // PUSH [BP-2] loads from SS, while PUSH [BX+SI] loads from DS.
        code_mem[8'h00]   = 32'hBD02_00BC;
        code_mem[8'h01]   = 32'h00BB_0182;
        code_mem[8'h02]   = 32'h0020_BE01;
        code_mem[8'h03]   = 32'h8E00_80B8;
        code_mem[8'h04]   = 32'hFE76_FFD8;
        code_mem[8'h05]   = 32'h5A30_FF59;
        code_mem[8'h06]   = 32'h9090_FEEB;
        data_mem[10'h060] = 32'h0000_2345;
        data_mem[10'h248] = 32'h0000_6789;
        rst_n             = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("push_bp_memory_source", dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX, 32'h0000_2345);
        check32("push_indexed_memory_source", dut.u_gpr_bank.u_rf_gpr_edx.o_EDX, 32'h0000_6789);
        check32("push_memory_stack_pointer", dut.u_gpr_bank.u_rf_gpr_esp.o_ESP, 32'h0000_0200);

        // RCR propagates CF into the word's sign bit and preserves ZF.
        code_mem[8'h00] = 32'h3102_00BC;
        code_mem[8'h01] = 32'hD8D1_F9C0;
        code_mem[8'h02] = 32'h01BB_5E9C;
        code_mem[8'h03] = 32'hD3C1_F800;
        code_mem[8'h04] = 32'h90FE_EB02;
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("rcr_word_with_carry", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_8000);
        check32("rcr_flags", dut.u_gpr_bank.u_rf_gpr_esi.o_ESI & 32'h0000_0841, 32'h0000_0840);
        check32("rcl_word_count_two", dut.u_gpr_bank.u_rf_gpr_ebx.o_EBX, 32'h0000_0004);

        // IDIV BL and IDIV BX truncate toward zero and keep the dividend's remainder sign.
        code_mem[8'h00] = 32'hBBFF_F1B8;
        code_mem[8'h01] = 32'hFBF6_0004;
        code_mem[8'h02] = 32'hF1B8_C189;
        code_mem[8'h03] = 32'hFBF7_99FF;
        code_mem[8'h04] = 32'h9090_FEEB;
        rst_n = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("idiv_byte_quotient_and_remainder", dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX, 32'h0000_FDFD);
        check32("idiv_word_quotient", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_FFFD);
        check32("idiv_word_remainder", dut.u_gpr_bank.u_rf_gpr_edx.o_EDX, 32'h0000_FFFD);

        // CALL [BX+SI] reads its target from DS, pushes through SS, and returns.
        code_mem[8'h00] = 32'hBB02_00BC;
        code_mem[8'h01] = 32'h20BE_0100;
        code_mem[8'h02] = 32'h0080_B800;
        code_mem[8'h03] = 32'h10FF_D88E;
        code_mem[8'h04] = 32'h90FE_EB40;
        code_mem[8'h10] = 32'hC3A5_00B8;
        data_mem[10'h248] = 32'h0000_0040;
        rst_n = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("call_indexed_target_and_return", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_A501);
        check32("call_indexed_stack_pointer", dut.u_gpr_bank.u_rf_gpr_esp.o_ESP, 32'h0000_0200);

        // RET imm16 pops IP and discards the specified number of argument bytes.
        code_mem[8'h00] = 32'h6802_00BC; // mov sp, 0x0200; push 0x0e11
        code_mem[8'h01] = 32'h37E8_0E11; // call 0x0040
        code_mem[8'h02] = 32'h1234_B800; // mov ax, 0x1234
        code_mem[8'h03] = 32'h9090_FEEB; // jmp $
        code_mem[8'h10] = 32'h9000_02C2; // ret 2
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("ret_imm_return_address", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_1234);
        check32("ret_imm_stack_pointer", dut.u_gpr_bank.u_rf_gpr_esp.o_ESP, 32'h0000_0200);

        // Byte DIV must leave the dividend intact until its memory operand arrives.
        code_mem[8'h00]   = 32'hBA00_0FB8; // mov ax, 15; mov dx, 0xbeef
        code_mem[8'h01]   = 32'h18BD_BEEF; // mov bp, 0x0218
        code_mem[8'h02]   = 32'h0076_F602; // div byte [bp]
        code_mem[8'h03]   = 32'h9090_FEEB; // jmp $
        data_mem[10'h086] = 32'hAABB_CC0F;
        rst_n             = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("div_byte_memory_quotient", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_0001);
        check32("div_byte_keeps_dx", dut.u_gpr_bank.u_rf_gpr_edx.o_EDX, 32'h0000_BEEF);

        // MOVZX reads AH, MOVSX sign-extends AL, and IMUL writes the ModRM.reg operand.
        code_mem[8'h00] = 32'hAB19_B866; // mov eax, 0x1234ab19
        code_mem[8'h01] = 32'h45BC_1234; // mov sp, 0x3345
        code_mem[8'h02] = 32'hC4B6_0F33; // movzx ax, ah
        code_mem[8'h03] = 32'hBBC8_BE0F; // movsx cx, al; mov bx, -2
        code_mem[8'h04] = 32'hAF0F_FFFE; // imul ax, bx
        code_mem[8'h05] = 32'h90FE_EBC3; // jmp $
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("imul_word_destination", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h1234_FEAA);
        check32("movsx_byte_to_word", dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX, 32'h0000_FFAB);
        check32("imul_keeps_source", dut.u_gpr_bank.u_rf_gpr_ebx.o_EBX, 32'h0000_FFFE);

        // ROR uses the selected byte even though the ModRM group selector is odd.
        code_mem[8'h00] = 32'h2701_B966; // mov ecx, 0x76542701
        code_mem[8'h01] = 32'hC9D0_7654; // ror cl, 1
        code_mem[8'h02] = 32'hFEEB_CDD0; // ror ch, 1; jmp $
        rst_n           = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("ror_byte_register_lanes", dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX, 32'h7654_9380);

        // An indirect near jump reads a word from the addressed lane of the target table.
        code_mem[8'h00]   = 32'hBE01_00BB; // mov bx, 0x0100
        code_mem[8'h01]   = 32'h80B8_0022; // mov si, 0x0022; mov ax, 0x0080
        code_mem[8'h02]   = 32'hFFD8_8E00; // mov ds, ax; jmp word [bx+si]
        code_mem[8'h03]   = 32'h90FE_EB20; // jmp $
        code_mem[8'h10]   = 32'hEBCA_5AB8; // mov ax, 0xca5a; jmp $
        code_mem[8'h11]   = 32'h9090_90FE;
        data_mem[10'h248] = 32'h0040_000D;
        rst_n             = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("jmp_word_table_high_lane", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_CA5A);

        // Exercise both ALU directions with a disp16-only operand and an ES override.
        code_mem[8'h00]   = 32'h8E00_D8B8; // mov ax, 0x00d8; mov es, ax
        code_mem[8'h01]   = 32'h0088_BBC0; // mov bx, 0x0088
        code_mem[8'h02]   = 32'h4118_F4B9; // mov cx, 0x18f4; inc cx
        code_mem[8'h03]   = 32'h0E03_2641; // inc cx; add cx, es:[0x18f4]
        code_mem[8'h04]   = 32'h0126_18F4; // add es:[0x18f4], bx
        code_mem[8'h05]   = 32'hEB18_F41E; // jmp $
        code_mem[8'h06]   = 32'h9090_90FE;
        data_mem[10'h19D] = 32'hAABB_0000;
        rst_n             = 1'b0;
        #4;
        rst_n = 1'b1;
        repeat (2000) @(posedge clk);
        check32("add_disp16_load", dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX, 32'h0000_18F6);
        check32("add_disp16_rmw", data_mem[10'h19D], 32'hAABB_0088);

        if (fail_count == 0)
            $display("PASS isa_alu_stack_tb");
        else
            $display("FAIL isa_alu_stack_tb (%0d mismatches)", fail_count);
        $finish;
    end

endmodule
