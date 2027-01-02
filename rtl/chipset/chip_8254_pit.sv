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
//  File       : chip_8254_pit.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  The timer models three 8254 counter channels with a programmable tick
//  divider and a byte wide CPU register interface.
// ----------------------------------------------------------------------------
//  Description:
//  Chip select and active-low read and write strobes qualify accesses. Control
//  words select the channel, mode and byte access format. LSB, MSB and paired
//  byte transactions use per-channel phase tracking; latch commands capture
//  count or status for subsequent reads.
//
//  On rising clock edges the divider generates the counter tick. Per-channel
//  reload, pending load and run state govern countdown and output transitions,
//  including the pulse and phase timing used by periodic modes. Active-low
//  asynchronous reset initializes the timer state. The model uses a single
//  clock domain and has no external GATE inputs.
//
//  Clocked updates include tick_div <= pit_tick ? '0 : tick_div + 1'b1;
//  mode[ri] <= LP_MODE3; run_en[ri] <= (ri == 0) ? 1'b1 : 1'b0; null_count[ri]
//  <= ri == 0 ? 1'b0 : 1'b1; latch_count[rb_ch] <= count[rb_ch];
//  latch_count[ch] <= count[ch].
//
//  Map the 3-bit programming mode to the internal mode encoding, folding
//  legacy aliases onto modes 2 and 3.
//
//  Convert four BCD digits into a 17-bit binary count; map an all-zero BCD
//  value to 10000.
//
//  Resolve the effective reload value from the raw count, BCD flag, and
//  channel mode, clamping modes 2/3 to at least 2.
//
//  Convert a 17-bit binary count into four packed BCD digits for the counter
//  read path.
//
//  Format a counter value for the CPU data bus, encoding the 65536 terminal
//  count as zero in binary mode.
// ============================================================================

// ============================================================================
// Intel 8254 PIT — simplified synthesizable model
// - Implements control-word decode, RW formats (LSB/MSB/LSB->MSB), and counter
//   latch command.
// - Aligns Mode 0 / Mode 2 / Mode 3 output behavior with datasheet timing.
// - Keeps the existing project bus interface (single clk domain, no GATE pins).
// ============================================================================

