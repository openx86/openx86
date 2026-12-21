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
//  File        : win95_boot_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Windows 9x guest boot and VGA desktop verification
// ----------------------------------------------------------------------------
//  Module Overview:
//  Testbench: Windows 9x guest boot and VGA desktop verification.
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify Windows 9x guest boot from SeaBIOS, paging enablement, and entry to the graphical desktop
//    - Verify VGA framebuffer output and frame hash (currently paused, retained in tree)
//  Test Flow:
//    1. Load ROM/disk images via tb_load_bin_to_bios/tb_load_bin_to_disk and validate sizes
//    2. Release reset and trace the CP1 banner, CP2 boot-sector fetch, and CP3 paging enable
//    3. Run to the desktop stage, capture a VGA frame via tb_save_frame, and compute the hash
//    4. Reach all checkpoints within MAX_CYCLES
//  Key Checkpoints:
//    - CP1/CP2/CP3 are reached in order
//    - The reset ROM halts within the cycle limit and the frame is saved correctly
// ============================================================================

module win95_boot_tb #(
    parameter int P_DISK_SECTOR_COUNT = 2880
);

    localparam int LP_FRAME_WIDTH  = 640;
    localparam int LP_FRAME_HEIGHT = 480;
    localparam int LP_FRAME_PIXELS = LP_FRAME_WIDTH * LP_FRAME_HEIGHT;
    localparam logic [31: 0] LP_HASH_OFFSET = 32'h811C_9DC5;
    localparam logic [31: 0] LP_HASH_PRIME  = 32'h0100_0193;
    logic clk;
    logic rst_n;
    logic         o_vga_hsync;
    logic         o_vga_vsync;
    logic [ 3: 0] o_vga_r;
    logic [ 3: 0] o_vga_g;
    logic [ 3: 0] o_vga_b;
    logic [15: 0] sdram_dq;
    logic         io_sdio_cmd;
    logic [ 3: 0] io_sdio_dat;
    int           max_cycles;

    openx86_soc_top #(
        .P_USE_SDIO_DISK     (1'b0),
        .P_DISK_SECTOR_COUNT (P_DISK_SECTOR_COUNT)
    ) dut (
        .o_vga_hsync       (o_vga_hsync),
        .o_vga_vsync       (o_vga_vsync),
        .o_vga_r           (o_vga_r),
        .o_vga_g           (o_vga_g),
        .o_vga_b           (o_vga_b),
        .o_ps2_kbd_clk_out (),
        .o_ps2_kbd_clk_oe  (),
        .i_ps2_kbd_clk_in  (1'b1),
        .o_ps2_kbd_dat_out (),
        .o_ps2_kbd_dat_oe  (),
        .i_ps2_kbd_dat_in  (1'b1),
        .o_ps2_aux_clk_out (),
        .o_ps2_aux_clk_oe  (),
        .i_ps2_aux_clk_in  (1'b1),
        .o_ps2_aux_dat_out (),
        .o_ps2_aux_dat_oe  (),
        .i_ps2_aux_dat_in  (1'b1),
        .o_sdio_clk        (),
        .io_sdio_cmd       (io_sdio_cmd),
        .io_sdio_dat       (io_sdio_dat),
        .o_sdram_clk       (),
        .o_sdram_cke       (),
        .o_sdram_cs_n      (),
        .o_sdram_ras_n     (),
        .o_sdram_cas_n     (),
        .o_sdram_we_n      (),
        .o_sdram_ba        (),
        .o_sdram_a         (),
        .o_sdram_dqm       (),
        .io_sdram_dq       (sdram_dq),
        .clk               (clk),
        .rst_n             (rst_n)
    );

    // Functional block: Load and validate an exact 128 KiB SeaBIOS binary.
    task automatic tb_load_bin_to_bios(input string path);
        int fh, n, extra;
        fh = $fopen(path, "rb");
        if (fh == 0)
            $fatal(1, "FAIL cannot open SEABIOS_BIN %s", path);
        n     = $fread(dut.u_bios_24lc32.mem, fh);
        extra = $fgetc(fh);
        $fclose(fh);
        if (n != 131072 || extra >= 0)
            $fatal(1, "FAIL SEABIOS_BIN must be exactly 128 KiB");
        $display("win95_boot_tb: SEABIOS_BIN loaded %0d bytes", n);
    endtask

    // Functional block: Load and validate a sector-aligned disk image within the IDE model's capacity.
    task automatic tb_load_bin_to_disk(input string path);
        int fh, n, extra;
        fh = $fopen(path, "rb");
        if (fh == 0)
            $fatal(1, "FAIL cannot open DISK_IMG %s", path);
        n     = $fread(dut.u_bus_controller.u_ide.u_disk.g_bram_only.image, fh);
        extra = $fgetc(fh);
        $fclose(fh);
        if (n == 0 || n % 512 != 0 || extra >= 0)
            $fatal(1, "FAIL DISK_IMG is empty, unaligned, or larger than the %0d-sector IDE disk",
                   P_DISK_SECTOR_COUNT);
        $display("win95_boot_tb: DISK_IMG loaded %0d bytes", n);
    endtask

    // Functional block: Write a minimal PC boot stub into the BIOS ROM for fallback runs.
    task automatic tb_apply_default_pc_bootstub();
        // Reset vector F000:FFF0 in the upper 64 KiB of the ROM.
        int unsigned base;
        base                           = 32'h0001_FFF0;
        dut.u_bios_24lc32.mem[base+0]  = 8'h66;
        dut.u_bios_24lc32.mem[base+1]  = 8'hB8;
        dut.u_bios_24lc32.mem[base+2]  = 8'h34;
        dut.u_bios_24lc32.mem[base+3]  = 8'h12;
        dut.u_bios_24lc32.mem[base+4]  = 8'h00;
        dut.u_bios_24lc32.mem[base+5]  = 8'h00;
        dut.u_bios_24lc32.mem[base+6]  = 8'h66;
        dut.u_bios_24lc32.mem[base+7]  = 8'h05;
        dut.u_bios_24lc32.mem[base+8]  = 8'h01;
        dut.u_bios_24lc32.mem[base+9]  = 8'h00;
        dut.u_bios_24lc32.mem[base+10] = 8'h00;
        dut.u_bios_24lc32.mem[base+11] = 8'h00;
        dut.u_bios_24lc32.mem[base+12] = 8'hF4;
        dut.u_bios_24lc32.mem[base+13] = 8'h90;
        dut.u_bios_24lc32.mem[base+14] = 8'h90;
        dut.u_bios_24lc32.mem[base+15] = 8'h90;
    endtask

    logic [11: 0] pixels [ 0: 1][0: LP_FRAME_PIXELS - 1];

    // Functional block: Dump the captured frame buffer to a PPM image file.
    task automatic tb_save_frame(input string path, input bit frame_bank);
        logic [11: 0] rgb;
        int fh;
        fh = $fopen(path, "wb");
        if (fh == 0)
            $fatal(1, "FAIL cannot write FRAME_DUMP %s", path);
        $fwrite(fh, "P6\n%0d %0d\n255\n", LP_FRAME_WIDTH, LP_FRAME_HEIGHT);
        for (int p = 0; p < LP_FRAME_PIXELS; p++) begin
            rgb = pixels[frame_bank][p];
            $fwrite(fh, "%c%c%c", {2{rgb[11: 8]}}, {2{rgb[ 7: 4]}}, {2{rgb[ 3: 0]}});
        end
        $fclose(fh);
    endtask

    always #5 clk = ~clk;

    // Functional block: Full boot stimulus: load artifacts, track boot checkpoints, and capture frames.
    initial begin : boot
        bit          has_bios, has_disk, has_expected_hash;
        bit          post_seen, boot_sector_seen, paging_seen, desktop_seen;
        bit          capturing, frame_bank, frame_ready, frame_after_paging, has_multiple_colors;
        int          pixel_x, pixel_y;
        int          uart_last_cycle;
        int          rom_halt_cycle;
        logic [ 7: 0] uart_byte;
        logic [11: 0] rgb, first_rgb;
        logic [31: 0] expected_hash, frame_hash, last_frame_hash, code_address;
        logic [55: 0] uart_tail;
        string       bios_path, disk_path, frame_path;

        clk              = 1'b0;
        rst_n            = 1'b0;
        max_cycles       = 500000;
        post_seen        = 1'b0;
        boot_sector_seen = 1'b0;
        paging_seen      = 1'b0;
        desktop_seen     = 1'b0;
        capturing        = 1'b0;
        frame_bank       = 1'b0;
        frame_ready      = 1'b0;
        frame_hash       = LP_HASH_OFFSET;
        last_frame_hash  = 32'h0;
        uart_tail        = '0;
        uart_last_cycle  = -32;
        rom_halt_cycle   = 0;
        has_bios         = $value$plusargs("SEABIOS_BIN=%s", bios_path);
        has_disk         = $value$plusargs("DISK_IMG=%s", disk_path);
        if (!has_disk)
            has_disk = $value$plusargs("DISK_BIN=%s", disk_path);
        has_expected_hash = $value$plusargs("EXPECT_DESKTOP_HASH=%h", expected_hash);
        void'($value$plusargs("FRAME_DUMP=%s", frame_path));
        void'($value$plusargs("MAX_CYCLES=%0d", max_cycles));
        if (max_cycles <= 0)
            $fatal(1, "FAIL MAX_CYCLES must be positive");
        if (has_bios != has_disk || (!has_bios && (has_expected_hash || frame_path != "")))
            $fatal(1, "FAIL guest verification requires both SEABIOS_BIN and DISK_IMG");
        $readmemh("rtl/device/vga/vga_font_8x16.hex", dut.u_vga.font_rom_inst.font_rom_inst.rom);
        if (has_bios) begin
            tb_load_bin_to_bios(bios_path);
            tb_load_bin_to_disk(disk_path);
        end else begin
            for (int i = 0; i < 131072; i++)
                dut.u_bios_24lc32.mem[i] = 8'hFF;
            tb_apply_default_pc_bootstub();
        end

        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        for (int cycle = 1; cycle <= max_cycles; cycle++) begin
            @(negedge clk);
            if (!has_bios) begin
                if (dut.u_cpu.cpu_core_0.u_pipeline.u_pipe_ctrl.o_halted) begin
                    rom_halt_cycle = cycle;
                    break;
                end
            end else begin
                if (!post_seen && dut.u_bus_controller.u_chip_com1.thr_write_pulse) begin
                    uart_byte = dut.u_bus_controller.u_chip_com1.thr_shadow;
                    if (uart_byte != uart_tail[ 7: 0] || cycle - uart_last_cycle > 32)
                        uart_tail = {uart_tail[47: 0], uart_byte};
                    uart_last_cycle = cycle;
                    if (uart_tail == 56'("SeaBIOS")) begin
                        post_seen = 1'b1;
                        $display("CP1 SeaBIOS serial banner (cycle=%0d)", cycle);
                    end
                end
                code_address = dut.u_cpu.cpu_core_0.o_code_address;
                if (!boot_sector_seen && post_seen &&
                    dut.u_sdram.behav_mem[32'h7DFC >> 2][31: 16] == 16'hAA55 &&
                    dut.u_cpu.cpu_core_0.o_code_valid && dut.u_cpu.cpu_core_0.i_code_ready &&
                    ((code_address == 32'h7C00) || (code_address == 32'h27A5C))) begin
                    boot_sector_seen = 1'b1;
                    $display("CP2 boot sector instruction fetch (cycle=%0d physical=%08h)", cycle, code_address);
                end
                if (!paging_seen && boot_sector_seen && dut.u_cpu.cpu_core_0.u_rf_cr0.o_PE &&
                    dut.u_cpu.cpu_core_0.u_rf_cr0.o_PG) begin
                    paging_seen = 1'b1;
                    $display("CP3 guest enabled paging (cycle=%0d)", cycle);
                end
                pixel_x = int'(dut.u_vga.h_count);
                pixel_y = int'(dut.u_vga.v_count);
                if (pixel_x == 0 && pixel_y == 0) begin
                    capturing           = 1'b1;
                    frame_hash          = LP_HASH_OFFSET;
                    frame_after_paging  = paging_seen && dut.u_cpu.cpu_core_0.u_rf_cr0.o_PG;
                    has_multiple_colors = 1'b0;
                    first_rgb           = {o_vga_r, o_vga_g, o_vga_b};
                end
                if (capturing && dut.u_vga.video_active) begin
                    rgb        = {o_vga_r, o_vga_g, o_vga_b};
                    frame_hash = (frame_hash ^ {20'd0, rgb}) * LP_HASH_PRIME;
                    has_multiple_colors |= (rgb != first_rgb);
                    if (frame_path != "")
                        pixels[frame_bank][pixel_y * LP_FRAME_WIDTH + pixel_x] = rgb;
                    if (pixel_x == LP_FRAME_WIDTH - 1 && pixel_y == LP_FRAME_HEIGHT - 1) begin
                        if (!frame_ready || frame_hash != last_frame_hash)
                            $display("VGA frame hash=%08h cycle=%0d", frame_hash, cycle);
                        frame_ready     = 1'b1;
                        last_frame_hash = frame_hash;
                        frame_bank      = ~frame_bank;
                        capturing       = 1'b0;
                        desktop_seen    = frame_after_paging && has_multiple_colors &&
                                          has_expected_hash && (frame_hash == expected_hash);
                    end
                end
                if (desktop_seen)
                    break;
            end
        end

        if (!has_bios) begin
            if (rom_halt_cycle == 0)
                $fatal(1, "FAIL reset ROM did not halt within %0d cycles", max_cycles);
            else if (dut.u_cpu.cpu_core_0.u_rf_gpr_eax.o_EAX !== 32'h0000_1235)
                $fatal(1, "FAIL reset ROM halted with unexpected EAX=%08h",
                       dut.u_cpu.cpu_core_0.u_rf_gpr_eax.o_EAX);
            else
                $display("PASS win95_boot_tb reset ROM arithmetic and HLT (cycle=%0d)", rom_halt_cycle);
        end else begin
            if (frame_ready && frame_path != "")
                tb_save_frame(frame_path, ~frame_bank);
            if (!desktop_seen)
                $fatal(1, "FAIL boot deadline POST=%b boot_sector=%b paging=%b frame=%08h expected_set=%b CS=%04h EIP=%08h",
                       post_seen, boot_sector_seen, paging_seen, last_frame_hash, has_expected_hash,
                       dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector, dut.u_cpu.cpu_core_0.u_pipeline.ifu_eip);
            else
                $display("PASS Windows guest desktop frame=%08h", last_frame_hash);
        end
        $finish;
    end

endmodule
