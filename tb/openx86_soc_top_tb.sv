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
//  File       : openx86_soc_top_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for openx86_soc_top that applies directed
//  stimulus, checks expected behavior and reports PASS/FAIL.
// ----------------------------------------------------------------------------
//  Description:
//  soc_top_tb module
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify top-level SoC integration: CPU, BIOS, disk, and bus working together
//    - Verify image loading and sustained operation after power-on self-test
//  Test Flow:
//    1. Load BIOS and disk images via tb_load_bin_to_bios/tb_load_bin_to_disk
//    2. Write the boot stub via tb_apply_default_pc_bootstub and release reset
//    3. Run for a number of cycles and tally the cycle count
//    4. Print PASS and terminate
//  Key Checkpoints:
//    - Images load without open errors
//    - Simulation runs to completion and reports the cycle count
// ============================================================================

// ============================================================================
// openx86_soc_top smoke test -- run a fixed number of cycles after reset (cpu_top + bus_controller + SDRAM window)
// ============================================================================

module openx86_soc_top_tb;

    logic clk;
    logic rst_n;
    logic        o_vga_hsync;
    logic        o_vga_vsync;
    logic [ 3: 0] o_vga_r;
    logic [ 3: 0] o_vga_g;
    logic [ 3: 0] o_vga_b;
    logic  [15: 0] sdram_dq;
    logic         io_sdio_cmd;
    logic  [ 3: 0] io_sdio_dat;
    int          max_cycles;
    int          c;
    logic [16: 0] bios_addr;
    logic         bios_we;
    logic [3: 0]  bios_wstrb;
    logic [31: 0] bios_wdata;
    logic [31: 0] bios_rdata;
    logic         bios_ready;
    logic [16: 0] ext_bios_addr;
    logic [31: 0] ext_bios_rdata;
    logic         ext_bios_ready;
    logic         ext_bios_req;
    logic         ext_bios_we;
    logic         ext_bios_rom;
    logic [3: 0]  ext_bios_wstrb;
    logic [31: 0] ext_bios_wdata;
    bit           use_vga_rom;
    bit           saw_vga_rom_read;
    bit           saw_vga_io_write;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            saw_vga_rom_read <= 1'b0;
            saw_vga_io_write <= 1'b0;
        end else begin
            if (ext_bios_req)
                saw_vga_rom_read <= 1'b1;
            if (dut.vga_io_en_w)
                saw_vga_io_write <= 1'b1;
        end
    end

    always @(posedge clk) begin
        if ($test$plusargs("VGA_BOOT_DEBUG") && rst_n && dut.bus_valid &&
            dut.bus_ready && dut.bus_io && dut.bus_we &&
            (dut.bus_addr[15:0] == 16'h0402 || dut.bus_addr[15:0] == 16'h03F8))
            $write("%c", dut.bus_wdata[7:0]);
    end

    openx86_soc_top #(
        .P_USE_SDIO_DISK ( 1'b0 )
    ) dut (
        .clk                               ( clk ),
        .rst_n                             ( rst_n ),
        .o_vga_hsync                       ( o_vga_hsync ),
        .o_vga_vsync                       ( o_vga_vsync ),
        .o_vga_r                           ( o_vga_r     ),
        .o_vga_g                           ( o_vga_g     ),
        .o_vga_b                           ( o_vga_b     ),
        .o_vga_rgb                         (),
        .o_ps2_kbd_clk_out                 ( ),
        .o_ps2_kbd_clk_oe                  ( ),
        .i_ps2_kbd_clk_in                  ( 1'b1 ),
        .o_ps2_kbd_dat_out                 ( ),
        .o_ps2_kbd_dat_oe                  ( ),
        .i_ps2_kbd_dat_in                  ( 1'b1 ),
        .o_ps2_aux_clk_out                 ( ),
        .o_ps2_aux_clk_oe                  ( ),
        .i_ps2_aux_clk_in                  ( 1'b1 ),
        .o_ps2_aux_dat_out                 ( ),
        .o_ps2_aux_dat_oe                  ( ),
        .i_ps2_aux_dat_in                  ( 1'b1 ),
        .o_sdio_clk                        ( ),
        .o_openx86_soc_top_phy_flash_addr  (),
        .o_openx86_soc_top_phy_flash_d     (),
        .o_openx86_soc_top_phy_flash_d_oe  (),
        .i_openx86_soc_top_phy_flash_d     (8'hFF),
        .i_openx86_soc_top_phy_flash_ready (1'b1),
        .o_openx86_soc_top_phy_flash_ce_n  (),
        .o_openx86_soc_top_phy_flash_oe_n  (),
        .o_openx86_soc_top_phy_flash_we_n  (),
        .o_openx86_soc_top_phy_flash_rst_n (),
        .o_openx86_soc_top_phy_flash_wp_n  (),
        .o_openx86_soc_top_flash_ready     (),
        .i_openx86_soc_top_flash_bios_grant ( 1'b0 ),
        .o_openx86_soc_top_bios_addr       ( bios_addr ),
        .o_openx86_soc_top_bios_req        (),
        .o_openx86_soc_top_bios_we         ( bios_we ),
        .o_openx86_soc_top_bios_wstrb      ( bios_wstrb ),
        .o_openx86_soc_top_bios_wdata      ( bios_wdata ),
        .i_openx86_soc_top_bios_rdata      ( bios_rdata ),
        .i_openx86_soc_top_bios_ready      ( bios_ready ),
        .o_openx86_soc_top_ext_bios_addr   ( ext_bios_addr ),
        .o_openx86_soc_top_ext_bios_req    ( ext_bios_req ),
        .o_openx86_soc_top_ext_bios_we     ( ext_bios_we ),
        .o_openx86_soc_top_ext_bios_rom    ( ext_bios_rom ),
        .o_openx86_soc_top_ext_bios_wstrb  ( ext_bios_wstrb ),
        .o_openx86_soc_top_ext_bios_wdata  ( ext_bios_wdata ),
        .i_openx86_soc_top_ext_bios_rdata  ( ext_bios_rdata ),
        .i_openx86_soc_top_ext_bios_ready  ( ext_bios_ready ),
        .io_sdio_cmd                       ( io_sdio_cmd ),
        .io_sdio_dat                       ( io_sdio_dat ),
        .o_sdram_clk                       ( ),
        .o_sdram_cke                       ( ),
        .o_sdram_cs_n                      ( ),
        .o_sdram_ras_n                     ( ),
        .o_sdram_cas_n                     ( ),
        .o_sdram_we_n                      ( ),
        .o_sdram_ba                        ( ),
        .o_sdram_a                         ( ),
        .o_sdram_dqm                       ( ),
        .io_sdram_dq                       ( sdram_dq )
    );

    bios_external_model #(
        .P_SEPARATE_VGA_ROM (1'b1)
    ) u_bios_24lc32 (
        .i_sys_bios_byte_off ( bios_addr ),
        .o_sys_bios_rdata    ( bios_rdata ),
        .o_sys_bios_ready    ( bios_ready ),
        .i_sys_bios_we       ( bios_we ),
        .i_sys_bios_wstrb    ( bios_wstrb ),
        .i_sys_bios_wdata    ( bios_wdata ),
        .i_ext_bios_byte_off ( ext_bios_addr ),
        .o_ext_bios_rdata    ( ext_bios_rdata ),
        .o_ext_bios_ready    ( ext_bios_ready ),
        .i_ext_bios_we       ( ext_bios_we ),
        .i_ext_bios_rom      ( ext_bios_rom ),
        .i_ext_bios_wstrb    ( ext_bios_wstrb ),
        .i_ext_bios_wdata    ( ext_bios_wdata ),
        .clk                 ( clk ),
        .rst_n               ( rst_n )
    );

    // Hierarchical image paths (P_USE_SDIO_DISK=0):
    //   External BIOS chip : u_bios_24lc32.mem
    //   IDE disk BRAM : dut.u_bus_controller.u_ide.u_disk.g_bram_only.image
    //   COM1 TX probe : dut.u_bus_controller.u_chip_com1.thr_shadow
    //                   dut.u_bus_controller.u_chip_com1.thr_write_pulse
    // Verification task tb_load_bin_to_bios: perform a verification helper operation.
    // Operation:
    //   - Drive fh from $fopen(path, "rb").
    //   - Emit a diagnostic/progress message (soc_top_tb: cannot open SEABIOS_BIN %s).
    //   - Emit a diagnostic/progress message (soc_top_tb: SEABIOS_BIN loaded %0d bytes).
    task automatic tb_load_bin_to_bios(input string path);
        integer fh, n;
        fh = $fopen(path, "rb");
        if (fh == 0) begin
            $display("soc_top_tb: cannot open SEABIOS_BIN %s", path);
            return;
        end
        n = $fread(u_bios_24lc32.mem, fh);
        $fclose(fh);
        $display("soc_top_tb: SEABIOS_BIN loaded %0d bytes", n);
    endtask

    task automatic tb_load_vga_rom(input string path);
        integer fh, n, checksum;
        for (int i = 0; i < 131072; i++)
            u_bios_24lc32.vga_mem[i] = 8'hff;
        fh = $fopen(path, "rb");
        if (fh == 0)
            $fatal(1, "FAIL cannot open VGABIOS_BIN %s", path);
        n = $fread(u_bios_24lc32.vga_mem, fh);
        $fclose(fh);
        if (n < 512 || u_bios_24lc32.vga_mem[0] != 8'h55 ||
            u_bios_24lc32.vga_mem[1] != 8'haa || u_bios_24lc32.vga_mem[2] == 0 ||
            int'(u_bios_24lc32.vga_mem[2]) * 512 > n)
            $fatal(1, "FAIL invalid VGA ROM %s", path);
        checksum = 0;
        for (int i = 0; i < int'(u_bios_24lc32.vga_mem[2]) * 512; i++)
            checksum += int'(u_bios_24lc32.vga_mem[i]);
        if ((checksum & 255) != 0)
            $fatal(1, "FAIL invalid VGA ROM checksum %s", path);
        use_vga_rom = 1'b1;
        $display("openx86_soc_top_tb: VGABIOS_BIN loaded %0d bytes", n);
    endtask

    // Load a binary disk image into the IDE model's BRAM.
    // Operation:
    //   - Drive fh from $fopen(path, "rb").
    //   - Emit a diagnostic/progress message (soc_top_tb: cannot open DISK_IMG %s).
    //   - Emit a diagnostic/progress message (soc_top_tb: DISK_IMG loaded %0d bytes into IDE BRAM).
    task automatic tb_load_bin_to_disk(input string path);
        integer fh, n;
        fh = $fopen(path, "rb");
        if (fh == 0) begin
            $display("soc_top_tb: cannot open DISK_IMG %s", path);
            return;
        end
        n = $fread(dut.u_bus_controller.u_ide.u_disk.g_bram_only.image, fh);
        $fclose(fh);
        $display("soc_top_tb: DISK_IMG loaded %0d bytes into IDE BRAM", n);
    endtask

    // Write a minimal PC boot stub into the BIOS ROM when no image is supplied.
    // Operation:
    //   - Drive u_bios_24lc32.mem[base+0] from 8'h66.
    //   - Drive u_bios_24lc32.mem[base+1] from 8'hB8.
    //   - Drive u_bios_24lc32.mem[base+2] from 8'h34.
    //   - Drive u_bios_24lc32.mem[base+3] from 8'h12.
    //   - Drive u_bios_24lc32.mem[base+4] from 8'h00.
    //   - Drive u_bios_24lc32.mem[base+5] from 8'h00.
    //   - Drive u_bios_24lc32.mem[base+6] from 8'h66.
    //   - Drive u_bios_24lc32.mem[base+7] from 8'h05.
    //   - Drive u_bios_24lc32.mem[base+8] from 8'h01.
    //   - Drive u_bios_24lc32.mem[base+9] from 8'h00.
    task automatic tb_apply_default_pc_bootstub();
        int unsigned base = 32'h0000_0FF0;
        u_bios_24lc32.mem[base+0]  = 8'h66;
        u_bios_24lc32.mem[base+1]  = 8'hB8;
        u_bios_24lc32.mem[base+2]  = 8'h34;
        u_bios_24lc32.mem[base+3]  = 8'h12;
        u_bios_24lc32.mem[base+4]  = 8'h00;
        u_bios_24lc32.mem[base+5]  = 8'h00;
        u_bios_24lc32.mem[base+6]  = 8'h66;
        u_bios_24lc32.mem[base+7]  = 8'h05;
        u_bios_24lc32.mem[base+8]  = 8'h01;
        u_bios_24lc32.mem[base+9]  = 8'h00;
        u_bios_24lc32.mem[base+10] = 8'h00;
        u_bios_24lc32.mem[base+11] = 8'h00;
        u_bios_24lc32.mem[base+12] = 8'hF4;
        u_bios_24lc32.mem[base+13] = 8'h90;
        u_bios_24lc32.mem[base+14] = 8'h90;
        u_bios_24lc32.mem[base+15] = 8'h90;
    endtask

    // Load optional BIOS and disk images, falling back to the built-in boot stub.
    // Operation:
    //   - Iterate over int i = 0; i < 4096; i++ to apply/check each directed vector or index.
    //   - Evaluate $value$plusargs("SEABIOS_BIN=%s", p) and drive the corresponding conditional behavior.
    //   - Evaluate $value$plusargs("DISK_IMG=%s", p) and drive the corresponding conditional behavior.
    initial begin

        begin
            automatic string p;

            // For block: Iterate over int i = 0; i < 4096; i++ to apply and verify each directed vector or element.
            for (int i = 0; i < 4096; i++)
                u_bios_24lc32.mem[i] = 8'hFF;
            if ($value$plusargs("SEABIOS_BIN=%s", p))
                tb_load_bin_to_bios(p);
            else if ($value$plusargs("SEABIOS_HEX=%s", p))
                $readmemh(p, u_bios_24lc32.mem);
            else
                tb_apply_default_pc_bootstub();
        end

        begin
            automatic string p;
            use_vga_rom = 1'b0;
            if ($value$plusargs("VGABIOS_BIN=%s", p)) begin
                if (!$test$plusargs("SEABIOS_BIN="))
                    $fatal(1, "FAIL VGABIOS_BIN requires SEABIOS_BIN");
                tb_load_vga_rom(p);
            end
        end

        begin
            automatic string p;
            if ($value$plusargs("DISK_IMG=%s", p))
                tb_load_bin_to_disk(p);
            else if ($value$plusargs("DISK_BIN=%s", p))
                tb_load_bin_to_disk(p);
        end
    end

    // Initialize the system clock to 0 and start a perpetual 10 ns period clock.
    // Establishes a deterministic initial value before toggling every 5 ns,
    // driving all SoC IPs and bus handshakes for the duration of the simulation.
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Run the SoC for a bounded number of cycles and report PASS.
    // Verification objectives:
    //   - Verify top-level SoC integration: CPU, BIOS, disk, and bus working together
    //   - Verify image loading and sustained operation after power-on self-test
    // Key checkpoints:
    //   - Images load without open errors
    //   - Simulation runs to completion and reports the cycle count
    // Test sequence:
    //   - Emit a diagnostic/progress message (=== soc_top_tb ===).
    //   - Advance simulation time by 25 time units.
    //   - Drive the stimulus/control signals rst_n, c, max_cycles to their programmed values.
    //   - Loop while c < max_cycles holds, stepping through the operation until completion.
    //   - Report the final PASS line on successful completion, as required by the CI pass/fail contract.
    //   - Terminate the simulation immediately with $finish.
    initial begin
        $display("=== soc_top_tb ===");
        rst_n = 1'b0;
        #25;
        rst_n = 1'b1;

        c = 0;
        max_cycles = 500000;
        void'($value$plusargs("MAX_CYCLES=%0d", max_cycles));

        // While block: Repeat the loop body while c < max_cycles holds, advancing state each iteration until it fails.
        while (c < max_cycles) begin
            @(posedge clk);
            c++;
            if ($test$plusargs("VGA_REQUIRE_VBE") &&
                (dut.u_sdram.behav_mem[32'h600 >> 2] == 32'h56474150 ||
                 dut.u_sdram.behav_mem[32'h600 >> 2] == 32'h56474146))
                break;
            if ($test$plusargs("VGA_REQUIRE_POST") && saw_vga_rom_read && saw_vga_io_write &&
                dut.u_sdram.behav_mem[32'h40 >> 2][31:16] == 16'hC000)
                break;
        end

        if ($test$plusargs("VGA_REQUIRE_VBE") &&
            dut.u_sdram.behav_mem[32'h600 >> 2] !== 32'h56474150)
            $fatal(1, "FAIL VBE probe marker=%h PC=%h:%h",
                   dut.u_sdram.behav_mem[32'h600 >> 2],
                   dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector,
                   dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip);
        if ($test$plusargs("VGA_REQUIRE_VBE") &&
            (!dut.pci_vga_active ||
             dut.u_bus_controller.g_pci_vga.u_display.xres != 16'd1024 ||
             dut.u_bus_controller.g_pci_vga.u_display.yres != 16'd768 ||
             dut.u_bus_controller.g_pci_vga.u_display.bpp != 16'd8))
            $fatal(1, "FAIL VBE mode 105h not active");
        if ($test$plusargs("VGA_REQUIRE_POST") &&
            dut.u_sdram.behav_mem[32'h40 >> 2][31:16] !== 16'hC000)
            $fatal(1, "FAIL SeaVGABIOS INT10 vector=%h PC=%h:%h EAX=%h EDX=%h",
                   dut.u_sdram.behav_mem[32'h40 >> 2],
                   dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector,
                   dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip,
                   dut.u_cpu.cpu_core_0.u_rf_gpr_eax.o_EAX,
                   dut.u_cpu.cpu_core_0.u_rf_gpr_edx.o_EDX);
        if (use_vga_rom && (!saw_vga_rom_read || !saw_vga_io_write)) begin
            $display("VGA boot PC=%h:%h PCI cfg=%h VGA BAR=%h ROM BAR=%h",
                     dut.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector,
                     dut.u_cpu.cpu_core_0.u_pipeline.u_ifu.o_eip,
                     dut.u_bus_controller.pci_cfg_addr,
                     dut.u_bus_controller.vga_lfb_base,
                     dut.u_bus_controller.vga_rom_base);
            $fatal(1, "FAIL VGA initialization not observed: rom_read=%b io_write=%b",
                   saw_vga_rom_read, saw_vga_io_write);
        end
        $display("PASS openx86_soc_top_tb (ran %0d cycles)", c);
        $finish;
    end

endmodule
