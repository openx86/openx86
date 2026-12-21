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
    logic        boot_trace_on;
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
    assign uart_write     = dut.u_bus_controller.u_chip_com1.thr_write_pulse;
    assign uart_data      = dut.u_bus_controller.u_chip_com1.thr_shadow;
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


    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            boot_sector_executed <= 1'b0;
        else if (cs_selector == 16'h0000 && fetch_eip == 32'h0000_7C00 &&
                 boot_signature == 16'hAA55)
            boot_sector_executed <= 1'b1;
    end

    // 引导窗口诊断（+BOOT_TRACE=1 启用）：UART 字节 CS:IP 归因 + thunk/引导扇区/
    // INT13 桩取指 + IVT[0x13] 变化 + EIU 交付目标。CI 默认关闭保持日志干净。
    // IDE 数据端口读捕获（+BOOT_TRACE=1 启用）：每 256 词（1 扇区）打
    // (LBA, 词累加和, 执行者 CS:IP)，与镜像离线比对验证磁盘数据路径。
    int unsigned ide_capture_cnt;
    logic [31: 0] ide_capture_sum;
    always @(posedge clk) begin
        if (rst_n && boot_trace_on &&
            !dut.u_bus_controller.cs_ide_n && !dut.u_bus_controller.rd_ide_n &&
            dut.u_bus_controller.chip_io_addr == 16'h01F0) begin
            ide_capture_sum = ide_capture_sum + dut.u_bus_controller.r_ide;
            ide_capture_cnt++;
            if (ide_capture_cnt == 256) begin
                $display("[IDEDATA %0d] lba=%0d wsum=%08h at %04h:%08h", cycle_count,
                         dut.u_bus_controller.u_ide.command_lba, ide_capture_sum,
                         cs_selector, fetch_eip);
                ide_capture_cnt = 0;
                ide_capture_sum = 0;
            end
        end
    end
    logic [31: 0] boot_trace_eip;
    logic [15: 0] boot_trace_cs;
    logic [31: 0] ivt13_trace;
    logic [31: 0] ivt10_trace;
    logic         boot_dump700_done;
    int unsigned  boot_trace_count;
    always @(posedge clk) begin
        if (rst_n && boot_trace_on) begin
            // 每个串口字节记录写入时的 CS:IP（归因 "."Error!" 等输出来源）
            if (uart_write)
                $display("[UART %0d] byte %02h '%s' at %04h:%08h",
                         cycle_count, uart_data,
                         (uart_data >= 8'h20 && uart_data < 8'h7F) ? string'(uart_data) : " ",
                         cs_selector, fetch_eip);
            // 低地址实模式取指：0:0x700 thunk 与 0:0x7c00 引导扇区，及 0x1FE0 重定位体
            if (((cs_selector == 16'h0000) && (fetch_eip >= 32'h0000_0600) && (fetch_eip < 32'h0000_8000)) ||
                ((cs_selector == 16'h1FE0) && (fetch_eip >= 32'h0000_7C00) && (fetch_eip < 32'h0000_7F00)) ||
                ((cs_selector == 16'h12CE) && (fetch_eip < 32'h0000_0400))) begin
                if ((fetch_eip != boot_trace_eip) || (cs_selector != boot_trace_cs)) begin
                    boot_trace_eip  <= fetch_eip;
                    boot_trace_cs   <= cs_selector;
                    if (boot_trace_count < 2000) begin
                        boot_trace_count = boot_trace_count + 1;
                        $display("[BOOTWIN %0d] fetch %04h:%08h", cycle_count, cs_selector, fetch_eip);
                    end
                end
                // 首次进入 0:0x700 thunk 时转储 RAM 0x700-0x73F 实际内容
                if ((cs_selector == 16'h0000) && (fetch_eip == 32'h0000_0700) && !boot_dump700_done) begin
                    boot_dump700_done = 1'b1;
                    for (int wi = 0; wi < 16; wi++)
                        $display("[THUNK %0d] ram[%03x] = %08h", cycle_count,
                                 32'h700 + wi * 4, dut.u_sdram.behav_mem[32'h700 / 4 + wi]);
                    // 引导扇区头部与全 RAM 扫描 bootstrap 特征字（判定存储丢失/错址）
                    for (int wi = 0; wi < 4; wi++)
                        $display("[BSECT %0d] ram[%05x] = %08h", cycle_count,
                                 32'h7c00 + wi * 4, dut.u_sdram.behav_mem[32'h7c00 / 4 + wi]);
                    for (int wi = 0; wi < 16 * 1024 * 1024 / 4; wi++)
                        if (dut.u_sdram.behav_mem[wi] == 32'h8ec031fa)
                            $display("[SCAN %0d] bootstrap word0 at ram word %08x (byte %08x)",
                                     cycle_count, wi, wi * 4);
                end
            end
            // INT13 两条服务路径取指：F000:8400 stub 与 F000:E3FE handle_13
            if ((cs_selector == 16'hF000) &&
                (((fetch_eip >= 32'h0000_8400) && (fetch_eip < 32'h0000_86B0)) ||
                 ((fetch_eip >= 32'h0000_E3FE) && (fetch_eip < 32'h0000_E520)))) begin
                if ((fetch_eip != boot_trace_eip) || (cs_selector != boot_trace_cs)) begin
                    boot_trace_eip  <= fetch_eip;
                    boot_trace_cs   <= cs_selector;
                    if (boot_trace_count < 2000) begin
                        boot_trace_count = boot_trace_count + 1;
                        $display("[INT13 %0d] fetch f000:%08h", cycle_count, fetch_eip);
                    end
                end
            end
            // IVT[0x13]（RAM 字 0x13 = 字节 0x4C..0x4F）变化：thunk 补丁是否生效
            if (dut.u_sdram.behav_mem[16'h13] !== ivt13_trace) begin
                ivt13_trace = dut.u_sdram.behav_mem[16'h13];
                $display("[IVT13 %0d] %08h", cycle_count, ivt13_trace);
            end
            // IVT[0x10]（RAM 字 0x10 = 字节 0x40..0x43）变化：INT10 向量被谁改写
            if (dut.u_sdram.behav_mem[16'h10] !== ivt10_trace) begin
                ivt10_trace = dut.u_sdram.behav_mem[16'h10];
                $display("[IVT10 %0d] %08h at %04h:%08h", cycle_count, ivt10_trace,
                         cs_selector, fetch_eip);
            end
            // EIU 中断交付提交：每次交付的向量与目标 CS:IP
            if (dut.u_cpu.cpu_core_0.u_pipeline.u_eiu.o_new_cs_valid &&
                dut.u_cpu.cpu_core_0.u_pipeline.u_eiu.o_new_eip_valid)
                $display("[DLV %0d] vec=%02h -> %04h:%08h",
                         cycle_count,
                         dut.u_cpu.cpu_core_0.u_pipeline.u_eiu.o_vector,
                         dut.u_cpu.cpu_core_0.u_pipeline.u_eiu.o_new_cs_selector,
                         dut.u_cpu.cpu_core_0.u_pipeline.u_eiu.o_new_eip);
        end
    end

    initial begin
        string bios_path;
        string disk_path;
        string dir_uart_output;
        rst_n                  = 1'b0;
        bios_banner_seen       = 1'b0;
        shell_prompt_seen      = 1'b0;
        directory_listing_seen = 1'b0;
        boot_trace_on          = 1'b0;
        cycle_count            = 0;
        max_cycles             = 400_000_000;
        dir_uart_offset        = 0;
        uart_output            = "";
        bios_path              = "artifacts/seabios-pc/bios.bin";
        disk_path              = "artifacts/freedos/shell.img";
        void'($value$plusargs("SEABIOS_BIN=%s", bios_path));
        if (!$value$plusargs("DISK_IMG=%s", disk_path))
            void'($value$plusargs("DISK_BIN=%s", disk_path));
        void'($value$plusargs("MAX_CYCLES=%d", max_cycles));
        void'($value$plusargs("BOOT_TRACE=%d", boot_trace_on));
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
            for (int wi = 0; wi < 6; wi++)
                $display("[IVT %0t] ram[%03h] = %08h", cycle_count,
                         16'h0040 + wi * 4,
                         dut.u_sdram.behav_mem[16'h0040 / 4 + wi]);
            for (int wi = 0; wi < 8; wi++)
                $display("[FIN700 %0d] ram[%03x] = %08h", cycle_count,
                         32'h700 + wi * 4, dut.u_sdram.behav_mem[32'h700 / 4 + wi]);
            // 内核执行区域转储（12ce:0x00-0x140 与 1060:0xff00-0x1000）
            for (int wi = 0; wi < 80; wi++)
                $display("[K12CE %0d] ram[%05x] = %08h", cycle_count,
                         32'h12CE0 + wi * 4, dut.u_sdram.behav_mem[(32'h12CE0 / 4) + wi]);
            for (int wi = 0; wi < 64; wi++)
                $display("[K1060 %0d] ram[%05x] = %08h", cycle_count,
                         32'h20500 + wi * 4, dut.u_sdram.behav_mem[(32'h20500 / 4) + wi]);
            // 内核阶段 GPR 采样：定位装载循环的工作状态
            $display("[GPR %0d] ax=%08h bx=%08h cx=%08h dx=%08h si=%08h di=%08h bp=%08h sp=%08h",
                     cycle_count,
                     dut.u_cpu.cpu_core_0.u_rf_gpr_eax.o_EAX,
                     dut.u_cpu.cpu_core_0.u_rf_gpr_ebx.o_EBX,
                     dut.u_cpu.cpu_core_0.u_rf_gpr_ecx.o_ECX,
                     dut.u_cpu.cpu_core_0.u_rf_gpr_edx.o_EDX,
                     dut.u_cpu.cpu_core_0.u_rf_gpr_esi.o_ESI,
                     dut.u_cpu.cpu_core_0.u_rf_gpr_edi.o_EDI,
                     dut.u_cpu.cpu_core_0.u_rf_gpr_ebp.o_EBP,
                     dut.u_cpu.cpu_core_0.u_rf_gpr_esp.o_ESP);
            // 解压输出校验：内核头（0x600-0x63F）+ 全 RAM 扫描 FreeDOS 标识串
            for (int wi = 0; wi < 16; wi++)
                $display("[KHDR %0d] ram[%05x] = %08h", cycle_count,
                         32'h600 + wi * 4, dut.u_sdram.behav_mem[(32'h600 / 4) + wi]);
            // 定位内核的 "cylind" 错误串与 "KERNEL  SYS" 结构，供反汇编检查代码
            // BDA 关键字段：设备字（软驱数在 bits 7:6）与固定盘数 hdcount
            $display("[BDA %0d] equip=%04h hdcount=%02h", cycle_count,
                     dut.u_sdram.behav_mem[32'h410 / 4][15: 0],
                     dut.u_sdram.behav_mem[32'h470 / 4][31: 24]);
            // 幽灵分区偏移 0x63A0BE57（FAT 引导扇区 0x1BE 代码字节被当分区表）
            for (int wi = 0; wi < 16 * 1024 * 1024 / 4 - 1; wi++)
                if ({dut.u_sdram.behav_mem[wi][7: 0], dut.u_sdram.behav_mem[wi][15: 8],
                     dut.u_sdram.behav_mem[wi][23: 16], dut.u_sdram.behav_mem[wi][31: 24]} ==
                    32'h63a0be57)
                    $display("[GHOST %0d] fake partition offset at byte %08x",
                             cycle_count, wi * 4);
            // 引导扇区全 RAM 副本扫描：BIOS 拷贝在 0x7c00，内核自建的副本
            // 若数据被污染（bpb_nsecs 字节错），LBA→CHS 的 hs 会变小
            for (int wi = 0; wi < 16 * 1024 * 1024 / 4 - 1; wi++)
                if ({dut.u_sdram.behav_mem[wi][31: 24], dut.u_sdram.behav_mem[wi + 1][7: 0],
                     dut.u_sdram.behav_mem[wi + 1][15: 8], dut.u_sdram.behav_mem[wi + 1][23: 16]} ==
                    {8'heb, 8'h3c, 8'h90, 8'h46}) begin
                    $display("[BSCOPY %0d] bootsector copy at byte %08x:", cycle_count, wi * 4);
                    // 转储 BPB 关键字段区（0x18-0x27 相对偏移 = 扇区数/头数/总数）
                    for (int dj = 0; dj < 4; dj++)
                        $display("[BSCPYD %0d] +%02x = %08h", cycle_count,
                                 32'h18 + dj * 4,
                                 dut.u_sdram.behav_mem[(wi * 4 + 32'h18) / 4 + dj]);
                end
            for (int wi = 0; wi < 16 * 1024 * 1024 / 4 - 1; wi++) begin
                if ({dut.u_sdram.behav_mem[wi][15: 8], dut.u_sdram.behav_mem[wi][23: 16],
                     dut.u_sdram.behav_mem[wi][31: 24],
                     dut.u_sdram.behav_mem[wi + 1][7: 0]} == "cyli") begin
                    $display("[CSTR %0d] 'cyli' at byte %08x", cycle_count, wi * 4 + 1);
                    for (int dj = -20; dj < 20; dj++)
                        $display("[CSTRD %0d] %08x = %08h", cycle_count,
                                 wi * 4 + dj * 4, dut.u_sdram.behav_mem[wi + dj]);
                end
                if ({dut.u_sdram.behav_mem[wi][23: 16], dut.u_sdram.behav_mem[wi][31: 24],
                     dut.u_sdram.behav_mem[wi + 1][7: 0], dut.u_sdram.behav_mem[wi + 1][15: 8],
                     dut.u_sdram.behav_mem[wi + 1][23: 16], dut.u_sdram.behav_mem[wi + 1][31: 24]} ==
                    "FreeDO")
                    $display("[FSTR %0d] 'FreeDO' at byte %08x", cycle_count, wi * 4 + 1);
            end
            $display("UART: %s", uart_output);
            // 内核媒体检测重试循环（调用者 05e7:5959 = 线性 0xBDC9）区域转储
            for (int wi = 0; wi < 1536 / 4; wi++)
                $display("[LOOPD %0d] %08x = %08h", cycle_count,
                         32'hbd00 + wi * 4, dut.u_sdram.behav_mem[32'hbd00 / 4 + wi]);
            // DOSDATA 段（05e7 → 线性 0x5E70）前 4KB：内核 ddt/BPB 驱动表所在
            for (int wi = 0; wi < 4096 / 4; wi++)
                $display("[DDTA %0d] %08x = %08h", cycle_count,
                         32'h5e70 + wi * 4, dut.u_sdram.behav_mem[32'h5e70 / 4 + wi]);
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
