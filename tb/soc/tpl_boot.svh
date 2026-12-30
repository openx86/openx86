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
//  File       : tpl_boot.svh
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 21:28:23 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Standalone SoC boot stimulus and checks for tpl_tb.
// ============================================================================

    if (P_STANDALONE) begin : g_boot
        logic card_cmd;
        logic card_cmd_oe;
        logic [3: 0] card_dat;
        logic card_dat_oe;
        logic key_valid;
        logic [7: 0] key_byte;
        logic key_ready;
        logic key_clk_low;
        logic key_dat_low;
        logic key_error;
        logic saw_sd_read;
        logic saw_reset;
        logic saw_flat;
        logic saw_post;
        logic saw_boot;
        logic sent_command;
        string prior_screen;
        int scenario;
        int max_cycles;
        int cycles;
        int setup_exit_step;

        assign io_sdio_cmd = card_cmd_oe ? card_cmd : 1'bz;
        assign io_sdio_dat = card_dat_oe ? card_dat : 4'bzzzz;
        pullup (io_sdio_cmd);
        for (genvar lane = 0; lane < 4; lane++) begin : g_sd_pullup
            pullup (io_sdio_dat[lane]);
        end
        assign kbd_clk_in = !(key_clk_low || (o_ps2_kbd_clk_oe && !o_ps2_kbd_clk_out));
        assign kbd_dat_in = !(key_dat_low || (o_ps2_kbd_dat_oe && !o_ps2_kbd_dat_out));

        sd_card_model #(.P_SECTORS(P_DISK_SECTOR_COUNT)) u_sd_card (
            .i_sd_clk           (o_sdio_clk),
            .i_cmd              (io_sdio_cmd),
            .i_host_cmd_oe      (u_soc.sdio_cmd_oe),
            .i_dat              (io_sdio_dat),
            .i_host_dat_oe      (u_soc.sdio_dat_oe),
            .i_corrupt_data_crc (1'b0),
            .o_cmd              (card_cmd),
            .o_cmd_oe           (card_cmd_oe),
            .o_dat              (card_dat),
            .o_dat_oe           (card_dat_oe),
            .clk                (clk),
            .rst_n              (rst_n)
        );

        ps2_keyboard_model #(.P_HALF_CYCLES(40), .P_INHIBIT_CYCLES(160)) u_keyboard (
            .i_ps2_clk        (kbd_clk_in),
            .i_ps2_data       (kbd_dat_in),
            .i_send_valid     (key_valid),
            .i_send_byte      (key_byte),
            .o_send_ready     (key_ready),
            .o_clk_drive_low  (key_clk_low),
            .o_data_drive_low (key_dat_low),
            .o_command_strobe (),
            .o_command        (),
            .o_frame_error    (key_error),
            .clk              (clk),
            .rst_n            (rst_n)
        );

        initial boot_clk = 1'b0;
        always #5 boot_clk = ~boot_clk;

        always @(posedge clk or negedge rst_n) begin
            if (!rst_n) begin
                saw_sd_read <= 1'b0;
                saw_reset   <= 1'b0;
                saw_flat    <= 1'b0;
                saw_post    <= 1'b0;
                saw_boot    <= 1'b0;
            end else begin
                if (u_sd_card.data_armed && u_sd_card.read_lba == 0)
                    saw_sd_read <= 1'b1;
                if (u_soc.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector == 16'hf000 &&
                    u_soc.u_cpu.cpu_core_0.u_pipeline.u_ifu.eip_r == 32'h0000_fff0)
                    saw_reset <= 1'b1;
                if (u_soc.u_cpu.cpu_core_0.u_rf_cr0.o_data[0] &&
                    u_soc.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector == 16'h0008)
                    saw_flat <= 1'b1;
                if (saw_flat && u_soc.u_sdram.behav_mem[22'h000010][31:16] == 16'hf000 &&
                    u_soc.u_sdram.behav_mem[22'h000013][31:16] == 16'hf000 &&
                    u_soc.u_sdram.behav_mem[22'h000016][31:16] == 16'hf000)
                    saw_post <= 1'b1;
                if (saw_post && !u_soc.u_cpu.cpu_core_0.u_rf_cr0.o_data[0] &&
                    u_soc.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector ==
                        u_soc.u_sdram.behav_mem[22'h000019][31:16] &&
                    u_soc.u_cpu.cpu_core_0.u_pipeline.u_ifu.eip_r[15:0] ==
                        u_soc.u_sdram.behav_mem[22'h000019][15:0])
                    saw_boot <= 1'b1;
            end
        end

        always @(posedge clk) begin
            if (rst_n && u_soc.u_chipset.u_chip_com1.thr_write_pulse)
                $write("%c", u_soc.u_chipset.u_chip_com1.thr_shadow);
            if (rst_n && key_error)
                $fatal(1, "FAIL PS/2 frame error");
        end

        function automatic string screen_text();
            string result;
            logic [7: 0] ch;
            result = "";
            for (int row = 0; row < 25; row++) begin
                for (int col = 0; col < 80; col++) begin
                    ch = u_soc.u_vga.vram_inst.mem[32'h0001_8000 + (row * 80 + col) * 2];
                    result = {result, (ch >= 8'h20 && ch <= 8'h7e) ? string'(ch) : " "};
                end
                result = {result, "\n"};
            end
            return result.tolower();
        endfunction

        function automatic bit contains_text(input string screen, input string needle);
            for (int i = 0; i + needle.len() <= screen.len(); i++) begin
                if (screen.substr(i, i + needle.len() - 1) == needle)
                    return 1'b1;
            end
            return 1'b0;
        endfunction

        function automatic bit visible_text_mode();
            return (u_soc.u_vga.vga_mode == 2'b01 || u_soc.u_vga.vga_mode == 2'b10) &&
                   u_soc.u_vga.video_active;
        endfunction

        function automatic bit new_version_line(input string screen);
            string line;
            for (int row = 0; row < 25; row++) begin
                line = screen.substr(row * 81, row * 81 + 79);
                if (contains_text(line, "dos") && contains_text(line, "6.22") &&
                    !contains_text(prior_screen, line))
                    return 1'b1;
            end
            return 1'b0;
        endfunction

        task automatic send_key(input logic [7: 0] code);
            @(negedge clk);
            while (!key_ready) begin
                if (cycles >= max_cycles) $fatal(1, "FAIL keyboard did not become ready");
                @(negedge clk);
                cycles++;
            end
            key_byte = code;
            key_valid = 1'b1;
            trace_key(code);
            @(negedge clk);
            key_valid = 1'b0;
        endtask

        task automatic release_key(input logic [7: 0] code);
            send_key(8'hf0);
            send_key(code);
        endtask

        task automatic load_roms();
            string bios_path;
            string vga_path;
            int fd;
            int n;
            bios_path = "bios/seabios/out/bios.bin";
            vga_path = "bios/seabios/out/vgabios.bin";
            if ($value$plusargs("SEABIOS_BIN=%s", bios_path)) begin end
            if ($value$plusargs("BIOS_BIN=%s", bios_path)) begin end
            if ($value$plusargs("VGABIOS_BIN=%s", vga_path)) begin end
            fd = $fopen(bios_path, "rb");
            if (fd == 0) $fatal(1, "FAIL cannot open BIOS %s", bios_path);
            n = $fread(u_bios_24lc32.mem, fd);
            $fclose(fd);
            if (n != 131072) $fatal(1, "FAIL BIOS must contain 131072 bytes, got %0d", n);
            fd = $fopen(vga_path, "rb");
            if (fd == 0) $fatal(1, "FAIL cannot open VGA BIOS %s", vga_path);
            for (int i = 0; i < 131072; i++) u_bios_24lc32.vga_mem[i] = 8'hff;
            n = $fread(u_bios_24lc32.vga_mem, fd);
            $fclose(fd);
            if (n < 512 || u_bios_24lc32.vga_mem[0] != 8'h55 ||
                u_bios_24lc32.vga_mem[1] != 8'haa)
                $fatal(1, "FAIL invalid VGA BIOS %s", vga_path);
            $display("BIOS %s, VGA BIOS %s (%0d bytes)", bios_path, vga_path, n);
        endtask

        task automatic load_disk();
            string path;
            int fd;
            int size;
            int n;
            path = P_DEFAULT_SD;
            if ($value$plusargs("SD_IMAGE=%s", path)) begin end
            for (int i = 0; i < P_DISK_SECTOR_COUNT * 512; i++) u_sd_card.image[i] = 8'h00;
            if (path == "") begin
                if (scenario == 2 || scenario == 3)
                    $fatal(1, "FAIL SD image required");
                $display("SD image: none");
            end else begin
                fd = $fopen(path, "rb");
                if (fd == 0) $fatal(1, "FAIL cannot open SD image %s", path);
                if ($fseek(fd, 0, 2) != 0) $fatal(1, "FAIL cannot seek SD image");
                size = $ftell(fd);
                if (size <= 0 || size > P_DISK_SECTOR_COUNT * 512 || size % 512 != 0)
                    $fatal(1, "FAIL invalid SD image size %0d", size);
                if ($fseek(fd, 0, 0) != 0) $fatal(1, "FAIL cannot rewind SD image");
                n = $fread(u_sd_card.image, fd);
                $fclose(fd);
                if (n != size) $fatal(1, "FAIL incomplete SD image read %0d/%0d", n, size);
                if ((scenario == 2 || scenario == 3) &&
                    (u_sd_card.image[510] != 8'h55 || u_sd_card.image[511] != 8'haa))
                    $fatal(1, "FAIL missing boot signature in %s", path);
                $display("SD image %s (%0d bytes, %0d sectors)", path, n, n / 512);
            end
        endtask

        initial begin
            string screen;
            bit passed;
            boot_rst_n = 1'b0;
            key_valid = 1'b0;
            key_byte = 8'h00;
            sent_command = 1'b0;
            setup_exit_step = 0;
            passed = 1'b0;
            scenario = P_SCENARIO;
            void'($value$plusargs("SCENARIO=%d", scenario));
            max_cycles = 500_000_000;
            void'($value$plusargs("MAX_CYCLES=%d", max_cycles));
            if (max_cycles <= 0) $fatal(1, "FAIL MAX_CYCLES must be positive");
            $readmemh("rtl/device/vga/vga_font_8x16.hex",
                      u_soc.u_vga.font_rom_inst.font_rom_inst.rom);
            load_roms();
            load_disk();
            #27;
            boot_rst_n = 1'b1;
            for (cycles = 0; cycles < max_cycles && !passed; cycles++) begin
                @(negedge clk);
                if ((cycles % 65536) == 0) begin
                    if (scenario == 2 || scenario == 3) screen = screen_text();
                    case (scenario)
                        0: passed = 1'b0;
                        1: passed = saw_reset && saw_post && saw_boot;
                        2: passed = saw_sd_read && visible_text_mode() &&
                                    contains_text(screen, "www.changwei.me");
                        3: begin
                            if (!sent_command && visible_text_mode() && setup_exit_step == 0 &&
                                contains_text(screen, "to exit setup, press f3")) begin
                                send_key(8'h04);
                                release_key(8'h04);
                                setup_exit_step = 1;
                            end else if (!sent_command && visible_text_mode() && setup_exit_step == 1 &&
                                         contains_text(screen, "and then press f3")) begin
                                send_key(8'h04);
                                release_key(8'h04);
                                setup_exit_step = 2;
                            end
                            if (!sent_command && visible_text_mode() &&
                                (contains_text(screen, "a:\\>") || contains_text(screen, "c:\\>"))) begin
                                prior_screen = screen;
                                send_key(8'h2a);
                                release_key(8'h2a);
                                send_key(8'h24);
                                release_key(8'h24);
                                send_key(8'h2d);
                                release_key(8'h2d);
                                send_key(8'h5a);
                                release_key(8'h5a);
                                sent_command = 1'b1;
                                $display("Sent ver to DOS");
                            end
                            passed = sent_command && saw_sd_read && visible_text_mode() &&
                                     new_version_line(screen);
                        end
                        default: $fatal(1, "FAIL unknown scenario %0d", scenario);
                    endcase
                end
                if ((cycles % 1000000) == 0) begin
                    $display("Boot cycle=%0d CS:EIP=%04h:%08h EAX=%08h EDX=%08h SD=%0d LBA=%0d POST=%b INT19=%b",
                             cycles, u_soc.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector,
                             u_soc.u_cpu.cpu_core_0.u_pipeline.u_ifu.eip_r,
                             u_soc.u_cpu.cpu_core_0.gpr_read_data[0],
                             u_soc.u_cpu.cpu_core_0.gpr_read_data[2],
                             u_sd_card.card_state, u_sd_card.read_lba, saw_post, saw_boot);
                    $fflush();
                end
            end
            if (scenario == 0) passed = saw_reset && cycles >= max_cycles;
            if (!passed)
                $fatal(1, "FAIL scenario=%0d cycles=%0d reset=%b flat=%b post=%b SD=%b key=%b screen=%s",
                       scenario, cycles, saw_reset, saw_flat, saw_post, saw_sd_read,
                       sent_command, screen_text());
            if (capture_enabled) begin
                int start_frames;
                int waited;
                start_frames = int'(capture_frames);
                waited = 0;
                while (int'(capture_frames) < start_frames + 2 && waited < 1_680_000) begin
                    @(negedge clk);
                    waited++;
                end
                if (int'(capture_frames) < start_frames + 2)
                    $fatal(1, "FAIL VGA recording timed out");
                cycle_record_finish_boundary();
                emu_finish(cycle_record_active ? int'(cycle_record_index) : int'(capture_cycle),
                           "PASS", $sformatf("SoC scenario %0d", scenario));
            end
            $display("\nPASS scenario=%0d cycles=%0d", scenario, cycles);
            $finish;
        end
    end else begin : g_external
        assign kbd_clk_in = 1'b1;
        assign kbd_dat_in = 1'b1;
    end
