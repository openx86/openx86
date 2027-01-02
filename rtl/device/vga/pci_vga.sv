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
//  File       : pci_vga.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI VGA register and video memory interface.
// ----------------------------------------------------------------------------
//  Description:
//  Routes PCI configuration, legacy VGA and DISPI I/O to register banks.
//  Legacy byte accesses use VGA plane logic and a shared external VRAM
//  transaction port. LFB and banked accesses use the same byte layout. VRAM
//  clear owns the port until complete. Requests remain stable until ready.
//  Scanout must share the backing store through an external arbiter.
// ============================================================================

module pci_vga #(
    parameter int P_VRAM_BYTES = 4 * 1024 * 1024, // Video memory bytes
    parameter logic [15: 0] P_VENDOR_ID = 16'h1234, // Vendor id
    parameter logic [15: 0] P_DEVICE_ID = 16'h1111 // Device id
) (
    input  logic          i_cfg_select, // Configuration select
    input  logic          i_cfg_write, // Configuration write
    input  logic [5: 0]   i_cfg_reg, // Configuration register
    input  logic [3: 0]   i_cfg_be, // Configuration byte enable
    input  logic [31: 0]  i_cfg_wdata, // Configuration write data
    output logic [31: 0]  o_cfg_rdata, // Configuration read data
    input  logic          i_io_valid, // Indicates a valid I/O transfer
    input  logic          i_io_write, // I/O write
    input  logic [15: 0]  i_io_addr, // I/O address
    input  logic [1: 0]   i_io_be, // I/O byte enable
    input  logic [15: 0]  i_io_wdata, // I/O write data
    output logic          o_io_ready, // Indicates readiness for I/O
    output logic [15: 0]  o_io_rdata, // I/O read data
    output logic          o_legacy_write, // Legacy write
    output logic [15: 0]  o_legacy_addr, // Legacy address
    output logic [7: 0]   o_legacy_wdata, // Legacy write data
    input  logic          i_mem_valid, // Indicates a valid memory transfer
    input  logic          i_mem_write, // Memory write
    input  logic [31: 0]  i_mem_addr, // Memory address
    input  logic [7: 0]   i_mem_wdata, // Memory write data
    output logic          o_mem_ready, // Indicates readiness for memory
    output logic [7: 0]   o_mem_rdata, // Memory read data
    output logic          o_vram_valid, // Indicates a valid video memory transfer
    output logic          o_vram_write, // Video memory write
    output logic [31: 0]  o_vram_addr, // Video memory address
    output logic [31: 0]  o_vram_wdata, // Video memory write data
    output logic [3: 0]   o_vram_be, // Video memory byte enable
    input  logic          i_vram_ready, // Indicates readiness for video memory
    input  logic [31: 0]  i_vram_rdata, // Video memory read data
    input  logic          i_hblank, // Hblank
    input  logic          i_vretrace, // Vretrace
    input  logic [7: 0]   i_palette_index, // Palette index
    output logic [17: 0]  o_palette_rgb, // Palette RGB
    output logic          o_vbe_enabled, // Vbe enabled
    output logic [31: 0]  o_lfb_base, // Lfb base
    output logic [31: 0]  o_rom_base, // ROM base
    output logic          o_rom_enable, // Enables ROM
    output logic [15: 0]  o_bank, // Bank
    output logic [2: 0]   o_command, // Command
    output logic [15: 0]  o_xres, // Xres
    output logic [15: 0]  o_yres, // Yres
    output logic [15: 0]  o_bpp, // Bits per pixel
    output logic [15: 0]  o_x_offset, // X offset
    output logic [15: 0]  o_y_offset, // Y offset
    output logic [17: 0]  o_pitch, // Pitch
    input  logic          i_palette_clk, // Palette clock
    input  logic          clk, // Module clock
    input  logic          rst_n // Active-low reset
);
    localparam logic [31: 0] LP_LFB_MASK = ~(32'(P_VRAM_BYTES) - 32'd1) & 32'hFFFF_FFF0; // Lfb mask constant
    typedef enum logic [1: 0] {
        IO_IDLE,
        IO_LOW,
        IO_HIGH,
        IO_RESPONSE
    } io_state_t;
    typedef enum logic [1: 0] {
        MEM_IDLE,
        MEM_REQUEST,
        MEM_RESPONSE
    } mem_state_t;

    io_state_t io_state;
    mem_state_t mem_state;
    logic [2: 0] command;
    logic [191: 0] bars;
    logic [5: 0] bar_hit;
    logic [39: 0] seq;
    logic [71: 0] gc;
    logic [7: 0] dac_mask;
    logic legacy_ready;
    logic [7: 0] legacy_rdata;
    wire logic legacy_valid = (io_state == IO_LOW || io_state == IO_HIGH);
    wire logic [15: 0] legacy_addr = i_io_addr + (io_state == IO_HIGH ? 16'd1 : 16'd0);
    wire logic [7: 0] legacy_wdata = io_state == IO_HIGH ? i_io_wdata[15: 8] : i_io_wdata[7: 0];
    wire logic vbe_select = command[0] && (i_io_addr == 16'h01CE || i_io_addr == 16'h01CF);
    logic vbe_ready;
    logic [15: 0] vbe_rdata;
    logic clear_request;
    logic clear_done;
    wire logic clear_active = clear_request && mem_state != MEM_REQUEST;
    logic [15: 0] bank;
    logic [31: 0] clear_addr;
    logic io_high_pending;
    logic [15: 0] io_result;
    logic legacy_window;
    logic [16: 0] legacy_offset;
    wire logic chain4 = seq[35];
    wire logic odd_even = !seq[34] && gc[44] && !chain4;
    wire logic [1: 0] plane_select = chain4 ? legacy_offset[1: 0] :
                          odd_even ? {gc[33], legacy_offset[0]} : gc[33: 32];
    wire logic [3: 0] plane_mask = odd_even ? (seq[19: 16] & (legacy_offset[0] ? 4'b1010 : 4'b0101)) :
                                              seq[19: 16];
    logic [31: 0] request_addr;
    logic [31: 0] request_data;
    logic [3: 0] request_be;
    logic request_write;
    logic request_planar;
    logic [7: 0] request_wdata;
    logic [31: 0] read_data;
    logic [7: 0] plane_rdata;
    logic [31: 0] plane_wdata;
    logic [3: 0] write_planes;
    wire logic [31: 0] memory_offset = bar_hit[0]    ? i_mem_addr - bars[31: 0]                            :
                                       o_vbe_enabled ? {bank, 16'h0000} + {16'h0000, legacy_offset[15: 0]} :
                                       chain4        ? {15'h0000, legacy_offset[16: 2], 2'b00}             :
                                       odd_even      ? {14'h0000, legacy_offset[16: 1], 2'b00}             :
                                                       {13'h0000, legacy_offset, 2'b00};
    wire logic mem_selected = command[1] && (bar_hit[0] ||
                          ((o_vbe_enabled ? (i_mem_addr >= 32'h000A_0000 && i_mem_addr < 32'h000B_0000 &&
                             bank < 16'((P_VRAM_BYTES + 65535) >> 16)) : legacy_window)));
    wire logic mem_planar = !o_vbe_enabled && legacy_window;
    logic [1: 0] mem_lane;

    pci_config_function #(
        .P_COMMAND_RESET (3'b011),
        .P_VENDOR_ID    (P_VENDOR_ID),
        .P_DEVICE_ID    (P_DEVICE_ID),
        .P_CLASS_CODE   (24'h030000),
        .P_BAR_MASKS    ({160'h0, LP_LFB_MASK}),
        .P_BAR_PREFETCH (6'b000001),
        .P_ROM_MASK     (32'hFFFF_0000)
    ) u_config (
        .i_select         (i_cfg_select),
        .i_write          (i_cfg_write),
        .i_reg            (i_cfg_reg),
        .i_be             (i_cfg_be),
        .i_wdata          (i_cfg_wdata),
        .i_status_set     (16'h0000),
        .i_interrupt      (1'b0),
        .o_rdata          (o_cfg_rdata),
        .o_command        (command),
        .o_bar_base       (bars),
        .o_rom_base       (o_rom_base),
        .o_rom_enable     (o_rom_enable),
        .o_interrupt_line (),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    pci_bar_decoder #(
        .P_BAR_MASKS ({160'h0, LP_LFB_MASK})
    ) u_bar_decode (
        .i_valid      (i_mem_valid),
        .i_io         (1'b0),
        .i_addr       (i_mem_addr),
        .i_command    (command),
        .i_bar_base   (bars),
        .i_rom_base   (32'h0000_0000),
        .i_rom_enable (1'b0),
        .o_bar_hit    (bar_hit),
        .o_rom_hit    ()
    );

    assign o_lfb_base = bars[31: 0];
    assign o_bank = bank;
    assign o_command = command;
    assign o_legacy_write = legacy_valid && legacy_ready && i_io_write;
    assign o_legacy_addr = legacy_addr;
    assign o_legacy_wdata = legacy_wdata;

    vga_legacy_regs u_legacy (
        .i_valid          (legacy_valid),
        .i_write          (i_io_write),
        .i_addr           (legacy_addr),
        .i_wdata          (legacy_wdata),
        .i_hblank         (i_hblank),
        .i_vretrace       (i_vretrace),
        .i_palette_index  (i_palette_index & dac_mask),
        .o_ready          (legacy_ready),
        .o_rdata          (legacy_rdata),
        .o_seq            (seq),
        .o_gc             (gc),
        .o_crtc           (),
        .o_attr           (),
        .o_misc           (),
        .o_dac_mask       (dac_mask),
        .o_palette_rgb    (o_palette_rgb),
        .o_display_enable (),
        .i_palette_clk    (i_palette_clk),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    vga_vbe_dispi #(
        .P_VRAM_BYTES (P_VRAM_BYTES)
    ) u_vbe (
        .i_valid         (i_io_valid && vbe_select),
        .i_write         (i_io_write),
        .i_addr          (i_io_addr),
        .i_be            (i_io_be),
        .i_wdata         (i_io_wdata),
        .i_clear_done    (clear_done),
        .o_ready         (vbe_ready),
        .o_rdata         (vbe_rdata),
        .o_clear_request (clear_request),
        .o_enabled       (o_vbe_enabled),
        .o_lfb_enable    (),
        .o_xres          (o_xres),
        .o_yres          (o_yres),
        .o_bpp           (o_bpp),
        .o_bank          (bank),
        .o_x_offset      (o_x_offset),
        .o_y_offset      (o_y_offset),
        .o_pitch         (o_pitch),
        .clk             (clk),
        .rst_n           (rst_n)
    );

    wire logic cond_i_io_valid_and = i_io_valid && vbe_select;
    wire logic cond_io_state_eq = io_state == IO_RESPONSE;
    wire logic cond_i_io_valid_and_2 = i_io_valid && !command[0];

    always_comb begin
        o_io_ready = 1'b0;
        o_io_rdata = 16'hFFFF;
        if (cond_i_io_valid_and) begin
            o_io_ready = vbe_ready;
            o_io_rdata = vbe_rdata;
        end else if (cond_io_state_eq) begin
            o_io_ready = 1'b1;
            o_io_rdata = io_result;
        end else if (cond_i_io_valid_and_2) begin
            o_io_ready = 1'b1;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            io_state <= IO_IDLE;
            io_high_pending <= 1'b0;
            io_result <= 16'hFFFF;
        end else begin
            unique case (io_state)
                IO_IDLE: if (i_io_valid && command[0] && !vbe_select) begin
                    io_high_pending <= i_io_be[1];
                    io_result <= 16'hFFFF;
                    if (i_io_be[0])
                        io_state <= IO_LOW;
                    else if (i_io_be[1])
                        io_state <= IO_HIGH;
                    else
                        io_state <= IO_RESPONSE;
                end
                IO_LOW: if (legacy_ready) begin
                    io_result[7: 0] <= legacy_rdata;
                    if (io_high_pending)
                        io_state <= IO_HIGH;
                    else
                        io_state <= IO_RESPONSE;
                end
                IO_HIGH: if (legacy_ready) begin
                    io_result[15: 8] <= legacy_rdata;
                    io_state <= IO_RESPONSE;
                end
                IO_RESPONSE: io_state <= IO_IDLE;
                default    : io_state <= IO_IDLE;
            endcase
        end
    end

    always_comb begin
        legacy_window = 1'b0;
        legacy_offset = 17'h00000;
        unique case (gc[51: 50])
            2'b00: begin
                legacy_window = i_mem_addr >= 32'h000A_0000 && i_mem_addr < 32'h000C_0000;
                legacy_offset = 17'(i_mem_addr - 32'h000A_0000);
            end
            2'b01: begin
                legacy_window = i_mem_addr >= 32'h000A_0000 && i_mem_addr < 32'h000B_0000;
                legacy_offset = 17'(i_mem_addr - 32'h000A_0000);
            end
            2'b10: begin
                legacy_window = i_mem_addr >= 32'h000B_0000 && i_mem_addr < 32'h000B_8000;
                legacy_offset = 17'(i_mem_addr - 32'h000B_0000);
            end
            default: begin
                legacy_window = i_mem_addr >= 32'h000B_8000 && i_mem_addr < 32'h000C_0000;
                legacy_offset = 17'(i_mem_addr - 32'h000B_8000);
            end
        endcase
    end


    vga_plane_datapath u_plane (
        .i_read_latch    (mem_state == MEM_RESPONSE && request_planar && !request_write),
        .i_plane_data    (read_data),
        .i_chain4        (chain4),
        .i_plane_select  (plane_select),
        .i_read_mode     (gc[43]),
        .i_write_mode    (gc[41: 40]),
        .i_plane_mask    (plane_mask),
        .i_set_reset     (gc[3: 0]),
        .i_set_enable    (gc[11: 8]),
        .i_color_compare (gc[19: 16]),
        .i_color_care    (gc[59: 56]),
        .i_rotate        (gc[26: 24]),
        .i_logic_op      (gc[28: 27]),
        .i_bit_mask      (gc[71: 64]),
        .i_wdata         (request_wdata),
        .o_rdata         (plane_rdata),
        .o_wdata         (plane_wdata),
        .o_write_planes  (write_planes),
        .clk             (clk),
        .rst_n           (rst_n)
    );

    assign o_vram_valid = clear_active || mem_state == MEM_REQUEST;
    assign o_vram_write = clear_active || request_write;
    assign o_vram_addr = clear_active ? clear_addr : request_addr;
    assign o_vram_wdata = clear_active ? 32'h0000_0000 :
                          request_planar ? plane_wdata : request_data;
    assign o_vram_be = clear_active ? 4'hF : request_planar ? write_planes : request_be;
    assign clear_done = clear_active && i_vram_ready && clear_addr == 32'(P_VRAM_BYTES - 4);
    assign o_mem_ready = i_mem_valid && (mem_state == MEM_RESPONSE || (mem_state == MEM_IDLE && !mem_selected));
    assign o_mem_rdata = mem_state == MEM_RESPONSE ?
                         (request_planar ? plane_rdata : read_data[int'(mem_lane) * 8 +: 8]) : 8'hFF;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_state <= MEM_IDLE;
            clear_addr <= 32'h0000_0000;
            request_addr <= 32'h0000_0000;
            request_data <= 32'h0000_0000;
            request_be <= 4'h0;
            request_write <= 1'b0;
            request_planar <= 1'b0;
            request_wdata <= 8'h00;
            read_data <= 32'h0000_0000;
            mem_lane <= 2'b00;
        end else begin
            if (!clear_request || clear_done)
                clear_addr <= 32'h0000_0000;
            else if (clear_active && i_vram_ready)
                clear_addr <= clear_addr + 32'd4;
            unique case (mem_state)
                MEM_IDLE: if (i_mem_valid && mem_selected && !clear_request) begin
                    request_addr <= {memory_offset[31: 2], 2'b00};
                    request_write <= i_mem_write;
                    request_planar <= mem_planar;
                    request_wdata <= i_mem_wdata;
                    mem_lane <= memory_offset[1: 0];
                    if (mem_planar) begin
                        request_data <= plane_wdata;
                        request_be <= write_planes;
                    end else begin
                        request_data <= {4{i_mem_wdata}};
                        request_be <= 4'b0001 << memory_offset[1: 0];
                    end
                    mem_state <= MEM_REQUEST;
                end
                MEM_REQUEST: if (i_vram_ready) begin
                    read_data <= i_vram_rdata;
                    mem_state <= MEM_RESPONSE;
                end
                MEM_RESPONSE: mem_state <= MEM_IDLE;
                default     : mem_state <= MEM_IDLE;
            endcase
        end
    end
endmodule
