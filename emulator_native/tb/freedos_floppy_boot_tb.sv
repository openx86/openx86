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
//  File        : freedos_floppy_boot_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Cold-boot and persistent FreeDOS file test using the NOR pins
// ----------------------------------------------------------------------------
//  Module Overview:
//  FreeDOS boot testbench that cold-boots from a NOR flash floppy image, runs
//  native COMMAND.COM commands, writes a file and verifies it survives power
//  cycling.
// ============================================================================

`include "devices_model/flash/parallel_nor_flash_model.svh"
module freedos_floppy_boot_tb;

    logic clk, rst_n, ps2_clk, ps2_data;
    logic [22: 0] flash_addr;
    logic [ 7: 0] flash_d, flash_q;
    logic flash_drive, flash_ce_n, flash_oe_n, flash_we_n, flash_rst_n, flash_ready;
    logic flash_boot_dma, boot_execution;
    string console;
    int cycles, last_int13_cycle;
    int max_cycles;

    openx86_soc_top #(
        .P_ENABLE_FLOPPY      (1'b1),
        .P_FLASH_RESET_CYCLES (8)
    ) dut (
        .o_vga_hsync                       (),
        .o_vga_vsync                       (),
        .o_vga_r                           (),
        .o_vga_g                           (),
        .o_vga_b                           (),
        .o_ps2_kbd_clk_out                 (),
        .o_ps2_kbd_clk_oe                  (),
        .o_ps2_kbd_dat_out                 (),
        .o_ps2_kbd_dat_oe                  (),
        .o_ps2_aux_clk_out                 (),
        .o_ps2_aux_clk_oe                  (),
        .o_ps2_aux_dat_out                 (),
        .o_ps2_aux_dat_oe                  (),
        .i_ps2_kbd_clk_in                  (ps2_clk),
        .i_ps2_kbd_dat_in                  (ps2_data),
        .i_ps2_aux_clk_in                  (1'b1),
        .i_ps2_aux_dat_in                  (1'b1),
        .o_sdio_clk                        (),
        .io_sdio_cmd                       (),
        .io_sdio_dat                       (),
        .o_sdram_clk                       (),
        .o_sdram_cke                       (),
        .o_sdram_cs_n                      (),
        .o_sdram_ras_n                     (),
        .o_sdram_cas_n                     (),
        .o_sdram_we_n                      (),
        .o_sdram_ba                        (),
        .o_sdram_a                         (),
        .o_sdram_dqm                       (),
        .io_sdram_dq                       (),
        .o_openx86_soc_top_phy_flash_addr  (flash_addr),
        .o_openx86_soc_top_phy_flash_d     (flash_d),
        .o_openx86_soc_top_phy_flash_d_oe  (flash_drive),
        .i_openx86_soc_top_phy_flash_d     (flash_q),
        .i_openx86_soc_top_phy_flash_ready (flash_ready),
        .o_openx86_soc_top_phy_flash_ce_n  (flash_ce_n),
        .o_openx86_soc_top_phy_flash_oe_n  (flash_oe_n),
        .o_openx86_soc_top_phy_flash_we_n  (flash_we_n),
        .o_openx86_soc_top_phy_flash_rst_n (flash_rst_n),
        .o_openx86_soc_top_phy_flash_wp_n  (),
        .clk                               (clk),
        .rst_n                             (rst_n)
    );

    parallel_nor_flash_model flash (
        .i_addr       (flash_addr),
        .i_data       (flash_d),
        .i_drive      (flash_drive),
        .i_ce_n       (flash_ce_n),
        .i_oe_n       (flash_oe_n),
        .i_we_n       (flash_we_n),
        .i_rst_n      (flash_rst_n),
        .i_wp_n       (1'b1),
        .i_force_busy (1'b0),
        .o_data       (flash_q),
        .o_ready      (flash_ready)
    );

    always #10 clk = !clk;
    always @(posedge clk) begin
        if (!rst_n) begin
            console        = "";
            cycles         <= 0;
            last_int13_cycle = -1000;
            flash_boot_dma <= 1'b0;
            boot_execution <= 1'b0;
        end else begin
            cycles <= cycles + 1;
            if (dut.u_bus_controller.u_chip_com1.thr_write_pulse) begin
                console = {console, string'(dut.u_bus_controller.u_chip_com1.thr_shadow)};
                if ($test$plusargs("FLOPPY_UART"))
                    $write("%c", dut.u_bus_controller.u_chip_com1.thr_shadow);
            end
            if (dut.u_bus_controller.floppy_dack && dut.u_bus_controller.dma_master_we &&
                dut.u_bus_controller.dma_master_addr == 32'h0000_7DFF && dut.floppy_lba == 13'd0)
                flash_boot_dma <= 1'b1;
            if (flash_boot_dma && dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector == 16'h0000 &&
                dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip >= 32'h0000_7C00 &&
                dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip < 32'h0000_7E00 &&
                dut.u_cpu.cpu_core_0.u_rf_gpr_edx.o_EDX[7:0] == 8'h00)
                boot_execution <= 1'b1;
            if (cycles == max_cycles)
                $fatal(1, "Flash boot timed out dma=%0b boot=%0b CS=%h IP=%h media=%0d FDC=%0d UART:\n%s",
                       flash_boot_dma, boot_execution, dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector,
                       dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip, dut.g_floppy.u_media.media_state,
                       dut.u_bus_controller.u_chip_fdc.fdc_state, console);
            if ($test$plusargs("FLOPPY_IRQ_TRACE") && cycles < 200_000) begin
                if (dut.pic_inta || dut.u_cpu.cpu_core_0.u_pipeline.u_eiu_pipeline.u_eiu.o_new_cs_valid)
                    $display("INT cycle=%0d ack=%b vec=%h CS:IP=%h:%h -> %h:%h SP=%h IVT 08=%h 0E=%h 13=%h",
                             cycles, dut.pic_inta, dut.pic_inta_vector,
                             dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector,
                             dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip,
                             dut.u_cpu.cpu_core_0.u_pipeline.u_eiu_pipeline.u_eiu.o_new_cs_selector,
                             dut.u_cpu.cpu_core_0.u_pipeline.u_eiu_pipeline.u_eiu.o_new_eip,
                             dut.u_cpu.cpu_core_0.u_rf_gpr_esp.o_ESP,
                             dut.u_sdram.behav_mem[8], dut.u_sdram.behav_mem[14], dut.u_sdram.behav_mem[19]);
                if (dut.u_bus_controller.chip_io_vld && !dut.u_bus_controller.cs_fdc_n)
                    $display("FDC cycle=%0d wr=%b port=%h wdata=%h rdata=%h command=%h phase=%0d",
                             cycles, dut.bus_we, dut.bus_addr[15:0], dut.bus_wdata[7:0],
                             dut.bus_rdata[7:0], dut.u_bus_controller.u_chip_fdc.command,
                             dut.u_bus_controller.u_chip_fdc.fdc_state);
            end
            if ($test$plusargs("FLOPPY_INT13_TRACE") && cycles < 110_000_000) begin
                logic [ 7: 0] ah;
                ah = dut.u_cpu.cpu_core_0.u_rf_gpr_eax.o_EAX[15: 8];
                if (dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector == 16'hF000 &&
                    dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip == 32'hE411 &&
                    cycles - last_int13_cycle > 500) begin
                    last_int13_cycle = cycles;
                    $display("INT13 c=%0d AH=%h AX=%h CX=%h DX=%h BX=%h SI=%h DS=%h ES=%h",
                             cycles, ah, dut.u_cpu.cpu_core_0.u_rf_gpr_eax.o_EAX[15: 0],
                             dut.u_cpu.cpu_core_0.u_rf_gpr_ecx.o_ECX[15: 0],
                             dut.u_cpu.cpu_core_0.u_rf_gpr_edx.o_EDX[15: 0],
                             dut.u_cpu.cpu_core_0.u_rf_gpr_ebx.o_EBX[15: 0],
                             dut.u_cpu.cpu_core_0.u_rf_gpr_esi.o_ESI[15: 0],
                             dut.u_cpu.cpu_core_0.u_rf_seg_ds.o_selector,
                             dut.u_cpu.cpu_core_0.u_rf_seg_es.o_selector);
                end
            end
            if ($test$plusargs("FLOPPY_TRACE") && cycles % 1_000_000 == 0)
                $display("cycle=%0d CS=%h IP=%h FDC=%0d NOR=%0d DMA=%0b FDCIRQ=%0b PIC=%h if=%b",
                         cycles, dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector,
                         dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip,
                         dut.u_bus_controller.u_chip_fdc.fdc_state, dut.g_floppy.u_media.media_state,
                         flash_boot_dma, dut.u_bus_controller.floppy_irq,
                         dut.pic_inta_vector, dut.u_cpu.cpu_core_0.u_pipeline.u_eiu_pipeline.eiu_inta_req);
        end
    end

    function automatic bit contains(input string output_text, input string needle);
        for (int i = 0; i + needle.len() <= output_text.len(); i++)
            if (output_text.substr(i, i + needle.len() - 1) == needle)
                return 1'b1;
        return 1'b0;
    endfunction

    task automatic wait_text(input string needle, input int start_pos);
        do begin
            repeat (1000) @(negedge clk);
        end while (console.len() <= start_pos ||
                     !contains(console.substr(start_pos, console.len() - 1), needle));
    endtask

    task automatic wait_prompt(input int start_pos);
        string recent;
        do begin
            repeat (1000) @(negedge clk);
            recent = console.substr(start_pos, console.len() - 1);
        end while (!contains(recent, "A:\\>") && !contains(recent, "A:>"));
    endtask

    task automatic send_ps2(input logic [ 7: 0] scan);
        logic [10: 0] frame;
        frame = {1'b1, ~^scan, scan, 1'b0};
        for (int i = 0; i < 11; i++) begin
            @(negedge clk);
            ps2_data = frame[i];
            repeat (32) @(negedge clk);
            ps2_clk = 1'b0;
            repeat (32) @(negedge clk);
            ps2_clk = 1'b1;
        end
        ps2_data = 1'b1;
    endtask

    function automatic logic [ 7: 0] f_scan(input byte character);
        case (character)
            "a": return 8'h1C;
            "c": return 8'h21;
            "d": return 8'h23;
            "e": return 8'h24;
            "h": return 8'h33;
            "i": return 8'h43;
            "n": return 8'h31;
            "o": return 8'h44;
            "p": return 8'h4D;
            "r": return 8'h2D;
            "t": return 8'h2C;
            "x": return 8'h22;
            "y": return 8'h35;
            "8": return 8'h3E;
            "6": return 8'h36;
            " ": return 8'h29;
            ".", ">": return 8'h49;
            8'h0D: return 8'h5A;
            default: return 8'h00;
        endcase
    endfunction

    task automatic type_command(input string command);
        logic [ 7: 0] scan;
        for (int i = 0; i < command.len(); i++) begin
            scan = f_scan(command.getc(i));
            if (scan == 8'h00)
                $fatal(1, "Test has no PS/2 mapping for %h", command.getc(i));
            if (command.getc(i) == ">")
                send_ps2(8'h12);
            send_ps2(scan);
            send_ps2(8'hF0);
            send_ps2(scan);
            if (command.getc(i) == ">") begin
                send_ps2(8'hF0);
                send_ps2(8'h12);
            end
            repeat (4000) @(negedge clk);
        end
    endtask

    task automatic power_cycle(input string bios_path);
        int file_handle;
        int bytes_read;
        @(negedge clk);
        rst_n = 1'b0;
        repeat (16) @(negedge clk);
        for (int i = 0; i < $size(dut.u_sdram.behav_mem); i++)
            dut.u_sdram.behav_mem[i] = 32'h0000_0000;
        file_handle = $fopen(bios_path, "rb");
        if (file_handle == 0)
            $fatal(1, "Cannot open BIOS %s", bios_path);
        bytes_read = $fread(dut.u_bios_24lc32.mem, file_handle);
        $fclose(file_handle);
        if (bytes_read != 131072)
            $fatal(1, "Expected a 128 KiB BIOS ROM");
        rst_n = 1'b1;
    endtask

    initial begin
        string bios_path, disk_path;
        int file_handle, bytes_read, output_start, programs_before;
        clk = 1'b0;
        rst_n = 1'b0;
        ps2_clk = 1'b1;
        ps2_data = 1'b1;
        max_cycles = 180_000_000;
        bios_path = "artifacts/seabios-floppy/bios.bin";
        disk_path = "artifacts/de2-115-floppy/flash-base.bin";
        void'($value$plusargs("SEABIOS_BIN=%s", bios_path));
        void'($value$plusargs("FLASH_IMG=%s", disk_path));
        void'($value$plusargs("MAX_CYCLES=%d", max_cycles));
        @(negedge clk);
        file_handle = $fopen(disk_path, "rb");
        if (file_handle == 0)
            $fatal(1, "Cannot open NOR image %s", disk_path);
        bytes_read = $fread(flash.mem, file_handle, 32'h0001_0000, 512 + 2880 * 512);
        $fclose(file_handle);
        if (bytes_read != 512 + 2880 * 512)
            $fatal(1, "Incomplete NOR image");
        power_cycle(bios_path);
        wait_prompt(0);
        if (!boot_execution)
            $fatal(1, "Shell did not come from the Flash floppy boot sector");
        output_start = console.len();
        type_command("dir\r");
        wait_text("bytes free", output_start);
        if (!contains(console.substr(output_start, console.len() - 1), "KERNEL"))
            $fatal(1, "Expected KERNEL.SYS in directory listing");
        output_start = console.len();
        programs_before = flash.program_count;
        type_command("echo openx86>p.txt\r");
        wait_prompt(output_start);
        if (flash.program_count <= programs_before)
            $fatal(1, "FreeDOS returned without programming the flash");
        output_start = console.len();
        type_command("type p.txt\r");
        wait_text("openx86", output_start);
        power_cycle(bios_path);
        wait_prompt(0);
        if (!boot_execution)
            $fatal(1, "Cold reboot failed to execute the Flash floppy boot sector");
        output_start = console.len();
        type_command("type p.txt\r");
        wait_text("openx86", output_start);
        $display("PASS freedos_floppy_boot_tb native COMMAND.COM, DIR, write and cold readback");
        $finish;
    end

endmodule
