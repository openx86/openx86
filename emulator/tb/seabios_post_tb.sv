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
//  File       : seabios_post_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 11:55:14 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: SeaBIOS POST full-flow SoC TB with standard boot transcript.
// ----------------------------------------------------------------------------
//  Description:
//  SeaBIOS POST full-flow SoC TB with standard boot transcript
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify the reset vector fetch and the 32-bit flat protected-mode POST entry
//    - Verify the standard SeaBIOS version banner and ordered boot-attempt transcript
//    - Verify POST initializes the IVT and halts in flat mode on "No bootable device."
//  Test Flow:
//    1. Load the 128 KiB SeaBIOS ROM (default profile: artifacts/seabios/bios.bin)
//       or fall back to the minimal boot stub; decode and print the reset vector
//    2. Release reset and monitor CS/EIP, CR0.PE, and COM1 THR writes
//    3. Advance CP1 (banner), CP2 (boot attempt start), CP3 (boot failure end) in order
//    4. Validate POST IVT state and the halted flat-mode CPU state, then report PASS/FAIL
//  Key Checkpoints:
//    - CP1: reset vector executed, flat32 reached, and the version banner captured
//    - CP2: "Booting from Hard Disk..." emitted and IVT entries initialized
//    - CP3: full boot failure transcript through "No bootable device." and CPU halted
// ============================================================================

