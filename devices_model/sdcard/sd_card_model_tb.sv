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
//  File       : sd_card_model_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:44 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for the SDHC card model covering native
//  initialization, command responses and block transfer CRC checks.
// ----------------------------------------------------------------------------
//  Description:
//  Native SDHC initialization, response and block CRC checks
// ============================================================================

`include "devices_model/sdcard/sd_card_model.svh"
module sd_card_model_tb;

    logic clk, rst_n, host_cmd, host_cmd_oe, bus_cmd, card_cmd, card_cmd_oe;
    logic [ 3: 0] card_dat;
    logic card_dat_oe;
    logic [135: 0] response;
    logic [15: 0] crc [0:3];

    assign bus_cmd = host_cmd_oe ? host_cmd : card_cmd_oe ? card_cmd : 1'b1;

    sd_card_model #(
        .P_SECTORS                (2),
        .P_INITIAL_BUSY_RESPONSES (1),
        .P_RESPONSE_DELAY         (2)
    ) card (
        .i_sd_clk           (clk),
        .i_cmd              (bus_cmd),
        .i_host_cmd_oe      (host_cmd_oe),
        .i_dat              (card_dat_oe ? card_dat : 4'hf),
        .i_host_dat_oe      (1'b0),
        .i_corrupt_data_crc (1'b0),
        .o_cmd              (card_cmd),
        .o_cmd_oe           (card_cmd_oe),
        .o_dat              (card_dat),
        .o_dat_oe           (card_dat_oe),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    always #10 clk = ~clk;

    function automatic logic [ 6: 0] command_crc(input logic [39: 0] value);
        logic [ 6: 0] check;
        logic feedback;
        check = 7'h00;
        for (int i = 39; i >= 0; i--) begin
            feedback = check[6] ^ value[i];
            check = {check[ 5: 0], 1'b0} ^ (feedback ? 7'h09 : 7'h00);
        end
        return check;
    endfunction

    function automatic logic [15: 0] data_crc(input logic [15: 0] old_crc, input logic value);
        logic feedback;
        feedback = old_crc[15] ^ value;
        return {old_crc[14: 0], 1'b0} ^ (feedback ? 16'h1021 : 16'h0000);
    endfunction

    task automatic send_command(input logic [ 5: 0] index, input logic [31: 0] argument);
        logic [39: 0] body;
        logic [47: 0] frame;
        body = {2'b01, index, argument};
        frame = {body, command_crc(body), 1'b1};
        for (int i = 47; i >= 0; i--) begin
            @(negedge clk);
            host_cmd_oe = 1'b1;
            host_cmd = frame[i];
        end
        @(negedge clk);
        host_cmd_oe = 1'b0;
        host_cmd = 1'b1;
    endtask

    task automatic receive_response(input int length, output logic [135: 0] result);
        int timeout;
        result = 136'h0;
        timeout = 0;
        do begin
            @(posedge clk);
            #1;
            timeout = timeout + 1;
            if (timeout > 80) $fatal(1, "SD response timed out");
        end while (bus_cmd != 1'b0);
        result = {result[134: 0], bus_cmd};
        for (int i = 1; i < length; i++) begin
            @(posedge clk);
            #1;
            result = {result[134: 0], bus_cmd};
        end
        if (!result[0]) $fatal(1, "SD response end bit missing");
    endtask

    task automatic command48(input logic [ 5: 0] index, input logic [31: 0] argument,
                             output logic [135: 0] result);
        send_command(index, argument);
        receive_response(48, result);
        repeat (8) @(negedge clk);
    endtask

    initial begin
        logic [ 7: 0] expected;
        logic [ 3: 0] expected_nibble;
        int timeout;
        clk = 1'b0;
        rst_n = 1'b0;
        host_cmd = 1'b1;
        host_cmd_oe = 1'b0;
        if (command_crc(40'h4000000000) !== 7'h4a || command_crc(40'h48000001aa) !== 7'h43)
            $fatal(1, "SD command CRC known-vector mismatch");
        repeat (3) @(negedge clk);
        for (int i = 0; i < 1024; i++) card.image[i] = 8'(i) ^ 8'h5a;
        rst_n = 1'b1;
        repeat (80) @(negedge clk);
        send_command(6'd0, 32'h00000000);
        repeat (8) @(negedge clk);
        command48(6'd8, 32'h000001aa, response);
        if (response[45: 40] !== 6'd8 || response[19: 8] !== 12'h1aa)
            $fatal(1, "SD CMD8 response mismatch");
        command48(6'd55, 32'h00000000, response);
        command48(6'd41, 32'h40ff8000, response);
        if (response[39]) $fatal(1, "SD card skipped configured busy response");
        command48(6'd55, 32'h00000000, response);
        command48(6'd41, 32'h40ff8000, response);
        if (!response[39] || !response[38]) $fatal(1, "SD card did not report SDHC ready");
        send_command(6'd2, 32'h00000000);
        receive_response(136, response);
        repeat (8) @(negedge clk);
        command48(6'd3, 32'h00000000, response);
        if (response[39: 24] !== 16'h1234) $fatal(1, "SD relative address mismatch");
        command48(6'd7, 32'h12340000, response);
        command48(6'd55, 32'h12340000, response);
        command48(6'd6, 32'h00000002, response);
        send_command(6'd17, 32'h00000001);
        receive_response(48, response);
        timeout = 0;
        do begin
            @(posedge clk);
            #1;
            timeout = timeout + 1;
            if (timeout > 30) $fatal(1, "SD data start timed out");
        end while (!card_dat_oe || card_dat != 4'h0);
        for (int i = 0; i < 4; i++) crc[i] = 16'h0000;
        for (int i = 0; i < 1024; i++) begin
            @(posedge clk);
            #1;
            expected = 8'(i / 2) ^ 8'h5a;
            expected_nibble = (i % 2 == 0) ? expected[ 7: 4] : expected[ 3: 0];
            if (!card_dat_oe || card_dat !== expected_nibble)
                $fatal(1, "SD block nibble %0d mismatch", i);
            for (int lane = 0; lane < 4; lane++) crc[lane] = data_crc(crc[lane], card_dat[lane]);
        end
        for (int i = 15; i >= 0; i--) begin
            @(posedge clk);
            #1;
            for (int lane = 0; lane < 4; lane++) begin
                if (card_dat[lane] !== crc[lane][i])
                    $fatal(1, "SD block CRC mismatch at lane %0d bit %0d", lane, i);
            end
        end
        @(posedge clk);
        #1;
        if (card_dat !== 4'hf) $fatal(1, "SD data end bits missing");
        $display("PASS sd_card_model_tb");
        $finish;
    end

    initial begin
        #200000;
        $fatal(1, "SD card model test timed out");
    end

endmodule
