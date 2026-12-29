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
//  File       : pci_irq_router_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI interrupt routing and PIC level test.
// ----------------------------------------------------------------------------
//  Description:
//  Checks ELCR masking, fixed INTx routing, PIC acknowledgement and
//  reassertion of a held level after end of interrupt.
// ============================================================================

`timescale 1ns/1ps
module pci_irq_router_tb;
    logic clk, rst_n, valid, write_en, addr;
    logic [7: 0] wdata, rdata;
    logic [3: 0] intx;
    logic [15: 0] irq, elcr;
    logic pic_cs_n, pic_rd_n, pic_wr_n, pic_a0, inta, intr;
    logic [7: 0] pic_wdata, pic_rdata, vector;

    pci_irq_router #(.P_IRQ_A (3), .P_ELCR_RESET (16'h0008)) dut (
        .i_valid (valid),
        .i_write (write_en),
        .i_addr  (addr),
        .i_wdata (wdata),
        .o_rdata (rdata),
        .i_intx  (intx),
        .o_irq   (irq),
        .o_elcr  (elcr),
        .clk     (clk),
        .rst_n   (rst_n)
    );
    chip_8259_pic u_pic (
        .i_cs_n        (pic_cs_n),
        .i_rd_n        (pic_rd_n),
        .i_wr_n        (pic_wr_n),
        .i_a0          (pic_a0),
        .i_d           (pic_wdata),
        .o_d           (pic_rdata),
        .i_ir          (irq[7: 0]),
        .i_elcr        (elcr[7: 0]),
        .i_inta        (inta),
        .o_intr        (intr),
        .o_inta_vector (vector),
        .clk           (clk),
        .rst_n         (rst_n)
    );
    always #5 clk = !clk;

    task automatic pic_write(input bit a0, input logic [7: 0] data);
        @(negedge clk);
        pic_cs_n = 1'b0;
        pic_wr_n = 1'b0;
        pic_a0 = a0;
        pic_wdata = data;
        @(negedge clk);
        pic_cs_n = 1'b1;
        pic_wr_n = 1'b1;
    endtask
    task automatic elcr_write(input bit high_byte, input logic [7: 0] data);
        @(negedge clk);
        valid = 1'b1;
        write_en = 1'b1;
        addr = high_byte;
        wdata = data;
        @(negedge clk);
        valid = 1'b0;
        write_en = 1'b0;
    endtask

    initial begin
        clk = 0;
        rst_n = 0;
        valid = 0;
        write_en = 0;
        addr = 0;
        wdata = 0;
        intx = 0;
        pic_cs_n = 1;
        pic_rd_n = 1;
        pic_wr_n = 1;
        pic_a0 = 0;
        pic_wdata = 0;
        inta = 0;
        repeat (3) @(negedge clk);
        rst_n = 1;
        if (elcr != 16'h0008) $fatal(1, "FAIL ELCR reset");
        elcr_write(1'b1, 8'hFF);
        if (elcr[15: 8] != 8'hDE) $fatal(1, "FAIL ELCR mask %h", elcr);
        elcr_write(1'b0, 8'h08);
        pic_write(0, 8'h11);
        pic_write(1, 8'h28);
        pic_write(1, 8'h00);
        pic_write(1, 8'h01);
        pic_write(1, 8'hF7);
        @(negedge clk);
        intx = 4'b0001;
        repeat (3) @(negedge clk);
        if (!intr || vector != 8'h2B) $fatal(1, "FAIL level interrupt");
        inta = 1;
        @(negedge clk);
        inta = 0;
        repeat (2) @(negedge clk);
        if (intr) $fatal(1, "FAIL ISR priority");
        pic_write(0, 8'h20);
        repeat (2) @(negedge clk);
        if (!intr) $fatal(1, "FAIL level reassertion");
        intx = 0;
        repeat (2) @(negedge clk);
        if (intr) $fatal(1, "FAIL level deassertion");
        $display("PASS pci_irq_router_tb");
        $finish;
    end
    initial begin
        repeat (500) @(posedge clk);
        $fatal(1, "FAIL IRQ timeout");
    end
endmodule
