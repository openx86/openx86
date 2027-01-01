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
//  File       : eiu_interrupt_delivery_unit_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-23 06:30:58 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: INT delivery test with mock IDT gate in memory.
// ----------------------------------------------------------------------------
//  Description:
//  INT delivery test with mock IDT gate in memory
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify INT delivery: IDT gate fetch, stack pushes, and CS/EIP loading
//    - Verify IRET return for same-privilege and stack-switch push scenarios
//  Test Flow:
//    1. Preload a mock IDT gate in memory and issue an interrupt
//    2. Check gate type, IF clearing, stack EFLAGS/CS/EIP, and new CS/EIP
//    3. Verify IRET restoration and saving of old SS/ESP during a stack switch
//  Key Checkpoints:
//    - Interrupt delivery leaves no stale memory request
//    - All pushed values and IRET restoration values are correct
// ============================================================================

`timescale 1ns/1ns

`include "openx86_defs.h.sv"

module eiu_interrupt_delivery_unit_tb;

    localparam logic [31: 0] LP_IDTR_BASE    = 32'h0000_1000; // IDTR base constant
    localparam logic [15: 0] LP_IDTR_LIMIT   = 16'h0FFF; // IDTR limit constant
    localparam logic [ 7: 0] LP_VECTOR       = 8'h21; // Vector constant
    localparam logic [31: 0] LP_GATE_ADDR    = LP_IDTR_BASE + {21'd0, LP_VECTOR, 3'b000}; // Gate address constant
    localparam logic [31: 0] LP_HANDLER_EIP  = 32'h0000_5000; // Handler instruction pointer constant
    localparam logic [15: 0] LP_HANDLER_CS   = 16'h0010; // Handler chip select constant
    localparam logic [31: 0] LP_SAVED_EIP    = 32'h0000_0100; // Saved instruction pointer constant
    localparam logic [15: 0] LP_SAVED_CS     = 16'h0008; // Saved chip select constant
    localparam logic [31: 0] LP_SAVED_ESP    = 32'h0000_9000; // Saved esp constant
    localparam logic [31: 0] LP_SAVED_EFLAGS = 32'h0000_0202; // Saved eflags constant
    localparam logic [31: 0] LP_NEW_ESP      = 32'h0000_A000; // New esp constant

    logic         clk;
    logic         rst_n;
    logic         start;
    logic         is_iret;
    logic         is_external;
    logic [ 7: 0] vector;
    logic         has_error_code;
    logic [31: 0] error_code;
    logic [31: 0] saved_eip;
    logic [15: 0] saved_cs_selector;
    logic [31: 0] saved_eflags;
    logic [31: 0] saved_esp;
    logic [31: 0] idtr_base;
    logic [15: 0] idtr_limit;
    logic         protected_mode;
    logic [31: 0] ss_base;
    wire logic [ 7: 0] inta_vector = 8'h21;
    logic [ 1: 0] cpl;
    logic [ 1: 0] gate_dpl;
    logic         need_stack_switch;
    logic [15: 0] new_ss;
    logic [31: 0] new_esp;
    logic [15: 0] current_ss;
    logic         busy;
    logic         inta_req;
    logic         done;
    logic         flush_pipeline;
    logic         clear_if;
    logic         new_eip_valid;
    logic [31: 0] new_eip;
    logic         new_cs_valid;
    logic [15: 0] new_cs_selector;
    logic         esp_write_enable;
    logic [31: 0] esp_write_data;
    logic         eflags_write_enable;
    logic [31: 0] eflags_write_data;
    logic         mem_valid;
    logic         mem_ready;
    logic         mem_write_enable;
    logic [ 1: 0] mem_size;
    logic [31: 0] mem_address;
    logic [31: 0] mem_write_data;

    logic [31: 0] mem [ 0: 16383];
    logic         mem_ready_r;
    logic         mem_completed_r;
    int           pass_count;
    int           wait_timeout;
    logic [31: 0] mem_lane_wdata;
    logic [31: 0] mem_lane_mask;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    wire logic [31: 0] mem_word_address = mem_address >> 2;
    wire logic [31: 0] mem_current_word = mem[mem_word_address];
    wire logic [31: 0] mem_next_word = mem[mem_word_address + 32'd1];

    wire logic [31: 0] mem_rdata = (mem_size == 2'b01 && mem_address[ 1: 0] == 2'b11) ?
                               {16'h0, mem_next_word[ 7: 0], mem_current_word[31: 24]} : mem_current_word;
    assign mem_ready         = mem_ready_r;
    wire logic         inta_vector_valid = inta_req;

    // Model byte-lane masking and write data for the delivery unit's bus requests.
    // Operation:
    //   - Decode mem_size to select the corresponding register/operation path.
    //   - Drive mem_lane_wdata from {24'h0, mem_write_data[ 7: 0]} << (mem_address[ 1: 0] * 8).
    //   - Drive mem_lane_wdata from {16'h0, mem_write_data[15: 0]} << (mem_address[ 1: 0] * 8).
    always_comb begin
        unique case (mem_size)
            2'b00: begin
                mem_lane_mask  = 32'h0000_00FF << (mem_address[ 1: 0] * 8);
                mem_lane_wdata = {24'h0, mem_write_data[ 7: 0]} << (mem_address[ 1: 0] * 8);
            end
            2'b01: begin
                mem_lane_mask  = 32'h0000_FFFF << (mem_address[ 1: 0] * 8);
                mem_lane_wdata = {16'h0, mem_write_data[15: 0]} << (mem_address[ 1: 0] * 8);
            end
            default: begin
                mem_lane_mask  = 32'hFFFF_FFFF;
                mem_lane_wdata = mem_write_data;
            end
        endcase
    end

    // Model memory handshake and apply lane-masked writes to the local test memory.
    // Sensitivity: posedge clk or negedge rst_n.
    // Operation:
    //   - Evaluate ~rst_n and drive the corresponding conditional behavior.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL interrupt delivery kept the previous memory request valid).
    //   - Drive mem_completed_r from mem_valid && mem_ready_r.
    //   - Evaluate mem_valid & mem_ready_r & mem_write_enable and drive the corresponding conditional behavior.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            mem_ready_r     <= 1'b0;
            mem_completed_r <= 1'b0;
        end else begin
            if (mem_completed_r && mem_valid)
                $fatal(1, "FAIL interrupt delivery kept the previous memory request valid");
            mem_completed_r <= mem_valid && mem_ready_r;
            // One-cycle delayed ready; deassert after accept so master can issue next beat
            mem_ready_r <= mem_valid & ~mem_ready_r;
            if (mem_valid & mem_ready_r & mem_write_enable) begin
                mem[mem_address >> 2] <= (mem[mem_address >> 2] & ~mem_lane_mask) |
                                         (mem_lane_wdata & mem_lane_mask);
            end
        end
    end

    eiu_interrupt_delivery_unit dut (
        .i_start               (start),
        .i_is_iret             (is_iret),
        .i_is_external         (is_external),
        .i_vector              (vector),
        .i_has_error_code      (has_error_code),
        .i_error_code          (error_code),
        .i_saved_eip           (saved_eip),
        .i_saved_cs_selector   (saved_cs_selector),
        .i_saved_eflags        (saved_eflags),
        .i_saved_esp           (saved_esp),
        .i_idtr_base           (idtr_base),
        .i_idtr_limit          (idtr_limit),
        .i_protected_mode      (protected_mode),
        .i_ss_base             (ss_base),
        .i_inta_vector_valid   (inta_vector_valid),
        .i_inta_vector         (inta_vector),
        .i_cpl                 (cpl),
        .i_gate_dpl            (gate_dpl),
        .i_need_stack_switch   (need_stack_switch),
        .i_new_ss              (new_ss),
        .i_new_esp             (new_esp),
        .i_current_ss          (current_ss),
        .o_busy                (busy),
        .o_inta_req            (inta_req),
        .o_done                (done),
        .o_flush_pipeline      (flush_pipeline),
        .o_clear_if            (clear_if),
        .o_new_eip_valid       (new_eip_valid),
        .o_new_eip             (new_eip),
        .o_new_cs_valid        (new_cs_valid),
        .o_new_cs_selector     (new_cs_selector),
        .o_esp_write_enable    (esp_write_enable),
        .o_esp_write_data      (esp_write_data),
        .o_eflags_write_enable (eflags_write_enable),
        .o_eflags_write_data   (eflags_write_data),
        .o_mem_valid           (mem_valid),
        .i_mem_ready           (mem_ready),
        .o_mem_write_enable    (mem_write_enable),
        .o_mem_size            (mem_size),
        .o_mem_address         (mem_address),
        .o_mem_write_data      (mem_write_data),
        .i_mem_rdata           (mem_rdata),
        .clk                   (clk),
        .rst_n                 (rst_n)
    );

    // Wait for the delivery unit to assert done, failing on a timeout.
    // Operation:
    //   - Loop while ~done holds, stepping through the operation until completion.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Terminate the simulation with $finish.
    task automatic wait_done();
        begin
            wait_timeout = 0;

            // While block: Repeat the loop body while ~done holds, advancing state each iteration until it fails.
            while (~done) begin
                @(posedge clk);
                wait_timeout++;
                if (wait_timeout > 10000) begin
                    $display("FAIL timeout waiting for done busy=%b mem_valid=%b mem_ready=%b state=%0d",
                             busy, mem_valid, mem_ready, dut.state);
                    $finish(1);
                end
            end
            // Sample pulse outputs on the done cycle (do not wait an extra clock first)
        end
    endtask

    // Main stimulus: verify interrupt and IRET delivery, frame contents, and fault paths.
    // Verification objectives:
    //   - Verify INT delivery: IDT gate fetch, stack pushes, and CS/EIP loading
    //   - Verify IRET return for same-privilege and stack-switch push scenarios
    // Key checkpoints:
    //   - Interrupt delivery leaves no stale memory request
    //   - All pushed values and IRET restoration values are correct
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, start, is_iret, is_external, vector, has_error_code to their programmed values.
    //   - Drive error_code from 32'h0.
    //   - Drive the stimulus/control signals saved_eip, saved_cs_selector, saved_eflags, saved_esp, idtr_base, idtr_limit, protected_mode to their programmed values.
    //   - Drive ss_base from 32'h0.
    //   - Drive cpl from 2'b00.
    //   - Drive gate_dpl from 2'b00.
    //   - Drive new_ss from 16'h0.
    //   - Drive new_esp from 32'h0.
    //   - Drive current_ss from 16'h0018.
    //   - Drive mem[(LP_GATE_ADDR + 32'd4) >> 2] from {LP_HANDLER_EIP[31: 16], 8'h8E, 8'h00}.
    initial begin
        clk               = 1'b0;
        rst_n             = 1'b0;
        start             = 1'b0;
        is_iret           = 1'b0;
        is_external       = 1'b0;
        vector            = LP_VECTOR;
        has_error_code    = 1'b0;
        error_code        = 32'h0;
        saved_eip         = LP_SAVED_EIP;
        saved_cs_selector = LP_SAVED_CS;
        saved_eflags      = LP_SAVED_EFLAGS;
        saved_esp         = LP_SAVED_ESP;
        idtr_base         = LP_IDTR_BASE;
        idtr_limit        = LP_IDTR_LIMIT;
        protected_mode    = 1'b1;
        ss_base           = 32'h0;
        cpl               = 2'b00;
        gate_dpl          = 2'b00;
        need_stack_switch = 1'b0;
        new_ss            = 16'h0;
        new_esp           = 32'h0;
        current_ss        = 16'h0018;
        pass_count        = 0;

        // Interrupt gate: lo={sel,off15:0}, hi={off31:16, attr=0x8E, reserved=0}
        mem[LP_GATE_ADDR >> 2]           = {LP_HANDLER_CS, LP_HANDLER_EIP[15: 0]};
        mem[(LP_GATE_ADDR + 32'd4) >> 2] = {LP_HANDLER_EIP[31: 16], 8'h8E, 8'h00};

        repeat (4) @(posedge clk);
        rst_n = 1'b1;
        repeat (2) @(posedge clk);

        start = 1'b1;
        @(posedge clk);
        start = 1'b0;
        wait_done();

        if (new_eip !== LP_HANDLER_EIP) begin
            $display("FAIL handler EIP got %h expected %h", new_eip, LP_HANDLER_EIP);
            $finish(1);
        end
        if (new_cs_selector !== LP_HANDLER_CS) begin
            $display("FAIL handler CS got %h expected %h", new_cs_selector, LP_HANDLER_CS);
            $finish(1);
        end
        if (~clear_if) begin
            $display("FAIL interrupt gate did not clear IF clear_if=%b gate_type=%h gate_hi=%h",
                     clear_if, dut.gate_type, dut.gate_hi_r);
            $finish(1);
        end
        if (mem[(LP_SAVED_ESP - 32'd4) >> 2] !== LP_SAVED_EFLAGS) begin
            $display("FAIL stack EFLAGS got %h", mem[(LP_SAVED_ESP - 32'd4) >> 2]);
            $finish(1);
        end
        if (mem[(LP_SAVED_ESP - 32'd8) >> 2] !== {16'h0, LP_SAVED_CS}) begin
            $display("FAIL stack CS got %h", mem[(LP_SAVED_ESP - 32'd8) >> 2]);
            $finish(1);
        end
        if (mem[(LP_SAVED_ESP - 32'd12) >> 2] !== LP_SAVED_EIP) begin
            $display("FAIL stack EIP got %h", mem[(LP_SAVED_ESP - 32'd12) >> 2]);
            $finish(1);
        end
        pass_count++;
        @(posedge clk);

        mem[(LP_SAVED_ESP - 32'd12) >> 2] = LP_HANDLER_EIP;
        mem[(LP_SAVED_ESP - 32'd8) >> 2]  = {16'h0, LP_HANDLER_CS};
        mem[(LP_SAVED_ESP - 32'd4) >> 2]  = LP_SAVED_EFLAGS;
        saved_esp                         = LP_SAVED_ESP - 32'd12;
        is_iret                           = 1'b1;
        start                             = 1'b1;
        @(posedge clk);
        start = 1'b0;
        wait_done();

        if (new_eip !== LP_HANDLER_EIP) begin
            $display("FAIL IRET EIP got %h", new_eip);
            $finish(1);
        end
        if (new_cs_selector !== LP_HANDLER_CS) begin
            $display("FAIL IRET CS got %h", new_cs_selector);
            $finish(1);
        end
        if (esp_write_data !== LP_SAVED_ESP) begin
            $display("FAIL IRET ESP got %h expected %h", esp_write_data, LP_SAVED_ESP);
            $finish(1);
        end
        pass_count++;

        // Privilege stack switch: push old SS:ESP onto new stack before frame
        need_stack_switch = 1'b1;
        new_ss            = 16'h0020;
        new_esp           = LP_NEW_ESP;
        current_ss        = 16'h0018;
        saved_esp         = LP_SAVED_ESP;
        is_iret           = 1'b0;
        start             = 1'b1;
        @(posedge clk);
        start = 1'b0;
        wait_done();

        if (mem[(LP_NEW_ESP - 32'd4) >> 2] !== {16'h0, 16'h0018}) begin
            $display("FAIL stack-switch old SS got %h", mem[(LP_NEW_ESP - 32'd4) >> 2]);
            $finish(1);
        end
        if (mem[(LP_NEW_ESP - 32'd8) >> 2] !== LP_SAVED_ESP) begin
            $display("FAIL stack-switch old ESP got %h", mem[(LP_NEW_ESP - 32'd8) >> 2]);
            $finish(1);
        end
        if (esp_write_data !== (LP_NEW_ESP - 32'd20)) begin
            // SS+ESP+EFLAGS+CS+EIP = 5 dwords
            $display("FAIL stack-switch new ESP got %h", esp_write_data);
            $finish(1);
        end
        pass_count++;

        // Real-mode IVT: one dword at base+vector*4 = {CS, IP}; 16-bit stack frame
        protected_mode          = 1'b0;
        need_stack_switch       = 1'b0;
        ss_base                 = 32'h0;
        idtr_base               = 32'h0;
        idtr_limit              = 16'h03FF;
        vector                  = 8'h10;
        saved_esp               = LP_SAVED_ESP;
        is_iret                 = 1'b0;
        mem[(32'h10 << 2) >> 2] = {16'hF000, 16'hE05B};
        start                   = 1'b1;
        @(posedge clk);
        start = 1'b0;
        wait_done();
        if (new_eip !== 32'h0000_E05B) begin
            $display("FAIL real-mode IVT EIP got %h", new_eip);
            $finish(1);
        end
        if (new_cs_selector !== 16'hF000) begin
            $display("FAIL real-mode IVT CS got %h", new_cs_selector);
            $finish(1);
        end
        if (esp_write_data !== (LP_SAVED_ESP - 32'd6)) begin
            $display("FAIL real-mode ESP got %h expected %h",
                     esp_write_data, LP_SAVED_ESP - 32'd6);
            $finish(1);
        end
        // FLAGS at ESP-2 ([31:16]), CS at ESP-4 ([15:0]), IP at ESP-6 ([31:16])
        if (mem[(LP_SAVED_ESP - 32'd2) >> 2][31: 16] !== LP_SAVED_EFLAGS[15: 0]) begin
            $display("FAIL real-mode stack FLAGS got %h",
                     mem[(LP_SAVED_ESP - 32'd2) >> 2][31: 16]);
            $finish(1);
        end
        if (mem[(LP_SAVED_ESP - 32'd4) >> 2][15: 0] !== LP_SAVED_CS) begin
            $display("FAIL real-mode stack CS got %h",
                     mem[(LP_SAVED_ESP - 32'd4) >> 2][15: 0]);
            $finish(1);
        end
        if (mem[(LP_SAVED_ESP - 32'd6) >> 2][31: 16] !== LP_SAVED_EIP[15: 0]) begin
            $display("FAIL real-mode stack IP got %h",
                     mem[(LP_SAVED_ESP - 32'd6) >> 2][31: 16]);
            $finish(1);
        end
        pass_count++;

        // Real-mode IRET pops 16-bit frame
        saved_esp = LP_SAVED_ESP - 32'd6;
        is_iret   = 1'b1;
        start     = 1'b1;
        @(posedge clk);
        start = 1'b0;
        wait_done();
        if (new_eip !== {16'h0, LP_SAVED_EIP[15: 0]}) begin
            $display("FAIL real-mode IRET EIP got %h", new_eip);
            $finish(1);
        end
        if (new_cs_selector !== LP_SAVED_CS) begin
            $display("FAIL real-mode IRET CS got %h", new_cs_selector);
            $finish(1);
        end
        if (esp_write_data !== LP_SAVED_ESP) begin
            $display("FAIL real-mode IRET ESP got %h", esp_write_data);
            $finish(1);
        end
        pass_count++;

        // The cache assembles a halfword spanning adjacent dwords before IRET reads it.
        saved_esp                   = LP_SAVED_ESP + 32'd3;
        mem[LP_SAVED_ESP >> 2]       = 32'h3400_0000;
        mem[(LP_SAVED_ESP >> 2) + 1] = 32'h0256_7812;
        mem[(LP_SAVED_ESP >> 2) + 2] = 32'h0000_0002;
        @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        wait_done();

        // If block: Validate new_eip !== 32'h0000_1234 || new_cs_selector !== 16'h5678 || eflags_write_data !== 32'h0000_0202 || esp_write_data !== L; abort or report an error when the condition is violated.
        if (new_eip !== 32'h0000_1234 || new_cs_selector !== 16'h5678 ||
            eflags_write_data !== 32'h0000_0202 || esp_write_data !== LP_SAVED_ESP + 32'd9)
            $fatal(1, "Odd IRET frame restored %04h:%08h, EFLAGS=%08h, ESP=%08h",
                   new_cs_selector, new_eip, eflags_write_data, esp_write_data);
        pass_count++;

        $display("PASS eiu_interrupt_delivery_unit_tb pass_count=%0d", pass_count);
        $finish;
    end

endmodule
