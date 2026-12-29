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
//  File       : eiu_exception_interrupt_unit_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-24 05:23:19 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: Smoke test for exception/interrupt delivery unit.
// ----------------------------------------------------------------------------
//  Description:
//  Smoke test for exception/interrupt delivery unit
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify acceptance timing of external interrupts by the exception/interrupt delivery unit
//    - Verify pipeline flush, vector, and IF clearing on interrupt delivery
//  Test Flow:
//    1. After reset wait for the EIP reload window
//    2. Inject an external interrupt and observe the delivery process
//    3. Check flush signal, vector, new EIP, and clear_if
//  Key Checkpoints:
//    - No interrupt is accepted incorrectly during EIP reload
//    - Interrupt delivery produces the correct vector and processor state
// ============================================================================

`timescale 1ns/1ns

module eiu_exception_interrupt_unit_tb;

    logic clk;
    logic rst_n;
    logic         flush_pipeline;
    logic         clear_if;
    logic         new_eip_valid;
    logic [31: 0] new_eip;
    logic [ 7: 0] vector;
    logic         error_code_valid;
    logic [31: 0] error_code;
    logic         ferr_n;
    logic         idu_busy;
    logic         mem_valid;
    logic         mem_ready;
    logic         mem_write_enable;
    logic [31: 0] mem_address;
    logic [31: 0] mem_write_data;
    logic [31: 0] mem_rdata;

    logic [31: 0] mem [ 0: 16383];
    logic         mem_ready_r;
    logic         external_intr;
    logic         reload_in_flight;
    logic         inta_req;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    assign mem_rdata = mem[mem_address[15: 2]];

    // Concurrent sequential logic driving mem_ready_r for the verification environment.
    // Sensitivity: posedge clk or negedge rst_n.
    // Operation:
    //   - Evaluate ~rst_n and drive the corresponding conditional behavior.
    //   - Evaluate mem_valid & mem_ready_r & mem_write_enable and drive the corresponding conditional behavior.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            mem_ready_r <= 1'b0;
        end else begin
            mem_ready_r <= mem_valid;
            if (mem_valid & mem_ready_r & mem_write_enable) begin
                mem[mem_address[15: 2]] <= mem_write_data;
            end
        end
    end

    assign mem_ready = mem_ready_r;

    // Verify external interrupts are gated during EIP reload and accepted afterwards.
    // Verification objectives:
    //   - Verify acceptance timing of external interrupts by the exception/interrupt delivery unit
    //   - Verify pipeline flush, vector, and IF clearing on interrupt delivery
    // Key checkpoints:
    //   - No interrupt is accepted incorrectly during EIP reload
    //   - Interrupt delivery produces the correct vector and processor state
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, external_intr, reload_in_flight to their programmed values.
    //   - Drive mem[12'h040] from 32'h0010_2000.
    //   - Drive mem[12'h041] from 32'hABCD_8E00.
    //   - Release active-low reset (rst_n = 1) so the DUT can begin normal operation.
    //   - Repeat the following operation 4 times.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL external interrupt accepted during EIP reload).
    //   - Repeat the following operation 64 times.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL external interrupt delivery flush=%b vector=%h).
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL external interrupt delivery timed out).
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL interrupt handler EIP=%h clear_if=%b).
    initial begin
        clk              = 1'b0;
        rst_n            = 1'b0;
        external_intr    = 1'b1;
        reload_in_flight = 1'b1;
        mem[14'h0040]    = 32'h0010_2000;
        mem[14'h0041]    = 32'hABCD_8E00;
        #4 rst_n = 1'b1;

        repeat (4) begin
            @(negedge clk);
            if (flush_pipeline || inta_req)
                $fatal(1, "FAIL external interrupt accepted during EIP reload");
        end
        reload_in_flight = 1'b0;
        repeat (64) begin
            @(negedge clk);
            if (inta_req) begin
                if (!flush_pipeline || vector !== 8'h20)
                    $fatal(1, "FAIL external interrupt delivery flush=%b vector=%h", flush_pipeline, vector);
                external_intr = 1'b0;
            end
            if (new_eip_valid)
                break;
        end
        if (!new_eip_valid)
            $fatal(1, "FAIL external interrupt delivery timed out");
        else if (new_eip !== 32'hABCD_2000 || !clear_if)
            $fatal(1, "FAIL interrupt handler EIP=%h clear_if=%b", new_eip, clear_if);
        else if (mem[14'h23FD] !== 32'h0000_0200 ||
                 mem[14'h23FE] !== 32'h0000_0008 ||
                 mem[14'h23FF] !== 32'h0000_0202)
            $fatal(1, "FAIL interrupt frame EIP=%h CS=%h EFLAGS=%h",
                   mem[14'h23FD], mem[14'h23FE], mem[14'h23FF]);
        else begin
            $display("PASS eiu_exception_interrupt_unit_tb");
            $finish;
        end
    end

    eiu_exception_interrupt_unit dut (
        .i_exception_valid     (1'b0),
        .i_exception_vector    (8'h0),
        .i_has_error_code      (1'b0),
        .i_error_code          (32'h0),
        .i_external_intr       (external_intr),
        .i_reload_in_flight    (reload_in_flight),
        .i_nmi                 (1'b0),
        .i_if_flag             (1'b1),
        .i_software_int_valid  (1'b0),
        .i_software_int_vector (8'h0),
        .i_software_int_eip    (32'h0),
        .i_iret_valid          (1'b0),
        .i_idtr_base           (32'h0000_0000),
        .i_idtr_limit          (16'h0FFF),
        .i_protected_mode      (1'b1),
        .i_ss_base             (32'h0),
        .i_current_eip         (32'h0000_0100),
        .i_external_eip        (32'h0000_0200),
        .i_current_cs_selector (16'h0008),
        .i_current_ss_selector (16'h0010),
        .i_current_eflags      (32'h0000_0202),
        .i_current_esp         (32'h0000_9000),
        .i_cpl                 (2'b0),
        .i_tss_base            (32'h0),
        .i_inta_vector_valid   (1'b1),
        .i_inta_vector         (8'h20),
        .o_flush_pipeline      (flush_pipeline),
        .o_clear_if            (clear_if),
        .o_new_eip_valid       (new_eip_valid),
        .o_new_eip             (new_eip),
        .o_new_cs_valid        (),
        .o_new_cs_selector     (),
        .o_esp_write_enable    (),
        .o_esp_write_data      (),
        .o_eflags_write_enable (),
        .o_eflags_write_data   (),
        .o_vector              (vector),
        .o_error_code_valid    (error_code_valid),
        .o_error_code          (error_code),
        .o_inta_req            (inta_req),
        .o_idu_busy            (idu_busy),
        .o_mem_valid           (mem_valid),
        .i_mem_ready           (mem_ready),
        .o_mem_write_enable    (mem_write_enable),
        .o_mem_size            (),
        .o_mem_address         (mem_address),
        .o_mem_write_data      (mem_write_data),
        .i_mem_rdata           (mem_rdata),
        .o_ferr_n              (ferr_n),
        .i_fpu_exception       (1'b0),
        .clk                   (clk),
        .rst_n                 (rst_n)
    );

endmodule
