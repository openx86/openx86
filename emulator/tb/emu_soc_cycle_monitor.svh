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
// ----------------------------------------------------------------------------
//  File        : emu_soc_cycle_monitor.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Simulation-only cycle and memory write capture
// ============================================================================

    import emu_cycle_capture_pkg::*;
    `include "emulator/tb/emu_soc_capture_schema.svh"
    localparam logic [4: 0] LP_SDRAM_WRITE_BEAT0 = 5'd16;
    localparam logic [4: 0] LP_SDRAM_WRITE_BEAT1 = 5'd17;
    logic cycle_record_active;
    logic cycle_record_armed;
    int unsigned cycle_reset_epoch;
    int unsigned cycle_reset_seen;
    logic cycle_last_rst_n;
    logic cycle_ram0_write;
    logic cycle_ram1_write;
    logic [21: 0] cycle_ram0_index;
    logic [21: 0] cycle_ram1_index;
    logic cycle_vram_a_write;
    logic cycle_vram_b_write;
    logic [18: 0] cycle_vram_a_index;
    logic [18: 0] cycle_vram_b_index;
    logic cycle_bios_write;
    logic [16: 0] cycle_bios_offset;
    logic [31: 0] cycle_bios_data;
    logic [ 3: 0] cycle_bios_wstrb;
    longint unsigned cycle_record_index;

    initial begin
        cycle_record_active = 1'b0;
        cycle_record_armed = 1'b0;
        cycle_reset_epoch = 0;
        cycle_reset_seen = 0;
        cycle_last_rst_n = 1'b0;
        cycle_ram0_write = 1'b0;
        cycle_ram1_write = 1'b0;
        cycle_vram_a_write = 1'b0;
        cycle_vram_b_write = 1'b0;
        cycle_bios_write = 1'b0;
        cycle_bios_wstrb = 4'b0;
        cycle_record_index = 64'd0;
        if ($test$plusargs("EMU_CYCLE_RECORD")) begin
            wait (rst_n === 1'b1);
            #1;
            if (!capture_enabled)
                $fatal(1, "FAIL cycle recording requires EMU_RUN_DIR");
            if (!emu_cycle_begin_soc({capture_dir, "/cycles.dat"}, LP_CYCLE_SCHEMA, cycle_capture_state,
                                     u_soc.u_sdram.behav_mem, u_soc.u_vga.vram_inst.mem,
                                     u_bios_24lc32.mem, u_bios_24lc32.shadow_mem,
                                     u_bios_24lc32.shadow_valid, P_BEHAVIORAL_MEM))
                $fatal(1, "FAIL cannot initialize cycle recording");
            cycle_last_rst_n = rst_n;
            cycle_record_active = 1'b1;
        end
    end

    always @(negedge rst_n) begin
        if (cycle_record_active)
            cycle_reset_epoch = cycle_reset_epoch + 1;
    end

    // Capture pre-edge write decisions; backing arrays contain the committed
    // values when the following falling edge is sampled.
    always @(posedge clk) begin
        cycle_ram0_write = 1'b0;
        cycle_ram1_write = 1'b0;
        cycle_vram_a_write = 1'b0;
        cycle_vram_b_write = 1'b0;
        cycle_bios_write = 1'b0;
        if (cycle_record_active)
            cycle_record_armed = 1'b1;
        if (cycle_record_active && rst_n) begin
            if (P_BEHAVIORAL_MEM && (u_soc.u_sdram.sdram_state == LP_SDRAM_WRITE_BEAT0)) begin
                if (!u_soc.u_sdram.split_second && u_soc.u_sdram.behav_valid0) begin
                    cycle_ram0_write = 1'b1;
                    cycle_ram0_index = 22'(u_soc.u_sdram.behav_word_idx0);
                end
                if (u_soc.u_sdram.split_second && u_soc.u_sdram.behav_valid1) begin
                    cycle_ram1_write = 1'b1;
                    cycle_ram1_index = 22'(u_soc.u_sdram.behav_word_idx1);
                end
            end
            if (P_BEHAVIORAL_MEM && (u_soc.u_sdram.sdram_state == LP_SDRAM_WRITE_BEAT1) &&
                !u_soc.u_sdram.lat_halfword_odd && u_soc.u_sdram.behav_valid1) begin
                cycle_ram1_write = 1'b1;
                cycle_ram1_index = 22'(u_soc.u_sdram.behav_word_idx1);
            end
            if (u_soc.u_vga.vram_inst.i_wea) begin
                cycle_vram_a_write = 1'b1;
                cycle_vram_a_index = 19'(u_soc.u_vga.vram_inst.i_addra);
            end
            if (u_soc.u_vga.vram_inst.i_web) begin
                cycle_vram_b_write = 1'b1;
                cycle_vram_b_index = 19'(u_soc.u_vga.vram_inst.i_addrb);
            end
            if (bios_we) begin
                cycle_bios_write = 1'b1;
                cycle_bios_offset = bios_addr;
                cycle_bios_data = bios_wdata;
                cycle_bios_wstrb = bios_wstrb;
            end
        end
    end

    always @(negedge clk) begin
        if (cycle_record_active && cycle_record_armed) begin
            if (cycle_ram0_write && !emu_cycle_write(32'd0, {8'h00, cycle_ram0_index, 2'b00}, 32'd4,
                                                    u_soc.u_sdram.behav_mem[cycle_ram0_index]))
                $fatal(1, "FAIL cannot record SDRAM write");
            if (cycle_ram1_write && !emu_cycle_write(32'd0, {8'h00, cycle_ram1_index, 2'b00}, 32'd4,
                                                    u_soc.u_sdram.behav_mem[cycle_ram1_index]))
                $fatal(1, "FAIL cannot record SDRAM write");
            if (cycle_vram_a_write && !emu_cycle_write(32'd1, 32'(cycle_vram_a_index), 32'd1,
                                                      32'(u_soc.u_vga.vram_inst.mem[cycle_vram_a_index])))
                $fatal(1, "FAIL cannot record VGA port A write");
            if (cycle_vram_b_write && !emu_cycle_write(32'd1, 32'(cycle_vram_b_index), 32'd1,
                                                      32'(u_soc.u_vga.vram_inst.mem[cycle_vram_b_index])))
                $fatal(1, "FAIL cannot record VGA port B write");
            if (cycle_bios_write) begin
                for (int lane = 0; lane < 4; lane++) begin
                    if (cycle_bios_wstrb[lane] &&
                        !emu_cycle_write(32'd2, 32'(cycle_bios_offset) + 32'(lane), 32'd1,
                                         32'(cycle_bios_data[lane*8 +: 8])))
                        $fatal(1, "FAIL cannot record BIOS shadow write");
                end
            end
            if ((cycle_reset_epoch != cycle_reset_seen) || (!rst_n && cycle_last_rst_n)) begin
                if (!emu_cycle_reset_bios())
                    $fatal(1, "FAIL cannot record BIOS reset");
                if (!rst_n && cycle_last_rst_n && (cycle_reset_epoch == cycle_reset_seen))
                    cycle_reset_seen = cycle_reset_epoch + 1;
                else
                    cycle_reset_seen = cycle_reset_epoch;
            end
            cycle_last_rst_n = rst_n;
            cycle_record_index = cycle_record_index + 64'd1;
            if (!emu_cycle_advance(cycle_record_index, cycle_capture_state))
                $fatal(1, "FAIL cannot record simulation cycle");
        end
    end

    // Finish after the current clock's writes and state have been committed.
    task automatic cycle_record_finish_boundary();
        if (cycle_record_active) begin
            if (clk !== 1'b0)
                @(negedge clk);
            #1;
        end
    endtask

    final begin
        if (cycle_record_active && !emu_cycle_end())
            $display("FAIL cannot finalize cycle recording");
    end
