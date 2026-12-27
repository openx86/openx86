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
//  File        : eeprom_24lc32_model.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : 24LC32A I2C EEPROM transaction, timing and write-cycle model
// ============================================================================

`ifndef OPENX86_24LC32_MODEL
`define OPENX86_24LC32_MODEL
// Cycle counts assume a 50 MHz model clock (20 ns per cycle) and 400 kHz I2C:
// tHIGH>=600ns (30), tLOW>=1300ns (65), tSU:DAT>=100ns (5),
// tSU:STA/tHD:STA/tSU:STO>=600ns (30), tBUF>=1300ns (65), tWC<=5ms (250000).
module eeprom_24lc32_model #(
    parameter logic [ 2: 0] P_DEVICE_ADDRESS        = 3'b000,
    parameter int           P_WRITE_CYCLES          = 250000,
    parameter int           P_MIN_SCL_HIGH_CYCLES   = 30,
    parameter int           P_MIN_SCL_LOW_CYCLES    = 65,
    parameter int           P_MIN_DATA_SETUP_CYCLES = 5,
    parameter int           P_MIN_START_SETUP_CYCLES = 30,
    parameter int           P_MIN_START_HOLD_CYCLES = 30,
    parameter int           P_MIN_STOP_SETUP_CYCLES = 30,
    parameter int           P_MIN_BUS_FREE_CYCLES   = 65
) (
    input  logic  i_scl,
    input  logic  i_sda,
    input  logic  i_wp,
    output logic  o_sda_drive_low,
    output logic  o_busy,
    input  logic  clk,
    input  logic  rst_n
);

    typedef enum logic [3: 0] {
        ST_IDLE,
        ST_CONTROL,
        ST_ADDR_HIGH,
        ST_ADDR_LOW,
        ST_WRITE_DATA,
        ST_ACK_SETUP,
        ST_ACK_RISE,
        ST_ACK_END,
        ST_READ_DATA,
        ST_READ_RELEASE,
        ST_READ_ACK,
        ST_READ_NEXT,
        ST_IGNORE
    } i2c_state_t;

    i2c_state_t state;
    i2c_state_t after_ack;
    logic [ 7: 0] mem [0:4095];
    logic [ 7: 0] page_data [0:31];
    logic [31: 0] page_valid;
    logic [ 6: 0] page_base;
    logic [11: 0] word_addr;
    logic [ 3: 0] address_high;
    logic [ 7: 0] shift_data;
    logic [ 7: 0] read_data;
    logic [ 3: 0] bit_count;
    logic prev_scl, prev_sda;
    logic acknowledge;
    logic pointer_valid;
    logic start_hold_active;
    logic bus_stopped;
    int unsigned busy_count;
    int unsigned scl_high_cycles;
    int unsigned scl_low_cycles;
    int unsigned scl_high_run;
    int unsigned sda_stable_cycles;
    int unsigned start_hold_cycles;
    int unsigned bus_free_cycles;

    assign o_busy = (busy_count != 0);

    initial begin
        for (int i = 0; i < 4096; i++)
            mem[i] = 8'hff;
    end

    always @(posedge clk or negedge rst_n) begin : serial_interface
        logic start_condition;
        logic stop_condition;
        logic scl_rise;
        logic scl_fall;
        logic sda_change;
        logic [ 7: 0] byte_value;
        if (!rst_n) begin
            state              = ST_IDLE;
            after_ack          = ST_IDLE;
            page_valid         = 32'h00000000;
            page_base          = 7'h00;
            word_addr          = 12'h000;
            address_high       = 4'h0;
            shift_data         = 8'h00;
            read_data          = 8'h00;
            bit_count          = 4'h0;
            prev_scl           = 1'b1;
            prev_sda           = 1'b1;
            acknowledge        = 1'b0;
            pointer_valid      = 1'b0;
            start_hold_active  = 1'b0;
            bus_stopped        = 1'b0;
            busy_count         = 0;
            scl_high_cycles    = 0;
            scl_low_cycles     = 0;
            scl_high_run       = 0;
            sda_stable_cycles  = 0;
            start_hold_cycles  = 0;
            bus_free_cycles    = 0;
            o_sda_drive_low    = 1'b0;
        end else begin
            start_condition = prev_sda && !i_sda && i_scl && prev_scl;
            stop_condition  = !prev_sda && i_sda && i_scl && prev_scl;
            scl_rise = !prev_scl && i_scl;
            scl_fall = prev_scl && !i_scl;
            sda_change = prev_sda != i_sda;
            if (busy_count != 0) busy_count = busy_count - 1;
            if (i_scl) begin
                scl_high_cycles = scl_high_cycles + 1;
                scl_high_run    = scl_high_run + 1;
                if (start_hold_active) start_hold_cycles = start_hold_cycles + 1;
                if (scl_rise) begin
                    if (state != ST_IDLE && scl_low_cycles < P_MIN_SCL_LOW_CYCLES)
                        $fatal(1, "24LC32 SCL low period is too short");
                    scl_high_cycles = 1;
                    scl_low_cycles  = 0;
                    if ((state == ST_CONTROL || state == ST_ADDR_HIGH ||
                         state == ST_ADDR_LOW || state == ST_WRITE_DATA ||
                         state == ST_READ_ACK) &&
                        sda_stable_cycles < P_MIN_DATA_SETUP_CYCLES)
                        $fatal(1, "24LC32 SDA setup to SCL rise is too short");
                end
            end else begin
                scl_low_cycles = scl_low_cycles + 1;
                scl_high_run   = 0;
                if (scl_fall) begin
                    if (state != ST_IDLE && scl_high_cycles < P_MIN_SCL_HIGH_CYCLES)
                        $fatal(1, "24LC32 SCL high period is too short");
                    if (start_hold_active && start_hold_cycles < P_MIN_START_HOLD_CYCLES)
                        $fatal(1, "24LC32 START hold time is too short");
                    scl_low_cycles    = 1;
                    scl_high_cycles   = 0;
                    start_hold_active = 1'b0;
                end
            end
            if (sda_change) sda_stable_cycles = 0;
            else if (!i_scl) sda_stable_cycles = sda_stable_cycles + 1;
            if (state == ST_IDLE && bus_stopped) bus_free_cycles = bus_free_cycles + 1;
            if (start_condition) begin
                if (bus_stopped && bus_free_cycles < P_MIN_BUS_FREE_CYCLES)
                    $fatal(1, "24LC32 bus free time is too short");
                if (scl_high_run < P_MIN_START_SETUP_CYCLES)
                    $fatal(1, "24LC32 START setup time is too short");
                state              = ST_CONTROL;
                shift_data         = 8'h00;
                bit_count          = 4'h0;
                page_valid         = 32'h00000000;
                o_sda_drive_low    = 1'b0;
                start_hold_active  = 1'b1;
                start_hold_cycles  = 0;
                bus_stopped        = 1'b0;
                bus_free_cycles    = 0;
            end else if (stop_condition) begin
                if (scl_high_run < P_MIN_STOP_SETUP_CYCLES)
                    $fatal(1, "24LC32 STOP setup time is too short");
                if (page_valid != 32'h00000000 && !i_wp) begin
                    for (int i = 0; i < 32; i++) begin
                        if (page_valid[i]) mem[{page_base, 5'(i)}] = page_data[i];
                    end
                    busy_count = P_WRITE_CYCLES;
                end
                page_valid         = 32'h00000000;
                state              = ST_IDLE;
                o_sda_drive_low    = 1'b0;
                start_hold_active  = 1'b0;
                bus_stopped        = 1'b1;
                bus_free_cycles    = 0;
            end else begin
                case (state)
                    ST_CONTROL, ST_ADDR_HIGH, ST_ADDR_LOW, ST_WRITE_DATA: begin
                        if (scl_rise) begin
                            byte_value = {shift_data[ 6: 0], i_sda};
                            shift_data = byte_value;
                            if (bit_count == 4'd7) begin
                                acknowledge = 1'b1;
                                case (state)
                                    ST_CONTROL: begin
                                        if (byte_value[ 7: 4] != 4'b1010 ||
                                            byte_value[ 3: 1] != P_DEVICE_ADDRESS || busy_count != 0) begin
                                            acknowledge = 1'b0;
                                            after_ack   = ST_IGNORE;
                                        end else if (byte_value[0]) begin
                                            // Current-address read uses the address pointer
                                            // retained from the previous access; random read
                                            // sets it via the two address bytes first.
                                            if (pointer_valid) after_ack = ST_READ_DATA;
                                            else begin
                                                acknowledge = 1'b0;
                                                after_ack   = ST_IGNORE;
                                            end
                                        end else begin
                                            after_ack = ST_ADDR_HIGH;
                                        end
                                    end
                                    ST_ADDR_HIGH: begin
                                        address_high = byte_value[ 3: 0];
                                        after_ack    = ST_ADDR_LOW;
                                    end
                                    ST_ADDR_LOW: begin
                                        word_addr     = {address_high, byte_value};
                                        pointer_valid = 1'b1;
                                        after_ack     = ST_WRITE_DATA;
                                    end
                                    default: begin
                                        page_base = word_addr[11: 5];
                                        page_data[word_addr[ 4: 0]] = byte_value;
                                        page_valid[word_addr[ 4: 0]] = 1'b1;
                                        word_addr[ 4: 0] = word_addr[ 4: 0] + 5'd1;
                                        after_ack = ST_WRITE_DATA;
                                    end
                                endcase
                                bit_count = 4'h0;
                                state = ST_ACK_SETUP;
                            end else begin
                                bit_count = bit_count + 4'd1;
                            end
                        end
                    end
                    ST_ACK_SETUP: begin
                        if (scl_fall) begin
                            o_sda_drive_low = acknowledge;
                            state = ST_ACK_RISE;
                        end
                    end
                    ST_ACK_RISE: begin
                        if (scl_rise) state = ST_ACK_END;
                    end
                    ST_ACK_END: begin
                        if (scl_fall) begin
                            o_sda_drive_low = 1'b0;
                            state = after_ack;
                            if (after_ack == ST_READ_DATA) begin
                                read_data = mem[word_addr];
                                bit_count = 4'h0;
                                o_sda_drive_low = !read_data[7];
                            end
                        end
                    end
                    ST_READ_DATA: begin
                        if (scl_rise) begin
                            if (bit_count == 4'd7)
                                state = ST_READ_RELEASE;
                            else
                                bit_count = bit_count + 4'd1;
                        end else if (scl_fall) begin
                            o_sda_drive_low = !read_data[7 - bit_count];
                        end
                    end
                    ST_READ_RELEASE: begin
                        if (scl_fall) begin
                            o_sda_drive_low = 1'b0;
                            state = ST_READ_ACK;
                        end
                    end
                    ST_READ_ACK: begin
                        if (scl_rise) begin
                            word_addr = word_addr + 12'd1;
                            state = i_sda ? ST_IGNORE : ST_READ_NEXT;
                        end
                    end
                    ST_READ_NEXT: begin
                        if (scl_fall) begin
                            read_data = mem[word_addr];
                            bit_count = 4'h0;
                            o_sda_drive_low = !read_data[7];
                            state = ST_READ_DATA;
                        end
                    end
                    default: begin end
                endcase
            end
            prev_scl = i_scl;
            prev_sda = i_sda;
        end
    end

endmodule
`endif
