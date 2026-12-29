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
    parameter bit P_READ_FROM_FETCH = 1'b0
) (
    // =========================
    // segmentation context inputs (selector + descriptor + offset)
    // =========================
    input  logic               i_protected_mode,
    input  logic               i_virtual_8086_mode,
    input  logic [5: 0][15: 0] i_segment_selector,
    input  logic [5: 0][63: 0] i_segment_descriptor,
    input  logic [2: 0]        i_segment_index,
    input  logic [1: 0]        i_current_privilege_level,
    input  logic [31: 0]       i_effective_address,
    input  logic               i_write_enable,
    // =========================
    // segmentation outputs (linear address or fault)
    // =========================
    output logic [31: 0]       o_linear_address,
    output logic               o_segment_not_present,
    output logic               o_stack_segment_fault,
    output logic               o_segment_fault,
    // =========================
    // clock and reset
    // =========================
    input  logic               clk,
    input  logic               rst_n
);

    // ============================================================
    // current segment descriptor (selected by index)
    // ============================================================
    logic  [63: 0] segment_descriptor;
    logic  [15: 0] current_selector;
    logic  [ 1: 0] selector_rpl;
    logic  [ 1: 0] effective_privilege;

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
    segment_descriptor_decode u_segment_descriptor_decode (
        .o_base                                (base),
        .o_limit                               (limit),
        .o_data_or_code_present                (data_or_code_present),
        .o_data_or_code_privilege_level        (data_or_code_privilege_level),
        .o_available_field                     (available_field),
        .o_segment_type                        (segment_type),
        .o_data_or_code_granularity            (data_or_code_granularity),
        .o_data_or_code_default_operation_size (data_or_code_default_operation_size),
        .o_data_or_code_executable             (data_or_code_executable),
        .o_data_expansion_direction            (data_expansion_direction),
        .o_data_writable                       (data_writable),
        .o_code_conforming                     (code_conforming),
        .o_code_readable                       (code_readable),
        .o_data_or_code_accessed               (data_or_code_accessed),
        .i_descriptor                          (segment_descriptor)
    );

    // ============================================================
    // segment type detection
    // ============================================================
    logic is_index_CS;
    logic is_index_SS;
    logic is_data_segment;
    logic is_read;
    logic is_write;

    // ============================================================
    // granularity detection
    // ============================================================
    logic is_granularity_byte;
    logic is_granularity_page;

    // Limit check: offset versus limit at byte/page granularity (including expand-down data segments)
    logic exception_limit;
    logic [31: 0] limit_page_scaled;
    logic [31: 0] expand_down_max;
    logic         expand_down_fault;

    // Privilege check: CPL/RPL versus DPL
    logic exception_rpl_cpl;
    logic exception_ss_privilege;

    logic exception_read;
    logic exception_write;

    logic exception_not_present;
    logic fault_limit_ss;
    logic fault_limit_gp;
    logic fault_access_ss;
    logic fault_access_gp;

    assign segment_descriptor      = i_segment_descriptor[i_segment_index];
    assign current_selector        = i_segment_selector[i_segment_index];
    assign selector_rpl            = current_selector[1: 0];
    assign effective_privilege     = (i_current_privilege_level > selector_rpl) ?
                                     i_current_privilege_level : selector_rpl;
    assign is_index_CS            = (i_segment_index == 3'b001);
    assign is_index_SS            = (i_segment_index == 3'b010);
    assign is_data_segment        = segment_type & ~data_or_code_executable;
    assign is_read                 = ~i_write_enable;
    assign is_write                = i_write_enable;
    assign is_granularity_byte    = ~data_or_code_granularity;
    assign is_granularity_page    = data_or_code_granularity;
    logic [31: 0] limit_ext;
    assign limit_ext              = {12'h0, limit};
    // G=1: limit is in 4KB units; scale and fill low 12 bits (Intel SDM)
    assign limit_page_scaled      = {limit, 12'hFFF};
    // Expand-down data segments: valid offsets are limit+1 .. 64K-1/4G-1.
    assign expand_down_max        = is_data_segment & data_expansion_direction &
                                    data_or_code_default_operation_size ?
                                    32'hFFFF_FFFF : 32'h0000_FFFF;
    assign expand_down_fault      = is_data_segment & data_expansion_direction &
                                    ((i_effective_address <= (is_granularity_page ?
                                                               limit_page_scaled : limit_ext)) |
                                     (i_effective_address > expand_down_max));
    assign exception_limit        = expand_down_fault |
                                    (~(is_data_segment & data_expansion_direction) &
                                     ((is_granularity_byte & (i_effective_address > limit_ext)) |
                                      (is_granularity_page & (i_effective_address > limit_page_scaled))));
    assign exception_not_present    = i_protected_mode & ~data_or_code_present;
    assign exception_ss_privilege   = i_protected_mode & is_index_SS &
                                      (i_current_privilege_level != data_or_code_privilege_level);
    assign exception_rpl_cpl        = i_protected_mode & ~exception_not_present & (
                                      (data_or_code_executable & ~code_conforming &
                                       (i_current_privilege_level < data_or_code_privilege_level)) |
                                      (is_data_segment &
                                       (effective_privilege > data_or_code_privilege_level))
                                      );
    // Only code segments require the readable bit for data reads; data segments
    // are always readable (R/W bit only controls write access).
    assign exception_read           = is_read & ~P_READ_FROM_FETCH &
                                      data_or_code_executable & ~code_readable;
    assign exception_write          = (is_write & is_index_CS) |
                                      (is_write & is_data_segment & ~data_writable);

    assign fault_limit_ss           = i_protected_mode & is_index_SS & exception_limit;
    assign fault_limit_gp           = i_protected_mode & ~is_index_SS & exception_limit;
    assign fault_access_ss          = i_protected_mode & is_index_SS &
                                      (exception_ss_privilege | exception_read | exception_write);
    assign fault_access_gp          = i_protected_mode & ~is_index_SS &
                                      (exception_rpl_cpl | exception_read | exception_write);

    assign o_segment_not_present    = exception_not_present;
    assign o_stack_segment_fault    = fault_limit_ss | fault_access_ss;
    assign o_segment_fault          = fault_limit_gp | fault_access_gp;

    // Linear address = segment base + offset.
    // Real/V86 mode: base = selector << 4. Real mode with PE set uses the hidden descriptor base -
    // all real-mode segment-load paths (MOV/POP/FAR JMP/CALL/RET/IRET/LxS) maintain it as
    // sel<<4, and the transition after clearing PE depends on the hidden base remaining continuous (x86 architectural behavior).
    // Protected mode: base from descriptor cache/decode.
    logic [31: 0] effective_base;
    assign effective_base   = (i_protected_mode & ~i_virtual_8086_mode) ?
                              base : {12'h0, current_selector, 4'h0};
    assign o_linear_address = effective_base + i_effective_address;

endmodule
