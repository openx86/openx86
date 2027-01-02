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
//  File       : bios_flash_controller.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 19:12:23 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Implements the external BIOS chip interface of soc_top using a
//  shared 8-bit parallel NOR flash plus on-chip PAM shadow RAM. BIOS reads
//  fetch 4 consecutive bytes from the top of the flash when the shadow bytes
//  are invalid; writes from the CPU update only the shadow bytes.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_sys_bios_byte_off, i_sys_bios_req,
//  i_sys_bios_we, i_sys_bios_wstrb, i_sys_bios_wdata, i_ext_bios_byte_off,
//  i_ext_bios_req, among others.
//
//  The output interface includes o_sys_bios_rdata, o_sys_bios_ready,
//  o_ext_bios_rdata, o_ext_bios_ready, o_flash_req,
//  o_bios_flash_controller_phy_addr, o_bios_flash_controller_phy_d, among
//  others.
//
//  On the rising edge of clk, the sequential logic updates shadow_mem and
//  shadow_read_r.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates ready_meta and ready_sync.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates state_r, clear_addr_r, req_addr_r, byte_idx_r, wait_count,
//  flash_word_r, result_word_r and req_is_sys_r.
//
//  Selection logic uses case decoding on state_r.
//
//  Continuous assignments include o_flash_req = state_r == B_WAIT_GRANT ||
//  state_r == B_READ_BYTE; o_sys_bios_ready = (state_r == B_IDLE &&
//  i_sys_bios_we) || (state_r == B_DONE && req_is_sys_r); o_ext_bios_ready =
//  state_r == B_DONE && !req_is_sys_r; o_sys_bios_rdata = result_word_r;
//  o_ext_bios_rdata = result_word_r.
//
//  Clocked updates include shadow_read_r <= shadow_mem[req_word_addr[16: 2]];
//  ready_meta <= i_bios_flash_controller_phy_ready; ready_sync <= ready_meta;
//  state_r <= B_CLEAR; state_r <= B_IDLE; clear_addr_r <= clear_addr_r +
//  15'd1.
// ============================================================================