module chip_8254_pit #(
    parameter int P_TICK_DIV = 1 // Clock division factor for tick
) (
    // =========================
    // CPU bus interface
    // =========================
    input  logic        i_cs_n, // Chip select (active-low)
    input  logic        i_rd_n, // Read (active-low)
    input  logic        i_wr_n, // Write (active-low)
    input  logic [1: 0] i_a, // Address
    input  logic [7: 0] i_d, // Data
    output logic [7: 0] o_d, // Data

    // =========================
    // counter outputs
    // =========================
    output logic        o_out0, // Channel 0 output
    output logic        o_out2, // Channel 2 output

    // =========================
    // clock and reset
    // =========================
    input  logic        clk, // Module clock
    input  logic        rst_n // Active-low reset
);

    localparam int LP_TICK_WIDTH = P_TICK_DIV > 1 ? $clog2(P_TICK_DIV) : 1; // Width of tick in bits
    logic [LP_TICK_WIDTH-1:0] tick_div;
    wire logic pit_tick = tick_div == LP_TICK_WIDTH'(P_TICK_DIV - 1);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            tick_div <= '0;
        else
            tick_div <= pit_tick ? '0 : tick_div + 1'b1;
    end

    localparam logic [ 2: 0] LP_MODE0 = 3'd0; // Encoding for mode 0
    localparam logic [ 2: 0] LP_MODE1 = 3'd1; // Encoding for mode 1
    localparam logic [ 2: 0] LP_MODE2 = 3'd2; // Encoding for mode 2
    localparam logic [ 2: 0] LP_MODE3 = 3'd3; // Encoding for mode 3
    localparam logic [ 2: 0] LP_MODE4 = 3'd4; // Encoding for mode 4
    localparam logic [ 2: 0] LP_MODE5 = 3'd5; // Encoding for mode 5

    // ============================================================
    // counter registers
    // ============================================================
    logic [16: 0] reload          [0: 2];
    logic [16: 0] count           [0: 2];
    logic [16: 0] latch_count     [0: 2];
    logic [ 2: 0] mode            [0: 2];
    logic [ 1: 0] rw_fmt          [0: 2];
    logic          bcd_en         [0: 2];
    logic [ 7: 0] pending_lsb     [0: 2];
    logic          write_wait_msb [0: 2];
    logic          load_pending   [0: 2];
    logic          run_en         [0: 2];
    logic          out_r          [0: 2];
    logic          latch_valid    [0: 2];
    logic          read_msb_phase [0: 2];
    logic [ 7: 0] latch_status    [0: 2];
    logic          status_valid    [0: 2];
    logic          null_count      [0: 2];
    logic [ 2: 0] mode_raw        [0: 2];

    // ============================================================
    // mode-specific timing signals
    // ============================================================
    logic          mode2_low_pulse [0: 2];
    logic          mode45_low_pulse [0: 2];
    logic          mode3_phase_high [0: 2];
    logic [16: 0] mode3_high_ticks [0: 2];
    logic [16: 0] mode3_low_ticks  [0: 2];
    logic [16: 0] mode3_phase_ticks [0: 2];

    // ============================================================
    // bus transaction signals
    // ============================================================
    wire logic io_write_strobe = (!i_cs_n) && (!i_wr_n);
    wire logic io_read_strobe = (!i_cs_n) && (!i_rd_n);


    assign o_out0 = out_r[0];
    assign o_out2 = out_r[2];

    // Functional block: Map the 3-bit programming mode to the internal mode encoding, folding legacy aliases onto modes 2 and 3.
    function automatic logic [ 2: 0] f_decode_mode(input logic [ 2: 0] i_mode_raw);
        unique case (i_mode_raw)
            3'b000 : f_decode_mode = LP_MODE0;
            3'b001 : f_decode_mode = LP_MODE1;
            3'b010 : f_decode_mode = LP_MODE2;
            3'b011 : f_decode_mode = LP_MODE3;
            3'b100 : f_decode_mode = LP_MODE4;
            3'b101 : f_decode_mode = LP_MODE5;
            3'b110 : f_decode_mode = LP_MODE2;
            3'b111 : f_decode_mode = LP_MODE3;
            default: f_decode_mode = LP_MODE0;
        endcase
    endfunction

    // Functional block: Convert four BCD digits into a 17-bit binary count; map an all-zero BCD value to 10000.
    function automatic logic [16: 0] f_bcd_to_count(input logic [15: 0] i_raw);
        int unsigned d0;
        int unsigned d1;
        int unsigned d2;
        int unsigned d3;
        int unsigned v;

        d0 = (i_raw[ 3: 0] > 4'd9) ? 32'd0 : 32'(i_raw[ 3: 0]);
        d1 = (i_raw[ 7: 4] > 4'd9) ? 32'd0 : 32'(i_raw[ 7: 4]);
        d2 = (i_raw[11: 8] > 4'd9) ? 32'd0 : 32'(i_raw[11: 8]);
        d3 = (i_raw[15: 12] > 4'd9) ? 32'd0 : 32'(i_raw[15: 12]);
        v  = (d3 * 1000) + (d2 * 100) + (d1 * 10) + d0;
        if (v == 0)
            f_bcd_to_count = 17'd10000;
        else
            f_bcd_to_count = v[16: 0];
    endfunction

    // Functional block: Resolve the effective reload value from the raw count, BCD flag, and channel mode, clamping modes 2/3 to at least 2.
    function automatic logic [16: 0] f_effective_reload(
        input  logic [15: 0] i_raw,
        input  logic [2: 0]  i_mode,
        input  logic         i_bcd
    );
        logic [16: 0] v;
        if (i_bcd)
            v = f_bcd_to_count(i_raw);
        else
            v = (i_raw == 16'h0000) ? 17'd65536 : { 1'b0, i_raw };

        if (((i_mode == LP_MODE2) || (i_mode == LP_MODE3)) && (v < 17'd2))
            v = 17'd2;

        f_effective_reload = v;
    endfunction

    function automatic logic [16: 0] f_mode3_high_ticks(input logic [16: 0] i_reload);
        f_mode3_high_ticks = (i_reload + 17'd1) >> 1;
    endfunction

    function automatic logic [16: 0] f_mode3_low_ticks(input logic [16: 0] i_reload);
        f_mode3_low_ticks = i_reload >> 1;
    endfunction

    // Functional block: Convert a 17-bit binary count into four packed BCD digits for the counter read path.
    function automatic logic [15: 0] f_count_to_bcd(input logic [16: 0] i_count);
        int unsigned v;
        int unsigned d0;
        int unsigned d1;
        int unsigned d2;
        int unsigned d3;

        v  = (i_count == 17'd10000) ? 32'd0 : 32'(i_count);
        v  = v % 10000;
        d3 = v / 1000;
        v  = v % 1000;
        d2 = v / 100;
        v  = v % 100;
        d1 = v / 10;
        d0 = v % 10;
        f_count_to_bcd = { d3[3: 0], d2[3: 0], d1[3: 0], d0[3: 0] };
    endfunction

    // Functional block: Format a counter value for the CPU data bus, encoding the 65536 terminal count as zero in binary mode.
    function automatic logic [15: 0] f_count_to_bus(
        input  logic [16: 0] i_count,
        input  logic         i_bcd
    );
        if (i_bcd)
            f_count_to_bus = f_count_to_bcd(i_count);
        else if (i_count == 17'd65536)
            f_count_to_bus = 16'h0000;
        else
            f_count_to_bus = i_count[15: 0];
    endfunction

    // Functional block: Select the low or high byte of a counter value according to the programmed read/write format and MSB phase.
    function automatic logic [ 7: 0] f_pick_read_byte(
        input  logic [15: 0] i_value,
        input  logic [1: 0]  i_rw,
        input  logic         i_msb_phase
    );
        unique case (i_rw)
            2'b01  : f_pick_read_byte = i_value[ 7: 0];
            2'b10  : f_pick_read_byte = i_value[15: 8];
            2'b11  : f_pick_read_byte = i_msb_phase ? i_value[15: 8] : i_value[ 7: 0];
            default: f_pick_read_byte = i_value[ 7: 0];
        endcase
    endfunction

    // Control-word and channel-data writes, latch commands, mode-dependent count and OUT waveform updates, and read phase tracking.
    always_ff @(posedge clk or negedge rst_n) begin
        logic [ 1: 0] ch;
        logic [ 1: 0] cw_rw;
        logic [ 2: 0] cw_mode;
        logic [15: 0] raw_count;
        logic [16: 0] new_reload;

        if (~rst_n) begin
            for (int ri = 0; ri < 3; ri = ri + 1) begin
                reload[ri]           <= 17'd65536;
                count[ri]            <= 17'd65536;
                latch_count[ri]      <= 17'd0;
                mode[ri]             <= LP_MODE3;
                rw_fmt[ri]           <= 2'b11;
                bcd_en[ri]           <= 1'b0;
                pending_lsb[ri]      <= 8'h00;
                write_wait_msb[ri]   <= 1'b1;
                load_pending[ri]     <= 1'b0;
                // Ch0 free-runs after reset so SeaBIOS timer_read (PIT path)
                // advances even when clock_setup/IRQ0 programming is skipped.
                run_en[ri]           <= (ri == 0) ? 1'b1 : 1'b0;
                out_r[ri]            <= 1'b1;
                latch_valid[ri]      <= 1'b0;
                read_msb_phase[ri]   <= 1'b0;
                latch_status[ri]     <= 8'h00;
                status_valid[ri]     <= 1'b0;
                null_count[ri]       <= ri == 0 ? 1'b0 : 1'b1;
                mode_raw[ri]         <= 3'b011;
                mode2_low_pulse[ri]  <= 1'b0;
                mode45_low_pulse[ri] <= 1'b0;
                mode3_phase_high[ri] <= 1'b1;
                mode3_high_ticks[ri] <= 17'd32768;
                mode3_low_ticks[ri]  <= 17'd32768;
                mode3_phase_ticks[ri] <= 17'd32768;
            end
        end else begin
            if (io_write_strobe && (i_a == 2'b11)) begin
                if (i_d[ 7: 6] == 2'b11) begin
                    // COUNT and STATUS are active-low latch requests.
                    for (int rb_ch = 0; rb_ch < 3; rb_ch++) begin
                        if (i_d[rb_ch + 1]) begin
                            if (!i_d[5] && !latch_valid[rb_ch]) begin
                                latch_count[rb_ch] <= count[rb_ch];
                                latch_valid[rb_ch] <= 1'b1;
                                read_msb_phase[rb_ch] <= 1'b0;
                            end
                            if (!i_d[4] && !status_valid[rb_ch]) begin
                                latch_status[rb_ch] <= {out_r[rb_ch], null_count[rb_ch],
                                                        rw_fmt[rb_ch], mode_raw[rb_ch], bcd_en[rb_ch]};
                                status_valid[rb_ch] <= 1'b1;
                            end
                        end
                    end
                end else begin
                    ch    = i_d[ 7:  6];
                    cw_rw = i_d[ 5: 4];

                    if (cw_rw == 2'b00) begin
                        if (!latch_valid[ch]) begin
                            latch_count[ch] <= count[ch];
                            latch_valid[ch] <= 1'b1;
                            read_msb_phase[ch] <= 1'b0;
                        end
                    end else begin
                        cw_mode = f_decode_mode(i_d[ 3: 1]);

                        mode[ch]             <= cw_mode;
                        mode_raw[ch]         <= i_d[3:1];
                        null_count[ch]       <= 1'b1;
                        status_valid[ch]     <= 1'b0;
                        rw_fmt[ch]           <= cw_rw;
                        bcd_en[ch]           <= i_d[0];
                        write_wait_msb[ch]   <= (cw_rw == 2'b11);
                        load_pending[ch]     <= 1'b0;
                        run_en[ch]           <= 1'b0;
                        latch_valid[ch]      <= 1'b0;
                        read_msb_phase[ch]   <= 1'b0;
                        mode2_low_pulse[ch]  <= 1'b0;
                        mode45_low_pulse[ch] <= 1'b0;
                        mode3_phase_high[ch] <= 1'b1;
                        mode3_high_ticks[ch] <= 17'd1;
                        mode3_low_ticks[ch]  <= 17'd1;
                        mode3_phase_ticks[ch] <= 17'd1;

                        if (cw_mode == LP_MODE0)
                            out_r[ch] <= 1'b0;
                        else
                            out_r[ch] <= 1'b1;
                    end
                end
            end else if (io_write_strobe && (i_a != 2'b11)) begin
                ch = i_a[ 1: 0];

                unique case (rw_fmt[ch])
                    2'b01: begin
                        // Write low byte only
                        raw_count = { 8'h00, i_d };
                        new_reload = f_effective_reload(raw_count, mode[ch], bcd_en[ch]);

                        reload[ch]           <= new_reload;
                        load_pending[ch]     <= 1'b1;
                        null_count[ch]       <= 1'b1;
                        run_en[ch]           <= 1'b1;
                        write_wait_msb[ch]   <= 1'b1;
                        latch_valid[ch]      <= 1'b0;
                        read_msb_phase[ch]   <= 1'b0;
                        mode2_low_pulse[ch]  <= 1'b0;
                        mode45_low_pulse[ch] <= 1'b0;

                        if (mode[ch] == LP_MODE0)
                            out_r[ch] <= 1'b0;
                    end
                    2'b10: begin
                        // Write high byte only
                        raw_count = { i_d, 8'h00 };
                        new_reload = f_effective_reload(raw_count, mode[ch], bcd_en[ch]);

                        reload[ch]           <= new_reload;
                        load_pending[ch]     <= 1'b1;
                        null_count[ch]       <= 1'b1;
                        run_en[ch]           <= 1'b1;
                        write_wait_msb[ch]   <= 1'b1;
                        latch_valid[ch]      <= 1'b0;
                        read_msb_phase[ch]   <= 1'b0;
                        mode2_low_pulse[ch]  <= 1'b0;
                        mode45_low_pulse[ch] <= 1'b0;

                        if (mode[ch] == LP_MODE0)
                            out_r[ch] <= 1'b0;
                    end
                    2'b11: begin
                        // Low byte then high byte
                        if (write_wait_msb[ch]) begin
                            pending_lsb[ch]    <= i_d;
                            write_wait_msb[ch] <= 1'b0;
                            latch_valid[ch]    <= 1'b0;
                            read_msb_phase[ch] <= 1'b0;

                            if (mode[ch] == LP_MODE0) begin
                                run_en[ch] <= 1'b0;
                                out_r[ch]  <= 1'b0;
                            end
                        end else begin
                            raw_count = { i_d, pending_lsb[ch] };
                            new_reload = f_effective_reload(raw_count, mode[ch], bcd_en[ch]);

                            reload[ch]           <= new_reload;
                            load_pending[ch]     <= 1'b1;
                            null_count[ch]       <= 1'b1;
                            run_en[ch]           <= 1'b1;
                            write_wait_msb[ch]   <= 1'b1;
                            latch_valid[ch]      <= 1'b0;
                            read_msb_phase[ch]   <= 1'b0;
                            mode2_low_pulse[ch]  <= 1'b0;
                            mode45_low_pulse[ch] <= 1'b0;

                            if (mode[ch] == LP_MODE0)
                                out_r[ch] <= 1'b0;
                        end
                    end
                    default: begin
                        write_wait_msb[ch] <= 1'b1;
                    end
                endcase
            end
            begin
                for (int unsigned ch_i = 0; ch_i < 3; ch_i = ch_i + 1) begin
                    // Bus programming affects only the selected counter.
                    if (io_write_strobe && ((i_a != 2'b11 && 32'(i_a) == ch_i) ||
                        (i_a == 2'b11 && i_d[7:6] != 2'b11 && i_d[5:4] != 2'b00 &&
                         32'(i_d[7:6]) == ch_i))) begin
                    end else if (load_pending[ch_i]) begin
                        load_pending[ch_i]    <= 1'b0;
                        null_count[ch_i]      <= 1'b0;
                        run_en[ch_i]          <= 1'b1;
                        count[ch_i]           <= reload[ch_i];
                        mode2_low_pulse[ch_i] <= 1'b0;
                        mode45_low_pulse[ch_i] <= 1'b0;

                        if (mode[ch_i] == LP_MODE0 || mode[ch_i] == LP_MODE1)
                            out_r[ch_i] <= 1'b0;
                        else
                            out_r[ch_i] <= 1'b1;

                        if (mode[ch_i] == LP_MODE3) begin
                            mode3_phase_high[ch_i] <= 1'b1;
                            mode3_high_ticks[ch_i] <= f_mode3_high_ticks(reload[ch_i]);
                            mode3_low_ticks[ch_i]  <= f_mode3_low_ticks(reload[ch_i]);
                            mode3_phase_ticks[ch_i] <= f_mode3_high_ticks(reload[ch_i]);
                        end
                    end else if (run_en[ch_i] && pit_tick) begin
                        unique case (mode[ch_i])
                            LP_MODE0,
                            LP_MODE1: begin
                                // Mode 0/1: count down to zero and assert OUT high
                                if (count[ch_i] > 17'd1) begin
                                    count[ch_i] <= count[ch_i] - 17'd1;
                                end else if (count[ch_i] == 17'd1) begin
                                    count[ch_i] <= 17'd0;
                                    out_r[ch_i] <= 1'b1;
                                    run_en[ch_i] <= 1'b0;
                                end
                            end
                            LP_MODE2: begin
                                // Mode 2: rate generator with a one-cycle low pulse
                                if (mode2_low_pulse[ch_i]) begin
                                    mode2_low_pulse[ch_i] <= 1'b0;
                                    out_r[ch_i]           <= 1'b1;
                                    count[ch_i]           <= reload[ch_i];
                                end else if (count[ch_i] > 17'd2) begin
                                    count[ch_i] <= count[ch_i] - 17'd1;
                                end else begin
                                    count[ch_i]          <= 17'd1;
                                    out_r[ch_i]          <= 1'b0;
                                    mode2_low_pulse[ch_i] <= 1'b1;
                                end
                            end
                            LP_MODE3: begin
                                // Mode 3: square wave with high/low halves derived from half the reload value
                                if (mode3_phase_ticks[ch_i] > 17'd1) begin
                                    mode3_phase_ticks[ch_i] <= mode3_phase_ticks[ch_i] - 17'd1;
                                end else if (mode3_phase_high[ch_i]) begin
                                    mode3_phase_high[ch_i] <= 1'b0;
                                    out_r[ch_i] <= 1'b0;
                                    if (mode3_low_ticks[ch_i] == 17'd0)
                                        mode3_phase_ticks[ch_i] <= 17'd1;
                                    else
                                        mode3_phase_ticks[ch_i] <= mode3_low_ticks[ch_i];
                                end else begin
                                    mode3_phase_high[ch_i] <= 1'b1;
                                    out_r[ch_i] <= 1'b1;
                                    if (mode3_high_ticks[ch_i] == 17'd0)
                                        mode3_phase_ticks[ch_i] <= 17'd1;
                                    else
                                        mode3_phase_ticks[ch_i] <= mode3_high_ticks[ch_i];
                                end

                                if (count[ch_i] > 17'd1)
                                    count[ch_i] <= count[ch_i] - 17'd1;
                                else
                                    count[ch_i] <= reload[ch_i];
                            end
                            LP_MODE4,
                            LP_MODE5: begin
                                // Mode 4/5: software-triggered strobe
                                if (mode45_low_pulse[ch_i]) begin
                                    mode45_low_pulse[ch_i] <= 1'b0;
                                    out_r[ch_i]            <= 1'b1;
                                    run_en[ch_i]           <= 1'b0;
                                end else if (count[ch_i] > 17'd1) begin
                                    count[ch_i] <= count[ch_i] - 17'd1;
                                end else if (count[ch_i] == 17'd1) begin
                                    count[ch_i]           <= 17'd0;
                                    out_r[ch_i]           <= 1'b0;
                                    mode45_low_pulse[ch_i] <= 1'b1;
                                end
                            end
                            default: begin
                                if (count[ch_i] > 17'd1)
                                    count[ch_i] <= count[ch_i] - 17'd1;
                                else if (count[ch_i] == 17'd1) begin
                                    count[ch_i] <= 17'd0;
                                    out_r[ch_i] <= 1'b1;
                                    run_en[ch_i] <= 1'b0;
                                end
                            end
                        endcase
                    end
                end
            end

            if (io_read_strobe && (i_a != 2'b11)) begin
                ch = i_a[ 1: 0];
                if (status_valid[ch]) begin
                    status_valid[ch] <= 1'b0;
                end else if (rw_fmt[ch] == 2'b11) begin
                    if (read_msb_phase[ch]) begin
                        read_msb_phase[ch] <= 1'b0;
                        if (latch_valid[ch])
                            latch_valid[ch] <= 1'b0;
                    end else begin
                        read_msb_phase[ch] <= 1'b1;
                    end
                end else begin
                    if (latch_valid[ch])
                        latch_valid[ch] <= 1'b0;
                end
            end
        end
    end

    // Read data port: return the latched or current count, assembling bytes according to the read/write format.
    always_comb begin
        logic [15: 0] read0;
        logic [15: 0] read1;
        logic [15: 0] read2;

        read0 = latch_valid[0] ? f_count_to_bus(latch_count[0], bcd_en[0]) : f_count_to_bus(count[0], bcd_en[0]);
        read1 = latch_valid[1] ? f_count_to_bus(latch_count[1], bcd_en[1]) : f_count_to_bus(count[1], bcd_en[1]);
        read2 = latch_valid[2] ? f_count_to_bus(latch_count[2], bcd_en[2]) : f_count_to_bus(count[2], bcd_en[2]);

        o_d = 8'hFF;
        if (io_read_strobe) begin
            unique case (i_a)
                2'd0   : o_d = status_valid[0] ? latch_status[0] : f_pick_read_byte(read0, rw_fmt[0], read_msb_phase[0]);
                2'd1   : o_d = status_valid[1] ? latch_status[1] : f_pick_read_byte(read1, rw_fmt[1], read_msb_phase[1]);
                2'd2   : o_d = status_valid[2] ? latch_status[2] : f_pick_read_byte(read2, rw_fmt[2], read_msb_phase[2]);
                default: o_d = 8'hFF;
            endcase
        end
    end

endmodule
