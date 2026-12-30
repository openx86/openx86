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
//  File       : msdos622_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 21:28:23 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Boot MS-DOS 6.22 and check the ver command.
// ============================================================================

module msdos622_tb;
    tri1 sdio_cmd;
    tri1 [3: 0] sdio_dat;
    wire [15: 0] sdram_dq;
    tpl_tb #(
        .P_SCENARIO   (3),
        .P_DEFAULT_SD ("images/disk/dos622/dos-622-disk1.img")
    ) u_template (
        .o_vga_hsync            (),
        .o_vga_vsync            (),
        .o_vga_r                (),
        .o_vga_g                (),
        .o_vga_b                (),
        .o_ps2_kbd_clk_out      (),
        .o_ps2_kbd_clk_oe       (),
        .i_ps2_kbd_clk_in       (1'b1),
        .o_ps2_kbd_dat_out      (),
        .o_ps2_kbd_dat_oe       (),
        .i_ps2_kbd_dat_in       (1'b1),
        .o_ps2_aux_clk_out      (),
        .o_ps2_aux_clk_oe       (),
        .i_ps2_aux_clk_in       (1'b1),
        .o_ps2_aux_dat_out      (),
        .o_ps2_aux_dat_oe       (),
        .i_ps2_aux_dat_in       (1'b1),
        .o_sdio_clk             (),
        .io_sdio_cmd            (sdio_cmd),
        .io_sdio_dat            (sdio_dat),
        .o_sdram_clk            (),
        .o_sdram_cke            (),
        .o_sdram_cs_n           (),
        .o_sdram_ras_n          (),
        .o_sdram_cas_n          (),
        .o_sdram_we_n           (),
        .o_sdram_ba             (),
        .o_sdram_a              (),
        .o_sdram_dqm            (),
        .io_sdram_dq            (sdram_dq),
        .i_clk                  (1'b1),
        .i_rst_n                (1'b1)
    );
endmodule

