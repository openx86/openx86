// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : changwei_boot_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Floppy-boot the changwei.asm image and verify VGA text output
// ============================================================================
//  Module Overview:
//  Testbench: Boot the 512-byte floppy image artifacts/changwei/changwei.bin
//  (assembled from emulator_native/assets/changwei_boot.asm) through the minimal floppy
//  SeaBIOS profile (artifacts/seabios-changwei/bios.bin) and verify that the
//  INT 10h teletype output writes "www.changwei.m1" to the VGA text buffer.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Load the minimal 128 KiB floppy SeaBIOS ROM (SEABIOS_BOOT_PROFILE=floppy)
//    - Mount the boot sector in the flash-backed 1.44 MiB floppy image at LBA0
//      using the OX86FDC1 base-image header
//    - Verify SeaBIOS initializes the FDC path, reads LBA0 through INT 13h DMA
//      to 0000:7C00, and executes the loaded boot sector
//    - Verify the boot sector's INT 10h AH=0x0E output appears in VGA text VRAM
//      at B8000 with attribute 0x07 as "www.changwei.m1"
//  Test Flow:
//    1. Load the 128 KiB floppy SeaBIOS ROM, check the reset vector
//    2. Build the flash-backed floppy base image (magic sector + changwei.bin)
//    3. Release reset, monitor UART, boot-sector execution, and VGA text VRAM
//    4. Verify the boot sector copy at 0000:7C00 and the VGA text attributes
//    5. Record a complete VGA frame when capture is enabled and report PASS
//  Key Checkpoints:
//    - CP1: SeaBIOS banner from the minimal floppy profile on COM1
//    - CP2: ATA-free floppy INT 13h transfer and execution at 0000:7C00
//    - CP3: "www.changwei.m1" in VGA text memory with attribute 0x07
// ============================================================================

