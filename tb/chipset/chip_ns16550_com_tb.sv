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
//  File       : chip_ns16550_com_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for chip_ns16550_com that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  chip_ns16550_com_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify NS16550 UART line/Modem control and status registers
//    - Verify loopback mode, baud-rate divisor, and receive data injection
//  Test Flow:
//    1. Write and read back control/status registers via wr/rd
//    2. Compare masked fields using check_eq/check_mask_eq
//    3. Inject receive data with inject_rx and verify MSR delta bits
//  Key Checkpoints:
//    - Register readback and masked comparisons are correct
//    - Loopback and receive datapath behavior meet expectations
// ============================================================================

// ============================================================================
// chip_ns16550_com testbench -- write THR + loopback read RBR, read LSR (ISA parallel port)
// ============================================================================
`timescale 1ns/1ps

module chip_ns16550_com_tb;

    // ============================================================
    // test signals
    // ============================================================
    logic        clk;
    logic        rst_n;
    logic        io_valid, io_we;
    logic [15: 0] io_addr;
    logic [ 7: 0] io_wdata, io_rdata;
    logic        rx_push;
    logic [ 7: 0] rx_data;

    logic com_hit;
    logic cs_n;
    logic wr_n;
    logic rd_n;

    assign com_hit = (io_addr >= 16'h03F8) && (io_addr <= 16'h03FF);
    assign cs_n    = !(io_valid && com_hit);
    assign wr_n    = !(io_valid && io_we && com_hit);
    assign rd_n    = !(io_valid && !io_we && com_hit);

    // ============================================================
    // DUT instantiation
    // ============================================================
    chip_ns16550_com dut (
        .clk       ( clk ),
        .rst_n     ( rst_n ),
        .i_cs_n    ( cs_n ),
        .i_rd_n    ( rd_n ),
        .i_wr_n    ( wr_n ),
        .i_a       ( io_addr[ 2: 0] ),
        .i_d       ( io_wdata ),
        .o_d       ( io_rdata ),
        .i_rx_push ( rx_push ),
        .i_rx_data ( rx_data )
    );

    // ============================================================
    // clock generation
    // ============================================================
    // Free-running clock generator with a 5 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #5 clk = ~clk;

    // ============================================================
    // tasks
    // ============================================================
    // Verification task wr: drive a write transfer on the bus/interface.
    // Operation:
    //   - Advance to the next falling edge of the clock.
    //   - Drive the stimulus/control signals io_valid, io_we, io_addr, io_wdata to their programmed values.
    task automatic wr(input logic [15: 0] a, input logic [ 7: 0] d);
        @(negedge clk);
        io_valid = 1;
        io_we    = 1;
        io_addr  = a;
        io_wdata = d;
        @(negedge clk);
        io_valid = 0;
        io_we    = 0;
    endtask

    // Drive a single UART I/O read cycle and capture the returned byte.
    // Operation:
    //   - Advance to the next falling edge of the clock.
    //   - Drive the stimulus/control signals io_valid, io_we, io_addr to their programmed values.
    //   - Advance simulation time by 1 1 ns.
    task automatic rd(input logic [15: 0] a, output logic [ 7: 0] d);
        @(negedge clk);
        io_valid = 1;
        io_we    = 0;
        io_addr  = a;
        #1;
        d = io_rdata;
        @(negedge clk);
        io_valid = 0;
    endtask

    // Compare an 8-bit UART readback against an expectation and fail on mismatch.
    // Operation:
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Abort the simulation with $fatal when a protocol or data check fails (check failure).
    //   - Report a labeled PASS diagnostic when the checked condition holds.
    task automatic check_eq(
        input  logic  [7: 0] got,
        input  logic  [7: 0] exp,
        input  string        tag
    );
        if (got !== exp) begin
            $display("FAIL %s got=%h exp=%h", tag, got, exp);
            $fatal(1);
        end else begin
            $display("PASS %s = %h", tag, got);
        end
    endtask

    // Compare a masked UART readback against an expectation and fail on mismatch.
    // Operation:
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Abort the simulation with $fatal when a protocol or data check fails (check failure).
    //   - Report a labeled PASS diagnostic when the checked condition holds.
    task automatic check_mask_eq(
        input  logic  [7: 0] got,
        input  logic  [7: 0] mask,
        input  logic  [7: 0] exp,
        input  string        tag
    );
        if ((got & mask) !== exp) begin
            $display("FAIL %s got=%h mask=%h exp=%h", tag, got, mask, exp);
            $fatal(1);
        end else begin
            $display("PASS %s got=%h", tag, got);
        end
    endtask

    // Inject one byte into the UART receiver with a single-cycle push strobe.
    // Operation:
    //   - Advance to the next rising edge of the clock.
    task automatic inject_rx(input logic [ 7: 0] d);
        @(negedge clk);
        rx_data = d;
        rx_push = 1'b1;
        @(negedge clk);
        rx_push = 1'b0;
    endtask

    logic [ 7: 0] rb;

    // Main stimulus: reset, check register defaults, and exercise TX/RX and interrupt behavior.
    // Verification objectives:
    //   - Verify NS16550 UART line/Modem control and status registers
    //   - Verify loopback mode, baud-rate divisor, and receive data injection
    // Key checkpoints:
    //   - Register readback and masked comparisons are correct
    //   - Loopback and receive datapath behavior meet expectations
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rx_push, rx_data, rst_n, io_valid to their programmed values.
    //   - Wait for 4 posedge clk events before proceeding.
    //   - Wait for 2 posedge clk events before proceeding.
    //   - Invoke check_eq to compare an 8-bit UART readback against an expectation and fail on mismatch.
    //   - Invoke rd to drive a single UART I/O read cycle and capture the returned byte.
    //   - Invoke wr to drive a write transfer on the bus/interface.
    //   - Invoke check_mask_eq to compare a masked UART readback against an expectation and fail on mismatch.
    //   - Invoke inject_rx to inject one byte into the UART receiver with a single-cycle push strobe.
    //   - Report a FAIL diagnostic and terminate the simulation when the check fails.
    //   - Abort the simulation with $fatal when a protocol or data check fails (check failure).
    initial begin
        clk    = 0;
        rx_push  = 0;
        rx_data  = 0;
        rst_n  = 0;
        io_valid = 0;
        repeat (4) @(posedge clk);
        rst_n = 1;
        repeat (2) @(posedge clk);

        // reset defaults: LSR bit5/bit6 set, DR cleared
        rd(16'h03FD, rb);
        check_eq(rb, 8'h60, "LSR reset value");

        // IER bits 4/5 are always zero on readback
        wr(16'h03F9, 8'hFF);
        rd(16'h03F9, rb);
        check_eq(rb, 8'hCF, "IER writable bits");

        // MCR bits 7:5 are hardwired to zero
        wr(16'h03FC, 8'hFF);
        rd(16'h03FC, rb);
        check_eq(rb, 8'h1F, "MCR writable bits");

        // DLAB path: DLL/DLM access through offsets 0/1
        wr(16'h03FB, 8'h80);
        wr(16'h03F8, 8'h34);
        wr(16'h03F9, 8'h12);
        rd(16'h03F8, rb);
        check_eq(rb, 8'h34, "DLL readback");
        rd(16'h03F9, rb);
        check_eq(rb, 8'h12, "DLM readback");
        wr(16'h03FB, 8'h03);

        // FIFO disabled -> IIR[7: 6]=00, no pending interrupt -> bit0=1
        wr(16'h03FA, 8'h00);
        wr(16'h03F9, 8'h00);
        rd(16'h03FA, rb);
        check_eq(rb, 8'h01, "IIR none pending");

        // THRE interrupt pending when enabled; ISR read clears THRE interrupt latch
        wr(16'h03F9, 8'h02);
        rd(16'h03FA, rb);
        check_mask_eq(rb, 8'h0F, 8'h02, "IIR THRE pending");
        rd(16'h03FA, rb);
        check_mask_eq(rb, 8'h0F, 8'h01, "IIR THRE cleared by ISR read");

        // Data ready interrupt reports as highest priority when data is available
        wr(16'h03F9, 8'h01);
        inject_rx(8'hA5);
        rd(16'h03FA, rb);
        check_mask_eq(rb, 8'h0F, 8'h04, "IIR RDA pending");
        rd(16'h03F8, rb);
        check_eq(rb, 8'hA5, "RBR read injected data");
        rd(16'h03FA, rb);
        check_mask_eq(rb, 8'h0F, 8'h01, "IIR cleared after RBR read");

        // Loopback modem mapping: MSR[7: 4] follows MCR[3],MCR[2],MCR[0],MCR[1]
        wr(16'h03FC, 8'h1F);
        rd(16'h03FE, rb);
        check_mask_eq(rb, 8'hF0, 8'hF0, "MSR loopback status high nibble");

        // Change loopback outputs to generate delta bits; second read clears deltas
        wr(16'h03FC, 8'h10);
        rd(16'h03FE, rb);
        check_mask_eq(rb, 8'hF0, 8'h00, "MSR status after loopback change");
        if ((rb & 8'h0F) == 8'h00) begin
            $display("FAIL MSR delta bits not set after loopback change rb=%h", rb);
            $fatal(1);
        end
        rd(16'h03FE, rb);
        check_mask_eq(rb, 8'h0F, 8'h00, "MSR deltas clear on read");

        wr(16'h03FC, 8'h10);
        wr(16'h03F8, 8'h55);
        rd(16'h03F8, rb);
        check_eq(rb, 8'h55, "THR->RBR loopback");

        rd(16'h03FD, rb);
        check_mask_eq(rb, 8'h01, 8'h00, "LSR DR clears after RBR read");

        // FIFO trigger, ordering, overflow, and reset.
        wr(16'h03FC, 8'h00);
        wr(16'h03FA, 8'h41);
        wr(16'h03F9, 8'h01);
        inject_rx(8'h11);
        inject_rx(8'h22);
        inject_rx(8'h33);
        rd(16'h03FA, rb);
        check_mask_eq(rb, 8'hCF, 8'hC1, "FIFO below trigger");
        inject_rx(8'h44);
        rd(16'h03FA, rb);
        check_mask_eq(rb, 8'hCF, 8'hC4, "FIFO trigger reached");
        rd(16'h03F8, rb);
        check_eq(rb, 8'h11, "FIFO first byte");
        rd(16'h03F8, rb);
        check_eq(rb, 8'h22, "FIFO second byte");
        wr(16'h03FA, 8'h03);
        rd(16'h03FD, rb);
        check_mask_eq(rb, 8'h01, 8'h00, "FIFO reset clears data");
        rd(16'h03F8, rb);
        check_eq(rb, 8'h00, "empty receiver reads zero");
        wr(16'h03FA, 8'h00);
        wr(16'h03F9, 8'h05);
        inject_rx(8'h55);
        inject_rx(8'h66);
        rd(16'h03FA, rb);
        check_mask_eq(rb, 8'h0F, 8'h06, "line status interrupt has priority");
        rd(16'h03FD, rb);
        check_mask_eq(rb, 8'h03, 8'h03, "receiver overrun");
        rd(16'h03FD, rb);
        check_mask_eq(rb, 8'h02, 8'h00, "overrun clears on LSR read");
        rd(16'h03F8, rb);
        check_eq(rb, 8'h55, "overrun preserves unread byte");
        // Cross FIFO trigger levels with every occupancy from empty to full.
        wr(16'h03FC, 8'h00);
        wr(16'h03F9, 8'h01);
        for (int trigger = 0; trigger < 4; trigger++)
            for (int count = 0; count <= 16; count++) begin
                int threshold;
                case (trigger)
                    0: threshold = 1;
                    1: threshold = 4;
                    2: threshold = 8;
                    default: threshold = 14;
                endcase
                wr(16'h03FA, 8'h03 | 8'(trigger << 6));
                for (int i = 0; i < count; i++)
                    inject_rx(8'(i + count));
                rd(16'h03FA, rb);
                if ((rb & 8'hCF) !== (count >= threshold ? 8'hC4 : 8'hC1))
                    $fatal(1, "UART trigger=%0d count=%0d IIR=%h", trigger, count, rb);
                for (int i = 0; i < count; i++) begin
                    rd(16'h03F8, rb);
                    if (rb !== 8'(i + count))
                        $fatal(1, "UART trigger=%0d count=%0d byte=%0d read=%h", trigger, count, i, rb);
                end
            end
        $display("PASS chip_ns16550_com_tb");
        $display("com_ns16550_tb done");
        $finish;
    end

endmodule
