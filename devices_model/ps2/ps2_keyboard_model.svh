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
//  File        : ps2_keyboard_model.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Open-drain PS/2 keyboard framing and common command model
// ============================================================================

`ifndef OPENX86_PS2_KEYBOARD_MODEL
`define OPENX86_PS2_KEYBOARD_MODEL
module ps2_keyboard_model #(
    parameter int P_HALF_CYCLES = 1250,
    parameter int P_INHIBIT_CYCLES = 5000,
    parameter bit P_IS_MOUSE = 1'b0
) (
    input  logic         i_ps2_clk,
    input  logic         i_ps2_data,
    input  logic         i_send_valid,
    input  logic [ 7: 0] i_send_byte,
    output logic         o_send_ready,
    output logic         o_clk_drive_low,
    output logic         o_data_drive_low,
    output logic         o_command_strobe,
    output logic [ 7: 0] o_command,
    output logic         o_frame_error,
    input  logic         clk,
    input  logic         rst_n
);

    typedef enum logic [3: 0] {
        ST_IDLE,
        ST_SEND_SETUP,
        ST_SEND_LOW,
        ST_SEND_HIGH,
        ST_RECEIVE_SETUP,
        ST_RECEIVE_LOW,
        ST_RECEIVE_HIGH,
        ST_ACK_SETUP,
        ST_ACK_LOW,
        ST_ACK_HIGH
    } keyboard_state_t;

    keyboard_state_t state;
    logic [ 7: 0] queue [0:7];
    logic [ 2: 0] queue_head, queue_tail;
    logic [ 3: 0] queue_count;
    logic [10: 0] tx_frame, rx_frame;
    logic [ 3: 0] bit_index;
    logic [ 7: 0] parameter_command;
    logic frame_valid;
    logic reporting_enabled;
    int unsigned timer;
    int unsigned inhibit_cycles;

    assign o_send_ready = reporting_enabled && queue_count < 4'd8;

    task automatic enqueue(input logic [ 7: 0] value);
        if (queue_count >= 4'd8)
            $fatal(1, "PS/2 keyboard response queue overflow");
        queue[queue_tail] = value;
        queue_tail = queue_tail + 3'd1;
        queue_count = queue_count + 4'd1;
    endtask

    task automatic respond_to_command(input logic [ 7: 0] command_byte);
        if (!frame_valid) begin
            enqueue(8'hfe);
        end else if (parameter_command != 8'h00) begin
            enqueue(8'hfa);
            if (parameter_command == 8'hf0 && command_byte == 8'h00)
                enqueue(8'h02);
            parameter_command = 8'h00;
        end else begin
            case (command_byte)
                8'hff: begin
                    enqueue(8'hfa);
                    enqueue(8'haa);
                    if (P_IS_MOUSE) enqueue(8'h00);
                    reporting_enabled = !P_IS_MOUSE;
                end
                8'hf2: begin
                    enqueue(8'hfa);
                    if (P_IS_MOUSE)
                        enqueue(8'h00);
                    else begin
                        enqueue(8'hab);
                        enqueue(8'h83);
                    end
                end
                8'hee: begin
                    if (P_IS_MOUSE) enqueue(8'hfe);
                    else enqueue(8'hee);
                end
                8'hf3: begin
                    enqueue(8'hfa);
                    parameter_command = command_byte;
                end
                8'hf0: begin
                    enqueue(8'hfa);
                    if (!P_IS_MOUSE) parameter_command = command_byte;
                end
                8'hed: begin
                    if (P_IS_MOUSE) enqueue(8'hfe);
                    else begin
                        enqueue(8'hfa);
                        parameter_command = command_byte;
                    end
                end
                8'he8: begin
                    if (P_IS_MOUSE) begin
                        enqueue(8'hfa);
                        parameter_command = command_byte;
                    end else enqueue(8'hfe);
                end
                8'hf4: begin
                    enqueue(8'hfa);
                    reporting_enabled = 1'b1;
                end
                8'hf5: begin
                    enqueue(8'hfa);
                    reporting_enabled = 1'b0;
                end
                8'hf6: begin
                    enqueue(8'hfa);
                    reporting_enabled = !P_IS_MOUSE;
                end
                8'he6, 8'he7, 8'hea: begin
                    if (P_IS_MOUSE) enqueue(8'hfa);
                    else enqueue(8'hfe);
                end
                8'heb: begin
                    if (P_IS_MOUSE) begin
                        enqueue(8'hfa);
                        enqueue(8'h08);
                        enqueue(8'h00);
                        enqueue(8'h00);
                    end else enqueue(8'hfe);
                end
                default: enqueue(8'hfe);
            endcase
        end
    endtask

    always @(posedge clk or negedge rst_n) begin
        logic [ 7: 0] next_byte;
        if (!rst_n) begin
            state             = ST_IDLE;
            queue_head        = 3'h0;
            queue_tail        = 3'h0;
            queue_count       = 4'h0;
            tx_frame          = 11'h000;
            rx_frame          = 11'h000;
            bit_index         = 4'h0;
            parameter_command = 8'h00;
            frame_valid       = 1'b0;
            reporting_enabled = !P_IS_MOUSE;
            timer             = 0;
            inhibit_cycles    = 0;
            o_clk_drive_low   = 1'b0;
            o_data_drive_low  = 1'b0;
            o_command_strobe  = 1'b0;
            o_command         = 8'h00;
            o_frame_error     = 1'b0;
        end else begin
            o_command_strobe = 1'b0;
            o_frame_error = 1'b0;
            if (i_send_valid && o_send_ready)
                enqueue(i_send_byte);
            if (!i_ps2_clk && !o_clk_drive_low) begin
                if (inhibit_cycles < P_INHIBIT_CYCLES)
                    inhibit_cycles = inhibit_cycles + 1;
            end else if (i_ps2_clk && i_ps2_data) begin
                inhibit_cycles = 0;
            end
            case (state)
                ST_IDLE: begin
                    o_clk_drive_low  = 1'b0;
                    o_data_drive_low = 1'b0;
                    if (i_ps2_clk && !i_ps2_data && inhibit_cycles >= P_INHIBIT_CYCLES) begin
                        inhibit_cycles = 0;
                        rx_frame = 11'h000;
                        bit_index = 4'h0;
                        timer = P_HALF_CYCLES;
                        state = ST_RECEIVE_SETUP;
                    end else if (i_ps2_clk && i_ps2_data && queue_count != 0) begin
                        next_byte = queue[queue_head];
                        queue_head = queue_head + 3'd1;
                        queue_count = queue_count - 4'd1;
                        tx_frame = {1'b1, ~(^next_byte), next_byte, 1'b0};
                        bit_index = 4'h0;
                        o_data_drive_low = 1'b1;
                        timer = P_HALF_CYCLES;
                        state = ST_SEND_SETUP;
                    end
                end
                ST_SEND_SETUP: begin
                    if (timer != 0) timer = timer - 1;
                    else if (i_ps2_clk) begin
                        o_clk_drive_low = 1'b1;
                        timer = P_HALF_CYCLES;
                        state = ST_SEND_LOW;
                    end
                end
                ST_SEND_LOW: begin
                    if (timer != 0) timer = timer - 1;
                    else begin
                        o_clk_drive_low = 1'b0;
                        timer = P_HALF_CYCLES;
                        state = ST_SEND_HIGH;
                    end
                end
                ST_SEND_HIGH: begin
                    if (timer != 0) timer = timer - 1;
                    else if (i_ps2_clk) begin
                        if (bit_index == 4'd10) begin
                            o_data_drive_low = 1'b0;
                            state = ST_IDLE;
                        end else begin
                            bit_index = bit_index + 4'd1;
                            o_data_drive_low = !tx_frame[bit_index];
                            timer = P_HALF_CYCLES;
                            state = ST_SEND_SETUP;
                        end
                    end
                end
                ST_RECEIVE_SETUP: begin
                    if (timer != 0) timer = timer - 1;
                    else begin
                        rx_frame[bit_index] = i_ps2_data;
                        o_clk_drive_low = 1'b1;
                        timer = P_HALF_CYCLES;
                        state = ST_RECEIVE_LOW;
                    end
                end
                ST_RECEIVE_LOW: begin
                    if (timer != 0) timer = timer - 1;
                    else begin
                        o_clk_drive_low = 1'b0;
                        timer = P_HALF_CYCLES;
                        state = ST_RECEIVE_HIGH;
                    end
                end
                ST_RECEIVE_HIGH: begin
                    if (timer != 0) timer = timer - 1;
                    else if (bit_index == 4'd10) begin
                        frame_valid = !rx_frame[0] && rx_frame[10] && (^{rx_frame[ 9: 1]});
                        o_command = rx_frame[ 8: 1];
                        o_command_strobe = frame_valid;
                        o_frame_error = !frame_valid;
                        o_data_drive_low = 1'b1;
                        timer = P_HALF_CYCLES;
                        state = ST_ACK_SETUP;
                    end else begin
                        bit_index = bit_index + 4'd1;
                        timer = P_HALF_CYCLES;
                        state = ST_RECEIVE_SETUP;
                    end
                end
                ST_ACK_SETUP: begin
                    if (timer != 0) timer = timer - 1;
                    else begin
                        o_clk_drive_low = 1'b1;
                        timer = P_HALF_CYCLES;
                        state = ST_ACK_LOW;
                    end
                end
                ST_ACK_LOW: begin
                    if (timer != 0) timer = timer - 1;
                    else begin
                        o_clk_drive_low = 1'b0;
                        timer = P_HALF_CYCLES;
                        state = ST_ACK_HIGH;
                    end
                end
                ST_ACK_HIGH: begin
                    if (timer != 0) timer = timer - 1;
                    else begin
                        o_data_drive_low = 1'b0;
                        respond_to_command(o_command);
                        state = ST_IDLE;
                    end
                end
                default: state = ST_IDLE;
            endcase
        end
    end

endmodule
`endif