module changwei_boot_tb;
    import emu_trace_pkg::*;

    localparam int            LP_BIOS_BYTES       = 128 * 1024;
    localparam int            LP_FLOPPY_SECTORS   = 2880;
    localparam int            LP_SECTOR_BYTES     = 512;
    localparam int            LP_FLOPPY_MAX_BYTES = LP_FLOPPY_SECTORS * LP_SECTOR_BYTES;
    localparam int            LP_MAGIC_BYTES      = 512;
    localparam int            LP_FLOPPY_BASE      = 'h01_0000;
    localparam int            LP_TEXT_CELLS       = 80 * 25;
    localparam int            LP_VGA_TEXT_OFFSET  = 'h18000;
    localparam int            LP_BOOT_SECTOR_WORD = 'h7DFE >> 2;
    localparam int            LP_VGA_POLL_PERIOD  = 4_096;
    localparam string         LP_BOOT_MESSAGE     = "www.changwei.m1";
    // Floppy flash media base-image magic "OX86FDC1" (little-endian byte order).
    localparam logic [ 7: 0]  LP_FLOPPY_MAGIC [0: 7] = '{
        8'h4F, 8'h58, 8'h38, 8'h36, 8'h46, 8'h44, 8'h43, 8'h31
    };

    logic         clk;
    logic         rst_n;
    logic         ps2_clk;
    logic         ps2_data;
    logic [15: 0] cs_selector;
    logic [31: 0] fetch_eip;
    logic [15: 0] boot_signature;
    logic         boot_sector_executed;
    logic         banner_seen;
    logic         vga_message_seen;
    logic         uart_message_seen;
    logic         thunk_seen;
    logic         uart_write;
    logic [ 7: 0] uart_data;
    int unsigned  cycle_count;
    int unsigned  max_cycles;
    string        uart_output;
    string        vga_text;
    logic [ 7: 0] reference_font [0: 4095];
    logic [ 7: 0] r_disk_image [0: LP_FLOPPY_MAX_BYTES - 1];
    int unsigned  r_disk_bytes;
    logic [31: 0] previous_fetch_eip;
    logic [15: 0] previous_cs;

    emu_soc_platform #(
        .P_USE_SDIO_DISK (1'b0),
        .P_ENABLE_FLOPPY (1'b1)
    ) dut (
        .o_vga_hsync       (),
        .o_vga_vsync       (),
        .o_vga_r           (),
        .o_vga_g           (),
        .o_vga_b           (),
        .o_ps2_kbd_clk_out (),
        .o_ps2_kbd_clk_oe  (),
        .i_ps2_kbd_clk_in  (ps2_clk),
        .o_ps2_kbd_dat_out (),
        .o_ps2_kbd_dat_oe  (),
        .i_ps2_kbd_dat_in  (ps2_data),
        .o_ps2_aux_clk_out (),
        .o_ps2_aux_clk_oe  (),
        .i_ps2_aux_clk_in  (1'b1),
        .o_ps2_aux_dat_out (),
        .o_ps2_aux_dat_oe  (),
        .i_ps2_aux_dat_in  (1'b1),
        .o_sdio_clk        (),
        .io_sdio_cmd       (),
        .io_sdio_dat       (),
        .o_sdram_clk       (),
        .o_sdram_cke       (),
        .o_sdram_cs_n      (),
        .o_sdram_ras_n     (),
        .o_sdram_cas_n     (),
        .o_sdram_we_n      (),
        .o_sdram_ba        (),
        .o_sdram_a         (),
        .o_sdram_dqm       (),
        .io_sdram_dq       (),
        .clk               (clk),
        .rst_n             (rst_n)
    );

    assign cs_selector    = dut.u_soc.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector;
    assign fetch_eip      = dut.u_soc.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip;
    assign boot_signature = dut.u_soc.u_sdram.behav_mem[LP_BOOT_SECTOR_WORD][31: 16];
    assign uart_write     = dut.u_soc.u_bus_controller.u_chip_com1.thr_write_pulse;
    assign uart_data      = dut.u_soc.u_bus_controller.u_chip_com1.thr_shadow;

    // Functional block: check whether a substring occurs within a captured buffer.
    function automatic bit contains_text(input string haystack, input string needle);
        for (int index = 0; index + needle.len() <= haystack.len(); index++)
            if (haystack.substr(index, index + needle.len() - 1) == needle)
                return 1'b1;
        return 1'b0;
    endfunction

    // Functional block: return the index of a substring, or -1 when absent.
    function automatic int find_text(input string haystack, input string needle);
        for (int index = 0; index + needle.len() <= haystack.len(); index++)
            if (haystack.substr(index, index + needle.len() - 1) == needle)
                return index;
        return -1;
    endfunction

    // Functional block: reconstruct printable VGA text content from text VRAM.
    function automatic string read_vga_text();
        string        screen_text;
        logic [ 7: 0] character;
        screen_text = {LP_TEXT_CELLS{" "}};
        for (int index = 0; index < LP_TEXT_CELLS; index++) begin
            character = dut.u_soc.u_vga.vram_inst.mem[LP_VGA_TEXT_OFFSET + (index * 2)];
            if ((character >= 8'h20) && (character <= 8'h7E))
                screen_text.putc(index, character);
        end
        return screen_text;
    endfunction

    // Functional block: read one byte from the SDRAM model at a physical address.
    function automatic logic [7: 0] read_ram_byte(input logic [31: 0] address);
        logic [31: 0] word;
        word = dut.u_soc.u_sdram.behav_mem[address[23: 2]];
        case (address[1: 0])
            2'd0:    return word[ 7:  0];
            2'd1:    return word[15:  8];
            2'd2:    return word[23: 16];
            default: return word[31: 24];
        endcase
    endfunction

    // Functional block: load the minimal 128 KiB floppy SeaBIOS ROM and check
    // that the reset vector at F000:FFF0 is a far jump into the ROM body.
    task automatic load_bios_image(input string bios_path);
        int           file_handle;
        int           bytes_read;
        logic [7: 0]  r_bios_image [0: LP_BIOS_BYTES - 1];
        file_handle = $fopen(bios_path, "rb");
        if (file_handle == 0)
            $fatal(1, "Cannot open BIOS image %s", bios_path);
        bytes_read = $fread(r_bios_image, file_handle);
        $fclose(file_handle);
        if (bytes_read != LP_BIOS_BYTES)
            $fatal(1, "Expected the 128 KiB minimal floppy SeaBIOS, got %0d bytes from %s",
                   bytes_read, bios_path);
        for (int index = 0; index < LP_BIOS_BYTES; index++)
            dut.u_soc.u_bios_24lc32.mem[index] = r_bios_image[index];
        if (dut.u_soc.u_bios_24lc32.mem[17'h1FFF0] != 8'hEA)
            $fatal(1, "BIOS reset vector is not a far jump: %02h",
                   dut.u_soc.u_bios_24lc32.mem[17'h1FFF0]);
        $display("Loaded minimal SeaBIOS %s (%0d bytes)", bios_path, bytes_read);
    endtask

    // Functional block: validate the floppy boot image and mount it at LBA0 of
    // the NOR flash-backed floppy media behind the 512-byte OX86FDC1 header.
    task automatic load_floppy_image(input string image_path);
        int file_handle;
        int bytes_read;
        int magic_index;
        file_handle = $fopen(image_path, "rb");
        if (file_handle == 0)
            $fatal(1, "Cannot open floppy image %s", image_path);
        bytes_read = $fread(r_disk_image, file_handle);
        if ($fgetc(file_handle) != -1) begin
            $fclose(file_handle);
            $fatal(1, "Floppy image %s exceeds the 1.44 MiB volume", image_path);
        end
        $fclose(file_handle);
        if ((bytes_read < LP_SECTOR_BYTES) || ((bytes_read % LP_SECTOR_BYTES) != 0) ||
            (bytes_read > LP_FLOPPY_MAX_BYTES))
            $fatal(1, "Invalid floppy image size %0d bytes from %s", bytes_read, image_path);
        if ((r_disk_image[510] != 8'h55) || (r_disk_image[511] != 8'hAA))
            $fatal(1, "Floppy image %s has no boot signature 55AA", image_path);
        for (magic_index = 0; magic_index < LP_MAGIC_BYTES; magic_index++)
            dut.g_flash.u_nor.mem[LP_FLOPPY_BASE + magic_index] =
                (magic_index < 8) ? LP_FLOPPY_MAGIC[magic_index] : 8'hFF;
        for (int index = 0; index < bytes_read; index++)
            dut.g_flash.u_nor.mem[LP_FLOPPY_BASE + LP_MAGIC_BYTES + index] =
                r_disk_image[index];
        r_disk_bytes = bytes_read;
        $display("Mounted floppy %s (%0d bytes, %0d sectors) at NOR base %05h",
                 image_path, bytes_read, bytes_read / LP_SECTOR_BYTES, LP_FLOPPY_BASE);
    endtask

    task automatic send_ps2_byte(input logic [ 7: 0] scan);
        logic [10: 0] frame;
        frame = {1'b1, ~^scan, scan, 1'b0};
        for (int index = 0; index < 11; index++) begin
            @(negedge clk);
            ps2_data = frame[index];
            repeat (32) @(negedge clk);
            ps2_clk = 1'b0;
            repeat (32) @(negedge clk);
            ps2_clk = 1'b1;
        end
        ps2_data = 1'b1;
    endtask

    function automatic logic [ 7: 0] dos_scan(input byte character);
        case (character)
            "a": return 8'h1C;
            "c": return 8'h21;
            "d": return 8'h23;
            "e": return 8'h24;
            "m": return 8'h3A;
            "n": return 8'h31;
            "o": return 8'h44;
            "r": return 8'h2D;
            "v": return 8'h2A;
            8'h0D: return 8'h5A;
            default: return 8'h00;
        endcase
    endfunction

    task automatic type_dos_command(input string command);
        logic [ 7: 0] scan;
        for (int index = 0; index < command.len(); index++) begin
            scan = dos_scan(command.getc(index));
            if (scan == 8'h00)
                $fatal(1, "Unsupported DOS test key %02h", command.getc(index));
            send_ps2_byte(scan);
            send_ps2_byte(8'hF0);
            send_ps2_byte(scan);
            repeat (4000) @(negedge clk);
        end
    endtask

    function automatic bit has_dos_prompt(input string text);
        return contains_text(text, "A:>") || contains_text(text, "A:\\>") || contains_text(text, "A>");
    endfunction

    task automatic verify_dos_boot();
        string current_screen;
        string recent_uart;
        int    uart_start;
        bit    observed;
        while (cycle_count < max_cycles && !(boot_sector_executed && cs_selector == 16'h0070))
            @(negedge clk);
        if (cycle_count >= max_cycles)
            $fatal(1, "DOS did not enter IO.SYS before the timeout");
        // F5 skips the installation disk's AUTOEXEC.BAT and CONFIG.SYS.
        send_ps2_byte(8'h03);
        send_ps2_byte(8'hF0);
        send_ps2_byte(8'h03);
        observed = 1'b0;
        while (cycle_count < max_cycles && !observed) begin
            repeat (LP_VGA_POLL_PERIOD) @(negedge clk);
            current_screen = read_vga_text();
            observed = has_dos_prompt(current_screen) || has_dos_prompt(uart_output);
        end
        if (!observed)
            $fatal(1, "DOS command prompt not reached: VGA='%s' UART='%s'", current_screen, uart_output);
        $display("DOS command prompt reached at cycle %0d", cycle_count);
        uart_start = uart_output.len();
        type_dos_command("command\r");
        observed = 1'b0;
        while (cycle_count < max_cycles && !observed) begin
            repeat (LP_VGA_POLL_PERIOD) @(negedge clk);
            current_screen = read_vga_text();
            recent_uart = uart_output.len() > uart_start ? uart_output.substr(uart_start, uart_output.len() - 1) : "";
            observed = has_dos_prompt(recent_uart);
        end
        if (!observed)
            $fatal(1, "COMMAND.COM did not return a prompt: VGA='%s' UART='%s'", current_screen, uart_output);
        uart_start = uart_output.len();
        type_dos_command("ver\r");
        observed = 1'b0;
        while (cycle_count < max_cycles && !observed) begin
            repeat (LP_VGA_POLL_PERIOD) @(negedge clk);
            recent_uart = uart_output.len() > uart_start ? uart_output.substr(uart_start, uart_output.len() - 1) : "";
            observed = contains_text(recent_uart, "MS-DOS Version 6.22");
        end
        if (!observed)
            $fatal(1, "VER did not report DOS 6.22: UART='%s' VGA='%s'", uart_output, read_vga_text());
        emu_info(cycle_count, "dos_version", "MS-DOS Version 6.22");
        emu_trace_flush();
        if (dut.capture_enabled)
            emu_finish(cycle_count, "PASS", "DOS 6.22 COMMAND.COM and VER");
        $display("PASS changwei_boot_tb DOS 6.22 COMMAND.COM and VER");
        $finish;
    endtask

    // Functional block: compare the 512-byte sector read into 0000:7C00
    // against the mounted floppy image to prove the INT 13h DMA path copied it.
    task automatic verify_boot_sector_copy();
        int          mismatch_count;
        logic [7: 0] ram_byte;
        mismatch_count = 0;
        for (int index = 0; index < LP_SECTOR_BYTES; index++) begin
            ram_byte = read_ram_byte(32'h0000_7C00 + 32'(index));
            if (ram_byte !== r_disk_image[index])
                mismatch_count = mismatch_count + 1;
        end
        if (mismatch_count != 0)
            $fatal(1, "Boot sector copy at 0000:7C00 differs from the floppy image in %0d bytes",
                   mismatch_count);
        $display("Verified 0000:7C00 matches the %0d-byte floppy boot image",
                 LP_SECTOR_BYTES);
    endtask

    // Functional block: verify every character cell of the boot message in VGA
    // text VRAM and check its attribute byte is the INT 10h teletype color 0x07.
    task automatic verify_vga_message(input string screen_text);
        int          position;
        logic [ 7: 0] character;
        logic [ 7: 0] attribute;
        position = find_text(screen_text, LP_BOOT_MESSAGE);
        if (position < 0)
            $fatal(1, "VGA text buffer does not contain '%s': '%s'",
                   LP_BOOT_MESSAGE, screen_text);
        for (int index = 0; index < LP_BOOT_MESSAGE.len(); index++) begin
            character = dut.u_soc.u_vga.vram_inst.mem[LP_VGA_TEXT_OFFSET + ((position + index) * 2)];
            attribute = dut.u_soc.u_vga.vram_inst.mem[LP_VGA_TEXT_OFFSET + ((position + index) * 2) + 1];
            if (character !== LP_BOOT_MESSAGE.getc(index))
                $fatal(1, "VGA character %0d mismatch: got %02h expected %02h",
                       index, character, LP_BOOT_MESSAGE.getc(index));
            if (attribute !== 8'h07)
                $fatal(1, "VGA attribute %0d mismatch: got %02h expected 07",
                       index, attribute);
        end
        $display("Verified VGA text '%s' at cell %0d with attribute 07",
                 LP_BOOT_MESSAGE, position);
    endtask

    // Compare the actual VGA pins with an independently loaded glyph bitmap
    // for a complete frame after the message has reached text memory.
    task automatic verify_vga_pixels(input string screen_text);
        int position;
        int cell_x;
        int cell_y;
        int x;
        int y;
        int char_index;
        int samples;
        int mismatches;
        int wait_cycles;
        logic [ 7: 0] glyph_row;
        logic [11: 0] expected_rgb;
        logic [11: 0] actual_rgb;
        position = find_text(screen_text, LP_BOOT_MESSAGE);
        cell_x = position % 80;
        cell_y = position / 80;
        if (position < 0 || cell_x + LP_BOOT_MESSAGE.len() > 80)
            $fatal(1, "Message does not fit on one VGA text row");
        wait_cycles = 0;
        do begin
            @(negedge clk);
            wait_cycles++;
        end while (((dut.u_soc.u_vga.h_count != 0) ||
                    (dut.u_soc.u_vga.v_count != 0)) && (wait_cycles < 420_010));
        if (wait_cycles >= 420_010)
            $fatal(1, "VGA frame start timed out");
        samples = 0;
        mismatches = 0;
        repeat (420_000) begin
            x = int'(dut.u_soc.u_vga.h_count) - cell_x * 8;
            y = int'(dut.u_soc.u_vga.v_count) - cell_y * 16;
            if ((x >= 0) && (x < LP_BOOT_MESSAGE.len() * 8) && (y >= 0) && (y < 16)) begin
                char_index = x / 8;
                glyph_row = reference_font[(int'(LP_BOOT_MESSAGE.getc(char_index)) * 16) + y];
                expected_rgb = glyph_row[7 - (x % 8)] ? 12'hAAA : 12'h000;
                actual_rgb = {dut.o_vga_r, dut.o_vga_g, dut.o_vga_b};
                if (actual_rgb !== expected_rgb) begin
                    if (mismatches < 5)
                        $display("VGA pixel mismatch x=%0d y=%0d got=%03h expected=%03h char=%02h glyph=%02h reference=%02h",
                                 x, y, actual_rgb, expected_rgb,
                                 dut.u_soc.u_vga.text_char, dut.u_soc.u_vga.text_glyph, glyph_row);
                    mismatches++;
                end
                samples++;
            end
            @(negedge clk);
        end
        if ((samples != LP_BOOT_MESSAGE.len() * 8 * 16) || (mismatches != 0))
            $fatal(1, "VGA glyph pixels invalid: samples=%0d mismatches=%0d", samples, mismatches);
        $display("Verified %0d VGA glyph pixels for '%s'", samples, LP_BOOT_MESSAGE);
    endtask

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Functional block: capture debug/boot UART, boot-sector execution and VGA
    // text-output checkpoints with cycle timestamps and trace milestones.
    always @(negedge clk) begin
        if (!rst_n) begin
            previous_fetch_eip    = 32'h0000_0000;
            previous_cs           = 16'h0000;
            cycle_count          = 0;
            uart_output          = "";
            banner_seen          = 1'b0;
            boot_sector_executed = 1'b0;
            uart_message_seen    = 1'b0;
            vga_message_seen     = 1'b0;
            thunk_seen           = 1'b0;
        end else begin
            cycle_count = cycle_count + 1;
            if (uart_write) begin
                if ((uart_data >= 8'h20) && (uart_data <= 8'h7E))
                    uart_output = {uart_output, string'(uart_data)};
                else if (uart_data == 8'h0A)
                    uart_output = {uart_output, "\n"};
                if (!banner_seen && contains_text(uart_output, "SeaBIOS")) begin
                    banner_seen = 1'b1;
                    emu_mark(cycle_count, "checkpoint", "SeaBIOS banner", "minimal floppy profile");
                    $display("CP1 SeaBIOS banner cycle=%0d", cycle_count);
                end
                if (!uart_message_seen && contains_text(uart_output, LP_BOOT_MESSAGE)) begin
                    uart_message_seen = 1'b1;
                    emu_mark(cycle_count, "milestone", LP_BOOT_MESSAGE, "INT 10h teletype on UART");
                    $display("TRACE boot_message cycle=%0d (UART)", cycle_count);
                end
            end
            if (!thunk_seen && (cs_selector == 16'h0000) &&
                (fetch_eip >= 32'h0000_0700) && (fetch_eip < 32'h0000_0800)) begin
                thunk_seen = 1'b1;
                $display("TRACE thunk cycle=%0d eip=%08h media=%0d present=%b",
                         cycle_count, fetch_eip,
                         dut.u_soc.g_floppy.u_media.media_state,
                         dut.u_soc.g_floppy.u_media.o_present);
            end
            if (boot_signature == 16'hAA55 && cs_selector == 16'h0000 &&
                fetch_eip >= 32'h0000_7C00 && fetch_eip < 32'h0000_7E00 &&
                !boot_sector_executed) begin
                boot_sector_executed = 1'b1;
                emu_mark(cycle_count, "milestone", "Boot sector executed", "floppy LBA0 at 0000:7C00");
                $display("TRACE boot_sector cycle=%0d cs=%04h eip=%08h",
                         cycle_count, cs_selector, fetch_eip);
            end
            if ($test$plusargs("DOS_TRACE") && cs_selector != previous_cs)
                $display("SEG_TRACE cycle=%0d from=%04h:%04h to=%04h:%04h",
                         cycle_count, previous_cs, previous_fetch_eip[15: 0],
                         cs_selector, fetch_eip[15: 0]);
            previous_cs        = cs_selector;
            previous_fetch_eip = fetch_eip;
            if ($test$plusargs("DOS_TRACE") && dut.u_soc.u_bus_controller.o_floppy_req) begin
                $display("FLOPPY_TRACE cycle=%0d lba=%0d dma=%08h cs=%04h eip=%08h",
                         cycle_count, dut.u_soc.floppy_lba,
                         dut.u_soc.u_bus_controller.dma_master_addr, cs_selector, fetch_eip);
            end
            if ($test$plusargs("DOS_TRACE") && (cycle_count % 1_000_000 == 0)) begin
                $display("DOS_MEMORY 0700=%02h%02h%02h%02h 7c00=%02h%02h%02h%02h",
                         read_ram_byte(32'h700), read_ram_byte(32'h701),
                         read_ram_byte(32'h702), read_ram_byte(32'h703),
                         read_ram_byte(32'h7c00), read_ram_byte(32'h7c01),
                         read_ram_byte(32'h7c02), read_ram_byte(32'h7c03));
                $display("DOS_TRACE cycle=%0d cs=%04h eip=%08h fdc=%0d media=%0d lba=%0d uart='%s'",
                         cycle_count, cs_selector, fetch_eip,
                         dut.u_soc.u_bus_controller.u_chip_fdc.fdc_state,
                         dut.u_soc.g_floppy.u_media.media_state,
                         dut.u_soc.floppy_lba, uart_output);
            end
            if (boot_sector_executed && !vga_message_seen &&
                ((cycle_count % LP_VGA_POLL_PERIOD) == 0)) begin
                vga_text = read_vga_text();
                if (contains_text(vga_text, LP_BOOT_MESSAGE)) begin
                    vga_message_seen = 1'b1;
                    emu_mark(cycle_count, "milestone", LP_BOOT_MESSAGE, "INT 10h teletype on VGA");
                    $display("TRACE vga_message cycle=%0d", cycle_count);
                end
            end
        end
    end

    // Functional block: load artifacts, run the floppy boot, verify the VGA
    // text output and record at least one complete VGA frame before PASS.
    initial begin
        string bios_path;
        string disk_path;
        int    capture_wait;
        logic [31: 0] capture_target;
        rst_n        = 1'b0;
        ps2_clk      = 1'b1;
        ps2_data     = 1'b1;
        max_cycles   = 20_000_000;
        uart_output  = "";
        vga_text     = "";
        r_disk_bytes = 0;
        bios_path    = "artifacts/seabios-changwei/bios.bin";
        disk_path    = "images/disk/changwei.bin";
        void'($value$plusargs("SEABIOS_BIN=%s", bios_path));
        void'($value$plusargs("DISK_IMG=%s", disk_path));
        void'($value$plusargs("MAX_CYCLES=%d", max_cycles));
        $readmemh("rtl/device/vga/vga_font_8x16.hex", dut.u_soc.u_vga.font_rom_inst.font_rom_inst.rom);
        $readmemh("rtl/device/vga/vga_font_8x16.hex", reference_font);
        // Let the behavioral NOR flash model initialize its array before mounting the image.
        @(negedge clk);
        load_bios_image(bios_path);
        load_floppy_image(disk_path);
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        if (r_disk_bytes == LP_FLOPPY_MAX_BYTES && r_disk_image[3] == "M" &&
            r_disk_image[4] == "S" && r_disk_image[5] == "D")
            verify_dos_boot();
        while ((cycle_count < max_cycles) && !(vga_message_seen && uart_message_seen))
            @(negedge clk);
        vga_text = read_vga_text();
        if (!vga_message_seen && contains_text(vga_text, LP_BOOT_MESSAGE)) begin
            vga_message_seen = 1'b1;
            emu_mark(cycle_count, "milestone", LP_BOOT_MESSAGE, "INT 10h teletype on VGA");
            $display("TRACE vga_message cycle=%0d (final scan)", cycle_count);
        end
        if (!banner_seen)
            $fatal(1, "SeaBIOS banner was not observed on UART; UART='%s'", uart_output);
        if (!boot_sector_executed)
            $fatal(1, "Floppy boot sector at 0000:7C00 was never executed (cycle %0d cs=%04h eip=%08h media=%0d present=%b fdc=%0d cmd=%02h ram7dfc=%08h uart='%s')",
                   cycle_count, cs_selector, fetch_eip,
                   dut.u_soc.g_floppy.u_media.media_state,
                   dut.u_soc.g_floppy.u_media.o_present,
                   dut.u_soc.u_bus_controller.u_chip_fdc.fdc_state,
                   dut.u_soc.u_bus_controller.u_chip_fdc.command,
                   dut.u_soc.u_sdram.behav_mem[32'h7DFC >> 2], uart_output);
        if (!vga_message_seen)
            $fatal(1, "Expected '%s' in VGA text memory; VGA='%s' UART='%s'",
                   LP_BOOT_MESSAGE, vga_text, uart_output);
        verify_boot_sector_copy();
        verify_vga_message(vga_text);
        emu_mark(cycle_count, "checkpoint", "Floppy boot handoff", "LBA0 -> 0000:7C00 -> VGA text");
        if (dut.capture_enabled) begin
            // The current frame may have started before the final character was written.
            capture_target = dut.capture_frames + 2;
            capture_wait = 0;
            while ((dut.capture_frames < capture_target) && (capture_wait < 840_010)) begin
                @(negedge clk);
                capture_wait++;
            end
            if (dut.capture_frames < capture_target)
                $fatal(1, "VGA capture timed out before a complete post-message frame");
        end
        verify_vga_pixels(vga_text);
        emu_info(cycle_count, "vga_message", LP_BOOT_MESSAGE);
        emu_info(cycle_count, "floppy_image_bytes", $sformatf("%0d", r_disk_bytes));
        emu_info(cycle_count, "cs", $sformatf("%04h", cs_selector));
        emu_info(cycle_count, "eip", $sformatf("%08h", fetch_eip));
        emu_trace_flush();
        if (dut.capture_enabled)
            emu_finish(cycle_count, "PASS", "Minimal SeaBIOS floppy boot and www.changwei.m1 on VGA");
        $display("PASS changwei_boot_tb minimal SeaBIOS floppy boot, www.changwei.m1 on VGA (cycle %0d)",
                 cycle_count);
        $finish;
    end

endmodule
