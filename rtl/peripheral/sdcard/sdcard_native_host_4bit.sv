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
//  File        : sdcard_native_host_4bit.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : sdcard_native_host_4bit module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Native 4-bit SD host engine performing single-block read/write
//  transactions with busy/error handshakes.
// ============================================================================

module sdcard_native_host_4bit (
    input  logic         i_start, // start one CMD17 single-block read (pulse or single cycle, edge-detected)
    input  logic [31: 0] i_lba, // logical block address (512-byte block number)
    output logic         o_busy, // busy: transfer in progress
    output logic         o_done, // completion pulse: full block loaded into payload RAM
    output logic         o_err, // error pulse (rarely asserted in this minimal implementation)
    output logic         o_payload_we, // sector-buffer write enable
    output logic [ 8: 0] o_payload_addr, // sector-buffer byte address 0..511
    output logic [ 7: 0] o_payload_data, // sector-buffer write data
    output logic         o_sdcard_native_host_4bit_phy_clk, // SD clock output (tied directly to this module's clk)
    output logic         o_sdcard_native_host_4bit_phy_cmd_out, // CMD line drive data (with oe)
    output logic         o_sdcard_native_host_4bit_phy_cmd_oe, // CMD output enable (open-drain host model)
    input  logic         i_sdcard_native_host_4bit_phy_cmd_in, // CMD bus readback
    output logic [ 3: 0] o_sdcard_native_host_4bit_phy_dat_out, // DAT[3: 0] drive
    output logic         o_sdcard_native_host_4bit_phy_dat_oe, // DAT output enable
    input  logic [ 3: 0] i_sdcard_native_host_4bit_phy_dat_in, // DAT bus readback
    input  logic         clk, // host logic clock
    input  logic         rst_n // asynchronous active-low reset
);

    typedef enum logic [ 3: 0] {
        ST_IDLE,          // idle, waiting for start
        ST_LATCH_LBA,     // latch LBA and prepare the command frame
        ST_SEND_CMD,      // serially shift out the 48-bit command frame
        ST_GAP_HOST,      // release the CMD bus and enter the pre-response gap
        ST_PRE_RESP,      // fixed-cycle wait for the card to start driving a response
        ST_RECV_RESP,     // shift in a 48-bit R1-type response (simplified in this model)
        ST_WAIT_TOKEN_E, // wait for the data-start token 0xE on DAT
        ST_READ_LO,       // read the low nibble (4-bit bus)
        ST_READ_HI,      // assemble the byte and write it to the payload
        ST_FINISH,        // assert done and return to idle
        ST_ERR            // error exit (reserved)
    } sd_host_state_t;

    // SDIO host transaction state
    sd_host_state_t state;

    logic [ 5: 0]  send_bit_ix;   // command bit shift index 0..47
    logic [ 5: 0]  resp_bit_ix;   // response bit shift index
    logic [ 2: 0]  gap_cnt;       // gap counter after the host releases the bus
    logic [ 8: 0]  byte_ix;       // byte index within the sector
    logic [ 3: 0]  lo_nib;        // low 4 bits of the current byte (sample low DAT nibble first)
    logic [31: 0]  latched_lba;   // latched LBA
    logic [47: 0]  cmd_frame;     // 48-bit command frame (assembled combinationally)
    logic          start_d;       // i_start registered by one cycle for edge detection
    logic          start_pulse;   // one-cycle start pulse

    // Combinational: detect the start rising edge and assemble the CMD17 frame (CRC field is a placeholder)
    always_comb begin
        start_pulse = i_start & ~start_d;
        cmd_frame   = { 1'b0, 1'b1, 6'd17, latched_lba, 7'h7F, 1'b1 };
    end

    // Register i_start for one cycle so combinational logic can generate a one-cycle pulse
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n)
            start_d <= 1'b0;
        else
            start_d <= i_start;
    end

    assign o_sdcard_native_host_4bit_phy_clk = clk;

    // Main FSM: CMD17 single-block read followed by sequential payload writes
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            state      <= ST_IDLE;
            send_bit_ix <= '0;
            resp_bit_ix <= '0;
            gap_cnt    <= '0;
            byte_ix    <= '0;
            lo_nib     <= '0;
            latched_lba <= '0;
            o_busy     <= 1'b0;
            o_done     <= 1'b0;
            o_err      <= 1'b0;
            o_payload_we   <= 1'b0;
            o_payload_addr <= '0;
            o_payload_data <= '0;
            o_sdcard_native_host_4bit_phy_cmd_out <= 1'b1;
            o_sdcard_native_host_4bit_phy_cmd_oe  <= 1'b0;
            o_sdcard_native_host_4bit_phy_dat_out <= 4'hF;
            o_sdcard_native_host_4bit_phy_dat_oe  <= 1'b0;
        end else begin
            o_done   <= 1'b0;
            o_err    <= 1'b0;
            o_payload_we <= 1'b0;

            unique case (state)
                ST_IDLE: begin // wait for start_pulse
                    o_busy <= 1'b0;
                    o_sdcard_native_host_4bit_phy_cmd_oe  <= 1'b0;
                    o_sdcard_native_host_4bit_phy_cmd_out <= 1'b1;
                    o_sdcard_native_host_4bit_phy_dat_oe  <= 1'b0;
                    o_sdcard_native_host_4bit_phy_dat_out <= 4'hF;
                    if (start_pulse) begin
                        state         <= ST_LATCH_LBA;
                        o_busy        <= 1'b1;
                    end
                end

                ST_LATCH_LBA: begin // latch the block address and enable CMD output
                    latched_lba <= i_lba;
                    send_bit_ix <= '0;
                    state       <= ST_SEND_CMD;
                    o_sdcard_native_host_4bit_phy_cmd_oe <= 1'b1;
                end

                ST_SEND_CMD: begin // MSB first: shift out cmd_frame bit by bit
                    o_sdcard_native_host_4bit_phy_cmd_out <= cmd_frame[47 - send_bit_ix];
                    o_sdcard_native_host_4bit_phy_cmd_oe  <= 1'b1;
                    if (send_bit_ix == 6'd47)
                        state <= ST_GAP_HOST;
                    else
                        send_bit_ix <= send_bit_ix + 6'd1;
                end

                ST_GAP_HOST: begin // host releases CMD to high-impedance, yielding the bus for the card response
                    o_sdcard_native_host_4bit_phy_cmd_oe  <= 1'b0;
                    o_sdcard_native_host_4bit_phy_cmd_out <= 1'b1;
                    gap_cnt    <= '0;
                    resp_bit_ix <= '0;
                    state      <= ST_PRE_RESP;
                end

                ST_PRE_RESP: begin // enter response sampling after a fixed 8-cycle gap
                    if (gap_cnt == 3'd7)
                        state <= ST_RECV_RESP;
                    else
                        gap_cnt <= gap_cnt + 3'd1;
                end

                ST_RECV_RESP: begin // simplified: only advance the bit counter (readback is not decoded)
                    if (resp_bit_ix == 6'd47)
                        state <= ST_WAIT_TOKEN_E;
                    else
                        resp_bit_ix <= resp_bit_ix + 6'd1;
                end

                ST_WAIT_TOKEN_E: begin // wait for data token 0xE (4-bit bus)
                    if (i_sdcard_native_host_4bit_phy_dat_in == 4'hE) begin
                        state   <= ST_READ_LO;
                        byte_ix <= '0;
                    end
                end

                ST_READ_LO: begin // sample the low nibble first
                    lo_nib <= i_sdcard_native_host_4bit_phy_dat_in;
                    state  <= ST_READ_HI;
                end

                ST_READ_HI: begin // then the high nibble to assemble an 8-bit byte for the buffer
                    o_payload_we   <= 1'b1;
                    o_payload_addr <= byte_ix;
                    o_payload_data <= { i_sdcard_native_host_4bit_phy_dat_in, lo_nib };
                    if (byte_ix == 9'd511)
                        state <= ST_FINISH;
                    else begin
                        byte_ix <= byte_ix + 9'd1;
                        state   <= ST_READ_LO;
                    end
                end

                ST_FINISH: begin
                    o_done <= 1'b1;
                    o_busy <= 1'b0;
                    state  <= ST_IDLE;
                end

                ST_ERR: begin
                    o_err  <= 1'b1;
                    o_busy <= 1'b0;
                    state  <= ST_IDLE;
                end

                default: state <= ST_IDLE;
            endcase
        end
    end

endmodule
