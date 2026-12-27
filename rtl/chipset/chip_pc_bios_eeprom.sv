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
//  File        : chip_pc_bios_eeprom.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : 128KiB BIOS ROM for E0000–FFFFF (+ C0000 alias)
// ----------------------------------------------------------------------------
//  Module Overview:
//  128-KiB system BIOS ROM mapped at E0000-FFFFF with the C0000-DFFFF
//  extended window aliased into the same storage array.
// ============================================================================

// System/option BIOS: physical 128KiB covering E0000–FFFFF (SeaBIOS ROM_SIZE=128).
// Extended ROM window C0000–DFFFF aliases into the same array (low 17 bits).

module chip_pc_bios_eeprom #(
    parameter string P_ROM_INIT_FILE = ""
) (
    // =========================
    // system BIOS window interface (E0000–FFFFF, 17-bit offset)
    // =========================
    input  logic [16: 0] i_sys_bios_byte_off,
    output logic [31: 0] o_sys_bios_rdata,
    input  logic         i_sys_bios_we,
    input  logic [31: 0] i_sys_bios_wdata,
    // =========================
    // extended ROM window interface
    // =========================
    input  logic [16: 0] i_ext_bios_byte_off,
    output logic [31: 0] o_ext_bios_rdata,
    // =========================
    // clock and reset
    // =========================
    input  logic         clk,
    input  logic         rst_n
);

    localparam int unsigned LP_EEPROM_BYTES = 131072;

    logic [ 7: 0] mem [0:LP_EEPROM_BYTES - 1] /* verilator public_flat_rw */;
    // PAM shadowing sends romvar writes to shadow RAM; per-byte valid bits
    // select the read source. With PAM enabled, the E0000-FFFFF BIOS window
    // is writable without modifying the underlying EEPROM image.
    logic [ 7: 0] shadow_mem [0:LP_EEPROM_BYTES-1];
    logic [LP_EEPROM_BYTES - 1: 0] shadow_valid;
    logic [16: 0] ext_a0;
    logic [16: 0] ext_a1;
    logic [16: 0] ext_a2;
    logic [16: 0] ext_a3;
    logic [16: 0] sys_a0;
    logic [16: 0] sys_a1;
    logic [16: 0] sys_a2;
    logic [16: 0] sys_a3;

    // Functional block: Assemble four consecutive ROM bytes into each 32-bit BIOS read word for the extended and system windows.
    always_comb begin : comb_address_mapping
        ext_a0           = i_ext_bios_byte_off;
        ext_a1           = i_ext_bios_byte_off + 17'd1;
        ext_a2           = i_ext_bios_byte_off + 17'd2;
        ext_a3           = i_ext_bios_byte_off + 17'd3;
        sys_a0           = i_sys_bios_byte_off;
        sys_a1           = i_sys_bios_byte_off + 17'd1;
        sys_a2           = i_sys_bios_byte_off + 17'd2;
        sys_a3           = i_sys_bios_byte_off + 17'd3;
        o_ext_bios_rdata = {f_rom_byte(ext_a3), f_rom_byte(ext_a2),
                            f_rom_byte(ext_a1), f_rom_byte(ext_a0)};
        o_sys_bios_rdata = {f_rom_byte(sys_a3), f_rom_byte(sys_a2),
                            f_rom_byte(sys_a1), f_rom_byte(sys_a0)};
    end

    function automatic logic [ 7: 0] f_rom_byte (input logic [16: 0] a);
        f_rom_byte = shadow_valid[a] ? shadow_mem[a] : mem[a];
    endfunction

    // FPGA builds can preload the ROM. System testbenches load a binary image
    // directly into mem when P_ROM_INIT_FILE is empty.
    initial begin : initialize_rom
        if (P_ROM_INIT_FILE != "")
            $readmemh(P_ROM_INIT_FILE, mem);
    end

    // Functional block: Write four bytes of system BIOS data into shadow RAM and mark those addresses valid.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // One validity bit per shadow byte keeps unwritten bytes mapped to ROM.
            /* verilator lint_off WIDTHCONCAT */
            shadow_valid <= '0;
            /* verilator lint_on WIDTHCONCAT */
        end else if (i_sys_bios_we) begin
            shadow_mem[sys_a0]   <= i_sys_bios_wdata[ 7: 0];
            shadow_mem[sys_a1]   <= i_sys_bios_wdata[15: 8];
            shadow_mem[sys_a2]   <= i_sys_bios_wdata[23: 16];
            shadow_mem[sys_a3]   <= i_sys_bios_wdata[31: 24];
            shadow_valid[sys_a0] <= 1'b1;
            shadow_valid[sys_a1] <= 1'b1;
            shadow_valid[sys_a2] <= 1'b1;
            shadow_valid[sys_a3] <= 1'b1;
        end
    end

endmodule
