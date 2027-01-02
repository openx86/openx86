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
//  File       : vga_plane_datapath.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  VGA planar read and write data operations.
// ----------------------------------------------------------------------------
//  Description:
//  Four byte lanes represent planes zero through three. A completed legacy
//  read captures the plane latches. Read mode one compares selected planes.
//  Write modes apply rotation, set/reset, logical operations and the bit mask
//  to the latched data. Chain four passes the CPU byte directly and selects
//  one plane. The address decoder supplies the plane selection and write
//  mask.
// ============================================================================
module vga_plane_datapath (
    input  logic          i_read_latch, // Read latch
    input  logic [31: 0]  i_plane_data, // Plane data
    input  logic          i_chain4, // Chain4
    input  logic [ 1: 0]  i_plane_select, // Plane select
    input  logic          i_read_mode, // Read mode
    input  logic [ 1: 0]  i_write_mode, // Write mode
    input  logic [ 3: 0]  i_plane_mask, // Plane mask
    input  logic [ 3: 0]  i_set_reset, // Set reset
    input  logic [ 3: 0]  i_set_enable, // Enables set
    input  logic [ 3: 0]  i_color_compare, // Color compare
    input  logic [ 3: 0]  i_color_care, // Color care
    input  logic [ 2: 0]  i_rotate, // Rotate
    input  logic [ 1: 0]  i_logic_op, // Logic operation
    input  logic [ 7: 0]  i_bit_mask, // Bit mask
    input  logic [ 7: 0]  i_wdata, // Write data
    output logic [ 7: 0]  o_rdata, // Read data
    output logic [31: 0]  o_wdata, // Write data
    output logic [ 3: 0]  o_write_planes, // Write planes
    input  logic          clk, // Module clock
    input  logic          rst_n // Active-low reset
);

    logic [31: 0] latch_data;
    logic [ 7: 0] mismatch;
    logic [ 7: 0] rotated;
    wire logic [ 3: 0] direct_mask = 4'b0001 << i_plane_select;

    assign rotated = (i_wdata >> i_rotate) |
                     (i_wdata << (4'd8 - {1'b0, i_rotate}));
    assign o_write_planes = i_plane_mask & (i_chain4 ? direct_mask : 4'hF);

    function automatic logic [7: 0] f_write_plane (
        input logic [7: 0] latch_byte,
        input logic [7: 0] rotated_byte,
        input logic [7: 0] cpu_byte,
        input logic       set_bit,
        input logic       set_enable,
        input logic [1: 0] mode,
        input logic [1: 0] op,
        input logic [7: 0] mask
    );
        logic [7: 0] source_byte;
        logic [7: 0] effective_mask;
        logic [7: 0] result_byte;
        begin
            source_byte = 8'h00;
            effective_mask = mask;
            unique case (mode)
                2'd0: source_byte = set_enable ? {8{set_bit}} : rotated_byte;
                2'd1: source_byte = latch_byte;
                2'd2: source_byte = {8{cpu_byte[0]}};
                2'd3: begin
                    source_byte = {8{set_bit}};
                    effective_mask = mask & rotated_byte;
                end
                default: source_byte = 8'h00;
            endcase
            if (mode == 2'd1) begin
                result_byte = latch_byte;
            end else begin
                unique case (op)
                    2'd0   : result_byte = source_byte;
                    2'd1   : result_byte = source_byte & latch_byte;
                    2'd2   : result_byte = source_byte | latch_byte;
                    2'd3   : result_byte = source_byte ^ latch_byte;
                    default: result_byte = source_byte;
                endcase
                result_byte = (result_byte & effective_mask) |
                              (latch_byte & ~effective_mask);
            end
            f_write_plane = result_byte;
        end
    endfunction

    for (genvar plane = 0; plane < 4; plane++) begin : g_plane
        logic [7: 0] plane_cpu;
        assign plane_cpu = (i_write_mode == 2'd2) ? {8{i_wdata[plane]}} : i_wdata;
        assign o_wdata[plane * 8 +: 8] = i_chain4 ? i_wdata :
            f_write_plane(latch_data[plane * 8 +: 8], rotated, plane_cpu,
                          i_set_reset[plane], i_set_enable[plane],
                          i_write_mode, i_logic_op, i_bit_mask);
    end

    always_comb begin
        mismatch = 8'h00;
        for (int plane = 0; plane < 4; plane++) begin
            mismatch |= (i_plane_data[plane * 8 +: 8] ^ {8{i_color_compare[plane]}}) &
                        {8{i_color_care[plane]}};
        end
        o_rdata = i_read_mode && !i_chain4 ? ~mismatch :
                                             i_plane_data[int'(i_plane_select) * 8 +: 8];
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            latch_data <= 32'h0000_0000;
        else if (i_read_latch && !i_chain4)
            latch_data <= i_plane_data;
    end
endmodule
