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
//  File       : ps2_keyboard_model_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:44 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for the PS/2 keyboard model and host PHY covering
//  bidirectional clock/data transfers and scancode delivery.
// ----------------------------------------------------------------------------
//  Description:
//  PS/2 keyboard and host PHY bidirectional protocol checks
// ============================================================================

`include "devices_model/ps2/ps2_keyboard_model.svh"
module ps2_keyboard_model_tb;

    logic clk, rst_n, ps2_clk, ps2_data;
    logic host_clk_out, host_clk_oe, host_data_out, host_data_oe;
    logic keyboard_clk_low, keyboard_data_low;
    logic tx_req, tx_busy, tx_done, tx_err, rx_strobe, rx_err;
    logic [ 7: 0] tx_byte, rx_byte;
    logic send_valid, send_ready, command_strobe, frame_error;
    logic [ 7: 0] send_byte, command_byte;
    logic [ 7: 0] received [0:7];
    int received_count, command_count;
    logic tx_complete;

    assign ps2_clk  = !((host_clk_oe && !host_clk_out) || keyboard_clk_low);
    assign ps2_data = !((host_data_oe && !host_data_out) || keyboard_data_low);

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

    ps2_keyboard_model #(
        .P_HALF_CYCLES    (40),
        .P_INHIBIT_CYCLES (100)
    ) keyboard (
        .i_ps2_clk        (ps2_clk),
        .i_ps2_data       (ps2_data),
        .i_send_valid     (send_valid),
        .i_send_byte      (send_byte),
        .o_send_ready     (send_ready),
        .o_clk_drive_low  (keyboard_clk_low),
        .o_data_drive_low (keyboard_data_low),
        .o_command_strobe (command_strobe),
        .o_command        (command_byte),
        .o_frame_error    (frame_error),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    always #10 clk = ~clk;

    always @(negedge clk) begin
        if (!rst_n) begin
            received_count = 0;
            command_count  = 0;
            tx_complete    = 1'b0;
        end else begin
            if (rx_err || tx_err || frame_error)
                $fatal(1, "PS/2 framing or host transmission error");
            if (rx_strobe) begin
                if (received_count >= 8) $fatal(1, "PS/2 receive queue overflow");
                received[received_count] = rx_byte;
                received_count = received_count + 1;
            end
            if (command_strobe) begin
                command_count = command_count + 1;
                if (command_count == 1 && command_byte != 8'hf4)
                    $fatal(1, "PS/2 enable command mismatch: %02x", command_byte);
                if (command_count == 2 && command_byte != 8'hff)
                    $fatal(1, "PS/2 reset command mismatch: %02x", command_byte);
            end
            if (tx_done) tx_complete = 1'b1;
        end
    end

    task automatic queue_scan(input logic [ 7: 0] value);
        @(negedge clk);
        if (!send_ready) $fatal(1, "Keyboard queue unexpectedly full");
        send_byte  = value;
        send_valid = 1'b1;
        @(negedge clk);
        send_valid = 1'b0;
    endtask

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

    initial begin
        clk        = 1'b0;
        rst_n      = 1'b0;
        tx_req     = 1'b0;
        tx_byte    = 8'h00;
        send_valid = 1'b0;
        send_byte  = 8'h00;
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        queue_scan(8'h1c);
        wait (received_count >= 1);
        if (received[0] !== 8'h1c)
            $fatal(1, "PS/2 keyboard scan code mismatch");
        host_command(8'hf4);
        wait (received_count >= 2);
        if (received[1] !== 8'hfa || command_count != 1)
            $fatal(1, "PS/2 enable acknowledgement mismatch");
        host_command(8'hff);
        wait (received_count >= 4);
        if (received[2] !== 8'hfa || received[3] !== 8'haa || command_count != 2)
            $fatal(1, "PS/2 reset response mismatch");
        $display("PASS ps2_keyboard_model_tb");
        $finish;
    end

    initial begin
        #2000000;
        $fatal(1, "PS/2 keyboard model test timed out");
    end

endmodule
