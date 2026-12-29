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
//  File       : chip_i8042_ps2_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for chip_i8042_ps2 with directed command, status,
//  interrupt and keyboard/mouse FIFO tests.
// ----------------------------------------------------------------------------
//  Description:
//  Directed 8042 command, interrupt and FIFO tests
// ============================================================================

module chip_i8042_ps2_tb;
    logic clk;
    logic rst_n;
    logic cs_n, rd_n, wr_n, a0;
    logic [7: 0] wdata, rdata, kbd_data, aux_data;
    logic kbd_push, aux_push, kbd_irq, aux_irq;
    chip_i8042_ps2 dut (
        .i_cs_n                               (cs_n),
        .i_rd_n                               (rd_n),
        .i_wr_n                               (wr_n),
        .i_a0                                 (a0),
        .i_d                                  (wdata),
        .o_d                                  (rdata),
        .i_kbd_push                           (kbd_push),
        .i_kbd_data                           (kbd_data),
        .i_aux_push                           (aux_push),
        .i_aux_data                           (aux_data),
        .o_kbd_irq                            (kbd_irq),
        .o_aux_irq                            (aux_irq),
        .o_chip_i8042_ps2_phy_ps2_kbd_clk_out (),
        .o_chip_i8042_ps2_phy_ps2_kbd_clk_oe  (),
        .i_chip_i8042_ps2_phy_ps2_kbd_clk_in  (1'b1),
        .o_chip_i8042_ps2_phy_ps2_kbd_dat_out (),
        .o_chip_i8042_ps2_phy_ps2_kbd_dat_oe  (),
        .i_chip_i8042_ps2_phy_ps2_kbd_dat_in  (1'b1),
        .o_chip_i8042_ps2_phy_ps2_aux_clk_out (),
        .o_chip_i8042_ps2_phy_ps2_aux_clk_oe  (),
        .i_chip_i8042_ps2_phy_ps2_aux_clk_in  (1'b1),
        .o_chip_i8042_ps2_phy_ps2_aux_dat_out (),
        .o_chip_i8042_ps2_phy_ps2_aux_dat_oe  (),
        .i_chip_i8042_ps2_phy_ps2_aux_dat_in  (1'b1),
        .clk                                  (clk),
        .rst_n                                (rst_n)
    );
    always #5 clk = ~clk;
    task automatic wr(input logic port_cmd, input logic [7: 0] data);
        @(negedge clk);
        cs_n = 1'b0;
        wr_n = 1'b0;
        a0 = port_cmd;
        wdata = data;
        @(negedge clk);
        cs_n = 1'b1;
        wr_n = 1'b1;
    endtask
    task automatic rd(input logic port_cmd, input logic [7: 0] expected);
        @(negedge clk);
        cs_n = 1'b0;
        rd_n = 1'b0;
        a0 = port_cmd;
        #1;
        if (rdata !== expected)
            $fatal(1, "8042 read cmd=%b got=%h expected=%h", port_cmd, rdata, expected);
        @(negedge clk);
        cs_n = 1'b1;
        rd_n = 1'b1;
        @(negedge clk);
    endtask
    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        cs_n = 1'b1;
        rd_n = 1'b1;
        wr_n = 1'b1;
        a0 = 1'b0;
        wdata = 8'h00;
        kbd_push = 1'b0;
        aux_push = 1'b0;
        kbd_data = 8'h00;
        aux_data = 8'h00;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        rd(1'b1, 8'h00);
        wr(1'b1, 8'h20);
        rd(1'b0, 8'h03);
        wr(1'b1, 8'h60);
        wr(1'b0, 8'h20);
        wr(1'b1, 8'h20);
        rd(1'b0, 8'h20);
        wr(1'b1, 8'hAE);
        wr(1'b1, 8'hA8);
        wr(1'b1, 8'h60);
        wr(1'b0, 8'h03);
        wr(1'b1, 8'hAA);
        rd(1'b0, 8'h55);
        wr(1'b1, 8'hAB);
        rd(1'b0, 8'h00);
        wr(1'b1, 8'hD2);
        wr(1'b0, 8'h5A);
        wr(1'b1, 8'hD3);
        wr(1'b0, 8'hA5);
        if (!kbd_irq || !aux_irq)
            $fatal(1, "8042 IRQs missing");
        rd(1'b0, 8'h5A);
        rd(1'b0, 8'hA5);
        if (kbd_irq || aux_irq)
            $fatal(1, "8042 IRQs did not clear");
        @(negedge clk);
        kbd_push = 1'b1;
        kbd_data = 8'h11;
        @(negedge clk);
        kbd_push = 1'b0;
        cs_n = 1'b0;
        rd_n = 1'b0;
        a0 = 1'b0;
        #1;
        if (rdata != 8'h11)
            $fatal(1, "8042 injected data missing");
        @(negedge clk);
        cs_n = 1'b1;
        rd_n = 1'b1;
        kbd_push = 1'b1;
        kbd_data = 8'h22;
        @(negedge clk);
        kbd_push = 1'b0;
        rd(1'b0, 8'h22);
        if (kbd_irq || aux_irq)
            $fatal(1, "8042 simultaneous push/pop count incorrect");
        // Exercise every command-byte and injected keyboard/AUX payload.
        for (int value = 0; value < 256; value++) begin
            wr(1'b1, 8'h60);
            wr(1'b0, 8'(value));
            wr(1'b1, 8'h20);
            rd(1'b0, 8'(value));
        end
        for (int value = 0; value < 256; value++) begin
            wr(1'b1, 8'hD2);
            wr(1'b0, 8'(value));
            rd(1'b0, 8'(value));
            wr(1'b1, 8'hD3);
            wr(1'b0, 8'(value));
            rd(1'b0, 8'(value));
        end
        $display("PASS chip_i8042_ps2_tb");
        $finish;
    end
endmodule
