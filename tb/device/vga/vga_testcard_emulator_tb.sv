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
//  File       : vga_testcard_emulator_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 19:08:29 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Standalone emulator testbench that preloads the VGA adapter VRAM with an
//  animated RGB332 test card, records scanout pins and periodically traces
//  state.
// ----------------------------------------------------------------------------
//  Description:
//  Standalone animated VGA test-card emulator testbench
// ----------------------------------------------------------------------------
//  Test Flow:
//    1. Preload the real vga_graphics_adapter VRAM with an RGB332 test card
//    2. Release reset and let the adapter scan out 640x480@60Hz timing
//    3. Rotate the card palette after every completed frame and record VGA
//       pins through emu_vga_recorder, with trace snapshots every 50k cycles
//    4. Report PASS with frame, phase and VRAM checksum summary
// ============================================================================

module vga_testcard_emulator_tb;
    import emu_cycle_capture_pkg::*;

    import emu_trace_pkg::*;

    localparam int LP_SCREEN_W       = 640; // Width or value of screen in its destination representation
    localparam int LP_SCREEN_H       = 480; // Screen h constant
    localparam int LP_FRAME_CYCLES   = 420000; // Number of clock cycles for frame
    localparam int LP_DEFAULT_CYCLES = 1680000; // Number of clock cycles for default
    localparam int LP_SNAP_INTERVAL  = 50000; // Snap interval constant
    localparam int LP_CLOCK_HZ       = 100000000; // Clock frequency in Hz
    localparam int LP_MIN_FRAMES     = 2; // Minimum frames constant

    logic        clk;
    logic        rst_n;
    logic        o_vga_hsync;
    logic        o_vga_vsync;
    logic [ 3:0] o_vga_r;
    logic [ 3:0] o_vga_g;
    logic [ 3:0] o_vga_b;
    int          max_cycles;
    int          c;
    int          last_snap_cycle;
    int          last_rec_frames;
    logic [ 7:0] vga_font             [0:4095];
    logic [31:0] card_checksum;
    logic        rec_pix_valid;
    logic        rec_frame_end;
    logic [31:0] rec_completed_frames;
    logic [31:0] rec_saved_frames;
    logic        cycle_record_active;
    localparam string LP_CYCLE_SCHEMA = {
        "vga.mode:1\n",
        "vga.h_count:1\n",
        "vga.v_count:1\n",
        "vga.video_active:1\n",
        "vga.frames:1\n",
        "vga.saved_frames:1\n",
        "vga.vram_checksum:1\n",
        "cpu.present:1\n",
        "chipset.present:1\n",
        "bus.present:1\n",
        "cpu.reset_n:1\n"
    }; // Cycle schema constant

    function automatic logic [8191:0] cycle_state();
        logic [8191:0] state;
        state          = '0;
        state[0+:32]   = 32'(u_vga.vga_mode);
        state[32+:32]  = 32'(u_vga.h_count);
        state[64+:32]  = 32'(u_vga.v_count);
        state[96+:32]  = 32'(u_vga.video_active);
        state[128+:32] = rec_completed_frames;
        state[160+:32] = rec_saved_frames;
        state[192+:32] = card_checksum;
        state[224+:32] = 32'h0000_0000;
        state[256+:32] = 32'h0000_0000;
        state[288+:32] = 32'h0000_0000;
        state[320+:32] = 32'(rst_n);
        return state;
    endfunction

    logic io_write;
    logic [15: 0] io_address;
    logic [7: 0] io_data;

    vga_graphics_adapter u_vga (
        .i_io_en_w                        (io_write),
        .i_io_en_r                        (1'b0),
        .i_io_addr                        (io_address),
        .i_io_data_w                      (io_data),
        .o_io_data_r                      (),
        .i_mem_en_w                       (1'b0),
        .i_mem_en_r                       (1'b0),
        .i_mem_addr                       (20'h00000),
        .i_mem_data_w                     (8'h00),
        .o_mem_data_r                     (),
        .o_vga_graphics_adapter_phy_hsync (o_vga_hsync),
        .o_vga_graphics_adapter_phy_vsync (o_vga_vsync),
        .o_vga_graphics_adapter_phy_r     (o_vga_r),
        .o_vga_graphics_adapter_phy_g     (o_vga_g),
        .o_vga_graphics_adapter_phy_b     (o_vga_b),
        .clk                              (clk),
        .rst_n                            (rst_n)
    );

    task automatic write_vga_port(input logic [15: 0] addr, input logic [7: 0] data);
        @(negedge clk);
        io_write   = 1'b1;
        io_address = addr;
        io_data    = data;
        @(negedge clk);
        io_write = 1'b0;
    endtask

    // VGA pixel stream and frame-end pulse are sampled by the reusable recorder.
    assign rec_pix_valid = u_vga.video_active;
    assign rec_frame_end = (u_vga.h_count == 10'd799) && (u_vga.v_count == 10'd524);

    emu_vga_recorder #(
        .P_FRAME_W (LP_SCREEN_W),
        .P_FRAME_H (LP_SCREEN_H)
    ) u_vga_recorder (
        .i_pix_valid        (rec_pix_valid),
        .i_pix_x            (u_vga.h_count),
        .i_pix_y            (u_vga.v_count),
        .i_pix_r            (o_vga_r),
        .i_pix_g            (o_vga_g),
        .i_pix_b            (o_vga_b),
        .i_frame_end        (rec_frame_end),
        .i_hsync            (o_vga_hsync),
        .i_vsync            (o_vga_vsync),
        .o_completed_frames (rec_completed_frames),
        .o_saved_frames     (rec_saved_frames),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    // Functional block: Pack 3-3-2 RGB components into one RGB332 VRAM byte.
    function automatic logic [7:0] rgb332(input int r, input int g, input int b);
        return {r[2:0], g[2:0], b[1:0]};
    endfunction

    // Functional block: Plot one VRAM pixel with bounds checking.
    task automatic put_pixel(input int x, input int y, input logic [7:0] color);
        if ((x >= 0) && (x < LP_SCREEN_W) && (y >= 0) && (y < LP_SCREEN_H)) begin
            u_vga.vram_inst.mem[y*LP_SCREEN_W+x] = color;
        end
    endtask

    // Functional block: Draw scaled 8x16 font text using the VGA font ROM image.
    task automatic draw_text(input string text, input int x0, input int y0, input int scale,
                             input logic [7:0] color);
        int         ch;
        int         px;
        int         py;
        logic [7:0] row_bits;
        for (int ci = 0; ci < text.len(); ci++) begin
            ch = int'(text[ci]);
            for (int gy = 0; gy < 16; gy++) begin
                row_bits = vga_font[(ch<<4)+gy];
                for (int gx = 0; gx < 8; gx++) begin
                    if (row_bits[7-gx]) begin
                        for (int sy = 0; sy < scale; sy++) begin
                            py = y0 + gy * scale + sy;
                            for (int sx = 0; sx < scale; sx++) begin
                                px = x0 + ci * 8 * scale + gx * scale + sx;
                                put_pixel(px, py, color);
                            end
                        end
                    end
                end
            end
        end
    endtask

    // Functional block: Render the complete animated test card for one palette phase.
    task automatic render_card(input int phase);
        logic [ 7:0] bars      [0:7];
        logic [ 7:0] accent;
        logic [ 7:0] pix_color;
        logic [ 7:0] shadow;
        logic [31:0] sum;
        int          bar_w;
        bars[0] = rgb332(6, 6, 3);
        bars[1] = rgb332(7, 7, 0);
        bars[2] = rgb332(0, 7, 3);
        bars[3] = rgb332(0, 7, 0);
        bars[4] = rgb332(7, 0, 3);
        bars[5] = rgb332(7, 0, 0);
        bars[6] = rgb332(0, 0, 3);
        bars[7] = rgb332(0, 0, 0);
        case (phase & 3)
            0:       accent = rgb332(0, 7, 3);
            1:       accent = rgb332(7, 7, 0);
            2:       accent = rgb332(7, 0, 3);
            default: accent = rgb332(0, 7, 0);
        endcase
        shadow = rgb332(0, 0, 0);
        bar_w  = LP_SCREEN_W / 8;
        sum    = 32'h0;
        for (int y = 0; y < LP_SCREEN_H; y++) begin
            for (int x = 0; x < LP_SCREEN_W; x++) begin
                if (y < 80) begin
                    pix_color = bars[x/bar_w];
                end else begin
                    if (y >= 420) begin
                        pix_color = bars[7-(x/bar_w)];
                    end else begin
                        if ((y >= 96) && (y < 384) && (x >= 32) && (x < 608)) begin
                            pix_color = rgb332(1, 1, 1);
                            if (((x % 32) == 0) || ((y % 32) == 0)) begin
                                pix_color = rgb332(1, 2, 2);
                            end
                        end else begin
                            pix_color = rgb332(0, 1 + (y >> 6), 2);
                            if (((x >> 5) & 1) != 0) begin
                                pix_color = rgb332(0, 1 + (y >> 6), 1);
                            end
                        end
                    end
                end
                if ((x < 6) || (x >= LP_SCREEN_W - 6) ||
                    (y < 80 ? ((y < 6) || (y >= 74)) : ((y >= 420) && ((y < 426) || (y >= 474)))))
                    begin
                    pix_color = accent;
                end
                u_vga.vram_inst.mem[y*LP_SCREEN_W+x] = pix_color;
                sum                                  = sum + {24'h0, pix_color};
            end
        end
        // Corner registration marks.
        for (int k = 0; k < 24; k++) begin
            put_pixel(20 + k, 20, rgb332(7, 7, 7));
            put_pixel(20, 20 + k, rgb332(7, 7, 7));
            put_pixel(LP_SCREEN_W - 21 - k, 20, rgb332(7, 7, 7));
            put_pixel(LP_SCREEN_W - 21, 20 + k, rgb332(7, 7, 7));
            put_pixel(20 + k, LP_SCREEN_H - 21, rgb332(7, 7, 7));
            put_pixel(20, LP_SCREEN_H - 21 - k, rgb332(7, 7, 7));
            put_pixel(LP_SCREEN_W - 21 - k, LP_SCREEN_H - 21, rgb332(7, 7, 7));
            put_pixel(LP_SCREEN_W - 21, LP_SCREEN_H - 21 - k, rgb332(7, 7, 7));
        end
        // Title block with a drop shadow.
        draw_text("OpenX86", 184, 132, 5, shadow);
        draw_text("OpenX86", 180, 128, 5, rgb332(7, 7, 7));
        draw_text("VGA TEST CARD", 180, 236, 3, shadow);
        draw_text("VGA TEST CARD", 176, 232, 3, rgb332(7, 7, 0));
        draw_text("640x480  RGB332  100 MHz", 136, 292, 2, shadow);
        draw_text("640x480  RGB332  100 MHz", 132, 288, 2, rgb332(3, 7, 7));
        draw_text($sformatf("PHASE %0d / 4  -  LIVE SCANOUT", phase & 3), 104, 344, 2, rgb332(
                  7, 7, 7));
        draw_text("OPENX86 EMULATOR  -  CAPTURED FROM VGA PINS", 160, 394, 1, rgb332(6, 6, 6));
        // Four phase indicators, one highlighted per frame.
        for (int p = 0; p < 4; p++) begin
            for (int yy = 0; yy < 14; yy++) begin
                for (int xx = 0; xx < 28; xx++) begin
                    if (p == (phase & 3)) begin
                        put_pixel(236 + p * 44 + xx, 56 + yy, rgb332(7, 7, 7));
                    end else begin
                        put_pixel(236 + p * 44 + xx, 56 + yy, rgb332(2, 2, 2));
                    end
                end
            end
        end
        card_checksum = sum;
    endtask

    // Functional block: Emit a detailed test-card snapshot at a cycle for the GUI.
    task automatic emit_snapshot(input int cycle, input string reason);
        emu_info(cycle, "reason", reason);
        emu_info(cycle, "scene", "Animated VGA test card (vga_graphics_adapter scanout)");
        emu_info(cycle, "phase", $sformatf("%0d / 4", cycle / LP_FRAME_CYCLES % 4));
        emu_info(cycle, "vga_mode", "Graphics 640x480, RGB332 VRAM -> RGB444 pins");
        emu_info(cycle, "vga_timing", "800x525 total; 525 HSYNC / 1 VSYNC per frame");
        emu_info(cycle, "frame_cycles", $sformatf("%0d", LP_FRAME_CYCLES));
        emu_info(cycle, "vga_frames", $sformatf("%0d", rec_completed_frames));
        emu_info(cycle, "vga_saved_frames", $sformatf("%0d", rec_saved_frames));
        emu_info(cycle, "vram_checksum", $sformatf("%08h", card_checksum));
        emu_info(cycle, "pixel_clock", "25.175 MHz equivalent (100 MHz clk / 4)");
        emu_info(cycle, "capture.interval_cycles", "50000");
        emu_info(cycle, "cpu.status", "unavailable");
        emu_info(cycle, "chipset.status", "unavailable");
        emu_info(cycle, "bus.status", "unavailable");
        emu_info(cycle, "vga.mode", $sformatf("%0h", u_vga.vga_mode));
        emu_info(cycle, "vga.h_count", $sformatf("%0h", u_vga.h_count));
        emu_info(cycle, "vga.v_count", $sformatf("%0h", u_vga.v_count));
        emu_info(cycle, "capture.complete", "1");
        emu_trace_flush();
        trace_memory_request(cycle);
    endtask

    // The standalone card exposes only its VRAM through the live memory view.
    task automatic trace_memory_request(input int cycle);
        integer        request_fd;
        integer        response_fd;
        integer        parsed;
        logic   [31:0] request_id;
        logic   [31:0] start_addr;
        logic   [ 3:0] address_mode;
        logic   [32:0] address;
        request_fd = $fopen({g_run_dir, "/memory_request.txt"}, "r");
        if (request_fd != 0) begin
            address_mode = 4'd0;
            parsed       = $fscanf(request_fd, "%h %h %h", request_id, start_addr, address_mode);
            $fclose(request_fd);
            if (parsed >= 2) begin
                response_fd = $fopen({g_run_dir, "/memory_response.txt"}, "w");
                if (response_fd != 0) begin
                    $fdisplay(response_fd, "%08h %08h %0d", request_id, start_addr, cycle);
                    for (int i = 0; i < 256; i++) begin
                        address = {1'b0, start_addr} + 33'(i);
                        if ((address_mode == 4'd0) && (address >= 33'h0000a0000) &&
                            (address < (33'h0000a0000 + 33'(LP_SCREEN_W * LP_SCREEN_H))))
                            begin
                            $fdisplay(response_fd, "%02h",
                                      u_vga.vram_inst.mem[address-33'h0000a0000]);
                        end else begin
                            $fdisplay(response_fd, "--");
                        end
                    end
                    $fdisplay(response_fd, "END");
                    $fclose(response_fd);
                end
            end
        end
    endtask

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Functional block: Fill VRAM, run animation phases and report verdict.
    initial begin
        int phase;
        rst_n               = 1'b0;
        io_write            = 1'b0;
        io_address          = 16'h0000;
        io_data             = 8'h00;
        c                   = 0;
        last_snap_cycle     = 0;
        last_rec_frames     = 0;
        card_checksum       = 32'h0;
        cycle_record_active = 1'b0;
        emu_trace_open("vga_testcard_emulator_tb", LP_CLOCK_HZ, LP_SCREEN_W, LP_SCREEN_H);
        $readmemh("rtl/device/vga/vga_font_8x16.hex", vga_font);
        render_card(0);
        $display("=== vga_testcard_emulator ===");
        $display("vga_testcard_emulator: VRAM loaded, checksum=%08h", card_checksum);
        max_cycles = LP_DEFAULT_CYCLES;
        void'($value$plusargs("MAX_CYCLES=%0d", max_cycles));
        rst_n = 1'b0;
        #27;
        rst_n = 1'b1;
        write_vga_port(16'h03CE, 8'h06);
        write_vga_port(16'h03CF, 8'h01);
        if ($test$plusargs("EMU_CYCLE_RECORD")) begin
            if (!emu_cycle_begin_vga(
                    {g_run_dir, "/cycles.dat"}, LP_CYCLE_SCHEMA, cycle_state(), u_vga.vram_inst.mem
                )) begin
                $fatal(1, "FAIL cannot initialize VGA cycle recording");
            end
            cycle_record_active = 1'b1;
        end
        emu_mark(0, "system", "Test card preloaded",
                 "VRAM filled with RGB332 test card; adapter reset released");
        emit_snapshot(0, "reset");
        while (c < max_cycles) begin
            @(posedge clk);
            c = c + 1;
            @(negedge clk);
            #1;
            if (rec_completed_frames > last_rec_frames) begin
                last_rec_frames = rec_completed_frames;
                phase           = int'(rec_completed_frames % 4);
                render_card(phase);
                if (cycle_record_active && !emu_cycle_replace_vram(u_vga.vram_inst.mem)) begin
                    $fatal(1, "FAIL cannot record VGA memory changes");
                end
                $display(
                    "vga_testcard_emulator: frame %0d complete, rendered phase %0d checksum=%08h",
                    rec_completed_frames - 1, phase, card_checksum);
                emu_mark(c, "frame", $sformatf(
                         "Frame %0d scanout complete", rec_completed_frames - 1), $sformatf(
                         "Period=420000 cycles, phase %0d palette queued next", phase));
                emit_snapshot(c, "frame");
                last_snap_cycle = c;
            end
            if ((c - last_snap_cycle) >= LP_SNAP_INTERVAL) begin
                last_snap_cycle = c;
                emit_snapshot(c, "periodic");
            end
            if ((c % 420000) == 0) begin
                $display("dbg c=%0d frames=%0d saved=%0d checksum=%08h", c, rec_completed_frames,
                         rec_saved_frames, card_checksum);
            end
            if (cycle_record_active && !emu_cycle_advance(64'(c), cycle_state())) begin
                $fatal(1, "FAIL cannot record VGA simulation cycle");
            end
        end
        emit_snapshot(c, "final");
        if (rec_completed_frames < LP_MIN_FRAMES) begin
            $fatal(1, "vga_testcard_emulator FAIL: only %0d complete VGA frames captured",
                   rec_completed_frames);
        end
        if (cycle_record_active) begin
            if (!emu_cycle_end()) begin
                $fatal(1, "FAIL cannot finalize VGA cycle recording");
            end
            cycle_record_active = 1'b0;
        end
        emu_finish(c, "PASS", $sformatf(
                   "frames=%0d saved_frames=%0d checksum=%08h",
                   rec_completed_frames,
                   rec_saved_frames,
                   card_checksum
                   ));
        $display(
            "PASS vga_testcard_emulator (cycles=%0d frames=%0d saved_frames=%0d checksum=%08h)", c,
            rec_completed_frames, rec_saved_frames, card_checksum);
        $finish;
    end

endmodule
