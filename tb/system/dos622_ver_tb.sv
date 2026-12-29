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
//  File       : dos622_ver_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  DOS 6.22 boot and version command verification.
// ----------------------------------------------------------------------------
//  Description:
//  Loads the supplied floppy image into the simulated board NOR device
//  without changing its contents. PS/2 frames type the version command after
//  the shell prompt. The VGA text buffer must contain the actual DOS version
//  response before completion.
// ============================================================================

`include "devices_model/flash/parallel_nor_flash_model.svh"
module dos622_ver_tb;

    logic clk, rst_n, ps2_clk, ps2_data;
    logic [22: 0] flash_addr;
    logic [ 7: 0] flash_d, flash_q;
    logic flash_drive, flash_ce_n, flash_oe_n, flash_we_n, flash_rst_n, flash_ready;
    logic flash_boot_dma, boot_execution;
    logic [16: 0] bios_addr, ext_bios_addr;
    logic [31: 0] bios_rdata, bios_wdata, ext_bios_rdata, ext_bios_wdata;
    logic [3: 0] bios_wstrb, ext_bios_wstrb;
    logic bios_we, bios_ready, ext_bios_we, ext_bios_ready;
    string console;
    string screen_snapshot;
    int cycles, last_int13_cycle;
    int max_cycles;
    logic dos_started;
    logic [15: 0] trace_cs [0:255];
    logic [31: 0] trace_ip [0:255];
    int trace_index;
    logic [47: 0] trace_previous;

    openx86_soc_top #(
        .P_ENABLE_FLOPPY      (1'b1),
        .P_FLASH_RESET_CYCLES (8)
    ) dut (
        .o_vga_hsync                       (),
        .o_vga_vsync                       (),
        .o_vga_r                           (),
        .o_vga_g                           (),
        .o_vga_b                           (),
        .o_vga_rgb                         (),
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
        .o_openx86_soc_top_flash_ready      (),
        .i_openx86_soc_top_flash_bios_grant (1'b0),
        .o_openx86_soc_top_bios_addr        (bios_addr),
        .o_openx86_soc_top_bios_req         (),
        .o_openx86_soc_top_bios_we          (bios_we),
        .o_openx86_soc_top_bios_wstrb       (bios_wstrb),
        .o_openx86_soc_top_bios_wdata       (bios_wdata),
        .i_openx86_soc_top_bios_rdata       (bios_rdata),
        .i_openx86_soc_top_bios_ready       (bios_ready),
        .o_openx86_soc_top_ext_bios_addr    (ext_bios_addr),
        .o_openx86_soc_top_ext_bios_req     (),
        .o_openx86_soc_top_ext_bios_rom (),
        .o_openx86_soc_top_ext_bios_we      (ext_bios_we),
        .o_openx86_soc_top_ext_bios_wstrb   (ext_bios_wstrb),
        .o_openx86_soc_top_ext_bios_wdata   (ext_bios_wdata),
        .i_openx86_soc_top_ext_bios_rdata   (ext_bios_rdata),
        .i_openx86_soc_top_ext_bios_ready   (ext_bios_ready),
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

    bios_external_model u_bios_24lc32 (
        .i_sys_bios_byte_off (bios_addr),
        .o_sys_bios_rdata    (bios_rdata),
        .o_sys_bios_ready    (bios_ready),
        .i_sys_bios_we       (bios_we),
        .i_sys_bios_wstrb    (bios_wstrb),
        .i_sys_bios_wdata    (bios_wdata),
        .i_ext_bios_byte_off (ext_bios_addr),
        .o_ext_bios_rdata    (ext_bios_rdata),
        .o_ext_bios_ready    (ext_bios_ready),
        .i_ext_bios_we       (ext_bios_we),
        .i_ext_bios_rom (1'b0),
        .i_ext_bios_wstrb    (ext_bios_wstrb),
        .i_ext_bios_wdata    (ext_bios_wdata),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    always #10 clk = !clk;
    always @(posedge clk) begin
        if (!rst_n) begin
            console = "";
            cycles <= 0;
            flash_boot_dma <= 1'b0;
            boot_execution <= 1'b0;
            dos_started <= 1'b0;
            trace_index <= 0;
            trace_previous <= '0;
        end else begin
            cycles <= cycles + 1;
            if (cycles % 100000 == 0) begin
                screen_snapshot = f_screen();
                if ($test$plusargs("DOS_SCREEN") && cycles % 10000000 == 0)
                    $display("DOS cycle=%0d CS=%h IP=%h screen=%s", cycles,
                             dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector,
                             dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip, screen_snapshot);
            end
            if (dut.u_bus_controller.u_chip_com1.thr_write_pulse) begin
                console = {console, string'(dut.u_bus_controller.u_chip_com1.thr_shadow)};
                if (contains(console, "Starting MS-DOS"))
                    dos_started <= 1'b1;
                if ($test$plusargs("DOS_UART"))
                    $write("%c", dut.u_bus_controller.u_chip_com1.thr_shadow);
            end
            if ($test$plusargs("DOS_TRACE") && dos_started && boot_execution &&
                {dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector,
                 dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip} != trace_previous) begin
                trace_cs[trace_index & 255] = dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector;
                trace_ip[trace_index & 255] = dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip;
                trace_previous <= {dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector,
                                   dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip};
                trace_index <= trace_index + 1;
                if (dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector == 16'h0000 &&
                    dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip < 32'h0000_0100) begin
                    $display("DOS last=%h SS=%h ESP=%h AX=%h BX=%h CX=%h DX=%h",
                             trace_previous, dut.u_cpu.cpu_core_0.u_rf_seg_ss.o_selector,
                             dut.u_cpu.cpu_core_0.u_rf_gpr_esp.o_ESP,
                             dut.u_cpu.cpu_core_0.u_rf_gpr_eax.o_EAX,
                             dut.u_cpu.cpu_core_0.u_rf_gpr_ebx.o_EBX,
                             dut.u_cpu.cpu_core_0.u_rf_gpr_ecx.o_ECX,
                             dut.u_cpu.cpu_core_0.u_rf_gpr_edx.o_EDX);
                    $display("DOS far pointer CS:00b4=%02h%02h:%02h%02h",
                             f_trace_byte((32'(trace_previous[47:32]) << 4) + 32'hB7),
                             f_trace_byte((32'(trace_previous[47:32]) << 4) + 32'hB6),
                             f_trace_byte((32'(trace_previous[47:32]) << 4) + 32'hB5),
                             f_trace_byte((32'(trace_previous[47:32]) << 4) + 32'hB4));
                    for (int i = 0; i < 32; i++)
                        $display("DOS code byte %0d %02h", i,
                                 f_trace_byte((32'(trace_previous[47:32]) << 4) +
                                              trace_previous[31:0] - 16 + 32'(i)));
                    for (int i = 0; i < 16; i++)
                        $display("DOS stack byte %0d %02h", i,
                                 f_trace_byte((32'(dut.u_cpu.cpu_core_0.u_rf_seg_ss.o_selector) << 4) +
                                              32'(dut.u_cpu.cpu_core_0.u_rf_gpr_esp.o_ESP[15:0]) + 32'(i)));
                    for (int i = 0; i < 256 && i < trace_index; i++)
                        $display("DOS trace %h:%h", trace_cs[(trace_index + 1 + i) & 255],
                                 trace_ip[(trace_index + 1 + i) & 255]);
                    $fatal(1, "DOS execution entered low memory after startup");
                end
            end
            if (dut.u_bus_controller.floppy_dack && dut.u_bus_controller.dma_master_we &&
                dut.u_bus_controller.dma_master_addr == 32'h0000_7DFF && dut.floppy_lba == 13'd0)
                flash_boot_dma <= 1'b1;
            if (flash_boot_dma && dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector == 16'h0000 &&
                dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip >= 32'h0000_7C00 &&
                dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip < 32'h0000_7E00)
                boot_execution <= 1'b1;
            if (cycles >= max_cycles)
                $fatal(1, "DOS boot timed out CS=%h IP=%h boot=%b UART=%s",
                       dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector,
                       dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip, boot_execution, {console, screen_snapshot});
        end
    end

    function automatic logic [7: 0] f_trace_byte(input logic [31: 0] addr);
        return 8'(dut.u_sdram.behav_mem[addr[23:2]] >> {addr[1:0], 3'b000});
    endfunction

    function automatic bit contains(input string output_text, input string needle);
        for (int i = 0; i + needle.len() <= output_text.len(); i++)
            if (output_text.substr(i, i + needle.len() - 1) == needle)
                return 1'b1;
        return 1'b0;
    endfunction

    function automatic string f_screen();
        string result;
        logic [7: 0] character;
        result = "";
        for (int row = 0; row < 25; row++) begin
            for (int col = 0; col < 80; col++) begin
                character = dut.u_vga.vram_inst.mem[32'h0001_8000 + 2 * (row * 80 + col)];
                result = {result, (character >= 8'h20 && character <= 8'h7E) ? string'(character) : " "};
            end
            result = {result, "\n"};
        end
        return result;
    endfunction

    task automatic wait_prompt(input int start_pos);
        do begin
            repeat (1000) @(negedge clk);
        end while (!contains(screen_snapshot, "A:\\>") && !contains(screen_snapshot, "A:>"));
    endtask

    function automatic bit f_version_response(input string screen);
        int command_pos;
        command_pos = -1;
        for (int i = 0; i + 3 <= screen.len(); i++) begin
            if (screen.substr(i, i + 2) == "ver" || screen.substr(i, i + 2) == "VER")
                command_pos = i;
        end
        return command_pos >= 0 && command_pos + 3 < screen.len() &&
               contains(screen.substr(command_pos + 3, screen.len() - 1), "6.22");
    endfunction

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
            "v": return 8'h2A;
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

    initial begin
        string bios_path, disk_path, magic;
        int file_handle, bytes_read, output_start;
        clk = 1'b0;
        rst_n = 1'b0;
        ps2_clk = 1'b1;
        ps2_data = 1'b1;
        max_cycles = 180_000_000;
        bios_path = "artifacts/seabios-floppy/bios.bin";
        disk_path = "images/disk/dos622/dos-622-disk1.img";
        void'($value$plusargs("SEABIOS_BIN=%s", bios_path));
        void'($value$plusargs("DISK_IMG=%s", disk_path));
        void'($value$plusargs("MAX_CYCLES=%d", max_cycles));
        @(negedge clk);
        file_handle = $fopen(disk_path, "rb");
        if (file_handle == 0)
            $fatal(1, "Cannot open DOS floppy image %s", disk_path);
        bytes_read = $fread(flash.mem, file_handle, 32'h0001_0200, 1474560);
        $fclose(file_handle);
        if (bytes_read != 1474560)
            $fatal(1, "Expected a 1.44 MiB floppy image");
        magic = "OX86FDC1";
        for (int i = 0; i < 8; i++)
            flash.mem[32'h0001_0000 + i] = 8'(magic.getc(i));
        file_handle = $fopen(bios_path, "rb");
        if (file_handle == 0)
            $fatal(1, "Cannot open BIOS %s", bios_path);
        bytes_read = $fread(u_bios_24lc32.mem, file_handle);
        $fclose(file_handle);
        if (bytes_read != 131072)
            $fatal(1, "Expected a 128 KiB BIOS ROM");
        repeat (16) @(negedge clk);
        rst_n = 1'b1;
        wait_prompt(0);
        if (!boot_execution)
            $fatal(1, "DOS shell did not boot from the floppy");
        output_start = console.len();
        type_command("ver\r");
        do begin
            repeat (1000) @(negedge clk);
        end while (!f_version_response(screen_snapshot));
        $display("PASS dos622_ver_tb: %s", screen_snapshot);
        $finish;
    end
endmodule
