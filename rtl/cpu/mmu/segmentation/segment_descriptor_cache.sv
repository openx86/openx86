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
//  File       : segment_descriptor_cache.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Per-segment descriptor cache holding the selector, cached descriptor
//  attributes and protection check results.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_protect_enable, i_segment_selector,
//  i_segment_descriptor, i_is_code_segment, i_write_data and i_write_enable.
//
//  The output interface includes o_read_data, o_base, o_limit, o_present,
//  o_privilege_level, o_accessed, o_granularity, among others.
//
//  Continuous assignments include o_read_data = 1'b0.
//
//  The module instantiates segment_descriptor_decode
//  (u_segment_descriptor_decode).
// ============================================================================

`include "openx86_defs.h.sv"

module segment_descriptor_cache (
    // =========================
    // protection mode inputs
    // =========================
    input  logic         i_protect_enable,
    input  logic [15: 0] i_segment_selector,
    input  logic [63: 0] i_segment_descriptor,
    input  logic         i_is_code_segment,

    // =========================
    // write interface
    // =========================
    input  logic [15: 0] i_write_data,
    input  logic         i_write_enable,

    // =========================
    // decoded attributes output
    // =========================
    output logic         o_read_data,
    output logic [31: 0] o_base,
    output logic [31: 0] o_limit,
    output logic [1: 0]  o_present,
    output logic         o_privilege_level,
    output logic         o_accessed,
    output logic         o_granularity,
    output logic         o_expansion_direction,
    output logic         o_readable,
    output logic         o_writable,
    output logic         o_executable,
    output logic         o_stack_size,
    output logic         o_conforming_privilege
);

    // ============================================================
    // sub-decoder outputs (protected mode)
    // ============================================================
    logic [31: 0] dec_base;
    logic [19: 0] dec_limit;
    logic        dec_present;
    logic [ 1: 0] dec_privilege_level;
    logic        dec_available_field;
    logic        dec_segment_type;
    logic        dec_granularity;
    logic        dec_default_operation_size;
    logic        dec_executable;
    logic        dec_data_expansion_direction;
    logic        dec_data_writable;
    logic        dec_code_conforming;
    logic        dec_code_readable;
    logic        dec_accessed;

    // ============================================================
    // segment descriptor decode
    // ============================================================
    segment_descriptor_decode u_segment_descriptor_decode (
    .o_base                                (dec_base),
    .o_limit                               (dec_limit),
    .o_data_or_code_present                (dec_present),
    .o_data_or_code_privilege_level        (dec_privilege_level),
    .o_available_field                     (dec_available_field),
    .o_segment_type                        (dec_segment_type),
    .o_data_or_code_granularity            (dec_granularity),
    .o_data_or_code_default_operation_size (dec_default_operation_size),
    .o_data_or_code_executable             (dec_executable),
    .o_data_expansion_direction            (dec_data_expansion_direction),
    .o_data_writable                       (dec_data_writable),
    .o_code_conforming                     (dec_code_conforming),
    .o_code_readable                       (dec_code_readable),
    .o_data_or_code_accessed               (dec_accessed),
    .i_descriptor                          (i_segment_descriptor)
);

    // ============================================================
    // protected/real mode attribute expansion: real mode uses register shifted for base, limit fixed at 64K
    // ============================================================
    always_comb begin : comb_attribute_expansion
    if (i_protect_enable) begin
        o_base                 = dec_base;
        o_limit                = {12'h0, dec_limit};
        o_present              = {1'b0, dec_present};
        o_privilege_level      = dec_privilege_level[0];
        o_accessed             = dec_accessed;
        o_granularity          = dec_granularity;
        o_expansion_direction  = dec_data_expansion_direction;
        o_readable             = dec_code_readable;
        o_writable            = dec_data_writable;
        o_executable           = dec_executable;
        o_stack_size           = dec_default_operation_size;
        o_conforming_privilege = dec_code_conforming;
    end else begin
        o_base                 = {12'b0, i_segment_selector, 4'b0};
        o_limit                = 32'h0000_ffff;
        o_present              = 2'b01;
        o_privilege_level      = 1'b0;
        o_accessed             = 1'b1;
        o_granularity          = `granularity_byte;
        o_expansion_direction  = `data_expansion_direction_up;
        o_readable             = 1'b1;
        o_writable            = 1'b1;
        o_executable           = i_is_code_segment;
        o_stack_size           = `default_operation_size_16;
        o_conforming_privilege = 1'b0;
    end
end

assign o_read_data = 1'b0;

endmodule
