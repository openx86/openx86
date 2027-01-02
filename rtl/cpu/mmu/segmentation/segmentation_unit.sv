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
//  File       : segmentation_unit.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Segmentation check unit that validates segment limits and access rights and
//  reports differentiated segment faults.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_protected_mode, i_virtual_8086_mode,
//  i_segment_selector, i_segment_descriptor, i_segment_index,
//  i_current_privilege_level, i_effective_address, among others.
//
//  The output interface includes o_linear_address, o_segment_not_present,
//  o_stack_segment_fault and o_segment_fault.
//
//  Continuous assignments include o_segment_not_present =
//  exception_not_present; o_stack_segment_fault = fault_limit_ss |
//  fault_access_ss; o_segment_fault = fault_limit_gp | fault_access_gp;
//  o_linear_address = effective_base + i_effective_address; segment_descriptor
//  = i_segment_descriptor[i_segment_index].
//
//  The module instantiates segment_descriptor_decode
//  (u_segment_descriptor_decode).
// ============================================================================

module segmentation_unit #(
    parameter bit P_READ_FROM_FETCH = 1'b0 // Read from fetch
) (
    // =========================
    // segmentation context inputs (selector + descriptor + offset)
    // =========================
    input  logic               i_protected_mode, // Protected mode
    input  logic               i_virtual_8086_mode, // Virtual 8086 mode
    input  logic [5: 0][15: 0] i_segment_selector, // Segment selector
    input  logic [5: 0][63: 0] i_segment_descriptor, // Segment descriptor
    input  logic [2: 0]        i_segment_index, // Segment index
    input  logic [1: 0]        i_current_privilege_level, // Current privilege level
    input  logic [31: 0]       i_effective_address, // Effective address
    input  logic               i_write_enable, // Enables write
    // =========================
    // segmentation outputs (linear address or fault)
    // =========================
    output logic [31: 0]       o_linear_address, // Linear address
    output logic               o_segment_not_present, // Segment not present
    output logic               o_stack_segment_fault, // Stack segment fault
    output logic               o_segment_fault, // Segment fault
    // =========================
    // clock and reset
    // =========================
    input  logic               clk, // Module clock
    input  logic               rst_n // Active-low reset
);

    // ============================================================
    // current segment descriptor (selected by index)
    // ============================================================
    logic  [63: 0] segment_descriptor;
    wire logic  [15: 0] current_selector = i_segment_selector[i_segment_index];
    wire logic  [ 1: 0] selector_rpl = current_selector[1: 0];
    wire logic  [ 1: 0] effective_privilege = (i_current_privilege_level > selector_rpl) ?
                                     i_current_privilege_level : selector_rpl;

    // ============================================================
    // decoded descriptor fields
    // ============================================================
    logic [31: 0] base;
    logic [19: 0] limit;
    logic        data_or_code_present;
    logic [ 1: 0] data_or_code_privilege_level;
    logic        available_field;
    logic        segment_type;
    logic        data_or_code_granularity;
    logic        data_or_code_default_operation_size;
    logic        data_or_code_executable;
    logic        data_expansion_direction;
    logic        data_writable;
    logic        code_conforming;
    logic        code_readable;
    logic        data_or_code_accessed;

    // ============================================================
    // segment descriptor decode
    // ============================================================
    wire segment_descriptor_pkg::segment_descriptor_t u_segment_descriptor_decode_fields =
        segment_descriptor_pkg::decode_segment_descriptor(segment_descriptor);
    assign base = u_segment_descriptor_decode_fields.base;
    assign limit = u_segment_descriptor_decode_fields.limit;
    assign data_or_code_present = u_segment_descriptor_decode_fields.present;
    assign data_or_code_privilege_level = u_segment_descriptor_decode_fields.privilege_level;
    assign available_field = u_segment_descriptor_decode_fields.available_field;
    assign segment_type = u_segment_descriptor_decode_fields.segment_type;
    assign data_or_code_granularity = u_segment_descriptor_decode_fields.granularity;
    assign data_or_code_default_operation_size = u_segment_descriptor_decode_fields.default_operation_size;
    assign data_or_code_executable = u_segment_descriptor_decode_fields.executable;
    assign data_expansion_direction = u_segment_descriptor_decode_fields.direction_conforming;
    assign data_writable = u_segment_descriptor_decode_fields.writable_readable;
    assign code_conforming = u_segment_descriptor_decode_fields.direction_conforming;
    assign code_readable = u_segment_descriptor_decode_fields.writable_readable;
    assign data_or_code_accessed = u_segment_descriptor_decode_fields.accessed;

    // ============================================================
    // segment type detection
    // ============================================================
    wire logic is_index_CS = (i_segment_index == 3'b001);
    wire logic is_index_SS = (i_segment_index == 3'b010);
    wire logic is_data_segment = segment_type & ~data_or_code_executable;
    wire logic is_read = ~i_write_enable;
    wire logic is_write = i_write_enable;

    // ============================================================
    // granularity detection
    // ============================================================
    wire logic is_granularity_byte = ~data_or_code_granularity;
    wire logic is_granularity_page = data_or_code_granularity;

    // Limit check: offset versus limit at byte/page granularity (including expand-down data segments)
    logic exception_limit;
    wire logic [31: 0] limit_page_scaled = {limit, 12'hFFF};
    wire logic [31: 0] expand_down_max = is_data_segment & data_expansion_direction &
                                    data_or_code_default_operation_size ?
                                    32'hFFFF_FFFF : 32'h0000_FFFF;

    // Privilege check: CPL/RPL versus DPL
    logic exception_rpl_cpl;
    wire logic exception_ss_privilege = i_protected_mode & is_index_SS &
                                      (i_current_privilege_level != data_or_code_privilege_level);

    wire logic exception_read = is_read & ~P_READ_FROM_FETCH &
                                      data_or_code_executable & ~code_readable;
    wire logic exception_write = (is_write & is_index_CS) |
                                      (is_write & is_data_segment & ~data_writable);

    wire logic exception_not_present = i_protected_mode & ~data_or_code_present;
    wire logic fault_limit_ss = i_protected_mode & is_index_SS & exception_limit;
    wire logic fault_limit_gp = i_protected_mode & ~is_index_SS & exception_limit;
    wire logic fault_access_ss = i_protected_mode & is_index_SS &
                                      (exception_ss_privilege | exception_read | exception_write);
    wire logic fault_access_gp = i_protected_mode & ~is_index_SS &
                                      (exception_rpl_cpl | exception_read | exception_write);

    assign segment_descriptor      = i_segment_descriptor[i_segment_index];
    wire logic [31: 0] limit_ext = {12'h0, limit};
    // G=1: limit is in 4KB units; scale and fill low 12 bits (Intel SDM)
    // Expand-down data segments: valid offsets are limit+1 .. 64K-1/4G-1.
    wire logic         expand_down_fault = is_data_segment & data_expansion_direction &
                                    ((i_effective_address <= (is_granularity_page ?
                                                               limit_page_scaled : limit_ext)) |
                                     (i_effective_address > expand_down_max));
    assign exception_limit        = expand_down_fault |
                                    (~(is_data_segment & data_expansion_direction) &
                                     ((is_granularity_byte & (i_effective_address > limit_ext)) |
                                      (is_granularity_page & (i_effective_address > limit_page_scaled))));
    assign exception_rpl_cpl        = i_protected_mode & ~exception_not_present & (
                                      (data_or_code_executable & ~code_conforming &
                                       (i_current_privilege_level < data_or_code_privilege_level)) |
                                      (is_data_segment &
                                       (effective_privilege > data_or_code_privilege_level))
                                      );
    // Only code segments require the readable bit for data reads; data segments
    // are always readable (R/W bit only controls write access).


    assign o_segment_not_present    = exception_not_present;
    assign o_stack_segment_fault    = fault_limit_ss | fault_access_ss;
    assign o_segment_fault          = fault_limit_gp | fault_access_gp;

    // Linear address = segment base + offset.
    // Real/V86 mode: base = selector << 4. Real mode with PE set uses the hidden descriptor base -
    // all real-mode segment-load paths (MOV/POP/FAR JMP/CALL/RET/IRET/LxS) maintain it as
    // sel<<4, and the transition after clearing PE depends on the hidden base remaining continuous (x86 architectural behavior).
    // Protected mode: base from descriptor cache/decode.
    wire logic [31: 0] effective_base = (i_protected_mode & ~i_virtual_8086_mode) ?
                              base : {12'h0, current_selector, 4'h0};
    assign o_linear_address = effective_base + i_effective_address;

endmodule
