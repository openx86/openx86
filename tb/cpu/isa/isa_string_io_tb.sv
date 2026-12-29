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
//  File       : isa_string_io_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 13:02:32 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: End-to-end ISA test for the string family through.
// ----------------------------------------------------------------------------
//  Description:
//  End-to-end ISA test for the string family through
//                cpu_core: REP STOS/LODS/SCAS/CMPS + INS/OUTS port
//                streaming (REP INSW is the FreeDOS INT13 read path)
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify end-to-end string instructions and I/O accesses
//    - Verify 16-bit effective address wrap-around, REP prefixes, and direction flag
//  Test Flow:
//    1. Load and run programs via run_prog
//    2. Trace CAPT/UOPX/MEM/SUOP/SFSM events
//    3. Compare results via check32 and check address wrap-around
//  Key Checkpoints:
//    - 16-bit effective addresses wrap correctly
//    - All string operation results match expectations
// ============================================================================

`timescale 1ns/1ns

module isa_string_io_tb;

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
    // IO model: 0x1F0 reads return a sequential word stream (INSW); writes are logged (OUTS byte by byte)
    logic [15: 0] io_rd_fifo [ 0: 15];
    logic [ 7: 0] io_wr_log  [ 0: 15];
    int           io_rd_ptr;
    int           io_wr_cnt;
    bit           trace_en;

    int           fail_count;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    // CAPT: raw beat capture at the IFU code port.
    // Sensitivity: posedge clk.
    // Operation:
    //   - Emit a diagnostic/progress message (CAPT t=%0t wi=%0d pa=%08h ca=%08h rd=%08h cm0=%08h).
    always @(posedge clk) begin

        // If block: Guard the following operations with rst_n && trace_en && dut.u_pipeline.u_ifu.fetch_active_r && dut.u_pipeline.u_ifu.fetch_code_phase && dut.u_pipeline.u_if.
        if (rst_n && trace_en && dut.u_pipeline.u_ifu.fetch_active_r &&
            dut.u_pipeline.u_ifu.fetch_code_phase &&
            dut.u_pipeline.u_ifu.i_code_ready)
            $display("CAPT t=%0t wi=%0d pa=%08h ca=%08h rd=%08h cm0=%08h",
                     $time, dut.u_pipeline.u_ifu.fetch_word_idx_r,
                     dut.u_pipeline.u_ifu.o_code_address,
                     dut.u_pipeline.u_ifu.i_code_data_read,
                     code_address, code_mem[0]);
    end

    // ALL uops (+TRACE): opcode/tttn/disp/zf pipeline view.
    // Sensitivity: posedge clk.
    // Operation:
    //   - Emit a diagnostic/progress message (UOPX t=%0t op=%0d tttn=%0d hi=%b disp=%08h imm=%08h cf=%b zf=%b sf=%b ).
    always @(posedge clk) begin

        // If block: Guard the following operations with rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid && ~dut.u_pipeline.u_exu_pipeline.u_exu.load_pending_r.
        if (rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid &&
            ~dut.u_pipeline.u_exu_pipeline.u_exu.load_pending_r)
            $display("UOPX t=%0t op=%0d tttn=%0d hi=%b disp=%08h imm=%08h cf=%b zf=%b sf=%b of=%b wip=%b ipd=%08h",
                     $time,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_tttn,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_rm_high,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_displacement,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_immediate,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_cf,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_zf,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_sf,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_of,
                     dut.u_pipeline.u_exu_pipeline.u_exu.disp_out.write_ip,
                     dut.u_pipeline.u_exu_pipeline.u_exu.disp_out.ip_data);
    end

    // MEM: data bus activity (+TRACE).
    // Sensitivity: posedge clk.
    // Operation:
    //   - Emit a diagnostic/progress message (MEM t=%0t %s io=%b pa=%08h sz=%0d wd=%08h op=%0d hd=%b ad=%08h dsp=%08).
    always @(posedge clk) begin

        // If block: Guard the following operations with rst_n && trace_en && data_valid && data_ready.
        if (rst_n && trace_en && data_valid && data_ready)
            $display("MEM t=%0t %s io=%b pa=%08h sz=%0d wd=%08h op=%0d hd=%b ad=%08h dsp=%08h",
                     $time,
                     data_write_enable ? "WR" : "RD", data_io_access,
                     data_address, data_size, data_data_write,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_has_disp,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_agu_base,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_displacement);
    end

    // FLGW: EFLAGS RF write monitor (+TRACE).
    // Sensitivity: posedge clk.
    // Operation:
    //   - Emit a diagnostic/progress message (FLGW t=%0t rf<=%08h en_exu=%b en_wbu=%b).
    always @(posedge clk) begin
        if (rst_n && trace_en && dut.u_rf_eflags.i_write_enable)
            $display("FLGW t=%0t rf<=%08h en_exu=%b en_wbu=%b",
                     $time, dut.u_rf_eflags.i_write_data,
                     dut.u_pipeline.u_exu_pipeline.u_exu.o_wrb_flags_enable,
                     dut.u_pipeline.o_wrb_FLAGS_write_enable);
    end

    // ALUDBG: cmp/alu internals on issue (+TRACE).
    // Sensitivity: posedge clk.
    // Operation:
    //   - Emit a diagnostic/progress message (ALUDBG t=%0t a=%08h b=%08h res=%08h azf=%b acf=%b asf=%b aof=%b rmh=%b).
    always @(posedge clk) begin

        // If block: Guard the following operations with rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid && (dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode == 6'd26).
        if (rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid &&
            (dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode == 6'd26))
            $display("ALUDBG t=%0t a=%08h b=%08h res=%08h azf=%b acf=%b asf=%b aof=%b rmh=%b regh=%b s1=%0d imm=%08h fd=%08h nzf=%b s1d=%08h eax=%08h",
                     $time,
                     dut.u_pipeline.u_exu_pipeline.u_exu.alu_a,
                     dut.u_pipeline.u_exu_pipeline.u_exu.alu_b,
                     dut.u_pipeline.u_exu_pipeline.u_exu.alu_res,
                     dut.u_pipeline.u_exu_pipeline.u_exu.alu_zf,
                     dut.u_pipeline.u_exu_pipeline.u_exu.alu_cf,
                     dut.u_pipeline.u_exu_pipeline.u_exu.alu_sf,
                     dut.u_pipeline.u_exu_pipeline.u_exu.alu_of,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_rm_high,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_reg_high,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_src1_reg,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_immediate,
                     dut.u_pipeline.u_exu_pipeline.u_exu.flags_data,
                     dut.u_pipeline.u_exu_pipeline.u_exu.new_zf,
                     dut.u_pipeline.u_exu_pipeline.u_exu.src1_data,
                     dut.u_gpr_bank.u_rf_gpr_eax.o_EAX);
    end

    // IFU fetch probes (+TRACE): fetch issue / fifo push.
    // Sensitivity: posedge clk.
    // Operation:
    //   - Emit a diagnostic/progress message (FISS t=%0t eip=%04h cnt=%0d next=%04h).
    //   - Emit a diagnostic/progress message (FPUSH t=%0t skip=%0d pb=%0d d0=%02h d1=%02h d2=%02h d3=%02h d4=%02h d5).
    always @(posedge clk) begin
        if (rst_n && trace_en && dut.u_pipeline.u_ifu.fetch_request)
            $display("FISS t=%0t eip=%04h cnt=%0d next=%04h",
                     $time, dut.u_pipeline.u_ifu.eip_r[15: 0],
                     dut.u_pipeline.u_ifu.fifo_count,
                     dut.u_pipeline.u_ifu.fetch_eip_next[15: 0]);
        if (rst_n && trace_en && dut.u_pipeline.u_ifu.fetch_instruction_ready_r)
            $display("FPUSH t=%0t skip=%0d pb=%0d d0=%02h d1=%02h d2=%02h d3=%02h d4=%02h d5=%02h",
                     $time, dut.u_pipeline.u_ifu.fetch_skip_r,
                     dut.u_pipeline.u_ifu.fetch_push_bytes_r,
                     dut.u_pipeline.u_ifu.fetch_instruction[0],
                     dut.u_pipeline.u_ifu.fetch_instruction[1],
                     dut.u_pipeline.u_ifu.fetch_instruction[2],
                     dut.u_pipeline.u_ifu.fetch_instruction[3],
                     dut.u_pipeline.u_ifu.fetch_instruction[4],
                     dut.u_pipeline.u_ifu.fetch_instruction[5]);
    end

    // STRING FSM per-cycle probes (+TRACE): kind/phase/pointer/count and issue handshake.
    // Sensitivity: posedge clk.
    // Operation:
    //   - Emit a diagnostic/progress message (SFSM t=%0t kind=%0d ph=%b si=%08h di=%08h cx=%0d lp=%b mv=%b hwe=%b hi).
    //   - Emit a diagnostic/progress message (SUOP t=%0t kind=%0d rep=%b repne=%b sz=%0d s1=%0d s2=%0d d=%0d imm=%08).
    always @(posedge clk) begin
        if (rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.movs_active_r)
            $display("SFSM t=%0t kind=%0d ph=%b si=%08h di=%08h cx=%0d lp=%b mv=%b hwe=%b hio=%b ha=%08h done=%b uv=%b mce=%b",
                     $time, dut.u_pipeline.u_exu_pipeline.u_exu.movs_kind_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.movs_store_phase_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.movs_si_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.movs_di_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.movs_cx_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.load_pending_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.o_mem_valid,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_hold_we_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_hold_io_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_hold_addr_r,
                     dut.u_pipeline.u_exu_pipeline.mem_done,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_op_complete_eff);

        // If block: Guard the following operations with rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid && (dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode == 6'd49).
        if (rst_n && trace_en && dut.u_pipeline.u_exu_pipeline.u_exu.i_uop_valid &&
            (dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_opcode == 6'd49))
            $display("SUOP t=%0t kind=%0d rep=%b repne=%b sz=%0d s1=%0d s2=%0d d=%0d imm=%08h mv=%b lp=%b mce=%b wrb=%b dh=%b ecx=%0d esi=%08h s3=%0d eip=%04h",
                     $time, dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_immediate[ 4: 2],
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_rep,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_repne,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_mem_size,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_src1_reg,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_src2_reg,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_dest_reg,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_uop.uop_immediate,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_valid,
                     dut.u_pipeline.u_exu_pipeline.u_exu.load_pending_r,
                     dut.u_pipeline.u_exu_pipeline.u_exu.mem_op_complete_eff,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_wrb_ready,
                     dut.u_pipeline.u_exu_pipeline.u_exu.disp_handled,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_gpr_ecx,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_gpr_esi,
                     dut.u_pipeline.u_exu_pipeline.u_exu.src3_data,
                     dut.u_pipeline.u_exu_pipeline.u_exu.i_eip);
    end

    assign mmu_ready      = 1'b1;
    assign mmu_data_read  = 32'h0;
    assign code_ready     = code_valid;
    assign code_data_read = code_mem[code_address[ 9: 2]];
    assign data_ready     = data_valid;

    // Data memory: writes merged by size+lane, reads return the naturally lane-aligned dword.
    // Sensitivity: posedge clk.
    // Operation:
    //   - When rst_n && data_valid && data_ready && data_write_enable && ~data_io_access, execute the guarded control/verification logic.
    always_ff @(posedge clk) begin
        if (rst_n && data_valid && data_ready && data_write_enable &&
            ~data_io_access) begin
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

    // IO: reads return a sequential word stream (low 16-bit payload, BIU convention); writes are logged byte by byte
    logic [15: 0] io_rd_word;
    assign io_rd_word = (io_rd_ptr < 16) ? io_rd_fifo[io_rd_ptr] : 16'h0;

    // Concurrent sequential logic driving io_rd_ptr, io_wr_cnt for the verification environment.
    // Sensitivity: posedge clk.
    // Operation:
    //   - Evaluate rst_n && data_valid && data_ready && data_io_access and drive the corresponding conditional behavior.
    //   - Drive io_wr_cnt from io_wr_cnt + 1.
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            io_rd_ptr <= 0;
            io_wr_cnt <= 0;
        end else if (data_valid && data_ready && data_io_access) begin
            if (~data_write_enable) begin
                io_rd_ptr <= io_rd_ptr + 1;
            end else if (io_wr_cnt < 16) begin
                io_wr_log[io_wr_cnt] <= data_data_write[ 7: 0];
                io_wr_cnt            <= io_wr_cnt + 1;
            end
        end
    end
    logic [63: 0] data_read_window;
    bit           check_wrapped_address;
    assign data_read_window = {data_mem[data_address[11: 2] + 10'd1], data_mem[data_address[11: 2]]};
    assign data_data_read   = data_io_access ? {16'h0, io_rd_word} :
                            (data_size == 2'b01 && data_address[ 1: 0] == 2'b11) ?
                            {16'h0, data_mem[data_address[11: 2] + 10'd1][ 7: 0],
                             data_mem[data_address[11: 2]][31: 24]} :
                            (data_size == 2'b10 && data_address[ 1: 0] != 2'b00) ?
                            32'(data_read_window >> {data_address[ 1: 0], 3'b000}) :
                            data_mem[data_address[11: 2]];

    // Concurrent sequential monitor updating verification state and checking for protocol/data violations.
    // Sensitivity: posedge clk.
    // Operation:
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL 16-bit effective address did not wrap: %08h).
    always @(posedge clk) begin

        // If block: Validate rst_n && check_wrapped_address && data_valid && data_address !== 32'h0000_0010; abort or report an error when the condition is violated.
        if (rst_n && check_wrapped_address && data_valid && data_address !== 32'h0000_0010)
            $fatal(1, "FAIL 16-bit effective address did not wrap: %08h", data_address);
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

    // Reset and run the loaded program for a fixed number of cycles.
    // Operation:
    //   - Assert active-low reset (rst_n = 0) and set all stimulus/control signals to their inactive defaults.
    //   - Advance simulation time by 4 1 ns.
    //   - Wait for 8000 posedge clk events before proceeding.
    task automatic run_prog ();
        begin
            rst_n = 1'b0;
            #4;
            rst_n = 1'b1;
            repeat (8000) @(posedge clk);
        end
    endtask

    // Main stimulus: load string and I/O programs and verify results, wrapping, and port traffic.
    // Verification objectives:
    //   - Verify end-to-end string instructions and I/O accesses
    //   - Verify 16-bit effective address wrap-around, REP prefixes, and direction flag
    // Key checkpoints:
    //   - 16-bit effective addresses wrap correctly
    //   - All string operation results match expectations
    // Test sequence:
    //   - Iterate over int i = 0; i < 256; i++ to apply/check each directed vector or index.
    //   - Iterate over int i = 0; i < 16; i++ to apply/check each directed vector or index.
    //   - Drive io_wr_log[i] from 8'h0.
    //   - Drive trace_en from $test$plusargs("TRACE").
    //   - Drive code_mem[8'h01] from 32'h04B9_0200.
    //   - Drive code_mem[8'h02] from 32'hAAF3_FC00.
    //   - Drive code_mem[8'h03] from 32'hEB02_00A1.
    //   - Drive code_mem[8'h04] from 32'h9090_90FE.
    //   - Invoke run_prog to reset and run the loaded program for a fixed number of cycles.
    //   - Invoke check32 to compare a 32-bit observed value against an expectation and tally failures.
    initial begin

        // For block: Iterate over int i = 0; i < 256; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 256; i++)
            code_mem[i] = 32'h9090_9090; // NOP slide

        // For block: Iterate over int i = 0; i < 1024; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 1024; i++)
            data_mem[i] = 32'h0;

        // For block: Iterate over int i = 0; i < 16; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 16; i++) begin
            io_rd_fifo[i] = 16'h0;
            io_wr_log[i]  = 8'h0;
        end
        fail_count = 0;
        trace_en   = $test$plusargs("TRACE");
        // FFF0 jump stub: E9 0D 00 -> 0x10000 (16-bit IP wraps to 0x0000)
        code_mem[8'hFC] = 32'h9000_0DE9;

        // ---- Program E: REP STOSB (multi-element fill, pointer advances step by step) ----
        //   B8 AA BB      mov ax,0xBBAA
        //   BF 00 02      mov di,0x0200
        //   B9 04 00      mov cx,4
        //   FC            cld
        //   F3 AA         rep stosb      ; [0x200..0x203]=0xAA
        //   A1 00 02      mov ax,[0x0200]
        //   EB FE         jmp $
        code_mem[8'h00] = 32'hBFBB_AAB8;
        code_mem[8'h01] = 32'h04B9_0200;
        code_mem[8'h02] = 32'hAAF3_FC00;
        code_mem[8'h03] = 32'hEB02_00A1;
        code_mem[8'h04] = 32'h9090_90FE;
        run_prog();
        check32("stosb_AX",   dut.u_gpr_bank.u_rf_gpr_eax.o_EAX,  32'h0000_AAAA);
        check32("stosb_mem",  data_mem[10'h080],            32'hAAAA_AAAA);
        check32("stosb_DI",   dut.u_gpr_bank.u_rf_gpr_edi.o_EDI,  32'h0000_0204);
        check32("stosb_CX",   dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX,  32'h0000_0000);

        // ---- Program F: REP LODSB (multi-element load, AL=last element) ----
        //   BE 00 02      mov si,0x0200
        //   B9 05 00      mov cx,5
        //   FC            cld
        //   F3 AC         rep lodsb      ; AL=[0x204]=0xEE
        //   EB FE         jmp $
        code_mem[8'h00] = 32'hB902_00BE;
        code_mem[8'h01] = 32'hF3FC_0005;
        code_mem[8'h02] = 32'h90FE_EBAC;
        data_mem[10'h080] = 32'hDDCC_BBAA;
        data_mem[10'h081] = 32'h0000_00EE;
        run_prog();
        check32("lodsb_AX",   dut.u_gpr_bank.u_rf_gpr_eax.o_EAX,  32'h0000_00EE);
        check32("lodsb_SI",   dut.u_gpr_bank.u_rf_gpr_esi.o_ESI,  32'h0000_0205);
        check32("lodsb_CX",   dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX,  32'h0000_0000);

        // ---- Program G: REPNE SCASB (stop on match, DI advances past the matched element) ----
        //   region [0x200]=AA BB CC 30 EE; target AL=0x30 (index 3)
        //   B8 30 CC      mov ax,0xCC30
        //   BF 00 02      mov di,0x0200
        //   B9 08 00      mov cx,8
        //   FC            cld
        //   F2 AE         repne scasb    ; match at 0x203 -> DI=0x204, CX=4
        //   EB FE         jmp $
        code_mem[8'h00] = 32'hBFCC_30B8;
        code_mem[8'h01] = 32'h08B9_0200;
        code_mem[8'h02] = 32'hAEF2_FC00;
        code_mem[8'h03] = 32'h9090_FEEB;
        data_mem[10'h080] = 32'h30CC_BBAA;
        data_mem[10'h081] = 32'h0000_00EE;
        run_prog();
        check32("scasb_DI",   dut.u_gpr_bank.u_rf_gpr_edi.o_EDI,  32'h0000_0204);
        check32("scasb_CX",   dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX,  32'h0000_0004);
        check32("scasb_ZF",   dut.u_rf_eflags.o_EFLAGS & 32'h40, 32'h40);

        // ---- Program H: REP INSW (FreeDOS INT13 sector-read path) ----
        //   BA F0 01      mov dx,0x01F0
        //   BF 00 02      mov di,0x0200
        //   B9 04 00      mov cx,4
        //   FC            cld
        //   F3 6D         rep insw       ; 4 words: [0x200..0x207]
        //   A1 00 02      mov ax,[0x0200]
        //   EB FE         jmp $
        code_mem[8'h00] = 32'hBF01_F0BA;
        code_mem[8'h01] = 32'h04B9_0200;
        code_mem[8'h02] = 32'h6DF3_FC00;
        code_mem[8'h03] = 32'hEB02_00A1;
        code_mem[8'h04] = 32'h9090_90FE;
        io_rd_fifo[0]   = 16'h1122;
        io_rd_fifo[1]   = 16'h3344;
        io_rd_fifo[2]   = 16'h5566;
        io_rd_fifo[3]   = 16'h7788;
        run_prog();
        check32("insw_AX",    dut.u_gpr_bank.u_rf_gpr_eax.o_EAX,  32'h0000_1122);
        check32("insw_mem0",  data_mem[10'h080],            32'h3344_1122);
        check32("insw_mem1",  data_mem[10'h081],            32'h7788_5566);
        check32("insw_DI",    dut.u_gpr_bank.u_rf_gpr_edi.o_EDI,  32'h0000_0208);
        check32("insw_CX",    dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX,  32'h0000_0000);

        // ---- Program I: REP OUTSB (byte-by-byte port writes, data from [DS:SI]) ----
        //   BE 00 02      mov si,0x0200      ; bytes 11 22
        //   BA F0 01      mov dx,0x01F0
        //   B9 02 00      mov cx,2
        //   FC            cld
        //   F3 6E         rep outsb      ; port writes 0x11, 0x22
        //   EB FE         jmp $
        code_mem[8'h00] = 32'hBA02_00BE;
        code_mem[8'h01] = 32'h02B9_01F0;
        code_mem[8'h02] = 32'h6EF3_FC00;
        code_mem[8'h03] = 32'h9090_FEEB;
        data_mem[10'h080] = 32'h4433_2211;
        run_prog();
        check32("outsb_cnt",  io_wr_cnt[31: 0],           32'h0000_0002);
        check32("outsb_b0",   {24'h0, io_wr_log[0]},      32'h0000_0011);
        check32("outsb_b1",   {24'h0, io_wr_log[1]},      32'h0000_0022);
        check32("outsb_SI",   dut.u_gpr_bank.u_rf_gpr_esi.o_ESI,  32'h0000_0202);

        // ---- Program J: REPE CMPSW (stop on mismatch, ZF=0) ----
        //   [0x200]=1111 2222 3333 4444 vs [0x220]=1111 2222 9999 4444
        //   BE 00 02      mov si,0x0200
        //   BF 20 02      mov di,0x0220
        //   B9 04 00      mov cx,4
        //   FC            cld
        //   F3 A7         repe cmpsw     ; mismatch at 3rd word -> CX=1
        //   EB FE         jmp $
        code_mem[8'h00] = 32'hBF02_00BE;
        code_mem[8'h01] = 32'h04B9_0220;
        code_mem[8'h02] = 32'hA7F3_FC00;
        code_mem[8'h03] = 32'h9090_FEEB;
        data_mem[10'h080] = 32'h2222_1111;
        data_mem[10'h081] = 32'h4444_3333;
        data_mem[10'h088] = 32'h2222_1111;
        data_mem[10'h089] = 32'h4444_9999;
        run_prog();
        check32("cmpsw_CX",   dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX,  32'h0000_0001);
        check32("cmpsw_SI",   dut.u_gpr_bank.u_rf_gpr_esi.o_ESI,  32'h0000_0206);
        check32("cmpsw_DI",   dut.u_gpr_bank.u_rf_gpr_edi.o_EDI,  32'h0000_0226);
        check32("cmpsw_ZF",   dut.u_rf_eflags.o_EFLAGS & 32'h40, 32'h0000_0000);

        // ---- Program K: single STOSW (no REP: pointer advances by 2, word-lane placement) ----
        //   B8 EE FF      mov ax,0xFFEE
        //   BF 00 02      mov di,0x0200
        //   FC            cld
        //   AB            stosw          ; [0x200] high halfword = 0xFFEE
        //   EB FE         jmp $
        code_mem[8'h00] = 32'hBFFF_EEB8;
        code_mem[8'h01] = 32'hABFC_0200;
        code_mem[8'h02] = 32'h9090_FEEB;
        run_prog();
        // check only the low word (high word is residue from a previous program); store lands in the low halfword of [0x200]
        check32("stosw_mem",  data_mem[10'h080] & 32'h0000_FFFF, 32'h0000_FFEE);
        check32("stosw_DI",   dut.u_gpr_bank.u_rf_gpr_edi.o_EDI,  32'h0000_0202);

        // ---- Program L: 66-prefix imm32 length + E9 rel16 target (relied on by SeaBIOS C code) ----
        //   66 B8 78 56 34 12   mov eax,0x12345678 (66 prefix imm32, 6 bytes total)
        //   E9 03 00            jmp +3 (rel16 -> 0x000C)
        //   90 90 90            (skipped trap region)
        //   EB FE               jmp $
        code_mem[8'h00] = 32'h5678_B866;
        code_mem[8'h01] = 32'h03E9_1234;
        code_mem[8'h02] = 32'h9090_9000;
        code_mem[8'h03] = 32'h9090_FEEB;
        run_prog();
        check32("imm32_EAX",  dut.u_gpr_bank.u_rf_gpr_eax.o_EAX,  32'h1234_5678);
        check32("e9rel16_EIP", 32'(dut.u_pipeline.u_ifu.o_eip[15: 0]), 32'h0000_000C);

        // ---- Program M: 66 68 imm32 (PUSH imm32, relied on by SeaBIOS C prologues) ----
        //   66 68 78 56 34 12   push 0x12345678 (ESP-4, lands [SS:SP]=0x12345678)
        //   EB FE               jmp $
        code_mem[8'h00] = 32'h5678_6866;
        code_mem[8'h01] = 32'hFEEB_1234;
        run_prog();
        check32("push32_ESP",  dut.u_gpr_bank.u_rf_gpr_esp.o_ESP & 32'h0000_FFFF, 32'h0000_FFFC);
        check32("push32_mem",  data_mem[10'h3FF],          32'h1234_5678);

        // ---- Program N: A3/66 A3 acc-store (mov [disp32], eAX) ----
        //   66 B8 2E E8 0F 00   mov eax,0x000FE82E
        //   A3 58 00 00 00      mov [0x00000058],eax (address=disp32, independent of EAX!)
        //   EB FE               jmp $
        code_mem[8'h00] = 32'hE82E_B866;
        code_mem[8'h01] = 32'hA366_000F;
        code_mem[8'h02] = 32'h0000_0058;
        code_mem[8'h03] = 32'h9090_FEEB;
        data_mem[10'h016] = 32'hA5A5_5A5A; // [0x58] prefilled to observe overwrite
        run_prog();
        check32("accstore_mem", data_mem[10'h016], 32'h000F_E82E);

        // ---- Program O: 66 A1 disp16 (real-mode 66-prefix moffs, displacement follows address size) ----
        //   66 A1 58 00   mov eax,[0x0058] (dword load, 16-bit displacement, 4 bytes total)
        //   EB FE         jmp $
        // Before the fix: disp incorrectly followed operand size (66 -> 32-bit) and consumed disp32 -> derailment
        code_mem[8'h00] = 32'h0058_A166;
        code_mem[8'h01] = 32'h9090_FEEB;
        data_mem[10'h016] = 32'h1234_5678; // [0x58] dword
        run_prog();
        check32("moffs66_EAX", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX,  32'h1234_5678);

        // ---- Program P: 0F 84 Jcc rel16 (relied on by INT13 stub AH=02 dispatch) ----
        //   B4 02        mov ah,2
        //   80 FC 02     cmp ah,2        → ZF=1
        //   0F 84 08 00  je +8           -> should branch to target
        //   B0 01        mov al,1        (not-taken path)
        //   EB FE        jmp $
        //   target(0x13): B0 02  mov al,2
        //   EB FE        jmp $
        code_mem[8'h00] = 32'hFC80_02B4;
        code_mem[8'h01] = 32'h0884_0F02;
        code_mem[8'h02] = 32'hEB01_B000;
        code_mem[8'h03] = 32'h9090_90FE;
        code_mem[8'h04] = 32'hB090_9090;
        code_mem[8'h05] = 32'h90FE_EB02;
        run_prog();
        check32("jcc16_AL", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX & 32'h0000_00FF, 32'h0000_0002);

        // ---- Program Q: replica of read_one -- IN loop + CLC + RET + JC ----
        //   BB 00 02     mov bx,0x200
        //   B9 03 00     mov cx,3
        //   E8 0C 00     call 0x15 (sub)
        //   72 06        jc fail(0x11)   ; if CLC took effect, no branch -> AL=0x4B
        //   B0 4B        mov al,0x4B
        //   EB FE        jmp $
        //   90 90
        //   fail(0x11): B0 01  mov al,1 ; EB FE
        //   sub(0x15):  ED           in ax,dx
        //               83 C3 02     add bx,2
        //               49           dec cx
        //               75 F9        jnz sub
        //               F8           clc
        //               C3           ret
        code_mem[8'h00] = 32'hB902_00BB;
        code_mem[8'h01] = 32'h0CE8_0003;
        code_mem[8'h02] = 32'hB006_7200;
        code_mem[8'h03] = 32'h90FE_EB4B;
        code_mem[8'h04] = 32'h9001_B090;
        code_mem[8'h05] = 32'hC383_ED90;
        code_mem[8'h06] = 32'hF975_4902;
        code_mem[8'h07] = 32'h9090_C3F8;
        run_prog();
        check32("clc_ret_jc_AL", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX & 32'h0000_00FF, 32'h0000_004B);

        // ---- Program R: 36 8A 47 01 + 36 8A 67 01 (SS-prefix byte load [bx+disp8],
        // LBA byte-extraction pattern of the INT13 stub). ModRM 0x47 reg=000 -> AL (low lane),
        // ModRM 0x67 reg=100 -> AH (high lane, reg_high writeback path) -- two lanes back-to-back
        // Verify that an AH write does not clobber AL. SS base=0 (real mode) -> linear 0x201.
        //   BB 00 02     mov bx,0x200
        //   36 8A 47 01  mov al, ss:[bx+1]   ; AL=mem[0x201]=0x22
        //   36 8A 67 01  mov ah, ss:[bx+1]   ; AH=0x22 (must not clobber AL)
        //   EB FE        jmp $
        code_mem[8'h00] = 32'h8A02_00BB;
        code_mem[8'h01] = 32'h678A_0147;
        code_mem[8'h02] = 32'h90FE_EB01;
        code_mem[8'h03] = 32'h9090_90FE;
        data_mem[10'h080] = 32'h4433_2211; // [0x200]=11 [0x201]=22
        run_prog();
        check32("ss_byte_load_AL_AH", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_2222);

        // FAT12 entries can straddle dwords. The cache assembles such reads into [15:0].
        code_mem[8'h00] = 32'hAD02_03BE; // mov si, 0x0203; lodsw
        code_mem[8'h01] = 32'h9090_FEEB; // jmp $
        data_mem[10'h080] = 32'h34AA_BBCC;
        data_mem[10'h081] = 32'hDDEE_FF12;
        run_prog();
        check32("lodsw_spanning_eax", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_1234);
        check32("lodsw_spanning_esi", dut.u_gpr_bank.u_rf_gpr_esi.o_ESI, 32'h0000_0205);

        // JMP FAR [BP+0x5A] must transfer to the packed 16-bit CS:IP pointer.
        code_mem[8'h00] = 32'hFF01_00BD; // mov bp, 0x0100
        code_mem[8'h01] = 32'h9090_5A6E; // jmp far [bp+0x5a]
        code_mem[8'h90] = 32'hEBFA_CEB8; // 0060:0040 mov ax, 0xface
        code_mem[8'h91] = 32'h9090_90FE; // jmp $
        data_mem[10'h056] = 32'h0040_FFFF;
        data_mem[10'h057] = 32'hFFFF_0060;
        run_prog();
        check32("jmp_far_cs", {16'h0, dut.u_rf_seg_cs.o_selector}, 32'h0000_0060);
        check32("jmp_far_eax", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_FACE);

        // RETF 4 pops IP then CS from SS:SP before releasing four argument bytes.
        code_mem[8'h00] = 32'h6A02_00BC; // mov sp, 0x0200
        code_mem[8'h01] = 32'hCA40_6A60; // push 0x0060; push 0x0040; retf
        code_mem[8'h02] = 32'hFEEB_0004; // retf immediate; jmp $
        run_prog();
        check32("ret_far_cs", {16'h0, dut.u_rf_seg_cs.o_selector}, 32'h0000_0060);
        check32("ret_far_eax", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_FACE);
        check32("ret_far_esp", dut.u_gpr_bank.u_rf_gpr_esp.o_ESP, 32'h0000_0204);

        // DF and IF must survive writeback. REP MOVSW runs backwards after STD.
        code_mem[8'h00] = 32'hBF02_04BE;
        code_mem[8'h01] = 32'h02B9_0306;
        code_mem[8'h02] = 32'hF3FD_FB00;
        code_mem[8'h03] = 32'hFC5A_9CA5;
        code_mem[8'h04] = 32'hEB5B_9CFA;
        code_mem[8'h05] = 32'h9090_90FE;
        data_mem[10'h080] = 32'h3344_0000;
        data_mem[10'h081] = 32'h0000_1122;
        data_mem[10'h0C1] = 32'h0000_0000;
        run_prog();
        check32("rep_movsw_backwards", data_mem[10'h0C1], 32'h1122_3344);
        check32("std_sti_flags", dut.u_gpr_bank.u_rf_gpr_edx.o_EDX & 32'h600, 32'h600);
        check32("cld_cli_flags", dut.u_gpr_bank.u_rf_gpr_ebx.o_EBX & 32'h600, 32'h000);

        // An address-size-16 load ignores high ESI and wraps the resulting offset.
        code_mem[8'h00]       = 32'hFFF0_BE66;
        code_mem[8'h01]       = 32'h448A_2222;
        code_mem[8'h02]       = 32'h90FE_EB20;
        data_mem[10'h004]       = 32'h0000_005A;
        check_wrapped_address = 1'b1;
        run_prog();
        check_wrapped_address = 1'b0;
        check32("addr16_load", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_005A);

        // MOV BH,[SI] followed by INC SI has no SIB byte in 16-bit addressing.
        code_mem[8'h00] = 32'hBB01_01BE;
        code_mem[8'h01] = 32'h3C8A_0033;
        code_mem[8'h02] = 32'h90FE_EB46;
        data_mem[10'h040] = 32'h0000_FB00;
        data_mem[10'h080] = 32'h00FD_0000;
        run_prog();
        check32("addr16_si_unscaled", dut.u_gpr_bank.u_rf_gpr_ebx.o_EBX, 32'h0000_FB33);
        check32("addr16_si_advance", dut.u_gpr_bank.u_rf_gpr_esi.o_ESI, 32'h0000_0102);

        // Operand-size override does not select ECX for REP in address-size-16 mode.
        code_mem[8'h00] = 32'h0000_B966;
        code_mem[8'h01] = 32'h00BE_5678;
        code_mem[8'h02] = 32'h0300_BF02;
        code_mem[8'h03] = 32'hEBA5_66F3;
        code_mem[8'h04] = 32'h9090_90FE;
        run_prog();
        check32("movsd_uses_cx", dut.u_gpr_bank.u_rf_gpr_ecx.o_ECX, 32'h5678_0000);
        check32("movsd_zero_count_edi", dut.u_gpr_bank.u_rf_gpr_edi.o_EDI, 32'h0000_0300);

        // A byte copy after REP MOVSW must execute even when the word count is zero.
        code_mem[8'h00] = 32'hBF0200BE;
        code_mem[8'h01] = 32'h01B90300;
        code_mem[8'h02] = 32'hF3E9D100;
        code_mem[8'h03] = 32'hA40173A5;
        code_mem[8'h04] = 32'hEBBEEFB8;
        code_mem[8'h05] = 32'h909090FE;
        data_mem[10'h080] = 32'hDDCC_BBAA;
        data_mem[10'h0C0] = 32'h0000_0000;
        run_prog();
        check32("rep_word_tail_1_ax", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_BEEF);
        check32("rep_word_tail_1_data", data_mem[10'h0C0], 32'h000000AA);
        code_mem[8'h00] = 32'hBF0200BE;
        code_mem[8'h01] = 32'h03B90300;
        code_mem[8'h02] = 32'hF3E9D100;
        code_mem[8'h03] = 32'hA40173A5;
        code_mem[8'h04] = 32'hEBBEEFB8;
        code_mem[8'h05] = 32'h909090FE;
        data_mem[10'h080] = 32'hDDCC_BBAA;
        data_mem[10'h0C0] = 32'h0000_0000;
        run_prog();
        check32("rep_word_tail_3_ax", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_BEEF);
        check32("rep_word_tail_3_data", data_mem[10'h0C0], 32'h00CCBBAA);
        code_mem[8'h00] = 32'hBF0200BE;
        code_mem[8'h01] = 32'h04B90300;
        code_mem[8'h02] = 32'hF3E9D100;
        code_mem[8'h03] = 32'hA40173A5;
        code_mem[8'h04] = 32'hEBBEEFB8;
        code_mem[8'h05] = 32'h909090FE;
        data_mem[10'h080] = 32'hDDCC_BBAA;
        data_mem[10'h0C0] = 32'h0000_0000;
        run_prog();
        check32("rep_word_tail_4_ax", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_BEEF);
        check32("rep_word_tail_4_data", data_mem[10'h0C0], 32'hDDCCBBAA);

        // Far CALL reads the pointer through DS and pushes CS:IP through SS.
        code_mem[8'h00] = 32'h8E00_20B8;
        code_mem[8'h01] = 32'h8EC0_31D8;
        code_mem[8'h02] = 32'h0300_BCD0;
        code_mem[8'h03] = 32'hBE01_00BD;
        code_mem[8'h04] = 32'hFF3E_0010;
        code_mem[8'h05] = 32'hC389_015A;
        code_mem[8'h06] = 32'h6000_689A;
        code_mem[8'h07] = 32'h90FE_EB00;
        code_mem[8'h98] = 32'hCBCA_FEB8;
        code_mem[8'h9A] = 32'hCBBE_EFB8;
        data_mem[10'h0C4] = 32'h6000_60AA;
        data_mem[10'h0C5] = 32'h0000_0000;
        run_prog();
        check32("far_call_indirect_result", dut.u_gpr_bank.u_rf_gpr_ebx.o_EBX, 32'h0000_CAFE);
        check32("far_call_direct_result", dut.u_gpr_bank.u_rf_gpr_eax.o_EAX, 32'h0000_BEEF);
        check32("far_call_saved_return", data_mem[10'h0BF], 32'hF000_001D);
        check32("far_call_stack_restored", dut.u_gpr_bank.u_rf_gpr_esp.o_ESP, 32'h0000_0300);

        if (fail_count == 0)
            $display("PASS isa_string_io_tb");
        else
            $display("FAIL isa_string_io_tb (%0d mismatches)", fail_count);
        $finish;
    end

endmodule