module bios_flash_controller #(
    parameter int          P_ACCESS_CYCLES    = 8, // Number of clock cycles for access
    parameter logic [22: 0] P_BIOS_FLASH_BASE = 23'h7E_0000, // BIOS flash base
    parameter bit          P_SEPARATE_VGA_ROM = 1'b0, // Separate VGA ROM
    parameter logic [22: 0] P_VGA_FLASH_BASE = 23'h7D_0000 // VGA flash base
) (
    input  logic [16: 0] i_sys_bios_byte_off, // Sys BIOS byte offset
    input  logic         i_sys_bios_req, // Sys BIOS request
    output logic [31: 0] o_sys_bios_rdata, // Sys BIOS read data
    output logic         o_sys_bios_ready, // Indicates readiness for sys BIOS
    input  logic         i_sys_bios_we, // Sys BIOS write enable
    input  logic [ 3: 0] i_sys_bios_wstrb, // Sys BIOS write byte strobes
    input  logic [31: 0] i_sys_bios_wdata, // Sys BIOS write data
    input  logic [16: 0] i_ext_bios_byte_off, // External BIOS byte offset
    input  logic         i_ext_bios_req, // External BIOS request
    input  logic         i_ext_bios_we, // External BIOS write enable
    input  logic         i_ext_bios_rom, // External BIOS ROM
    input  logic [3: 0]  i_ext_bios_wstrb, // External BIOS write byte strobes
    input  logic [31: 0] i_ext_bios_wdata, // External BIOS write data
    output logic [31: 0] o_ext_bios_rdata, // External BIOS read data
    output logic         o_ext_bios_ready, // Indicates readiness for external BIOS

    output logic         o_flash_req, // Flash request
    input  logic         i_flash_grant, // Flash grant

    output logic [22: 0] o_bios_flash_controller_phy_addr, // Address
    output logic [ 7: 0] o_bios_flash_controller_phy_d, // Data
    output logic         o_bios_flash_controller_phy_d_oe, // Data output enable
    input  logic [ 7: 0] i_bios_flash_controller_phy_d, // Data
    input  logic         i_bios_flash_controller_phy_ready, // Indicates readiness for a transfer
    output logic         o_bios_flash_controller_phy_ce_n, // Ce (active-low)
    output logic         o_bios_flash_controller_phy_oe_n, // Output enable (active-low)
    output logic         o_bios_flash_controller_phy_we_n, // Write enable (active-low)
    output logic         o_bios_flash_controller_phy_rst_n, // Reset (active-low)
    output logic         o_bios_flash_controller_phy_wp_n, // Wp (active-low)

    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    localparam int unsigned LP_WORDS = 32768; // Words constant

    typedef enum logic [2: 0] {
        B_CLEAR, B_IDLE, B_LOOKUP, B_WAIT_GRANT, B_READ_BYTE, B_DONE
    } bios_state_t;

    (* ramstyle = "M9K" *)
    logic [35: 0] shadow_mem [0: LP_WORDS - 1];
    (* ramstyle = "M9K" *)
    logic [35: 0] vga_shadow_mem [0:(P_SEPARATE_VGA_ROM ? 16384 : 1)-1];
    logic [35: 0] shadow_read_r;
    wire logic [31: 0] shadow_word = {shadow_read_r[34: 27], shadow_read_r[25: 18],
                          shadow_read_r[16: 9], shadow_read_r[7: 0]};
    logic [14: 0] clear_addr_r;
    bios_state_t  state_r;
    logic [16: 0] req_addr_r;
    logic [ 1: 0] byte_idx_r;
    logic [31: 0] wait_count;
    logic [31: 0] flash_word_r;
    logic [31: 0] flash_word_next;
    logic [31: 0] result_word_r;
    logic         req_is_sys_r;
    logic         ready_meta;
    logic         ready_sync;
    wire logic         bios_read_req = i_sys_bios_req || i_ext_bios_req;
    wire logic [16: 0] req_word_addr = i_sys_bios_req ? {i_sys_bios_byte_off[16: 2], 2'b00} :
                                                        {i_ext_bios_byte_off[16: 2], 2'b00};

    // System ROM aliases its high and low windows. Optional VGA ROM has independent backing.
    always_comb begin
        flash_word_next = flash_word_r;
        if (shadow_read_r[9 * byte_idx_r + 8])
            flash_word_next[8 * byte_idx_r +: 8] = shadow_read_r[9 * byte_idx_r +: 8];
        else
            flash_word_next[8 * byte_idx_r +: 8] = i_bios_flash_controller_phy_d;
    end

    assign o_flash_req = state_r == B_WAIT_GRANT || state_r == B_READ_BYTE;
    assign o_sys_bios_ready = (state_r == B_IDLE && i_sys_bios_we) ||
                              (state_r == B_DONE && req_is_sys_r);
    assign o_ext_bios_ready = (P_SEPARATE_VGA_ROM && state_r == B_IDLE && i_ext_bios_we) ||
                              (state_r == B_DONE && !req_is_sys_r);
    assign o_sys_bios_rdata = result_word_r;
    assign o_ext_bios_rdata = result_word_r;

    assign o_bios_flash_controller_phy_addr = (P_SEPARATE_VGA_ROM && !req_is_sys_r ?
                                              P_VGA_FLASH_BASE : P_BIOS_FLASH_BASE) +
                                              {6'd0, req_addr_r} + 23'(byte_idx_r);
    assign o_bios_flash_controller_phy_d = 8'h00;
    assign o_bios_flash_controller_phy_d_oe = 1'b0;
    assign o_bios_flash_controller_phy_ce_n = state_r != B_READ_BYTE;
    assign o_bios_flash_controller_phy_oe_n = state_r != B_READ_BYTE;
    assign o_bios_flash_controller_phy_we_n = 1'b1;
    assign o_bios_flash_controller_phy_rst_n = rst_n;
    assign o_bios_flash_controller_phy_wp_n = 1'b1;

    // Each byte has a valid bit. Clear the RAM sequentially for block RAM inference.
    always_ff @(posedge clk) begin : ff_shadow_ram
        if (state_r == B_CLEAR) begin
            shadow_mem[clear_addr_r] <= 36'd0;
            if (P_SEPARATE_VGA_ROM && !clear_addr_r[14])
                vga_shadow_mem[clear_addr_r[13:0]] <= 36'd0;
        end
        else if (state_r == B_IDLE && i_sys_bios_we) begin
            for (int lane = 0; lane < 4; lane++) begin
                if (i_sys_bios_wstrb[lane])
                    shadow_mem[i_sys_bios_byte_off[16: 2]][9 * lane +: 9] <=
                        {1'b1, i_sys_bios_wdata[8 * lane +: 8]};
            end
        end else if (P_SEPARATE_VGA_ROM && state_r == B_IDLE && i_ext_bios_we) begin
            if (!i_ext_bios_byte_off[16])
                for (int lane = 0; lane < 4; lane++)
                    if (i_ext_bios_wstrb[lane])
                        vga_shadow_mem[i_ext_bios_byte_off[15:2]][9 * lane +: 9] <=
                            {1'b1, i_ext_bios_wdata[8 * lane +: 8]};
        end else if (state_r == B_IDLE && bios_read_req) begin
            if (P_SEPARATE_VGA_ROM && !i_sys_bios_req)
                shadow_read_r <= i_ext_bios_rom    ? 36'h0         :
                                 req_word_addr[16] ? 36'hFFFFFFFFF :
                                                     vga_shadow_mem[req_word_addr[15:2]];
            else
                shadow_read_r <= shadow_mem[req_word_addr[16:2]];
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin : ff_ready_sync
        if (!rst_n) begin
            ready_meta <= 1'b0;
            ready_sync <= 1'b0;
        end else begin
            ready_meta <= i_bios_flash_controller_phy_ready;
            ready_sync <= ready_meta;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin : ff_bios_flash
        if (!rst_n) begin
            state_r       <= B_CLEAR;
            clear_addr_r  <= 15'd0;
            req_addr_r    <= 17'd0;
            byte_idx_r    <= 2'd0;
            wait_count    <= 32'd0;
            flash_word_r  <= 32'd0;
            result_word_r <= 32'd0;
            req_is_sys_r  <= 1'b0;
        end else begin
            case (state_r)
                B_CLEAR: begin
                    if (clear_addr_r == 15'(LP_WORDS - 1))
                        state_r <= B_IDLE;
                    else
                        clear_addr_r <= clear_addr_r + 15'd1;
                end
                B_IDLE: begin
                    if (bios_read_req && !i_sys_bios_we && !(P_SEPARATE_VGA_ROM && i_ext_bios_we)) begin
                        req_addr_r   <= req_word_addr;
                        req_is_sys_r <= i_sys_bios_req;
                        state_r      <= B_LOOKUP;
                    end
                end
                B_LOOKUP: begin
                    if (shadow_read_r[35] && shadow_read_r[26] &&
                        shadow_read_r[17] && shadow_read_r[8]) begin
                        result_word_r <= shadow_word;
                        state_r       <= B_DONE;
                    end else
                        state_r <= B_WAIT_GRANT;
                end
                B_WAIT_GRANT: begin
                    if (i_flash_grant) begin
                        byte_idx_r <= 2'd0;
                        wait_count <= 32'(P_ACCESS_CYCLES - 1);
                        state_r    <= B_READ_BYTE;
                    end
                end
                B_READ_BYTE: begin
                    if (i_flash_grant && wait_count == 32'd0 && ready_sync) begin
                        flash_word_r <= flash_word_next;
                        if (byte_idx_r == 2'd3) begin
                            result_word_r <= flash_word_next;
                            state_r       <= B_DONE;
                        end else begin
                            byte_idx_r <= byte_idx_r + 2'd1;
                            wait_count <= 32'(P_ACCESS_CYCLES - 1);
                        end
                    end else if (wait_count != 32'd0)
                        wait_count <= wait_count - 32'd1;
                end
                B_DONE : state_r <= B_IDLE;
                default: state_r <= B_CLEAR;
            endcase
        end
    end
endmodule
