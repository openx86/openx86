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
//  File       : chip_mc146818_rtc.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 12:34:43 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MC146818-compatible real-time clock and CMOS RAM with indexed access at
//  0x70/0x71, calendar registers, periodic/update interrupts and NMI masking.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cs_n, i_rd_n, i_wr_n, i_a0 and i_d.
//
//  The output interface includes o_d, o_rtc_irq and o_nmi_mask.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates index_reg, cmos_ram, sec_bin, min_bin, hour_bin, dow_bin,
//  dom_bin, month_bin, year_bin, sub_sec, among others.
//
//  Selection logic uses case decoding on cmos_ram[10][ 3: 0], rd_idx, m and
//  index_reg[ 6: 0].
//
//  Continuous assignments include o_rtc_irq = reg_c_irqf; o_nmi_mask =
//  index_reg[7]; io_write_strobe = !i_cs_n && !i_wr_n; io_read_strobe =
//  !i_cs_n && !i_rd_n; dm_bin = cmos_ram[11][2].
//
//  Helper functions used by the module include u8_to_bcd, u6_to_bcd,
//  u5_to_bcd_hour, bcd_to_u8, bcd_to_u6, bcd_to_u5_hour, among others.
//
//  Encode a 6-bit binary value (0-59) as two packed BCD digits, saturating at
//  59.
//
//  Decode a packed BCD byte into an 8-bit binary value, returning zero for
//  invalid digits.
//
//  Decode a packed BCD byte into a 6-bit binary value, returning zero for
//  invalid digits.
//
//  Decode a BCD hour byte into a 5-bit 24-hour value, clamping out-of-range
//  values to 23.
//
//  Return the number of days in a month, accounting for leap years.
//
//  Encode a seconds or minutes value in binary or BCD format according to
//  register B.
//
//  Clocked updates include cmos_ram[16] <= 8'h00; index_reg <= i_d;
//  sec_bin <= dm_bin ? i_d[ 5: 0] : bcd_to_u6(i_d); min_bin <= dm_bin ? i_d[
//  5: 0] : bcd_to_u6(i_d); hour_bin <= dec_hour(i_d, dm_bin, mode_24h);
//  dow_bin <= i_d[ 2: 0].
//
//  Encode a 6-bit binary value (0-59) as two packed BCD digits, saturating at
//  59.
//
//  Decode a packed BCD byte into an 8-bit binary value, returning zero for
//  invalid digits.
//
//  Decode a packed BCD byte into a 6-bit binary value, returning zero for
//  invalid digits.
//
//  Decode a BCD hour byte into a 5-bit 24-hour value, clamping out-of-range
//  values to 23.
//
//  Encode a seconds or minutes value in binary or BCD format according to
//  register B.
// ============================================================================

// ============================================================================
// MC146818-compatible RTC/CMOS (IBM PC/AT semantics)
// 0x70: low 7 bits are the index; bit 7 is the NMI mask (stored only, not used for addressing)
// 0x71: data port
// Reg A (0x0A): DV[ 6: 4] and RS[ 3: 0] are writable; UIP (bit 7) is asserted for approximately 244 us at the end of each second (approximate)
// Reg B (0x0B): SET freezes the calendar; DM selects BCD/binary; bit 1 = 1 selects 24-hour format
// Reg C (0x0C): read-only, reading clears PF/AF/UF/IRQF; writes are ignored
// Reg D (0x0D): read-only with VRT (bit 7) = 1; writes are ignored
// Century register 0x32 maps to cmos_ram[50], interpreted as BCD (consistent with common BIOS behavior)
// UIP/PIE timing may differ slightly from the divider on real silicon.
// ============================================================================

