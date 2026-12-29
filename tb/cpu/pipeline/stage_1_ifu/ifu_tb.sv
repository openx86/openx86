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
//  File       : ifu_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for ifu that verifies instruction prefetch through
//  a mock MMU/code bus, FIFO refill and pop behavior, EIP reload, fault
//  capture and 16-bit EIP wrap, reporting PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  Directed testbench for ifu fetch/FIFO/reload/fault paths
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify IFU instruction prefetch through a mock MMU/code bus
//    - Verify FIFO refill/pop, EIP reload, fault capture, and 16-bit EIP wrap-around
//  Test Flow:
//    1. Drive clock/reset and trigger prefetch via do_reload
//    2. Validate the fetch window via wait_instruction_valid and check_window
//    3. Apply EIP reload, fault, and wrap-around scenarios and compare item by item
//  Key Checkpoints:
//    - Fetch window bytes match memory contents
//    - Fault capture and EIP wrap-around behave correctly
// ============================================================================

`timescale 1ns/1ps

module ifu_tb;

    logic                clk;
    logic                rst_n;

    logic                o_code_valid;
    logic                i_code_ready;
    logic [31: 0]        o_code_address;
    logic [31: 0]        i_code_data_read;

    logic                o_mmu_req_valid;
    logic [31: 0]        o_mmu_effective_address;
    logic                i_mmu_req_ready;
    logic [31: 0]        i_mmu_physical_address;
    logic                i_mmu_segment_fault;
    logic                i_mmu_page_fault;
    logic                i_mmu_fault_present;
    logic [31: 0]        i_mmu_fault_linear_address;

    logic                i_protected_mode;
    logic [ 5: 0][63: 0] i_segment_descriptor;

    logic                i_start;
    logic [31: 0]        i_initial_eip;
    logic                i_reload_eip;
    logic [31: 0]        i_reload_eip_value;

    logic [15: 0][ 7: 0] o_instruction;
    logic                o_instruction_valid;
    logic                o_segment_fault;
    logic                o_page_fault;
    logic [31: 0]        o_fault_linear_address;
    logic [ 5: 0]        o_fifo_count;
    logic [31: 0]        o_eip;
    logic                i_dec_ready;
    logic                i_dec_fire;
    logic [ 3: 0]        i_dec_consume_bytes;
    logic                i_dec_error;
    logic                i_stall;

    logic                inject_page_fault;
    logic                inject_segment_fault;

    // Verification function function: perform a verification helper operation.
    // Operation:
    //   - Drive f_mem_byte from addr[7: 0] ^ 8'h3C.
    function automatic logic [7: 0] f_mem_byte(input logic [31: 0] addr);
        f_mem_byte = addr[7: 0] ^ 8'h3C;
    endfunction

    assign i_code_data_read = {f_mem_byte(o_code_address + 32'd3),
                               f_mem_byte(o_code_address + 32'd2),
                               f_mem_byte(o_code_address + 32'd1),
                               f_mem_byte(o_code_address)};
    assign i_mmu_req_ready           = 1'b1;
    assign i_mmu_physical_address    = o_mmu_effective_address;
    assign i_mmu_segment_fault       = inject_segment_fault & o_mmu_req_valid;
    assign i_mmu_page_fault          = inject_page_fault & o_mmu_req_valid;
    assign i_mmu_fault_present       = inject_segment_fault | inject_page_fault;
    assign i_mmu_fault_linear_address = 32'h1234_5678;

    ifu u_dut (
        .o_code_valid               (o_code_valid),
        .i_code_ready               (i_code_ready),
        .o_code_address             (o_code_address),
        .i_code_data_read           (i_code_data_read),
        .o_mmu_req_valid            (o_mmu_req_valid),
        .o_mmu_effective_address    (o_mmu_effective_address),
        .i_mmu_req_ready            (i_mmu_req_ready),
        .i_mmu_physical_address     (i_mmu_physical_address),
        .i_mmu_segment_fault        (i_mmu_segment_fault),
        .i_mmu_page_fault           (i_mmu_page_fault),
        .i_mmu_fault_present        (i_mmu_fault_present),
        .i_mmu_fault_linear_address (i_mmu_fault_linear_address),
        .i_protected_mode           (i_protected_mode),
        .i_segment_descriptor       (i_segment_descriptor),
        .i_start                    (i_start),
        .i_initial_eip              (i_initial_eip),
        .i_reload_eip               (i_reload_eip),
        .i_reload_eip_value         (i_reload_eip_value),
        .o_instruction              (o_instruction),
        .o_instruction_valid        (o_instruction_valid),
        .o_segment_fault            (o_segment_fault),
        .o_page_fault               (o_page_fault),
        .o_fault_linear_address     (o_fault_linear_address),
        .o_fifo_count               (o_fifo_count),
        .o_eip                      (o_eip),
        .i_dec_ready                (i_dec_ready),
        .i_dec_fire                 (i_dec_fire),
        .i_dec_consume_bytes        (i_dec_consume_bytes),
        .i_dec_error                (i_dec_error),
        .i_stall                    (i_stall),
        .clk                        (clk),
        .rst_n                      (rst_n)
    );

    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // Report a labeled failure and stop the simulation when a condition is false.
    // Operation:
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    task automatic check_cond(input logic cond, input string msg);
        if (!cond) begin
            $display("FAIL ifu_tb: %s", msg);
            $finish(1);
        end
    endtask

    // Wait for a valid instruction window within the given cycle bound.
    // Operation:
    //   - Loop while !o_instruction_valid && cnt < max_cycles holds, stepping through the operation until completion.
    //   - Advance simulation time by 1 1 ns.
    //   - Drive cnt from cnt + 1.
    task automatic wait_instruction_valid(input int max_cycles);
        int cnt;
        cnt = 0;
        while (!o_instruction_valid && cnt < max_cycles) begin
            @(posedge clk);
            #1;
            cnt = cnt + 1;
        end
        check_cond(o_instruction_valid, "timeout waiting for o_instruction_valid");
    endtask

    // Drive a one-cycle EIP reload pulse.
    // Operation:
    //   - Advance to the next falling edge of the clock.
    task automatic do_reload(input logic [31: 0] new_eip);
        @(negedge clk);
        i_reload_eip       = 1'b1;
        i_reload_eip_value = new_eip;
        @(negedge clk);
        i_reload_eip       = 1'b0;
    endtask

    // Compare a range of fetched instruction bytes against the local memory model.
    // Operation:
    //   - Iterate over int i = 0; i < count; i++ to apply/check each directed vector or index.
    //   - Drive a from base_eip + 32'(i).
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    task automatic check_window(input logic [31: 0] base_eip, input int first, input int count);
        for (int i = 0; i < count; i++) begin
            logic [31: 0] a;
            a = base_eip + 32'(i);
            if (o_instruction[first + i] !== f_mem_byte(a)) begin
                $display("FAIL ifu_tb: window[%0d] exp=%02h got=%02h",
                         first + i, f_mem_byte(a), o_instruction[first + i]);
                $finish(1);
            end
        end
    endtask

    // Main stimulus: sequential fetch, reload, fault injection, and window checks.
    // Verification objectives:
    //   - Verify IFU instruction prefetch through a mock MMU/code bus
    //   - Verify FIFO refill/pop, EIP reload, fault capture, and 16-bit EIP wrap-around
    // Key checkpoints:
    //   - Fetch window bytes match memory contents
    //   - Fault capture and EIP wrap-around behave correctly
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, i_code_ready, i_protected_mode to their programmed values.
    //   - Drive i_segment_descriptor from '0.
    //   - Drive i_initial_eip from 32'h0.
    //   - Drive i_reload_eip_value from 32'h0.
    //   - Drive i_dec_consume_bytes from 4'h0.
    //   - Drive the stimulus/control signals i_dec_error, i_stall, inject_page_fault, inject_segment_fault to their programmed values.
    //   - Wait for 3 posedge clk events before proceeding.
    //   - Advance simulation time by 1 1 ns.
    //   - Drive i_initial_eip from 32'h0000_1000.
    //   - Invoke wait_instruction_valid to wait for a valid instruction window within the given cycle bound.
    initial begin
        clk                     = 1'b0;
        rst_n                   = 1'b0;
        i_code_ready            = 1'b1;
        i_protected_mode        = 1'b0;
        i_segment_descriptor    = '0;
        i_start                 = 1'b0;
        i_initial_eip           = 32'h0;
        i_reload_eip            = 1'b0;
        i_reload_eip_value      = 32'h0;
        i_dec_ready             = 1'b1;
        i_dec_fire              = 1'b0;
        i_dec_consume_bytes     = 4'h0;
        i_dec_error             = 1'b0;
        i_stall                 = 1'b0;
        inject_page_fault       = 1'b0;
        inject_segment_fault    = 1'b0;

        repeat (3) @(posedge clk);
        #1;
        rst_n = 1'b1;

        // Start fetching at EIP 0x1000.
        @(negedge clk);
        i_start       = 1'b1;
        i_initial_eip = 32'h0000_1000;
        wait_instruction_valid(100);
        check_cond(o_eip == 32'h0000_1000, "initial EIP mismatch");
        check_cond(o_fifo_count >= 6'd15, "fifo count below 15 after first fetch");
        check_window(32'h0000_1000, 0, 16);

        // Consume 3 bytes: EIP advances and the window shifts, then refills.
        @(negedge clk);
        i_dec_fire          = 1'b1;
        i_dec_consume_bytes = 4'd3;
        @(negedge clk);
        i_dec_fire          = 1'b0;
        check_cond(o_eip == 32'h0000_1003, "EIP did not advance by consume bytes");
        check_cond(o_fifo_count == 6'd13, "fifo count did not drop by consume bytes");
        check_window(32'h0000_1003, 0, 13);

        // Wait for the automatic append refill and verify contiguous stream.
        begin
            int cnt;
            cnt = 0;

            // While block: Repeat the loop body while (o_fifo_count < 6'd29) && (cnt < 100) holds, advancing state each iteration until it fails.
            while ((o_fifo_count < 6'd29) && (cnt < 100)) begin
                @(posedge clk);
                #1;
                cnt = cnt + 1;
            end
            check_cond(o_fifo_count >= 6'd29, "fifo did not refill after pop");
        end
        check_window(32'h0000_1003, 0, 16);

        // Consume 13 bytes: the appended burst becomes visible in the window.
        @(negedge clk);
        i_dec_fire          = 1'b1;
        i_dec_consume_bytes = 4'd13;
        @(negedge clk);
        i_dec_fire          = 1'b0;
        check_cond(o_eip == 32'h0000_1010, "EIP mismatch after second consume");
        check_cond(o_fifo_count == 6'd16, "fifo count mismatch after second consume");
        check_window(32'h0000_1010, 0, 16);

        // Reload EIP clears the FIFO and restarts fetch at the new address.
        do_reload(32'h0000_2000);
        #1;
        check_cond(o_eip == 32'h0000_2000, "reload EIP mismatch");
        check_cond(o_fifo_count == 6'd0, "fifo not cleared by reload");
        wait_instruction_valid(100);
        check_window(32'h0000_2000, 0, 16);

        // Page fault capture on MMU request.
        inject_page_fault = 1'b1;
        do_reload(32'h0000_3000);
        repeat (6) @(posedge clk);
        #1;
        check_cond(o_page_fault == 1'b1, "page fault not reported");
        check_cond(o_segment_fault == 1'b0, "unexpected segment fault");
        check_cond(o_fault_linear_address == 32'h1234_5678, "fault linear address mismatch");
        check_cond(o_instruction_valid == 1'b0, "instruction valid during fault");

        // Reload clears the fault and segment faults are reported separately.
        inject_page_fault    = 1'b0;
        inject_segment_fault = 1'b1;
        do_reload(32'h0000_4000);
        repeat (6) @(posedge clk);
        #1;
        check_cond(o_segment_fault == 1'b1, "segment fault not reported");
        check_cond(o_page_fault == 1'b0, "unexpected page fault");
        inject_segment_fault = 1'b0;
        do_reload(32'h0000_4000);
        #1;
        check_cond(o_segment_fault == 1'b0, "segment fault not cleared by reload");
        check_cond(o_page_fault == 1'b0, "page fault not cleared by reload");
        wait_instruction_valid(100);
        check_window(32'h0000_4000, 0, 16);

        // 16-bit code segment: EIP wraps within the 64K segment on consume.
        i_protected_mode = 1'b0;
        do_reload(32'h0000_FFFC);
        wait_instruction_valid(100);
        check_window(32'h0000_FFFC, 0, 4);
        @(negedge clk);
        i_dec_fire          = 1'b1;
        i_dec_consume_bytes = 4'd4;
        @(negedge clk);
        i_dec_fire          = 1'b0;
        check_cond(o_eip == 32'h0000_0000, "16-bit EIP wrap failed");

        $display("ifu_tb PASS");
        $finish;
    end

endmodule