module seabios_post_tb;

    localparam int          LP_BIOS_BYTES   = 131072;
    localparam int          LP_FULL_POST_CP = 3;
    localparam logic [21:0] LP_W_IVT10      = 22'h000010;
    localparam logic [21:0] LP_W_IVT13      = 22'h000013;
    localparam logic [21:0] LP_W_IVT16      = 22'h000016;

    logic         clk;
    logic         rst_n;
    logic         o_vga_hsync;
    logic         o_vga_vsync;
    logic  [ 3:0] o_vga_r;
    logic  [ 3:0] o_vga_g;
    logic  [ 3:0] o_vga_b;
    logic  [15:0] sdram_dq;
    logic         io_sdio_cmd;
    logic  [ 3:0] io_sdio_dat;
    int           max_cycles;
    int           c;
    int           require_post;
    string        uart_buf;
    string        uart_cp3;
    int           thr_count;
    bit           has_seabios;
    logic  [15:0] reset_cs;
    logic  [31:0] reset_ip;
    logic  [31:0] eip_probe;
    logic  [15:0] cs_probe;
    logic         pe_probe;
    int           thr_cyc;
    int           post_stage;
    int           uart_match_pos;
    int           match_idx;
    int           checkpoint;
    int           cp3_dwell;
    bit           saw_reset_fetch;
    bit           saw_reset_jump;
    bit           saw_pe_set;
    bit           saw_flat32;
    bit           saw_post_state;

    tpl_tb #(
        .P_STANDALONE (1'b0),
        .P_USE_SDIO_DISK (1'b0)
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
        .i_clk               (clk),
        .i_rst_n             (rst_n)
    );

    // Functional block: Load a SeaBIOS binary into the 128 KiB ROM model and check its size.
    task automatic tb_load_bin_to_bios(input string path);
        integer fh;
        integer n;
        fh = $fopen(path, "rb");
        if (fh == 0) begin
            $fatal(1, "seabios_post_tb: cannot open SEABIOS_BIN %s", path);
        end
        n = $fread(dut.u_bios_24lc32.mem, fh);
        $fclose(fh);
        if (n != LP_BIOS_BYTES) begin
            $fatal(1, "seabios_post_tb: expected %0d-byte ROM, got %0d from %s", LP_BIOS_BYTES, n,
                   path);
        end
        has_seabios = 1'b1;
        $display("seabios_post_tb: SEABIOS_BIN loaded %0d bytes into 128KiB ROM", n);
    endtask

    // Functional block: Write a minimal POST-capable boot stub into the ROM when no image is supplied.
    task automatic tb_apply_default_pc_bootstub();
        // Reset vector at F000:FFF0 -> ROM offset 0x1FFF0
        int unsigned base = 32'h0001_FFF0;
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

    // Functional block: Search a token in the captured UART text starting at a byte offset.
    function automatic int find_text(input string haystack, input string needle, input int start);
        for (int index = start; index + needle.len() <= haystack.len(); index++) begin
            if (haystack.substr(index, index + needle.len() - 1) == needle) begin
                return index;
            end
        end
        return -1;
    endfunction

    // Functional block: Compute the highest contiguous POST checkpoint reached so far.
    function automatic int current_checkpoint();
        if (!has_seabios) begin
            return 0;
        end
        if (!(saw_reset_fetch && saw_reset_jump) || !saw_flat32 || (post_stage < 2)) begin
            return 0;
        end
        if (post_stage < 3) begin
            return 1;
        end
        if (post_stage < 4) begin
            return 2;
        end
        return LP_FULL_POST_CP;
    endfunction

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Functional block: Advance the ordered UART milestone matcher as bytes arrive.
    task automatic post_stage_step();
        case (post_stage)
            0: begin
                match_idx = find_text(uart_buf, "SeaBIOS (version ", uart_match_pos);
                if (match_idx >= 0) begin
                    uart_match_pos = match_idx + 1;
                    post_stage     = 1;
                end
            end
            1: begin
                match_idx = find_text(uart_buf, ")\n", uart_match_pos);
                if (match_idx >= 0) begin
                    uart_match_pos = match_idx + 1;
                    post_stage     = 2;
                    $display("TRACE banner cycle=%0d", thr_cyc);
                end
            end
            2: begin
                match_idx = find_text(uart_buf, "Booting from Hard Disk...\n", uart_match_pos);
                if (match_idx >= 0) begin
                    uart_match_pos = match_idx + 1;
                    post_stage     = 3;
                    $display("TRACE boot_hard_disk cycle=%0d", thr_cyc);
                end
            end
            3: begin
                match_idx = find_text(
                    uart_buf,
                    "Boot failed: could not read the boot disk\nBooting from DVD/CD...\nBoot failed: Could not read from CDROM\nNo bootable device.\n",
                    uart_match_pos
                );
                if (match_idx >= 0) begin
                    uart_match_pos = match_idx + 1;
                    post_stage     = 4;
                    $display("TRACE boot_failure cycle=%0d (transcript complete)", thr_cyc);
                end
            end
            default: begin
            end
        endcase
    endtask

    // Functional block: Capture CPU control-flow state and ordered UART POST milestones.
    always @(negedge clk) begin
        if (!rst_n) begin
            thr_cyc         = 0;
            thr_count       = 0;
            uart_buf        = "";
            post_stage      = 0;
            uart_match_pos  = 0;
            saw_reset_fetch = 1'b0;
            saw_reset_jump  = 1'b0;
            saw_pe_set      = 1'b0;
            saw_flat32      = 1'b0;
            saw_post_state  = 1'b0;
        end else begin
            thr_cyc   = thr_cyc + 1;
            eip_probe = dut.u_soc.u_cpu.cpu_core_0.u_pipeline.u_ifu.eip_r;
            cs_probe  = dut.u_soc.u_cpu.cpu_core_0.u_rf_seg_cs.o_selector;
            pe_probe  = dut.u_soc.u_cpu.cpu_core_0.u_rf_cr0.o_data[0];
            if (!saw_reset_fetch && (cs_probe == 16'hF000) && (eip_probe == 32'h0000_FFF0)) begin
                saw_reset_fetch = 1'b1;
                $display("TRACE reset_vector cycle=%0d cs=f000 eip=0000fff0 pe=%b", thr_cyc,
                         pe_probe);
            end
            if (has_seabios && saw_reset_fetch && !saw_reset_jump &&
                (cs_probe == reset_cs) && (eip_probe == reset_ip)) begin
                saw_reset_jump = 1'b1;
                $display("TRACE reset_target cycle=%0d cs=%04h eip=%h", thr_cyc, cs_probe,
                         eip_probe);
            end
            if (pe_probe) begin
                saw_pe_set = 1'b1;
            end
            if (pe_probe && (cs_probe == 16'h0008) && !saw_flat32) begin
                saw_flat32 = 1'b1;
                $display("TRACE protected_flat cycle=%0d cs=0008 eip=%h", thr_cyc, eip_probe);
            end
            if (dut.u_soc.u_chipset.u_chip_com1.thr_write_pulse) begin
                logic [7:0] ch;
                thr_count = thr_count + 1;
                ch        = dut.u_soc.u_chipset.u_chip_com1.thr_shadow;
                if (ch == 8'h0A) begin
                    uart_buf = {uart_buf, "\n"};
                end else begin
                    if ((ch >= 8'h20) && (ch <= 8'h7E)) begin
                        uart_buf = {uart_buf, string'(ch)};
                    end
                end
                post_stage_step();
            end
            if ((post_stage >= 3) && !saw_post_state) begin
                saw_post_state = 1'b1;
                if ((dut.u_soc.u_sdram.behav_mem[LP_W_IVT13][31:16] != 16'hF000) ||
                    (dut.u_soc.u_sdram.behav_mem[LP_W_IVT13][15: 0] == 16'h0000) ||
                    (dut.u_soc.u_sdram.behav_mem[LP_W_IVT10][31:16] != 16'hF000) ||
                    (dut.u_soc.u_sdram.behav_mem[LP_W_IVT10][15: 0] == 16'h0000) ||
                    (dut.u_soc.u_sdram.behav_mem[LP_W_IVT16][31:16] != 16'hF000) ||
                    (dut.u_soc.u_sdram.behav_mem[LP_W_IVT16][15: 0] == 16'h0000))
                    begin
                    $fatal(
                        1,
                        "seabios_post_tb FAIL: IVT not initialized ivt13=%08h ivt10=%08h ivt16=%08h",
                        dut.u_soc.u_sdram.behav_mem[LP_W_IVT13],
                        dut.u_soc.u_sdram.behav_mem[LP_W_IVT10],
                        dut.u_soc.u_sdram.behav_mem[LP_W_IVT16]);
                end
                $display("TRACE post_state cycle=%0d ivt13=%08h ivt10=%08h ivt16=%08h", thr_cyc,
                         dut.u_soc.u_sdram.behav_mem[LP_W_IVT13],
                         dut.u_soc.u_sdram.behav_mem[LP_W_IVT10],
                         dut.u_soc.u_sdram.behav_mem[LP_W_IVT16]);
            end
        end
    end

    // Functional block: Full POST stimulus and checkpoint verdict.
    initial begin
        string bios_path;
        int    new_cp;
        int    capture_wait;
        has_seabios = 1'b0;
        $readmemh("rtl/device/vga/vga_font_8x16.hex",
                  dut.u_soc.u_vga.font_rom_inst.font_rom_inst.rom);
        for (int i = 0; i < LP_BIOS_BYTES; i++) dut.u_bios_24lc32.mem[i] = 8'hFF;
        if ($value$plusargs("SEABIOS_BIN=%s", bios_path)) begin
            tb_load_bin_to_bios(bios_path);
        end else begin
            tb_apply_default_pc_bootstub();
        end
        reset_cs = 16'hF000;
        reset_ip = 32'h0000_FFF0;
        if (has_seabios) begin
            if (dut.u_bios_24lc32.mem[17'h1FFF0] != 8'hEA) begin
                $fatal(1, "seabios_post_tb FAIL: reset vector opcode %02h is not a far jump",
                       dut.u_bios_24lc32.mem[17'h1FFF0]);
            end
            reset_ip = {
                16'h0000, dut.u_bios_24lc32.mem[17'h1FFF2], dut.u_bios_24lc32.mem[17'h1FFF1]
            };
            reset_cs = {dut.u_bios_24lc32.mem[17'h1FFF4], dut.u_bios_24lc32.mem[17'h1FFF3]};
            $display("seabios_post_tb: reset vector far jump -> %04h:%04h", reset_cs,
                     reset_ip[15:0]);
        end
        $display("=== seabios_post_tb ===");
        max_cycles   = 500000;
        require_post = -1;
        void'($value$plusargs("MAX_CYCLES=%0d", max_cycles));
        void'($value$plusargs("REQUIRE_POST=%0d", require_post));
        if (require_post < 0) begin
            require_post = has_seabios ? LP_FULL_POST_CP : 0;
        end
        checkpoint = 0;
        cp3_dwell  = 0;
        uart_cp3   = "";
        rst_n      = 1'b0;
        #27;
        rst_n = 1'b1;
        c     = 0;
        while (c < max_cycles) begin
            @(posedge clk);
            c++;
            new_cp = current_checkpoint();
            if (new_cp > checkpoint) begin
                checkpoint = new_cp;
                $display("REACH CP%0d cycle=%0d cs=%04h eip=%h pe=%b post_stage=%0d", checkpoint,
                         c, cs_probe, eip_probe, pe_probe, post_stage);
            end
            if ((c % 50000) == 0) begin
                $display("dbg c=%0d cs=%04h eip=%h pe=%b thr=%0d cp=%0d post_stage=%0d", c,
                         cs_probe, eip_probe, pe_probe, thr_count, checkpoint, post_stage);
            end
            if (!has_seabios && saw_reset_fetch && (c > 200)) begin
                break;
            end
            if (has_seabios && (checkpoint >= LP_FULL_POST_CP)) begin
                if (cp3_dwell == 0) begin
                    uart_cp3 = uart_buf;
                end
                cp3_dwell = cp3_dwell + 1;
                if (cp3_dwell >= 256) begin
                    break;
                end
            end else begin
                if (has_seabios && (require_post > 0) &&
                         (require_post < LP_FULL_POST_CP) &&
                         (checkpoint >= require_post)) begin
                    break;
                end
            end
        end
        if (!has_seabios) begin
            if (!saw_reset_fetch || (eip_probe == 32'h0000_FFF0)) begin
                $fatal(1,
                       "seabios_post_tb FAIL: default boot stub did not advance past reset vector");
            end
        end
        if (has_seabios && (checkpoint < require_post)) begin
            $fatal(
                1,
                "seabios_post_tb FAIL CP%0d not reached (cp=%0d post_stage=%0d cs=%04h eip=%h pe=%b flat32=%b reset_jump=%b uart='%s')",
                require_post, checkpoint, post_stage, cs_probe, eip_probe, pe_probe, saw_flat32,
                saw_reset_jump, uart_buf);
        end
        if (has_seabios && (checkpoint >= LP_FULL_POST_CP)) begin
            if (uart_buf != uart_cp3) begin
                $fatal(1, "seabios_post_tb FAIL: unexpected serial output after boot failure");
            end
            if (!pe_probe || (cs_probe != 16'h0008)) begin
                $fatal(1,
                       "seabios_post_tb FAIL: CPU did not remain halted in flat mode cs=%04h pe=%b",
                       cs_probe, pe_probe);
            end
        end
        if (has_seabios && (eip_probe == 32'h0000_FFF0)) begin
            $fatal(1, "seabios_post_tb FAIL: EIP stuck at FFF0 after %0d cycles", c);
        end
        if (dut.capture_enabled) begin
            capture_wait = 0;
            while ((dut.capture_frames == 0) && (capture_wait < 840_000)) begin
                @(posedge clk);
                c++;
                capture_wait++;
            end
            if (dut.capture_frames == 0) begin
                $fatal(1, "seabios_post_tb FAIL: VGA capture timed out");
            end
            dut.cycle_record_finish_boundary();
            emu_trace_pkg::emu_finish(c, "PASS", "SeaBIOS POST");
        end
        $display(
            "PASS seabios_post (CP=%0d cycles=%0d seabios=%0d cs=%04h eip=%h pe=%b thr=%0d uart='%s')",
            checkpoint, c, has_seabios, cs_probe, eip_probe, pe_probe, thr_count, uart_buf);
        $finish;
    end

endmodule
