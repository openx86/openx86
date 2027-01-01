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
//  File       : bios_external_model.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Simulation model of the external BIOS chip connected to soc_top.
//  The system BIOS window E0000-FFFFF and the C0000-DFFFF extended window
//  alias into the same 128-KiB image; PAM shadow writes are kept per byte.
// ----------------------------------------------------------------------------
//  Description:
//  External 128KiB BIOS chip model with PAM shadow RAM
// ============================================================================

module bios_external_model #(
    parameter P_ROM_INIT_FILE = "", // ROM init file
    parameter bit P_SEPARATE_VGA_ROM = 1'b0, // Separate VGA ROM
    parameter P_VGA_ROM_INIT_FILE = "" // VGA ROM init file
) (
    input  logic [16: 0] i_sys_bios_byte_off, // Sys BIOS byte offset
    output logic [31: 0] o_sys_bios_rdata, // Sys BIOS read data
    output logic         o_sys_bios_ready, // Indicates readiness for sys BIOS
    input  logic         i_sys_bios_we, // Sys BIOS write enable
    input  logic [3: 0]  i_sys_bios_wstrb, // Sys BIOS write byte strobes
    input  logic [31: 0] i_sys_bios_wdata, // Sys BIOS write data
    input  logic [16: 0] i_ext_bios_byte_off, // External BIOS byte offset
    output logic [31: 0] o_ext_bios_rdata, // External BIOS read data
    output logic         o_ext_bios_ready, // Indicates readiness for external BIOS
    input  logic         i_ext_bios_we, // External BIOS write enable
    input  logic         i_ext_bios_rom, // External BIOS ROM
    input  logic [3: 0]  i_ext_bios_wstrb, // External BIOS write byte strobes
    input  logic [31: 0] i_ext_bios_wdata, // External BIOS write data
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    localparam int unsigned LP_EEPROM_BYTES = 131072; // Eeprom bytes

    logic [ 7: 0] mem [0:LP_EEPROM_BYTES - 1] /* verilator public_flat_rw */;
    logic [ 7: 0] shadow_mem [0:LP_EEPROM_BYTES - 1];
    logic [LP_EEPROM_BYTES - 1: 0] shadow_valid;
    logic [7: 0] vga_mem [0:LP_EEPROM_BYTES - 1];
    logic [7: 0] vga_shadow_mem [0:LP_EEPROM_BYTES - 1];
    logic [LP_EEPROM_BYTES - 1: 0] vga_shadow_valid;
    logic [16: 0] sys_a0;
    logic [16: 0] sys_a1;
    logic [16: 0] sys_a2;
    logic [16: 0] sys_a3;
    logic [16: 0] ext_a0;
    logic [16: 0] ext_a1;
    logic [16: 0] ext_a2;
    logic [16: 0] ext_a3;

    function automatic logic [7: 0] f_bios_byte(input logic [16: 0] a);
        f_bios_byte = shadow_valid[a] ? shadow_mem[a] : mem[a];
    endfunction

    function automatic logic [7: 0] f_vga_byte(input logic [16: 0] a);
        f_vga_byte = !i_ext_bios_rom && vga_shadow_valid[a] ? vga_shadow_mem[a] : vga_mem[a];
    endfunction

    assign sys_a0 = i_sys_bios_byte_off;
    assign sys_a1 = i_sys_bios_byte_off + 17'd1;
    assign sys_a2 = i_sys_bios_byte_off + 17'd2;
    assign sys_a3 = i_sys_bios_byte_off + 17'd3;
    assign ext_a0 = i_ext_bios_byte_off;
    assign ext_a1 = i_ext_bios_byte_off + 17'd1;
    assign ext_a2 = i_ext_bios_byte_off + 17'd2;
    assign ext_a3 = i_ext_bios_byte_off + 17'd3;
    assign o_sys_bios_rdata = {f_bios_byte(sys_a3), f_bios_byte(sys_a2),
                               f_bios_byte(sys_a1), f_bios_byte(sys_a0)};
    assign o_ext_bios_rdata = P_SEPARATE_VGA_ROM ?
                              {f_vga_byte(ext_a3), f_vga_byte(ext_a2),
                               f_vga_byte(ext_a1), f_vga_byte(ext_a0)} :
                              {f_bios_byte(ext_a3), f_bios_byte(ext_a2),
                               f_bios_byte(ext_a1), f_bios_byte(ext_a0)};
    assign o_sys_bios_ready = 1'b1;
    assign o_ext_bios_ready = 1'b1;

    initial begin : initialize_rom
        if (P_ROM_INIT_FILE != "")
            $readmemh(P_ROM_INIT_FILE, mem);
        if (P_SEPARATE_VGA_ROM && P_VGA_ROM_INIT_FILE != "")
            $readmemh(P_VGA_ROM_INIT_FILE, vga_mem);
    end

    always_ff @(posedge clk or negedge rst_n) begin : ff_vga_shadow
        if (!rst_n) begin
            /* verilator lint_off WIDTHCONCAT */
            vga_shadow_valid <= '0;
            /* verilator lint_on WIDTHCONCAT */
        end else if (P_SEPARATE_VGA_ROM && i_ext_bios_we) begin
            if (i_ext_bios_wstrb[0]) begin
                vga_shadow_mem[ext_a0] <= i_ext_bios_wdata[7: 0];
                vga_shadow_valid[ext_a0] <= 1'b1;
            end
            if (i_ext_bios_wstrb[1]) begin
                vga_shadow_mem[ext_a1] <= i_ext_bios_wdata[15: 8];
                vga_shadow_valid[ext_a1] <= 1'b1;
            end
            if (i_ext_bios_wstrb[2]) begin
                vga_shadow_mem[ext_a2] <= i_ext_bios_wdata[23: 16];
                vga_shadow_valid[ext_a2] <= 1'b1;
            end
            if (i_ext_bios_wstrb[3]) begin
                vga_shadow_mem[ext_a3] <= i_ext_bios_wdata[31: 24];
                vga_shadow_valid[ext_a3] <= 1'b1;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin : ff_shadow
        if (!rst_n) begin
            /* verilator lint_off WIDTHCONCAT */
            shadow_valid <= '0;
            /* verilator lint_on WIDTHCONCAT */
        end else if (i_sys_bios_we) begin
            if (i_sys_bios_wstrb[0]) begin
                shadow_mem[sys_a0] <= i_sys_bios_wdata[7: 0];
                shadow_valid[sys_a0] <= 1'b1;
            end
            if (i_sys_bios_wstrb[1]) begin
                shadow_mem[sys_a1] <= i_sys_bios_wdata[15: 8];
                shadow_valid[sys_a1] <= 1'b1;
            end
            if (i_sys_bios_wstrb[2]) begin
                shadow_mem[sys_a2] <= i_sys_bios_wdata[23: 16];
                shadow_valid[sys_a2] <= 1'b1;
            end
            if (i_sys_bios_wstrb[3]) begin
                shadow_mem[sys_a3] <= i_sys_bios_wdata[31: 24];
                shadow_valid[sys_a3] <= 1'b1;
            end
        end
    end

endmodule
