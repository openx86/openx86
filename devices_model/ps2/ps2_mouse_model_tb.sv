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
//  File       : ps2_mouse_model_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:44 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for the PS/2 mouse model checking command
//  responses, identify packets and movement packet assembly.
// ----------------------------------------------------------------------------
//  Description:
//  PS/2 mouse command, identify and movement packet checks
// ============================================================================

`include "devices_model/ps2/ps2_mouse_model.svh"
module ps2_mouse_model_tb;

    logic clk, rst_n, ps2_clk, ps2_data;
    logic host_clk_out, host_clk_oe, host_data_out, host_data_oe;
    logic mouse_clk_low, mouse_data_low;
    logic tx_req, tx_busy, tx_done, tx_err, rx_strobe, rx_err;
    logic [ 7: 0] tx_byte, rx_byte;
    logic send_valid, send_ready, frame_error;
    logic [ 7: 0] send_byte;
    logic [ 7: 0] received [0:11];
    int received_count;
    logic tx_complete;

    assign ps2_clk  = !((host_clk_oe && !host_clk_out) || mouse_clk_low);
    assign ps2_data = !((host_data_oe && !host_data_out) || mouse_data_low);

    ps2_host_phy #(
        .P_CLK_HZ (50_000_000)
    ) host (
        .i_ps2_host_phy_clk_in  (ps2_clk),
        .i_ps2_host_phy_dat_in  (ps2_data),
        .o_ps2_host_phy_clk_out (host_clk_out),
        .o_ps2_host_phy_clk_oe  (host_clk_oe),
        .o_ps2_host_phy_dat_out (host_data_out),
        .o_ps2_host_phy_dat_oe  (host_data_oe),
        .i_tx_req              (tx_req),
        .i_tx_byte             (tx_byte),
        .o_tx_busy             (tx_busy),
        .o_tx_done             (tx_done),
        .o_tx_err              (tx_err),
        .o_rx_strobe           (rx_strobe),
        .o_rx_byte             (rx_byte),
        .o_rx_err              (rx_err),
        .clk                   (clk),
        .rst_n                 (rst_n)
    );

    ps2_mouse_model #(
        .P_HALF_CYCLES    (40),
        .P_INHIBIT_CYCLES (100)
    ) mouse (
        .i_ps2_clk        (ps2_clk),
        .i_ps2_data       (ps2_data),
        .i_send_valid     (send_valid),
        .i_send_byte      (send_byte),
        .o_send_ready     (send_ready),
        .o_clk_drive_low  (mouse_clk_low),
        .o_data_drive_low (mouse_data_low),
        .o_command_strobe (),
        .o_command        (),
        .o_frame_error    (frame_error),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    always #10 clk = ~clk;

    always @(negedge clk) begin
        if (!rst_n) begin
            received_count = 0;
            tx_complete = 1'b0;
        end else begin
            if (rx_err || tx_err || frame_error)
                $fatal(1, "PS/2 mouse framing or transmission error");
            if (rx_strobe) begin
                if (received_count >= 12) $fatal(1, "PS/2 mouse receive queue overflow");
                received[received_count] = rx_byte;
                received_count = received_count + 1;
            end
            if (tx_done) tx_complete = 1'b1;
        end
    end

    task automatic host_command(input logic [ 7: 0] value);
        @(negedge clk);
        while (tx_busy) @(negedge clk);
        tx_complete = 1'b0;
        tx_byte = value;
        tx_req = 1'b1;
        @(negedge clk);
        tx_req = 1'b0;
        wait (tx_complete);
    endtask

    task automatic queue_byte(input logic [ 7: 0] value);
        @(negedge clk);
        if (!send_ready) $fatal(1, "PS/2 mouse reporting is not enabled");
        send_byte = value;
        send_valid = 1'b1;
        @(negedge clk);
        send_valid = 1'b0;
    endtask

    initial begin
        clk        = 1'b0;
        rst_n      = 1'b0;
        tx_req     = 1'b0;
        tx_byte    = 8'h00;
        send_valid = 1'b0;
        send_byte  = 8'h00;
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        if (send_ready) $fatal(1, "Mouse reporting enabled before command");
        host_command(8'hf4);
        wait (received_count >= 1);
        if (received[0] !== 8'hfa || !send_ready)
            $fatal(1, "Mouse enable acknowledgement mismatch");
        queue_byte(8'h09);
        queue_byte(8'h02);
        queue_byte(8'hfe);
        wait (received_count >= 4);
        if (received[1] !== 8'h09 || received[2] !== 8'h02 || received[3] !== 8'hfe)
            $fatal(1, "Mouse movement packet mismatch");
        host_command(8'hf2);
        wait (received_count >= 6);
        if (received[4] !== 8'hfa || received[5] !== 8'h00)
            $fatal(1, "Mouse identify response mismatch");
        host_command(8'hff);
        wait (received_count >= 9);
        if (received[6] !== 8'hfa || received[7] !== 8'haa || received[8] !== 8'h00 || send_ready)
            $fatal(1, "Mouse reset response mismatch");
        $display("PASS ps2_mouse_model_tb");
        $finish;
    end

    initial begin
        #3000000;
        $fatal(1, "PS/2 mouse model test timed out");
    end

endmodule
