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
//  File       : emu_soc_platform_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 11:55:14 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Emulator memory address translation and safe read checks
// ----------------------------------------------------------------------------
//  Description:
//  Emulator memory address translation and safe read checks
// ============================================================================

module emu_soc_platform_tb;
    logic                   clk;
    logic                   rst_n;
    tri                     sdio_cmd;
    tri              [ 3:0] sdio_dat;
    tri              [15:0] sdram_dq;
    logic            [32:0] result;
    logic            [ 8:0] byte_result;
    int                     wait_cycles;
    longint unsigned        vga_bios_cycle;
    longint unsigned        ram_cycle;
    longint unsigned        dma_cycle;
    longint unsigned        reset_cycle;
    logic            [31:0] oracle_ram0;
    logic            [31:0] oracle_ram1;
    logic            [31:0] oracle_dma;

    tpl_tb #(.P_STANDALONE(1'b0)) dut (
        .o_vga_hsync       (),
        .o_vga_vsync       (),
        .o_vga_r           (),
        .o_vga_g           (),
        .o_vga_b           (),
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
        .io_sdio_cmd       (sdio_cmd),
        .io_sdio_dat       (sdio_dat),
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
        .i_clk               (clk),
        .i_rst_n             (rst_n)
    );

    task automatic check_live_window(input logic [3:0] mode, input logic [31:0] address,
                                     input logic [7:0] expected);
        integer        request_fd;
        integer        response_fd;
        integer        parsed;
        logic   [31:0] response_id;
        logic   [31:0] response_address;
        logic   [31:0] response_cycle;
        logic   [ 7:0] first_byte;
        if (dut.capture_enabled) begin
            request_fd = $fopen({dut.capture_dir, "/memory_request.txt"}, "w");
            if (request_fd == 0) begin
                $fatal(1, "FAIL cannot create live memory request");
            end
            $fdisplay(request_fd, "00000001 %08h %01h", address, mode);
            $fclose(request_fd);
            dut.trace_memory_request();
            response_fd = $fopen({dut.capture_dir, "/memory_response.txt"}, "r");
            if (response_fd == 0) begin
                $fatal(1, "FAIL cannot read live memory response");
            end
            parsed =
                $fscanf(response_fd, "%h %h %d", response_id, response_address, response_cycle);
            if (parsed != 3 || response_id != 32'd1 || response_address != address) begin
                $fatal(1, "FAIL invalid live memory response header");
            end
            parsed = $fscanf(response_fd, "%h", first_byte);
            $fclose(response_fd);
            if (parsed != 1 || first_byte !== expected) begin
                $fatal(1, "FAIL live memory mode=%0d address=%08h value=%02h expected=%02h", mode,
                       address, first_byte, expected);
            end
        end
    endtask

    always #5 clk = ~clk;

    // Observe the actual backing-store contents independently of the recorder.
    always @(negedge clk) begin
        #1;
        if (dut.cycle_record_active && rst_n) begin
            if (dut.u_soc.u_sdram.behav_mem[32'h0000_0100>>2] !== oracle_ram0) begin
                oracle_ram0 = dut.u_soc.u_sdram.behav_mem[32'h0000_0100>>2];
                $display("CAPTURE_ORACLE ram %0d 00000100 %08h", dut.cycle_record_index,
                         oracle_ram0);
            end
            if (dut.u_soc.u_sdram.behav_mem[32'h0000_0104>>2] !== oracle_ram1) begin
                oracle_ram1 = dut.u_soc.u_sdram.behav_mem[32'h0000_0104>>2];
                $display("CAPTURE_ORACLE ram %0d 00000104 %08h", dut.cycle_record_index,
                         oracle_ram1);
            end
            if (dut.u_soc.u_sdram.behav_mem[32'h0000_0200>>2] !== oracle_dma) begin
                oracle_dma = dut.u_soc.u_sdram.behav_mem[32'h0000_0200>>2];
                $display("CAPTURE_ORACLE ram %0d 00000200 %08h", dut.cycle_record_index,
                         oracle_dma);
            end
        end
    end

    initial begin
        clk                                           = 1'b0;
        rst_n                                         = 1'b0;
        oracle_ram0                                   = 32'h0000_0000;
        oracle_ram1                                   = 32'h0000_0000;
        oracle_dma                                    = 32'h0000_0000;
        dut.u_bios_24lc32.mem[17'h1fffe]              = 8'h11;
        dut.u_bios_24lc32.mem[17'h1ffff]              = 8'h22;
        dut.u_bios_24lc32.mem[17'h00000]              = 8'h33;
        dut.u_bios_24lc32.mem[17'h00001]              = 8'h44;
        dut.u_soc.u_sdram.behav_mem[32'h0001_0020>>2] = 32'h4433_2211;
        #27;
        rst_n = 1'b1;
        force dut.u_soc.u_chipset.u_bus_controller.sysport_a20_en = 1'b1;
        force dut.u_soc.u_cpu.cpu_core_0.cr0_data = 32'h0000_0000;
        force dut.u_soc.u_cpu.cpu_core_0.cr3_data = 32'h0000_1000;
        force dut.u_soc.u_cpu.cpu_core_0.cr4_data = 32'h0000_0000;
        force dut.u_soc.u_cpu.cpu_core_0.seg_cs_selector = 16'h1000;
        force dut.u_soc.u_cpu.cpu_core_0.EFLAGS = 32'h0000_0002;
        #1;
        result = dut.trace_translate_address(4'd2, 32'h0000_0020);
        if (result !== {1'b1, 32'h0001_0020}) begin
            $fatal(1, "FAIL real-mode segment translation: %h", result);
        end
        check_live_window(4'd2, 32'h0000_0020, 8'h11);
        force dut.u_soc.u_cpu.cpu_core_0.cr0_data = 32'h0000_0001;
        force dut.u_soc.u_cpu.cpu_core_0.seg_cs_descriptor = 64'h1000_0fff_0000_9200;
        #1;
        result = dut.trace_translate_address(4'd2, 32'h0000_0020);
        if (result !== {1'b1, 32'h0000_1020}) begin
            $fatal(1, "FAIL protected-mode segment translation: %h", result);
        end
        result = dut.trace_translate_address(4'd2, 32'h0000_1000);
        if (result[32]) begin
            $fatal(1, "FAIL segment limit not enforced");
        end
        force dut.u_soc.u_cpu.cpu_core_0.EFLAGS = 32'h0002_0002;
        #1;
        result = dut.trace_translate_address(4'd2, 32'h0000_0020);
        if (result !== {1'b1, 32'h0001_0020}) begin
            $fatal(1, "FAIL virtual-8086 segment translation: %h", result);
        end
        dut.u_soc.u_sdram.behav_mem[32'h0000_1000>>2]     = 32'h0000_2001;
        dut.u_soc.u_sdram.behav_mem[32'h0000_2000>>2]     = 32'h0000_3001;
        dut.u_soc.u_sdram.behav_mem[(32'h0000_2000>>2)+1] = 32'h0000_4001;
        dut.u_soc.u_sdram.behav_mem[32'h0000_3000>>2]     = 32'h4433_2211;
        force dut.u_soc.u_cpu.cpu_core_0.cr0_data = 32'h8000_0001;
        force dut.u_soc.u_cpu.cpu_core_0.EFLAGS = 32'h0000_0002;
        #1;
        result = dut.trace_translate_address(4'd1, 32'h0000_0002);
        if (result !== {1'b1, 32'h0000_3002}) begin
            $fatal(1, "FAIL page translation: %h", result);
        end
        byte_result = dut.trace_physical_byte(result[31:0]);
        if (byte_result !== {1'b1, 8'h33}) begin
            $fatal(1, "FAIL translated memory byte: %h", byte_result);
        end
        check_live_window(4'd1, 32'h0000_0002, 8'h33);
        result = dut.trace_translate_address(4'd1, 32'h0000_1000);
        if (result !== {1'b1, 32'h0000_4000}) begin
            $fatal(1, "FAIL second page translation: %h", result);
        end
        result = dut.trace_translate_address(4'd1, 32'h0000_2000);
        if (result[32]) begin
            $fatal(1, "FAIL absent page accepted");
        end
        dut.u_soc.u_sdram.behav_mem[32'h0000_1000>>2] = 32'h0040_0081;
        dut.u_soc.u_sdram.behav_mem[32'h0040_0000>>2] = 32'h0050_0001;
        force dut.u_soc.u_cpu.cpu_core_0.cr4_data = 32'h0000_0010;
        #1;
        result = dut.trace_translate_address(4'd1, 32'h0000_0123);
        if (result !== {1'b1, 32'h0050_0123}) begin
            $fatal(1, "FAIL RTL two-level page translation: %h", result);
        end
        dut.u_soc.u_sdram.behav_mem[32'h0000_0010>>2] = 32'h0000_00ab;
        force dut.u_soc.u_chipset.u_bus_controller.sysport_a20_en = 1'b0;
        #1;
        byte_result = dut.trace_physical_byte(32'h0010_0010);
        if (byte_result !== {1'b1, 8'hab}) begin
            $fatal(1, "FAIL A20 wrapping: %h", byte_result);
        end
        // Exercise real committed writes, including both VGA ports and a BIOS
        // shadow write that wraps around the end of the ROM window.
        force dut.u_soc.vga_mem_en_w = 1'b1;
        force dut.u_soc.vga_mem_addr = 20'h00012;
        force dut.u_soc.vga_mem_data_w = 8'h5a;
        force dut.u_soc.u_vga.vram_inst.i_web = 1'b1;
        force dut.u_soc.u_vga.vram_inst.i_addrb = 19'h00034;
        force dut.u_soc.u_vga.vram_inst.i_wdatab = 8'ha5;
        force dut.bios_we = 1'b1;
        force dut.bios_wstrb = 4'b1111;
        force dut.bios_addr = 17'h1fffe;
        force dut.bios_wdata = 32'h8877_6655;
        @(negedge clk);
        #1;
        vga_bios_cycle = dut.cycle_record_index;
        if (dut.u_soc.u_vga.vram_inst.mem[19'h00012] !== 8'h5a ||
            dut.u_soc.u_vga.vram_inst.mem[19'h00034] !== 8'ha5)
            begin
            $fatal(1, "FAIL dual-port VGA write");
        end
        if (dut.u_bios_24lc32.shadow_mem[17'h1fffe] !== 8'h55 ||
            dut.u_bios_24lc32.shadow_mem[17'h00001] !== 8'h88)
            begin
            $fatal(1, "FAIL wrapped BIOS shadow write");
        end
        release dut.u_soc.vga_mem_en_w;
        release dut.u_soc.vga_mem_addr;
        release dut.u_soc.vga_mem_data_w;
        release dut.u_soc.u_vga.vram_inst.i_web;
        release dut.u_soc.u_vga.vram_inst.i_addrb;
        release dut.u_soc.u_vga.vram_inst.i_wdatab;
        // Verify byte strobes preserve the neighboring shadow byte.
        force dut.bios_addr = 17'h00000;
        force dut.bios_wstrb = 4'b0001;
        force dut.bios_wdata = 32'hDEAD_BEEF;
        @(negedge clk);
        #1;
        if (dut.u_bios_24lc32.shadow_mem[17'h00000] !== 8'hEF ||
            dut.u_bios_24lc32.shadow_mem[17'h00001] !== 8'h88)
            $fatal(1, "FAIL BIOS shadow byte strobes");
        release dut.bios_we;
        release dut.bios_wstrb;
        release dut.bios_addr;
        release dut.bios_wdata;
        force dut.u_soc.o_sdram_en = 1'b0;
        force dut.u_soc.o_sdram_we = 1'b1;
        force dut.u_soc.o_sdram_addr_off = 24'h000102;
        force dut.u_soc.o_sdram_wdata = 32'haabb_ccdd;
        force dut.u_soc.o_sdram_be_n = 4'b0000;
        wait_cycles = 0;
        while ((!dut.u_soc.u_sdram.init_done || dut.u_soc.u_sdram.o_busy) && (wait_cycles < 12000)) begin
            @(negedge clk);
            wait_cycles++;
        end
        if (!dut.u_soc.u_sdram.init_done || dut.u_soc.u_sdram.o_busy) begin
            $fatal(1, "FAIL SDRAM initialization timeout");
        end
        force dut.u_soc.o_sdram_en = 1'b1;
        @(posedge clk);
        #1;
        force dut.u_soc.o_sdram_en = 1'b0;
        wait_cycles = 0;
        while (!dut.u_soc.u_sdram.o_ready && (wait_cycles < 500)) begin
            @(negedge clk);
            wait_cycles++;
        end
        if (!dut.u_soc.u_sdram.o_ready) begin
            $fatal(1, "FAIL SDRAM write timeout");
        end
        #1;
        ram_cycle = dut.cycle_record_index;
        if (dut.u_soc.u_sdram.behav_mem[32'h0000_0100 >> 2] !== 32'haabb_0000 ||
            dut.u_soc.u_sdram.behav_mem[32'h0000_0104 >> 2] !== 32'h0000_ccdd)
            begin
            $fatal(1, "FAIL split SDRAM write");
        end
        release dut.u_soc.o_sdram_en;
        release dut.u_soc.o_sdram_we;
        release dut.u_soc.o_sdram_addr_off;
        release dut.u_soc.o_sdram_wdata;
        release dut.u_soc.o_sdram_be_n;
        // Drive the controller's DMA master interface so arbitration and byte
        // lane selection exercise the same path as a peripheral transfer.
        force dut.u_soc.u_chipset.u_bus_controller.dma_master_valid = 1'b0;
        force dut.u_soc.u_chipset.u_bus_controller.dma_master_we = 1'b1;
        force dut.u_soc.u_chipset.u_bus_controller.dma_master_addr = 32'h0000_0201;
        force dut.u_soc.u_chipset.u_bus_controller.dma_master_wdata = 8'hc7;
        wait_cycles = 0;
        while ((dut.u_soc.i_sdram_busy || dut.u_soc.i_sdram_ready) && (wait_cycles < 500)) begin
            @(negedge clk);
            wait_cycles++;
        end
        if (dut.u_soc.i_sdram_busy || dut.u_soc.i_sdram_ready) begin
            $fatal(1, "FAIL DMA idle timeout");
        end
        force dut.u_soc.u_chipset.u_bus_controller.dma_master_valid = 1'b1;
        @(posedge clk);
        #1;
        force dut.u_soc.u_chipset.u_bus_controller.dma_master_valid = 1'b0;
        wait_cycles = 0;
        while (!dut.u_soc.i_sdram_ready && (wait_cycles < 500)) begin
            @(negedge clk);
            wait_cycles++;
        end
        if (!dut.u_soc.i_sdram_ready) begin
            $fatal(1, "FAIL DMA write timeout");
        end
        #1;
        dma_cycle = dut.cycle_record_index;
        if (dut.u_soc.u_sdram.behav_mem[32'h0000_0200>>2] !== 32'h0000_c700) begin
            $fatal(1, "FAIL DMA byte lane write");
        end
        release dut.u_soc.u_chipset.u_bus_controller.dma_master_valid;
        release dut.u_soc.u_chipset.u_bus_controller.dma_master_we;
        release dut.u_soc.u_chipset.u_bus_controller.dma_master_addr;
        release dut.u_soc.u_chipset.u_bus_controller.dma_master_wdata;
        rst_n = 1'b0;
        @(negedge clk);
        #1;
        reset_cycle = dut.cycle_record_index;
        if (dut.u_bios_24lc32.shadow_valid[17'h1fffe]) begin
            $fatal(1, "FAIL BIOS shadow validity after reset");
        end
        rst_n = 1'b1;
        $display("CAPTURE_MARK vga_bios=%0d ram=%0d dma=%0d reset=%0d", vga_bios_cycle, ram_cycle,
                 dma_cycle, reset_cycle);
        dut.cycle_record_finish_boundary();
        $display("PASS emu_soc_platform_tb");
        $finish;
    end
endmodule
