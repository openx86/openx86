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
//  File        : dos_boot_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Boot FreeDOS through ATA and verify interactive PS/2 commands
// ----------------------------------------------------------------------------
//  Module Overview:
//  Testbench: Boot FreeDOS through ATA and verify interactive PS/2 commands.
// ============================================================================

module dos_boot_tb;

    localparam int unsigned LP_BIOS_BYTES       = 128 * 1024;
    localparam int unsigned LP_TEXT_CELLS       = 80 * 25;
    localparam int unsigned LP_VGA_TEXT_OFFSET  = 'h18000;
    localparam int unsigned LP_BOOT_SECTOR_WORD = 'h7DFC >> 2;
    localparam int unsigned LP_SAMPLE_INTERVAL  = 1000;
    localparam int unsigned LP_STATUS_INTERVAL  = 5_000_000;
    localparam logic [ 7: 0] LP_DIR_KEYS [ 0: 3] = '{8'h23, 8'h43, 8'h2D, 8'h5A};

    logic        clk;
    logic        rst_n;
    logic        ps2_kbd_clk_in;
    logic        ps2_kbd_dat_in;
    logic        bios_banner_seen;
    logic        boot_sector_executed;
    logic        shell_prompt_seen;
    logic        dir_keys_sent;
    logic        directory_listing_seen;
    logic [15: 0] cs_selector;
    logic [31: 0] fetch_eip;
    logic [15: 0] boot_signature;
    logic        uart_write;
    logic [ 7: 0] uart_data;
    logic        dbgcon_write;
    logic [ 7: 0] dbgcon_data;
    int unsigned cycle_count;
    int unsigned max_cycles;
    int unsigned dir_uart_offset;
    string       uart_output;
    string       dbgcon_output;
    string       vga_text;
    string       vga_before_dir;

    openx86_soc_top #(
        .P_USE_SDIO_DISK   (1'b0)
    ) dut (
        .o_vga_hsync       (),
        .o_vga_vsync       (),
        .o_vga_r           (),
        .o_vga_g           (),
        .o_vga_b           (),
        .o_ps2_kbd_clk_out (),
        .o_ps2_kbd_clk_oe  (),
        .i_ps2_kbd_clk_in  (ps2_kbd_clk_in),
        .o_ps2_kbd_dat_out (),
        .o_ps2_kbd_dat_oe  (),
        .i_ps2_kbd_dat_in  (ps2_kbd_dat_in),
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

    assign cs_selector    = dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector;
    assign fetch_eip      = dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip;
    assign boot_signature = dut.u_sdram.behav_mem[LP_BOOT_SECTOR_WORD][31: 16];
    assign uart_write = dut.u_bus_controller.chip_wr_gate &
                        (dut.u_bus_controller.chip_io_addr == 16'h03F8) &
                        ~dut.u_bus_controller.u_chip_com1.dlab;
    assign uart_data  = dut.u_bus_controller.i_bus_data_write[ 7: 0];
    assign dbgcon_write   = dut.u_bus_controller.dbgcon_write_pulse_r;
    assign dbgcon_data    = dut.u_bus_controller.dbgcon_write_data_r;

    function automatic logic contains_text(input string haystack, input string needle);
        for (int index = 0; index + needle.len() <= haystack.len(); index++) begin
            if (haystack.substr(index, index + needle.len() - 1) == needle)
                return 1'b1;
        end
        return 1'b0;
    endfunction

    function automatic logic has_dos_prompt(input string screen_text);
        return contains_text(screen_text, "A:\\>") || contains_text(screen_text, "C:\\>") ||
               contains_text(screen_text, "A:>")    || contains_text(screen_text, "C:>");
    endfunction

    function automatic logic has_directory_listing(input string screen_text);
        return contains_text(screen_text, "KERNEL") && contains_text(screen_text, "bytes free");
    endfunction

    function automatic string read_vga_text();
        string        screen_text;
        logic [ 7: 0] character;
        screen_text = {LP_TEXT_CELLS{" "}};
        for (int index = 0; index < LP_TEXT_CELLS; index++) begin
            character = dut.u_vga.vram_inst.mem[LP_VGA_TEXT_OFFSET + (index * 2)];
            if ((character >= 8'h20) && (character <= 8'h7E))
                screen_text.putc(index, character);
        end
        return screen_text;
    endfunction

    task automatic load_boot_artifacts(input string bios_path, input string disk_path);
        int file_handle;
        int bytes_read;
        file_handle = $fopen(bios_path, "rb");
        if (file_handle == 0)
            $fatal(1, "Cannot open SeaBIOS ROM %s", bios_path);
        bytes_read = $fread(dut.u_bios_24lc32.mem, file_handle);
        if (bytes_read != LP_BIOS_BYTES || $fgetc(file_handle) != -1)
            $fatal(1, "Expected a 128 KiB SeaBIOS ROM at %s", bios_path);
        $fclose(file_handle);
        file_handle = $fopen(disk_path, "rb");
        if (file_handle == 0)
            $fatal(1, "Cannot open FreeDOS disk %s", disk_path);
        bytes_read = $fread(dut.u_bus_controller.u_ide.u_disk.g_bram_only.image, file_handle);
        if (bytes_read < 512 || (bytes_read % 512) != 0 || $fgetc(file_handle) != -1)
            $fatal(1, "Expected complete ATA sectors within the disk model's capacity at %s", disk_path);
        $fclose(file_handle);
        $display("Loaded SeaBIOS %s and FreeDOS disk %s (%0d bytes)", bios_path, disk_path, bytes_read);
    endtask

    task automatic send_ps2_byte(input logic [ 7: 0] scancode);
        logic [10: 0] frame;
        frame = {1'b1, ~^scancode, scancode, 1'b0};
        for (int bit_index = 0; bit_index < 11; bit_index++) begin
            @(negedge clk);
            ps2_kbd_dat_in = frame[bit_index];
            repeat (32) @(negedge clk);
            ps2_kbd_clk_in = 1'b0;
            repeat (32) @(negedge clk);
            ps2_kbd_clk_in = 1'b1;
        end
        @(negedge clk);
        ps2_kbd_dat_in = 1'b1;
    endtask

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        ps2_kbd_clk_in = 1'b1;
        ps2_kbd_dat_in = 1'b1;
        dir_keys_sent  = 1'b0;
        wait (shell_prompt_seen);
        foreach (LP_DIR_KEYS[index]) begin
            send_ps2_byte(LP_DIR_KEYS[index]);
            send_ps2_byte(8'hF0);
            send_ps2_byte(LP_DIR_KEYS[index]);
        end
        dir_keys_sent = 1'b1;
        $display("PS/2 typed DIR at cycle %0d", cycle_count);
    end

    always @(posedge clk) begin
        if (rst_n && uart_write) begin
            if ((uart_data >= 8'h20) && (uart_data <= 8'h7E))
                uart_output = {uart_output, string'(uart_data)};
            else if (uart_data == 8'h0A)
                uart_output = {uart_output, "\n"};
            if (!bios_banner_seen && contains_text(uart_output, "SeaBIOS")) begin
                bios_banner_seen = 1'b1;
                $display("CP1 SeaBIOS banner at cycle %0d", cycle_count);
            end
        end
    end

    // SeaBIOS/QEMU debugcon（端口 0x402）输出：BIOS panic/调试消息走这里
    always @(posedge clk) begin
        if (rst_n && dbgcon_write) begin
            if ((dbgcon_data >= 8'h20) && (dbgcon_data <= 8'h7E))
                dbgcon_output = {dbgcon_output, string'(dbgcon_data)};
            else if (dbgcon_data == 8'h0A) begin
                dbgcon_output = {dbgcon_output, "\n"};
                $display("DBGCON: %s", dbgcon_output);
                dbgcon_output = "";
            end
        end
    end

    `ifndef SYNTHESIS
    // 临时调试：总线级 IO 写监视（COM1 全寄存器 / 0x402），验证 panic 输出路径
    always @(posedge clk) begin
        if (rst_n && dut.u_bus_controller.chip_wr_gate &&
            (dut.u_bus_controller.chip_io_addr >= 16'h03F8) &&
            (dut.u_bus_controller.chip_io_addr <= 16'h03FF))
            $display("[IOBUS %0t] port=%04x data=%02x dlab=%b cs=%04x eip=%08h",
                     $time, dut.u_bus_controller.chip_io_addr,
                     dut.u_bus_controller.i_bus_data_write[ 7: 0],
                     dut.u_bus_controller.u_chip_com1.dlab,
                     cs_selector, fetch_eip);
    end
    `endif

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            boot_sector_executed <= 1'b0;
        else if (cs_selector == 16'h0000 && fetch_eip == 32'h0000_7C00 &&
                 boot_signature == 16'hAA55)
            boot_sector_executed <= 1'b1;
    end

    initial begin
        string bios_path;
        string disk_path;
        string dir_uart_output;
        rst_n                  = 1'b0;
        bios_banner_seen       = 1'b0;
        shell_prompt_seen      = 1'b0;
        directory_listing_seen = 1'b0;
        cycle_count            = 0;
        max_cycles             = 80_000_000;
        dir_uart_offset        = 0;
        uart_output            = "";
        bios_path              = "artifacts/seabios-pc/bios.bin";
        disk_path              = "artifacts/freedos/shell.img";
        void'($value$plusargs("SEABIOS_BIN=%s", bios_path));
        if (!$value$plusargs("DISK_IMG=%s", disk_path))
            void'($value$plusargs("DISK_BIN=%s", disk_path));
        void'($value$plusargs("MAX_CYCLES=%d", max_cycles));
        load_boot_artifacts(bios_path, disk_path);
        $readmemh("rtl/device/vga/vga_font_8x16.hex", dut.u_vga.font_rom_inst.font_rom_inst.rom);
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        while (cycle_count < max_cycles && !directory_listing_seen) begin
            @(negedge clk);
            cycle_count++;
            if ((cycle_count % LP_STATUS_INTERVAL) == 0)
                $display("FreeDOS cycle %0d CS:IP=%04h:%08h boot=%b shell=%b",
                         cycle_count, cs_selector, fetch_eip, boot_sector_executed, shell_prompt_seen);
            if ((cycle_count % LP_SAMPLE_INTERVAL) == 0) begin
                vga_text = read_vga_text();
                if (bios_banner_seen && boot_sector_executed && !shell_prompt_seen &&
                    (has_dos_prompt(vga_text) || has_dos_prompt(uart_output))) begin
                    vga_before_dir    = vga_text;
                    dir_uart_offset   = uart_output.len();
                    shell_prompt_seen = 1'b1;
                    $display("CP3 FreeDOS prompt at cycle %0d", cycle_count);
                end
                if (dir_keys_sent) begin
                    dir_uart_output        = uart_output.substr(dir_uart_offset, uart_output.len() - 1);
                    directory_listing_seen = (vga_text != vga_before_dir && has_directory_listing(vga_text)) ||
                                             has_directory_listing(dir_uart_output);
                end
            end
        end
        if (!directory_listing_seen) begin
            $display("UART: %s", uart_output);
            $display("DBGCON: %s", dbgcon_output);
            $display("VGA: %s", read_vga_text());
            $fatal(1, "FreeDOS timed out after %0d cycles at %04h:%08h (BIOS=%b boot=%b shell=%b DIR sent=%b)",
                   cycle_count, cs_selector, fetch_eip, bios_banner_seen, boot_sector_executed,
                   shell_prompt_seen, dir_keys_sent);
        end
        $display("PASS dos_boot_tb BIOS banner, boot sector, FreeDOS prompt and DIR listing (cycle %0d)", cycle_count);
        $finish;
    end

endmodule
