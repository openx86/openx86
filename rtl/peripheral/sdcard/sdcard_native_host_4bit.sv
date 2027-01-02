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
//  File       : sdcard_native_host_4bit.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Native four bit SD card host.
// ----------------------------------------------------------------------------
//  Description:
//  The host initializes the card, sends commands and transfers CRC checked
//  blocks through the PHY interface. A clock divider selects initialization
//  and transfer rates. State transitions sequence command responses, data and
//  busy checks with bounded timeouts.
// ============================================================================

module sdcard_native_host_4bit #(
    parameter int P_CLK_HZ           = 50_000_000, // Clock frequency in Hz
    parameter int P_INIT_HZ          = 400_000, // Init frequency in Hz
    parameter int P_TRANSFER_HZ      = 25_000_000, // Transfer frequency in Hz
    parameter int P_RESPONSE_TIMEOUT = 64, // Response timeout
    parameter int P_DATA_TIMEOUT     = 2_500_000, // Data timeout
    parameter int P_INIT_ATTEMPTS    = 10000 // Init attempts
) (
    input  logic         i_start, // Start
    input  logic         i_write, // Write
    input  logic [31: 0] i_lba, // Lba
    input  logic [7: 0]  i_write_data, // Write data
    output logic [8: 0]  o_write_addr, // Write address
    output logic         o_busy, // Indicates the module is busy
    output logic         o_done, // Done
    output logic         o_err, // Err
    output logic         o_payload_we, // Payload write enable
    output logic [8: 0]  o_payload_addr, // Payload address
    output logic [7: 0]  o_payload_data, // Payload data
    output logic         o_sdcard_native_host_4bit_phy_clk, // Clock
    output logic         o_sdcard_native_host_4bit_phy_cmd_out, // Command out
    output logic         o_sdcard_native_host_4bit_phy_cmd_oe, // Command output enable
    input  logic         i_sdcard_native_host_4bit_phy_cmd_in, // Command in
    output logic [3: 0]  o_sdcard_native_host_4bit_phy_dat_out, // Data out
    output logic         o_sdcard_native_host_4bit_phy_dat_oe, // Data output enable
    input  logic [3: 0]  i_sdcard_native_host_4bit_phy_dat_in, // Data in
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    localparam int LP_INIT_DIV_RAW = (P_CLK_HZ + 2 * P_INIT_HZ - 1) / (2 * P_INIT_HZ); // Init division raw constant
    localparam int LP_TRANSFER_DIV_RAW = (P_CLK_HZ + 2 * P_TRANSFER_HZ - 1) / (2 * P_TRANSFER_HZ); // Transfer division raw constant
    localparam int LP_INIT_DIV = LP_INIT_DIV_RAW > 0 ? LP_INIT_DIV_RAW : 1; // Clock division factor for init
    localparam int LP_TRANSFER_DIV = LP_TRANSFER_DIV_RAW > 0 ? LP_TRANSFER_DIV_RAW : 1; // Clock division factor for transfer

    typedef enum logic [ 4: 0] {
        ST_IDLE,
        ST_POWERUP,
        ST_PREPARE,
        ST_SEND,
        ST_RELEASE,
        ST_WAIT_RESPONSE,
        ST_RECEIVE_RESPONSE,
        ST_CHECK_RESPONSE,
        ST_WAIT_SELECT_BUSY,
        ST_COMMAND_GAP,
        ST_WAIT_DATA,
        ST_READ_DATA,
        ST_READ_CRC,
        ST_READ_END,
        ST_WRITE_GAP,
        ST_WRITE_START,
        ST_WRITE_DATA,
        ST_WRITE_CRC,
        ST_WRITE_END,
        ST_WRITE_RELEASE,
        ST_WAIT_WRITE_TOKEN,
        ST_WRITE_TOKEN_BITS,
        ST_WRITE_TOKEN_END,
        ST_WRITE_BUSY,
        ST_FINISH,
        ST_ERROR
    } sd_host_state_t;

    typedef enum logic [ 3: 0] {
        SEQ_CMD0,
        SEQ_CMD8,
        SEQ_CMD55_INIT,
        SEQ_ACMD41,
        SEQ_CMD2,
        SEQ_CMD3,
        SEQ_CMD7,
        SEQ_CMD16,
        SEQ_CMD55_BUS,
        SEQ_ACMD6,
        SEQ_CMD17,
        SEQ_CMD24
    } sd_sequence_state_t;

    sd_host_state_t state;
    sd_sequence_state_t sd_sequence_state;
    logic initialized, high_capacity, speed_up_pending, start_d, latched_write;
    logic sd_clk;
    logic [31: 0] clock_count;
    wire logic [31: 0] clock_divisor = initialized ? 32'(LP_TRANSFER_DIV) : 32'(LP_INIT_DIV);
    logic sd_rise, sd_fall;
    logic [ 5: 0] command_index;
    logic [31: 0] command_argument;
    logic [39: 0] command_body;
    logic [47: 0] command_frame;
    logic [ 5: 0] transmit_index;
    logic transmit_started;
    logic [135: 0] response;
    logic [ 7: 0] response_count, response_length;
    logic response_bad;
    logic [31: 0] wait_count, init_attempts;
    logic [ 7: 0] power_clocks;
    logic [ 3: 0] gap_clocks;
    logic [15: 0] relative_address;
    logic [31: 0] latched_lba;
    logic [ 8: 0] byte_index;
    logic [ 3: 0] high_nibble;
    logic low_nibble;
    logic [15: 0] data_crc [0:3];
    logic [ 4: 0] crc_index;
    logic crc_bad;
    logic [ 3: 0] write_nibble;
    logic [ 2: 0] write_status;
    logic [ 1: 0] write_status_bits;
    logic write_busy_seen;

    function automatic logic [ 6: 0] crc7_40(input logic [39: 0] value);
        logic [ 6: 0] crc;
        logic feedback;
        crc = 7'h00;
        for (int i = 39; i >= 0; i--) begin
            feedback = crc[6] ^ value[i];
            crc = {crc[ 5: 0], 1'b0} ^ (feedback ? 7'h09 : 7'h00);
        end
        return crc;
    endfunction

    function automatic logic [ 6: 0] crc7_120(input logic [119: 0] value);
        logic [ 6: 0] crc;
        logic feedback;
        crc = 7'h00;
        for (int i = 119; i >= 0; i--) begin
            feedback = crc[6] ^ value[i];
            crc = {crc[ 5: 0], 1'b0} ^ (feedback ? 7'h09 : 7'h00);
        end
        return crc;
    endfunction

    function automatic logic [15: 0] crc16_bit(input logic [15: 0] crc, input logic data_bit);
        logic feedback;
        feedback = crc[15] ^ data_bit;
        return {crc[14: 0], 1'b0} ^ (feedback ? 16'h1021 : 16'h0000);
    endfunction

    assign sd_rise = (clock_count == clock_divisor - 32'd1) && !sd_clk;
    assign sd_fall = (clock_count == clock_divisor - 32'd1) && sd_clk;
    assign o_sdcard_native_host_4bit_phy_clk = sd_clk;
    assign o_write_addr = byte_index;
    assign write_nibble = low_nibble ? i_write_data[ 3: 0] : i_write_data[ 7: 4];
    assign o_busy = (state != ST_IDLE);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sd_clk      <= 1'b0;
            clock_count <= 32'h00000000;
        end else if (clock_count >= clock_divisor - 32'd1) begin
            clock_count <= 32'h00000000;
            sd_clk <= ~sd_clk;
        end else begin
            clock_count <= clock_count + 32'd1;
        end
    end

    always_comb begin
        command_index = 6'd0;
        command_argument = 32'h00000000;
        case (sd_sequence_state)
            SEQ_CMD0: command_index = 6'd0;
            SEQ_CMD8: begin
                command_index = 6'd8;
                command_argument = 32'h000001aa;
            end
            SEQ_CMD55_INIT: command_index = 6'd55;
            SEQ_ACMD41: begin
                command_index = 6'd41;
                command_argument = 32'h40ff8000;
            end
            SEQ_CMD2: command_index = 6'd2;
            SEQ_CMD3: command_index = 6'd3;
            SEQ_CMD7: begin
                command_index = 6'd7;
                command_argument = {relative_address, 16'h0000};
            end
            SEQ_CMD16: begin
                command_index = 6'd16;
                command_argument = 32'd512;
            end
            SEQ_CMD55_BUS: begin
                command_index = 6'd55;
                command_argument = {relative_address, 16'h0000};
            end
            SEQ_ACMD6: begin
                command_index = 6'd6;
                command_argument = 32'h00000002;
            end
            SEQ_CMD17: begin
                command_index = 6'd17;
                command_argument = high_capacity ? latched_lba : latched_lba << 9;
            end
            SEQ_CMD24: begin
                command_index = 6'd24;
                command_argument = high_capacity ? latched_lba : latched_lba << 9;
            end
            default: begin end
        endcase
        command_body = {2'b01, command_index, command_argument};
    end

    wire logic cond_sd_sequence_state_eq = sd_sequence_state == SEQ_CMD2;
    wire logic cond_response_ne = response[47: 46] != 2'b00 || !response[0];
    wire logic cond_sd_sequence_state_eq_2 = sd_sequence_state == SEQ_ACMD41;
    wire logic cond_response_ne_2 = response[45: 40] != 6'h3f || response[ 7: 1] != 7'h7f;
    wire logic cond_sd_sequence_state_eq_3 = sd_sequence_state == SEQ_CMD8 && response[19: 8] != 12'h1aa;
    wire logic cond_sd_sequence_state_eq_4 = sd_sequence_state == SEQ_CMD3 && response[23: 21] != 3'b000;
    wire logic cond_sd_sequence_state_eq_5 = |((sd_sequence_state == SEQ_CMD55_INIT || sd_sequence_state == SEQ_CMD55_BUS ||
                 sd_sequence_state == SEQ_CMD7 || sd_sequence_state == SEQ_CMD16 ||
                 sd_sequence_state == SEQ_ACMD6 || sd_sequence_state == SEQ_CMD17 ||
                 sd_sequence_state == SEQ_CMD24) &&
                ((response[39: 8] & 32'hfff9a000) != 32'h00000000));
    wire logic cond_sd_sequence_state_eq_6 = (sd_sequence_state == SEQ_CMD55_INIT || sd_sequence_state == SEQ_CMD55_BUS) && !response[13];

    always_comb begin
        response_bad = 1'b0;
        if (cond_sd_sequence_state_eq) begin
            if (response[135: 128] != 8'h3f || !response[0] ||
                response[ 7: 1] != crc7_120(response[127: 8]))
                response_bad = 1'b1;
        end else begin
            if (cond_response_ne)
                response_bad = 1'b1;
            if (cond_sd_sequence_state_eq_2) begin
                if (cond_response_ne_2)
                    response_bad = 1'b1;
            end else if (response[45: 40] != command_index ||
                         response[ 7: 1] != crc7_40(response[47: 8])) begin
                response_bad = 1'b1;
            end
            if (cond_sd_sequence_state_eq_3)
                response_bad = 1'b1;
            if (cond_sd_sequence_state_eq_4)
                response_bad = 1'b1;
            if (cond_sd_sequence_state_eq_5)
                response_bad = 1'b1;
            if (cond_sd_sequence_state_eq_6)
                response_bad = 1'b1;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= ST_IDLE;
            sd_sequence_state <= SEQ_CMD0;
            initialized <= 1'b0;
            high_capacity <= 1'b0;
            speed_up_pending <= 1'b0;
            start_d <= 1'b0;
            latched_write <= 1'b0;
            latched_lba <= 32'h00000000;
            relative_address <= 16'h0000;
            command_frame <= 48'h000000000000;
            transmit_index <= 6'h00;
            transmit_started <= 1'b0;
            response <= 136'h0;
            response_count <= 8'h00;
            response_length <= 8'd48;
            wait_count <= 32'h00000000;
            init_attempts <= 32'h00000000;
            power_clocks <= 8'h00;
            gap_clocks <= 4'h0;
            byte_index <= 9'h000;
            high_nibble <= 4'h0;
            low_nibble <= 1'b0;
            crc_index <= 5'h00;
            crc_bad <= 1'b0;
            write_status <= 3'b000;
            write_status_bits <= 2'b00;
            write_busy_seen <= 1'b0;
            o_done <= 1'b0;
            o_err <= 1'b0;
            o_payload_we <= 1'b0;
            o_payload_addr <= 9'h000;
            o_payload_data <= 8'h00;
            o_sdcard_native_host_4bit_phy_cmd_out <= 1'b1;
            o_sdcard_native_host_4bit_phy_cmd_oe <= 1'b0;
            o_sdcard_native_host_4bit_phy_dat_out <= 4'hf;
            o_sdcard_native_host_4bit_phy_dat_oe <= 1'b0;
            for (int i = 0; i < 4; i++) data_crc[i] <= 16'h0000;
        end else begin
            start_d <= i_start;
            o_done <= 1'b0;
            o_err <= 1'b0;
            o_payload_we <= 1'b0;
            case (state)
                ST_IDLE: begin
                    o_sdcard_native_host_4bit_phy_cmd_oe <= 1'b0;
                    o_sdcard_native_host_4bit_phy_cmd_out <= 1'b1;
                    o_sdcard_native_host_4bit_phy_dat_oe <= 1'b0;
                    o_sdcard_native_host_4bit_phy_dat_out <= 4'hf;
                    if (i_start && !start_d) begin
                        latched_lba <= i_lba;
                        latched_write <= i_write;
                        if (initialized) begin
                            sd_sequence_state <= i_write ? SEQ_CMD24 : SEQ_CMD17;
                            state <= ST_PREPARE;
                        end else begin
                            sd_sequence_state <= SEQ_CMD0;
                            power_clocks <= 8'h00;
                            init_attempts <= 32'h00000000;
                            state <= ST_POWERUP;
                        end
                    end
                end
                ST_POWERUP: begin
                    if (sd_rise) begin
                        if (power_clocks == 8'd79) begin
                            power_clocks <= 8'h00;
                            state <= ST_PREPARE;
                        end else power_clocks <= power_clocks + 8'd1;
                    end
                end
                ST_PREPARE: begin
                    command_frame <= {command_body, crc7_40(command_body), 1'b1};
                    transmit_index <= 6'd47;
                    transmit_started <= 1'b0;
                    state <= ST_SEND;
                end
                ST_SEND: begin
                    if (sd_fall) begin
                        o_sdcard_native_host_4bit_phy_cmd_oe <= 1'b1;
                        o_sdcard_native_host_4bit_phy_cmd_out <= command_frame[transmit_index];
                        transmit_started <= 1'b1;
                    end
                    if (sd_rise && transmit_started) begin
                        if (transmit_index == 6'd0)
                            state <= ST_RELEASE;
                        else
                            transmit_index <= transmit_index - 6'd1;
                    end
                end
                ST_RELEASE: begin
                    if (sd_fall) begin
                        o_sdcard_native_host_4bit_phy_cmd_oe <= 1'b0;
                        o_sdcard_native_host_4bit_phy_cmd_out <= 1'b1;
                        if (sd_sequence_state == SEQ_CMD0) begin
                            sd_sequence_state <= SEQ_CMD8;
                            gap_clocks <= 4'h0;
                            state <= ST_COMMAND_GAP;
                        end else begin
                            response_count <= 8'h00;
                            response_length <= sd_sequence_state == SEQ_CMD2 ? 8'd136 : 8'd48;
                            response <= 136'h0;
                            wait_count <= 32'h00000000;
                            state <= ST_WAIT_RESPONSE;
                        end
                    end
                end
                ST_WAIT_RESPONSE: begin
                    if (sd_rise) begin
                        if (!i_sdcard_native_host_4bit_phy_cmd_in) begin
                            response <= 136'h0;
                            response_count <= 8'd1;
                            state <= ST_RECEIVE_RESPONSE;
                        end else if (wait_count >= 32'(P_RESPONSE_TIMEOUT)) begin
                            state <= ST_ERROR;
                        end else wait_count <= wait_count + 32'd1;
                    end
                end
                ST_RECEIVE_RESPONSE: begin
                    if (sd_rise) begin
                        response <= {response[134: 0], i_sdcard_native_host_4bit_phy_cmd_in};
                        if (response_count == response_length - 8'd1)
                            state <= ST_CHECK_RESPONSE;
                        else
                            response_count <= response_count + 8'd1;
                    end
                end
                ST_CHECK_RESPONSE: begin
                    if (response_bad) begin
                        state <= ST_ERROR;
                    end else if (sd_sequence_state == SEQ_CMD17) begin
                        wait_count <= 32'h00000000;
                        state <= ST_WAIT_DATA;
                    end else if (sd_sequence_state == SEQ_CMD24) begin
                        gap_clocks <= 4'h0;
                        state <= ST_WRITE_GAP;
                    end else begin
                        gap_clocks <= 4'h0;
                        state <= ST_COMMAND_GAP;
                        case (sd_sequence_state)
                            SEQ_CMD8      : sd_sequence_state <= SEQ_CMD55_INIT;
                            SEQ_CMD55_INIT: sd_sequence_state <= SEQ_ACMD41;
                            SEQ_ACMD41: begin
                                if (response[39]) begin
                                    high_capacity <= response[38];
                                    sd_sequence_state <= SEQ_CMD2;
                                end else if (init_attempts >= 32'(P_INIT_ATTEMPTS)) begin
                                    state <= ST_ERROR;
                                end else begin
                                    init_attempts <= init_attempts + 32'd1;
                                    sd_sequence_state <= SEQ_CMD55_INIT;
                                end
                            end
                            SEQ_CMD2: sd_sequence_state <= SEQ_CMD3;
                            SEQ_CMD3: begin
                                relative_address <= response[39: 24];
                                sd_sequence_state <= SEQ_CMD7;
                            end
                            SEQ_CMD7: begin
                                sd_sequence_state <= high_capacity ? SEQ_CMD55_BUS : SEQ_CMD16;
                                wait_count <= 32'h00000000;
                                state <= ST_WAIT_SELECT_BUSY;
                            end
                            SEQ_CMD16    : sd_sequence_state <= SEQ_CMD55_BUS;
                            SEQ_CMD55_BUS: sd_sequence_state <= SEQ_ACMD6;
                            SEQ_ACMD6: begin
                                sd_sequence_state <= latched_write ? SEQ_CMD24 : SEQ_CMD17;
                                speed_up_pending <= 1'b1;
                            end
                            default: state <= ST_ERROR;
                        endcase
                    end
                end
                ST_WAIT_SELECT_BUSY: begin
                    if (sd_rise) begin
                        if (i_sdcard_native_host_4bit_phy_dat_in[0]) begin
                            gap_clocks <= 4'h0;
                            state <= ST_COMMAND_GAP;
                        end else if (wait_count >= 32'(P_DATA_TIMEOUT)) begin
                            state <= ST_ERROR;
                        end else wait_count <= wait_count + 32'd1;
                    end
                end
                ST_COMMAND_GAP: begin
                    if (sd_rise) begin
                        if (gap_clocks == 4'd7) begin
                            if (speed_up_pending) begin
                                initialized <= 1'b1;
                                speed_up_pending <= 1'b0;
                            end
                            state <= ST_PREPARE;
                        end else gap_clocks <= gap_clocks + 4'd1;
                    end
                end
                ST_WAIT_DATA: begin
                    if (sd_rise) begin
                        if (i_sdcard_native_host_4bit_phy_dat_in == 4'h0) begin
                            byte_index <= 9'h000;
                            low_nibble <= 1'b0;
                            crc_bad <= 1'b0;
                            for (int i = 0; i < 4; i++) data_crc[i] <= 16'h0000;
                            state <= ST_READ_DATA;
                        end else if (wait_count >= 32'(P_DATA_TIMEOUT)) begin
                            state <= ST_ERROR;
                        end else wait_count <= wait_count + 32'd1;
                    end
                end
                ST_READ_DATA: begin
                    if (sd_rise) begin
                        for (int i = 0; i < 4; i++)
                            data_crc[i] <= crc16_bit(data_crc[i], i_sdcard_native_host_4bit_phy_dat_in[i]);
                        if (!low_nibble) begin
                            high_nibble <= i_sdcard_native_host_4bit_phy_dat_in;
                            low_nibble <= 1'b1;
                        end else begin
                            o_payload_we <= 1'b1;
                            o_payload_addr <= byte_index;
                            o_payload_data <= {high_nibble, i_sdcard_native_host_4bit_phy_dat_in};
                            low_nibble <= 1'b0;
                            if (byte_index == 9'd511) begin
                                crc_index <= 5'h00;
                                state <= ST_READ_CRC;
                            end else byte_index <= byte_index + 9'd1;
                        end
                    end
                end
                ST_READ_CRC: begin
                    if (sd_rise) begin
                        for (int i = 0; i < 4; i++) begin
                            if (i_sdcard_native_host_4bit_phy_dat_in[i] != data_crc[i][15 - crc_index])
                                crc_bad <= 1'b1;
                        end
                        if (crc_index == 5'd15)
                            state <= ST_READ_END;
                        else crc_index <= crc_index + 5'd1;
                    end
                end
                ST_READ_END: begin
                    if (sd_rise) begin
                        if (crc_bad || i_sdcard_native_host_4bit_phy_dat_in != 4'hf)
                            state <= ST_ERROR;
                        else
                            state <= ST_FINISH;
                    end
                end
                ST_WRITE_GAP: begin
                    if (sd_rise) begin
                        if (gap_clocks == 4'd7)
                            state <= ST_WRITE_START;
                        else gap_clocks <= gap_clocks + 4'd1;
                    end
                end
                ST_WRITE_START: begin
                    if (sd_fall) begin
                        o_sdcard_native_host_4bit_phy_dat_oe <= 1'b1;
                        o_sdcard_native_host_4bit_phy_dat_out <= 4'h0;
                        byte_index <= 9'h000;
                        low_nibble <= 1'b0;
                        for (int i = 0; i < 4; i++) data_crc[i] <= 16'h0000;
                        state <= ST_WRITE_DATA;
                    end
                end
                ST_WRITE_DATA: begin
                    if (sd_fall) begin
                        o_sdcard_native_host_4bit_phy_dat_out <= write_nibble;
                        for (int i = 0; i < 4; i++)
                            data_crc[i] <= crc16_bit(data_crc[i], write_nibble[i]);
                        if (!low_nibble) begin
                            low_nibble <= 1'b1;
                        end else begin
                            low_nibble <= 1'b0;
                            if (byte_index == 9'd511) begin
                                crc_index <= 5'h00;
                                state <= ST_WRITE_CRC;
                            end else byte_index <= byte_index + 9'd1;
                        end
                    end
                end
                ST_WRITE_CRC: begin
                    if (sd_fall) begin
                        for (int i = 0; i < 4; i++)
                            o_sdcard_native_host_4bit_phy_dat_out[i] <= data_crc[i][15 - crc_index];
                        if (crc_index == 5'd15)
                            state <= ST_WRITE_END;
                        else crc_index <= crc_index + 5'd1;
                    end
                end
                ST_WRITE_END: begin
                    if (sd_fall) begin
                        o_sdcard_native_host_4bit_phy_dat_out <= 4'hf;
                        state <= ST_WRITE_RELEASE;
                    end
                end
                ST_WRITE_RELEASE: begin
                    if (sd_fall) begin
                        o_sdcard_native_host_4bit_phy_dat_oe <= 1'b0;
                        wait_count <= 32'h00000000;
                        state <= ST_WAIT_WRITE_TOKEN;
                    end
                end
                ST_WAIT_WRITE_TOKEN: begin
                    if (sd_rise) begin
                        if (!i_sdcard_native_host_4bit_phy_dat_in[0]) begin
                            write_status <= 3'b000;
                            write_status_bits <= 2'b00;
                            state <= ST_WRITE_TOKEN_BITS;
                        end else if (wait_count >= 32'(P_RESPONSE_TIMEOUT)) begin
                            state <= ST_ERROR;
                        end else wait_count <= wait_count + 32'd1;
                    end
                end
                ST_WRITE_TOKEN_BITS: begin
                    if (sd_rise) begin
                        write_status <= {write_status[ 1: 0], i_sdcard_native_host_4bit_phy_dat_in[0]};
                        if (write_status_bits == 2'd2)
                            state <= ST_WRITE_TOKEN_END;
                        else write_status_bits <= write_status_bits + 2'd1;
                    end
                end
                ST_WRITE_TOKEN_END: begin
                    if (sd_rise) begin
                        if (!i_sdcard_native_host_4bit_phy_dat_in[0] || write_status != 3'b010) begin
                            state <= ST_ERROR;
                        end else begin
                            wait_count <= 32'h00000000;
                            write_busy_seen <= 1'b0;
                            state <= ST_WRITE_BUSY;
                        end
                    end
                end
                ST_WRITE_BUSY: begin
                    if (sd_rise) begin
                        if (!i_sdcard_native_host_4bit_phy_dat_in[0])
                            write_busy_seen <= 1'b1;
                        else if (write_busy_seen || wait_count >= 32'd8)
                            state <= ST_FINISH;
                        if (wait_count >= 32'(P_DATA_TIMEOUT))
                            state <= ST_ERROR;
                        else wait_count <= wait_count + 32'd1;
                    end
                end
                ST_FINISH: begin
                    o_done <= 1'b1;
                    state <= ST_IDLE;
                end
                ST_ERROR: begin
                    o_err <= 1'b1;
                    initialized <= 1'b0;
                    speed_up_pending <= 1'b0;
                    o_sdcard_native_host_4bit_phy_cmd_oe <= 1'b0;
                    o_sdcard_native_host_4bit_phy_cmd_out <= 1'b1;
                    o_sdcard_native_host_4bit_phy_dat_oe <= 1'b0;
                    o_sdcard_native_host_4bit_phy_dat_out <= 4'hf;
                    state <= ST_IDLE;
                end
                default: state <= ST_ERROR;
            endcase
        end
    end

endmodule
