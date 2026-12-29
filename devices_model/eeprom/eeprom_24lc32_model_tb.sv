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
//  File       : eeprom_24lc32_model_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for the 24LC32 I2C EEPROM model covering device
//  addressing, page writes, busy polling and write-protect behavior.
// ----------------------------------------------------------------------------
//  Description:
//  Check EEPROM addressing, page writes, busy and protection
// ============================================================================

`include "devices_model/eeprom/eeprom_24lc32_model.svh"
module eeprom_24lc32_model_tb;

    logic clk, rst_n, scl, sda, master_low, slave_low, wp, busy;
    logic [ 7: 0] data;

    assign sda = !(master_low || slave_low);

    eeprom_24lc32_model #(
        .P_DEVICE_ADDRESS         (3'b000),
        .P_WRITE_CYCLES           (1500),
        .P_MIN_SCL_HIGH_CYCLES    (2),
        .P_MIN_SCL_LOW_CYCLES     (2),
        .P_MIN_DATA_SETUP_CYCLES  (2),
        .P_MIN_START_SETUP_CYCLES (2),
        .P_MIN_START_HOLD_CYCLES  (2),
        .P_MIN_STOP_SETUP_CYCLES  (2),
        .P_MIN_BUS_FREE_CYCLES    (2)
    ) dut (
        .i_scl           (scl),
        .i_sda           (sda),
        .i_wp            (wp),
        .o_sda_drive_low (slave_low),
        .o_busy          (busy),
        .clk             (clk),
        .rst_n           (rst_n)
    );

    always #10 clk = ~clk;

    task automatic ticks(input int count);
        repeat (count) @(negedge clk);
    endtask

    task automatic start_bus;
        master_low = 1'b0;
        ticks(4);
        scl = 1'b1;
        ticks(4);
        master_low = 1'b1;
        ticks(4);
        scl = 1'b0;
        ticks(4);
    endtask

    task automatic stop_bus;
        scl = 1'b0;
        master_low = 1'b1;
        ticks(4);
        scl = 1'b1;
        ticks(4);
        master_low = 1'b0;
        ticks(4);
    endtask

    task automatic send_byte(input logic [ 7: 0] value, input logic expect_ack);
        for (int i = 7; i >= 0; i--) begin
            master_low = !value[i];
            ticks(4);
            scl = 1'b1;
            ticks(4);
            scl = 1'b0;
            ticks(4);
        end
        master_low = 1'b0;
        ticks(4);
        scl = 1'b1;
        ticks(4);
        if (sda !== !expect_ack)
            $fatal(1, "EEPROM ACK mismatch for %02x", value);
        scl = 1'b0;
        ticks(4);
    endtask

    task automatic read_byte(output logic [ 7: 0] value, input logic send_ack);
        master_low = 1'b0;
        for (int i = 7; i >= 0; i--) begin
            ticks(4);
            scl = 1'b1;
            ticks(4);
            value[i] = sda;
            scl = 1'b0;
            ticks(4);
        end
        master_low = send_ack;
        ticks(4);
        scl = 1'b1;
        ticks(4);
        scl = 1'b0;
        ticks(4);
        master_low = 1'b0;
    endtask

    task automatic select_address(input logic [11: 0] address);
        start_bus();
        send_byte(8'ha0, 1'b1);
        send_byte({4'h0, address[11: 8]}, 1'b1);
        send_byte(address[ 7: 0], 1'b1);
    endtask

    task automatic random_read(input logic [11: 0] address, output logic [ 7: 0] value);
        select_address(address);
        start_bus();
        send_byte(8'ha1, 1'b1);
        read_byte(value, 1'b0);
        stop_bus();
    endtask

    initial begin
        clk        = 1'b0;
        rst_n      = 1'b0;
        scl        = 1'b1;
        master_low = 1'b0;
        wp         = 1'b0;
        ticks(4);
        rst_n = 1'b1;
        ticks(4);
        start_bus();
        send_byte(8'ha2, 1'b0);
        stop_bus();
        select_address(12'h01e);
        send_byte(8'h11, 1'b1);
        send_byte(8'h22, 1'b1);
        send_byte(8'h33, 1'b1);
        stop_bus();
        if (!busy) $fatal(1, "EEPROM did not enter write cycle");
        start_bus();
        send_byte(8'ha0, 1'b0);
        stop_bus();
        while (busy) ticks(1);
        select_address(12'h01e);
        start_bus();
        send_byte(8'ha1, 1'b1);
        read_byte(data, 1'b1);
        if (data !== 8'h11) $fatal(1, "EEPROM first sequential byte mismatch");
        read_byte(data, 1'b1);
        if (data !== 8'h22) $fatal(1, "EEPROM second sequential byte mismatch");
        read_byte(data, 1'b0);
        if (data !== 8'hff) $fatal(1, "EEPROM sequential read crossed into a modified byte");
        stop_bus();
        random_read(12'h000, data);
        if (data !== 8'h33) $fatal(1, "EEPROM page write did not wrap");
        wp = 1'b1;
        select_address(12'h000);
        send_byte(8'h55, 1'b1);
        stop_bus();
        if (busy) $fatal(1, "Write-protected EEPROM entered write cycle");
        wp = 1'b0;
        random_read(12'h000, data);
        if (data !== 8'h33) $fatal(1, "EEPROM write protection failed");
        $display("PASS eeprom_24lc32_model_tb");
        $finish;
    end

    initial begin
        #1000000;
        $fatal(1, "EEPROM model test timed out");
    end

endmodule
