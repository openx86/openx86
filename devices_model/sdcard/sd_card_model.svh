// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : sd_card_model.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : SDHC native initialization and single-block transfer model
// ============================================================================

`ifndef OPENX86_SD_CARD_MODEL
`define OPENX86_SD_CARD_MODEL
module sd_card_model #(
    parameter int P_SECTORS = 8,
    parameter int P_INITIAL_BUSY_RESPONSES = 1,
    parameter int P_RESPONSE_DELAY = 2,
    parameter int P_WRITE_BUSY_CYCLES = 8
) (
    input  logic         i_sd_clk,
    input  logic         i_cmd,
    input  logic         i_host_cmd_oe,
    input  logic [ 3: 0] i_dat,
    input  logic         i_host_dat_oe,
    input  logic         i_corrupt_data_crc,
    output logic         o_cmd,
    output logic         o_cmd_oe,
    output logic [ 3: 0] o_dat,
    output logic         o_dat_oe,
    input  logic         clk,
    input  logic         rst_n
);

    typedef enum logic [2: 0] {
        CARD_IDLE,
        CARD_READY,
        CARD_IDENT,
        CARD_STANDBY,
        CARD_TRANSFER
    } card_state_t;

    card_state_t card_state;
    logic [ 7: 0] image [0:P_SECTORS * 512 - 1];
    logic [47: 0] command_shift;
    int unsigned command_bits;
    int unsigned idle_clocks;
    int unsigned acmd41_count;
    logic app_command;
    logic bus_width_4;
    logic [15: 0] relative_address;
    logic [135: 0] response;
    int unsigned response_bits;
    int unsigned response_delay;
    logic response_pending;
    logic data_armed;
    int unsigned data_delay;
    int unsigned data_index;
    logic [31: 0] read_lba;
    logic [15: 0] data_crc [0:3];
    logic [ 7: 0] write_buffer [0:511];
    logic [31: 0] write_lba;
    int unsigned write_phase, write_index, write_delay, write_busy_count;
    logic write_bad;

    function automatic logic [ 6: 0] crc7_40(input logic [39: 0] value);
        logic [ 6: 0] crc;
        logic feedback;
        crc = 7'h00;
        for (int i = 39; i >= 0; i--) begin
            feedback = crc[6] ^ value[i];
            crc = {crc[ 5: 0], 1'b0};
            if (feedback) crc = crc ^ 7'h09;
        end
        return crc;
    endfunction

    function automatic logic [15: 0] crc16_bit(input logic [15: 0] crc, input logic data_bit);
        logic feedback;
        logic [15: 0] next_crc;
        feedback = crc[15] ^ data_bit;
        next_crc = {crc[14: 0], 1'b0};
        if (feedback) next_crc = next_crc ^ 16'h1021;
        return next_crc;
    endfunction

    function automatic logic [ 6: 0] crc7_120(input logic [119: 0] value);
        logic [ 6: 0] crc;
        logic feedback;
        crc = 7'h00;
        for (int i = 119; i >= 0; i--) begin
            feedback = crc[6] ^ value[i];
            crc = {crc[ 5: 0], 1'b0};
            if (feedback) crc = crc ^ 7'h09;
        end
        return crc;
    endfunction

    task automatic respond48(input logic [ 5: 0] command, input logic [31: 0] payload,
                             input logic has_crc);
        logic [39: 0] body;
        body = {1'b0, 1'b0, command, payload};
        response = {88'h0, body, has_crc ? crc7_40(body) : 7'h7f, 1'b1};
        response_bits = 48;
        response_delay = P_RESPONSE_DELAY;
        response_pending = 1'b1;
    endtask

    task automatic process_command(input logic [47: 0] frame);
        logic [ 5: 0] command;
        logic [31: 0] argument;
        logic [31: 0] status;
        logic was_app;
        command = frame[45: 40];
        argument = frame[39: 8];
        if (frame[47: 46] != 2'b01 || !frame[0] || frame[ 7: 1] != crc7_40(frame[47: 8]))
            $fatal(1, "SD command framing or CRC7 error");
        if (response_pending || data_armed || write_phase != 0)
            $fatal(1, "SD host sent command while card was responding");
        was_app = app_command;
        if (command != 6'd55) app_command = 1'b0;
        status = 32'h00000900;
        case (command)
            6'd0: begin
                if (idle_clocks < 74) $fatal(1, "SD CMD0 before 74 initialization clocks");
                card_state = CARD_IDLE;
                app_command = 1'b0;
                bus_width_4 = 1'b0;
                acmd41_count = 0;
            end
            6'd8: begin
                if (card_state != CARD_IDLE || argument[11: 0] != 12'h1aa)
                    $fatal(1, "Invalid SD CMD8");
                respond48(6'd8, 32'h000001aa, 1'b1);
            end
            6'd55: begin
                app_command = 1'b1;
                respond48(6'd55, status | 32'h00000020, 1'b1);
            end
            6'd41: begin
                if (!was_app || card_state != CARD_IDLE || !argument[30])
                    $fatal(1, "Invalid SD ACMD41");
                acmd41_count = acmd41_count + 1;
                if (acmd41_count > P_INITIAL_BUSY_RESPONSES) begin
                    card_state = CARD_READY;
                    respond48(6'h3f, 32'hc0ff8000, 1'b0);
                end else begin
                    respond48(6'h3f, 32'h40ff8000, 1'b0);
                end
            end
            6'd2: begin
                if (card_state != CARD_READY) $fatal(1, "SD CMD2 before ready");
                card_state = CARD_IDENT;
                response = {8'h3f, 120'h13579bdf2468ace0123456789abcde,
                            crc7_120(120'h13579bdf2468ace0123456789abcde), 1'b1};
                response_bits = 136;
                response_delay = P_RESPONSE_DELAY;
                response_pending = 1'b1;
            end
            6'd3: begin
                if (card_state != CARD_IDENT) $fatal(1, "SD CMD3 before identification");
                card_state = CARD_STANDBY;
                relative_address = 16'h1234;
                respond48(6'd3, {relative_address, 16'h0700}, 1'b1);
            end
            6'd7: begin
                if (card_state != CARD_STANDBY || argument[31: 16] != relative_address)
                    $fatal(1, "SD CMD7 selected the wrong card");
                card_state = CARD_TRANSFER;
                respond48(6'd7, status, 1'b1);
            end
            6'd6: begin
                if (!was_app || card_state != CARD_TRANSFER || argument[ 1: 0] != 2'b10)
                    $fatal(1, "Invalid SD ACMD6 bus-width selection");
                bus_width_4 = 1'b1;
                respond48(6'd6, status, 1'b1);
            end
            6'd17: begin
                if (card_state != CARD_TRANSFER || !bus_width_4 || argument >= P_SECTORS)
                    $fatal(1, "Invalid SD CMD17 sector request");
                read_lba = argument;
                data_armed = 1'b1;
                data_delay = 4;
                data_index = 0;
                for (int i = 0; i < 4; i++) data_crc[i] = 16'h0000;
                respond48(6'd17, status, 1'b1);
            end
            6'd24: begin
                if (card_state != CARD_TRANSFER || !bus_width_4 || argument >= P_SECTORS)
                    $fatal(1, "Invalid SD CMD24 sector request");
                write_lba = argument;
                write_phase = 1;
                write_index = 0;
                write_bad = 1'b0;
                for (int i = 0; i < 4; i++) data_crc[i] = 16'h0000;
                respond48(6'd24, status, 1'b1);
            end
            default: $fatal(1, "Unsupported SD command %0d", command);
        endcase
    endtask

    always @(posedge i_sd_clk or negedge i_sd_clk or negedge rst_n) begin : card_bus
        logic [47: 0] frame;
        logic [ 3: 0] nibble;
        logic [ 7: 0] value;
        if (!rst_n) begin
            card_state       = CARD_IDLE;
            command_shift    = 48'h000000000000;
            command_bits     = 0;
            idle_clocks      = 0;
            acmd41_count     = 0;
            app_command      = 1'b0;
            bus_width_4      = 1'b0;
            relative_address = 16'h0000;
            response         = 136'h0;
            response_bits    = 0;
            response_delay   = 0;
            response_pending = 1'b0;
            data_armed       = 1'b0;
            data_delay       = 0;
            data_index       = 0;
            read_lba         = 32'h00000000;
            write_lba        = 32'h00000000;
            write_phase      = 0;
            write_index      = 0;
            write_delay      = 0;
            write_busy_count = 0;
            write_bad        = 1'b0;
            o_cmd            = 1'b1;
            o_cmd_oe         = 1'b0;
            o_dat            = 4'hf;
            o_dat_oe         = 1'b0;
            for (int i = 0; i < 4; i++) data_crc[i] = 16'h0000;
        end else if (i_sd_clk) begin
            if (!i_host_cmd_oe && i_cmd && idle_clocks < 1000)
                idle_clocks = idle_clocks + 1;
            if (i_host_cmd_oe) begin
                if (command_bits == 0) begin
                    if (!i_cmd) begin
                        command_shift = 48'h000000000000;
                        command_bits = 1;
                    end
                end else begin
                    frame = {command_shift[46: 0], i_cmd};
                    command_shift = frame;
                    if (command_bits == 47) begin
                        command_bits = 0;
                        process_command(frame);
                    end else command_bits = command_bits + 1;
                end
            end
            if (i_host_dat_oe && o_dat_oe)
                $fatal(1, "SD data bus contention");
            if (!response_pending) begin
                case (write_phase)
                    1: begin
                        if (i_host_dat_oe) begin
                            if (i_dat != 4'h0) $fatal(1, "SD write start bits missing");
                            write_phase = 2;
                            write_index = 0;
                        end
                    end
                    2: begin
                        if (!i_host_dat_oe) $fatal(1, "SD write data ended early");
                        if ((write_index % 2) == 0)
                            write_buffer[write_index / 2][ 7: 4] = i_dat;
                        else
                            write_buffer[write_index / 2][ 3: 0] = i_dat;
                        for (int i = 0; i < 4; i++) data_crc[i] = crc16_bit(data_crc[i], i_dat[i]);
                        write_index = write_index + 1;
                        if (write_index == 1024) begin
                            write_index = 0;
                            write_phase = 3;
                        end
                    end
                    3: begin
                        if (!i_host_dat_oe) $fatal(1, "SD write CRC ended early");
                        for (int i = 0; i < 4; i++) begin
                            if (i_dat[i] != data_crc[i][15 - write_index]) write_bad = 1'b1;
                        end
                        write_index = write_index + 1;
                        if (write_index == 16) write_phase = 4;
                    end
                    4: begin
                        if (!i_host_dat_oe || i_dat != 4'hf)
                            $fatal(1, "SD write end bits missing");
                        if (!write_bad) begin
                            for (int i = 0; i < 512; i++)
                                image[int'(write_lba) * 512 + i] = write_buffer[i];
                        end
                        write_phase = 5;
                        write_delay = 1;
                        write_index = 0;
                    end
                    default: begin end
                endcase
            end
        end else begin
            if (response_pending) begin
                if (response_delay != 0) begin
                    response_delay = response_delay - 1;
                    o_cmd_oe = 1'b0;
                end else if (response_bits != 0) begin
                    o_cmd_oe = 1'b1;
                    o_cmd = response[response_bits - 1];
                    response_bits = response_bits - 1;
                end else begin
                    o_cmd_oe = 1'b0;
                    o_cmd = 1'b1;
                    response_pending = 1'b0;
                end
            end else if (data_armed) begin
                if (data_delay != 0) begin
                    data_delay = data_delay - 1;
                end else if (data_index == 0) begin
                    o_dat_oe = 1'b1;
                    o_dat = 4'h0;
                    data_index = 1;
                end else if (data_index <= 1024) begin
                    value = image[int'(read_lba) * 512 + int'((data_index - 1) / 2)];
                    nibble = data_index[0] ? value[ 7: 4] : value[ 3: 0];
                    o_dat = nibble;
                    for (int i = 0; i < 4; i++) data_crc[i] = crc16_bit(data_crc[i], nibble[i]);
                    data_index = data_index + 1;
                end else if (data_index <= 1040) begin
                    for (int i = 0; i < 4; i++) o_dat[i] = data_crc[i][1040 - data_index];
                    if (i_corrupt_data_crc && data_index == 1040) o_dat[0] = !o_dat[0];
                    data_index = data_index + 1;
                end else if (data_index == 1041) begin
                    o_dat = 4'hf;
                    data_index = data_index + 1;
                end else begin
                    o_dat_oe = 1'b0;
                    o_dat = 4'hf;
                    data_armed = 1'b0;
                end
            end else if (write_phase == 5) begin
                if (write_delay != 0) begin
                    write_delay = write_delay - 1;
                end else begin
                    o_dat_oe = 1'b1;
                    o_dat = 4'he;
                    write_index = 0;
                    write_phase = 6;
                end
            end else if (write_phase == 6) begin
                if (write_index < 3) begin
                    case (write_index)
                        0: o_dat = write_bad ? 4'hf : 4'he;
                        1: o_dat = write_bad ? 4'he : 4'hf;
                        default: o_dat = write_bad ? 4'hf : 4'he;
                    endcase
                    write_index = write_index + 1;
                end else begin
                    o_dat = 4'hf;
                    write_busy_count = write_bad ? 0 : P_WRITE_BUSY_CYCLES;
                    write_phase = 7;
                end
            end else if (write_phase == 7) begin
                if (write_busy_count != 0) begin
                    o_dat = 4'he;
                    write_busy_count = write_busy_count - 1;
                end else begin
                    o_dat = 4'hf;
                    o_dat_oe = 1'b0;
                    write_phase = 0;
                end
            end
        end
    end

endmodule
`endif