module chip_mc146818_rtc #(
    parameter logic [15: 0] P_EXT_MEMORY_KB = 16'h0000, // External memory kb
    parameter int           P_CLK_HZ        = 8_192  // Reference frequency for calendar advance and divider (may be lowered for simulation)
) (
    // =========================
    // CPU bus interface
    // =========================
    input  logic        i_cs_n, // Chip select (active-low)
    input  logic        i_rd_n, // Read (active-low)
    input  logic        i_wr_n, // Write (active-low)
    input  logic        i_a0, // A0
    input  logic [7: 0] i_d, // Data
    output logic [7: 0] o_d, // Data
    // =========================
    // interrupt output
    // =========================
    output logic        o_rtc_irq, // RTC interrupt
    // =========================
    // NMI mask (0x70 bit7: 0=NMI enabled, 1=masked)
    // =========================
    output logic        o_nmi_mask, // Nmi mask
    // =========================
    // clock and reset
    // =========================
    input  logic        clk, // Module clock
    input  logic        rst_n // Active-low reset
);

    localparam int LP_UIP_CYC = (64'(P_CLK_HZ) * 64'd244 >= 64'd1_000_000) ?
                             int'((64'(P_CLK_HZ) * 64'd244) / 64'd1_000_000) : 1; // Uip cycles constant
    localparam int LP_CW      = $clog2(P_CLK_HZ + 1); // Cw constant
    localparam logic [LP_CW-1: 0] LP_SUB_LAST = LP_CW'(P_CLK_HZ - 1); // Subtraction last constant
    localparam logic [LP_CW-1: 0] LP_UIP_START = (P_CLK_HZ > LP_UIP_CYC) ? LP_CW'(P_CLK_HZ - LP_UIP_CYC) : LP_CW'(0); // Uip start constant

    // ============================================================
    // bus transaction signals
    // ============================================================
    wire logic io_write_strobe = !i_cs_n && !i_wr_n;
    wire logic io_read_strobe = !i_cs_n && !i_rd_n;


    // ============================================================
    // CMOS RAM and index register
    // ============================================================
    logic [ 7: 0] index_reg;
    logic [ 7: 0] cmos_ram [ 0: 127];

    // ============================================================
    // mode configuration bits
    // ============================================================
    logic dm_bin;
    logic mode_24h;
    wire logic set_stop = cmos_ram[11][7];
    wire logic pie_en = cmos_ram[11][6];
    wire logic aie_en = cmos_ram[11][5];
    wire logic uie_en = cmos_ram[11][4];

    assign dm_bin   = cmos_ram[11][2];
    assign mode_24h = cmos_ram[11][1];

    // ============================================================
    // binary time values
    // ============================================================
    logic [ 5: 0] sec_bin, min_bin;
    logic [ 4: 0] hour_bin;
    logic [ 2: 0] dow_bin;
    logic [ 4: 0] dom_bin;
    logic [ 3: 0] month_bin;
    logic [ 7: 0] year_bin;

    // ============================================================
    // update timing
    // ============================================================
    logic [LP_CW-1: 0] sub_sec;
    logic          uip_phase;

    // ============================================================
    // register C flags
    // ============================================================
    logic reg_c_pf, reg_c_af, reg_c_uf, reg_c_irqf;

    // ============================================================
    // periodic interrupt divider
    // ============================================================
    logic [LP_CW-1: 0] pie_div;
    logic [LP_CW-1: 0] pie_reload_q;

    // ============================================================
    // alarm and read control
    // ============================================================
    logic        alarm_check_pending;
    wire logic read_c_pulse = io_read_strobe && i_a0 && (index_reg[ 6: 0] == 7'h0C);
    logic read_c_d1;


    function automatic logic [ 7: 0] u8_to_bcd(input logic [ 7: 0] v);
        logic [ 7: 0] t;
        t = v > 8'd99 ? 8'd99 : v;
        u8_to_bcd = {4'(t / 10), 4'(t % 10)};
    endfunction

    // Functional block: Encode a 6-bit binary value (0-59) as two packed BCD digits, saturating at 59.
    function automatic logic [ 7: 0] u6_to_bcd(input logic [ 5: 0] v);
        logic [ 5: 0] t;
        t = v > 6'd59 ? 6'd59 : v;
        // Tens and ones digits are each 4-bit BCD (8 bits total); the previous {2'b0,...} formed 10 bits and triggered WIDTHTRUNC
        u6_to_bcd = {4'(t / 10), 4'(t % 10)};
    endfunction

    function automatic logic [ 7: 0] u5_to_bcd_hour(input logic [ 4: 0] v);
        logic [ 4: 0] t;
        t = v > 5'd23 ? 5'd23 : v;
        u5_to_bcd_hour = {1'b0, 3'(t / 10), 4'(t % 10)};
    endfunction

    // Functional block: Decode a packed BCD byte into an 8-bit binary value, returning zero for invalid digits.
    function automatic logic [ 7: 0] bcd_to_u8(input logic [ 7: 0] b);
        logic [ 3: 0] hi, lo;
        hi = b[ 7:  4];
        lo = b[ 3: 0];
        if (hi > 4'd9 || lo > 4'd9)
            bcd_to_u8 = 8'd0;
        else
            bcd_to_u8 = 8'(hi * 4'd10 + lo);
    endfunction

    // Functional block: Decode a packed BCD byte into a 6-bit binary value, returning zero for invalid digits.
    function automatic logic [ 5: 0] bcd_to_u6(input logic [ 7: 0] b);
        logic [ 3: 0] hi, lo;
        hi = b[ 7:  4];
        lo = b[ 3: 0];
        if (hi > 4'd5 || lo > 4'd9)
            bcd_to_u6 = 6'd0;
        else
            bcd_to_u6 = 6'(hi * 4'd10 + lo);
    endfunction

    // Functional block: Decode a BCD hour byte into a 5-bit 24-hour value, clamping out-of-range values to 23.
    function automatic logic [ 4: 0] bcd_to_u5_hour(input logic [ 7: 0] b);
        logic [ 3: 0] hi, lo;
        hi = b[ 7:  4];
        lo = b[ 3: 0];
        if (hi > 4'd2 || lo > 4'd9)
            bcd_to_u5_hour = 5'd0;
        else if (8'(hi * 4'd10 + lo) > 8'd23)
            bcd_to_u5_hour = 5'd23;
        else
            bcd_to_u5_hour = 5'(hi * 4'd10 + lo);
    endfunction

    function automatic int century_bcd(input logic [ 7: 0] cf);
        century_bcd = 32'(bcd_to_u8(cf));
    endfunction

    function automatic int full_year(input logic [ 7: 0] cent_bcd, input  logic [ 7: 0] ybin);
        full_year = century_bcd(cent_bcd) * 32'd100 + 32'(ybin);
    endfunction

    function automatic logic leap_y(input int y);
        leap_y = (y % 4 == 0) && ((y % 100 != 0) || (y % 400 == 0));
    endfunction

    // Functional block: Return the number of days in a month, accounting for leap years.
    function automatic int dim(input int m, input int y);
        unique case (m)
            1, 3, 5, 7, 8, 10, 12: dim = 31;
            4, 6, 9, 11: dim = 30;
            2: dim = leap_y(y) ? 29 : 28;
            default: dim = 31;
        endcase
    endfunction

    // Functional block: Encode a seconds or minutes value in binary or BCD format according to register B.
    function automatic logic [ 7: 0] enc_sec_min(
        input  logic [5: 0] binv,
        input  logic        bin_mode
    );
        enc_sec_min = bin_mode ? {2'b0, binv} : u6_to_bcd(binv);
    endfunction

    // Functional block: Encode a 24-hour value into the RTC hour register in either 12-hour (with PM bit) or 24-hour format.
    function automatic logic [ 7: 0] enc_hour(
        input  logic [4: 0] h24,
        input  logic        bin_mode,
        input  logic        is_24h
    );
        logic [ 4: 0] h12v;
        logic pm;
        if (is_24h) begin
            enc_hour = bin_mode ? {3'b0, h24} : u5_to_bcd_hour(h24);
        end else begin
            if (h24 == 0) begin
                h12v = 5'd12;
                pm   = 1'b0;
            end else if (h24 < 12) begin
                h12v = h24;
                pm   = 1'b0;
            end else if (h24 == 12) begin
                h12v = 5'd12;
                pm   = 1'b1;
            end else begin
                h12v = h24 - 5'd12;
                pm   = 1'b1;
            end
            if (bin_mode)
                enc_hour = {pm, 2'b0, h12v};
            else
                enc_hour = {pm, 7'(u8_to_bcd({3'b0, h12v}) & 8'h7F)};
        end
    endfunction

    // Functional block: Decode the RTC hour register into a 5-bit 24-hour value, honoring the PM bit for 12-hour mode.
    function automatic logic [ 4: 0] dec_hour(
        input  logic [7: 0] raw,
        input  logic        bin_mode,
        input  logic        is_24h
    );
        logic [ 4: 0] h;
        logic pm;
        if (is_24h) begin
            dec_hour = bin_mode ? raw[ 4: 0] : bcd_to_u5_hour(raw);
        end else begin
            pm = raw[7];
            if (bin_mode) begin
                h = 5'(raw[ 5: 0]);
                if (h == 0 || h > 5'd12)
                    h = 5'd12;
            end else begin
                h = bcd_to_u5_hour(raw & 8'h7F);
                if (h > 5'd12)
                    h = 5'd12;
            end
            if (h == 12) begin
                if (pm)
                    dec_hour = 5'd12;
                else
                    dec_hour = 5'd0;
            end else begin
                if (pm)
                    dec_hour = h + 5'd12;
                else
                    dec_hour = h;
            end
        end
    endfunction

    // Functional block: Increment the BCD century byte, wrapping to zero after 99.
    function automatic logic [ 7: 0] century_bcd_inc(input logic [ 7: 0] b);
        logic [ 7: 0] v;
        v = bcd_to_u8(b);
        if (v >= 8'd99)
            century_bcd_inc = 8'h0;
        else
            century_bcd_inc = u8_to_bcd(v + 1'b1);
    endfunction

    // Reg A rate-select bits RS[3: 0] map to periodic interrupt divider constants.
    always_comb begin
        unique case (cmos_ram[10][ 3: 0])
            4'd0   : pie_reload_q = '0;
            4'd1   : pie_reload_q = LP_CW'(P_CLK_HZ / 32768);
            4'd2   : pie_reload_q = LP_CW'(P_CLK_HZ / 16384);
            4'd3   : pie_reload_q = LP_CW'(P_CLK_HZ / 8192);
            4'd4   : pie_reload_q = LP_CW'(P_CLK_HZ / 4096);
            4'd5   : pie_reload_q = LP_CW'(P_CLK_HZ / 2048);
            4'd6   : pie_reload_q = LP_CW'(P_CLK_HZ / 1024);
            4'd7   : pie_reload_q = LP_CW'(P_CLK_HZ / 512);
            4'd8   : pie_reload_q = LP_CW'(P_CLK_HZ / 256);
            4'd9   : pie_reload_q = LP_CW'(P_CLK_HZ / 128);
            4'd10  : pie_reload_q = LP_CW'(P_CLK_HZ / 64);
            4'd11  : pie_reload_q = LP_CW'(P_CLK_HZ / 32);
            4'd12  : pie_reload_q = LP_CW'(P_CLK_HZ / 16);
            4'd13  : pie_reload_q = LP_CW'(P_CLK_HZ / 8);
            4'd14  : pie_reload_q = LP_CW'(P_CLK_HZ / 4);
            default: pie_reload_q = LP_CW'(P_CLK_HZ / 2);
        endcase
    end

    wire logic [ 7: 0] enc_sec = enc_sec_min(sec_bin, dm_bin);
    wire logic [ 7: 0] enc_min = enc_sec_min(min_bin, dm_bin);
    wire logic [ 7: 0] enc_hourv = enc_hour(hour_bin, dm_bin, mode_24h);
    wire logic [ 7: 0] enc_dom = dm_bin ? {3'b0, dom_bin} : u8_to_bcd({3'b0, dom_bin});
    wire logic [ 7: 0] enc_mon = dm_bin ? {4'b0, month_bin} : u8_to_bcd({4'b0, month_bin});
    wire logic [ 7: 0] enc_year = dm_bin ? year_bin : u8_to_bcd(year_bin);
    wire logic [ 7: 0] enc_dow = {5'b0, dow_bin};

    wire logic alarm_now = (cmos_ram[1][7] || cmos_ram[1] == enc_sec) &&
                       (cmos_ram[3][7] || cmos_ram[3] == enc_min) &&
                       (cmos_ram[5][7] || cmos_ram[5] == enc_hourv);  // All alarm fields match (including 'don't care' bit 7)


    logic [ 6: 0] rd_idx;
    // Read data port: indexed register or encoded RAM/special register value.
    always_comb begin
        o_d = 8'hFF;
        rd_idx = index_reg[ 6: 0];
        if (io_read_strobe) begin
            if (!i_a0)
                o_d = index_reg;
            else begin
                unique case (rd_idx)
                    7'h00  : o_d = enc_sec;
                    7'h01  : o_d = cmos_ram[1];
                    7'h02  : o_d = enc_min;
                    7'h03  : o_d = cmos_ram[3];
                    7'h04  : o_d = enc_hourv;
                    7'h05  : o_d = cmos_ram[5];
                    7'h06  : o_d = enc_dow;
                    7'h07  : o_d = enc_dom;
                    7'h08  : o_d = enc_mon;
                    7'h09  : o_d = enc_year;
                    7'h0A  : o_d = {uip_phase, cmos_ram[10][ 6: 0]};
                    7'h0B  : o_d = cmos_ram[11];
                    7'h0C  : o_d = {reg_c_irqf, reg_c_pf, reg_c_af, reg_c_uf, 4'b0};
                    7'h0D  : o_d = 8'h80;
                    default: o_d = cmos_ram[rd_idx];
                endcase
            end
        end
    end

    assign reg_c_irqf = (reg_c_pf && pie_en) || (reg_c_af && aie_en) || (reg_c_uf && uie_en);
    assign o_rtc_irq = reg_c_irqf;
    // Bit 7 of a 0x70 write is stored in index_reg[7] (0 = NMI enabled) for bus-controller CPU NMI routing
    assign o_nmi_mask = index_reg[7];

    // CMOS writes, calendar advance, UIP, PIE/AIE/UIE, and flag clearing on Reg C read.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            index_reg <= '0;
            for (int i = 0; i < 128; i++)
                cmos_ram[i] <= 8'h00;
            sec_bin   <= 6'd0;
            min_bin   <= 6'd0;
            hour_bin  <= 5'd0;
            dow_bin   <= 3'd2;
            dom_bin   <= 5'd6;
            month_bin <= 4'd10;
            year_bin  <= 8'd97;
            sub_sec   <= '0;
            uip_phase <= 1'b0;
            reg_c_pf   <= 1'b0;
            reg_c_af   <= 1'b0;
            reg_c_uf   <= 1'b0;
            pie_div    <= '0;
            alarm_check_pending <= 1'b0;
            read_c_d1  <= 1'b0;
            cmos_ram[10] <= 8'h26;
            cmos_ram[11] <= 8'h02;
            cmos_ram[16] <= 8'h00;
            cmos_ram[23] <= P_EXT_MEMORY_KB[7:0];
            cmos_ram[24] <= P_EXT_MEMORY_KB[15:8];
            cmos_ram[48] <= P_EXT_MEMORY_KB[7:0];
            cmos_ram[49] <= P_EXT_MEMORY_KB[15:8];
            cmos_ram[50] <= 8'h19;
        end else begin
            alarm_check_pending <= 1'b0;

            if (read_c_d1) begin
                reg_c_pf   <= 1'b0;
                reg_c_af   <= 1'b0;
                reg_c_uf   <= 1'b0;
            end
            if (io_write_strobe) begin
                    if (!i_a0)
                        index_reg <= i_d;
                    else begin
                        unique case (index_reg[ 6: 0])
                            7'h00: sec_bin  <= dm_bin ? i_d[ 5: 0] : bcd_to_u6(i_d);
                            7'h02: min_bin  <= dm_bin ? i_d[ 5: 0] : bcd_to_u6(i_d);
                            7'h04: hour_bin <= dec_hour(i_d, dm_bin, mode_24h);
                            7'h06: dow_bin  <= i_d[ 2: 0];
                            7'h07: begin
                                logic [ 7: 0] dom_u8;
                                dom_u8 = bcd_to_u8(i_d);
                                dom_bin <= dm_bin ? i_d[ 4: 0] : dom_u8[ 4: 0];
                            end
                            7'h08: begin
                                logic [ 7: 0] mon_u8;
                                mon_u8 = bcd_to_u8(i_d);
                                month_bin <= dm_bin ? i_d[ 3: 0] : mon_u8[ 3: 0];
                            end
                            7'h09: year_bin <= dm_bin ? (i_d > 8'd99 ? 8'd99 : i_d)
                                : bcd_to_u8(i_d);
                            7'h01, 7'h03, 7'h05: cmos_ram[index_reg[ 6: 0]] <= i_d;
                            7'h0A              : cmos_ram[10]               <= i_d & 8'h7F;
                            7'h0B              : cmos_ram[11]               <= i_d;
                            7'h32              : cmos_ram[50]               <= i_d;
                            7'h0C, 7'h0D       : ;
                            default            : cmos_ram[index_reg[ 6: 0]] <= i_d;
                        endcase
                    end
                end

            if (!set_stop) begin
                    if (sub_sec < LP_SUB_LAST) begin
                        sub_sec <= sub_sec + 1'b1;
                        uip_phase <= ((sub_sec + 1'b1) >= LP_UIP_START);
                    end else begin
                        sub_sec   <= '0;
                        uip_phase <= 1'b0;
                        alarm_check_pending <= 1'b1;
                        // second carry chain
                        if (sec_bin != 6'd59)
                            sec_bin <= sec_bin + 1'b1;
                        else begin
                            sec_bin <= 6'd0;
                            if (min_bin != 6'd59)
                                min_bin <= min_bin + 1'b1;
                            else begin
                                min_bin <= 6'd0;
                                if (hour_bin != 5'd23)
                                    hour_bin <= hour_bin + 1'b1;
                                else begin
                                    hour_bin <= 5'd0;
                                    if (dow_bin == 3'd7)
                                        dow_bin <= 3'd1;
                                    else
                                        dow_bin <= dow_bin + 1'b1;
                                    begin
                                        int fy, dmax;
                                        fy = full_year(cmos_ram[50], year_bin);
                                        dmax = dim(32'(month_bin), fy);
                                        if (32'(dom_bin) == 32'(dmax)) begin
                                            dom_bin <= 5'd1;
                                            if (month_bin == 4'd12) begin
                                                month_bin <= 4'd1;
                                                if (year_bin == 8'd99) begin
                                                    year_bin <= 8'd0;
                                                    cmos_ram[50] <= century_bcd_inc(cmos_ram[50]);
                                                end else
                                                    year_bin <= year_bin + 1'b1;
                                            end else
                                                month_bin <= month_bin + 1'b1;
                                        end else
                                            dom_bin <= dom_bin + 1'b1;
                                    end
                                end
                            end
                        end
                        reg_c_uf <= 1'b1;
                    end
                end

            if (pie_reload_q > 0) begin
                    if (pie_div >= pie_reload_q - 1'b1) begin
                        pie_div <= '0;
                        reg_c_pf <= 1'b1;
                    end else
                        pie_div <= pie_div + 1'b1;
                end

            if (alarm_check_pending && alarm_now) begin
                reg_c_af   <= 1'b1;
            end

            read_c_d1 <= read_c_pulse;
        end
    end

endmodule
