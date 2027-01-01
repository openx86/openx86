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
//  File       : segment_descriptor_decode.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Combinational decoder unpacking a 64-bit segment descriptor into base,
//  limit, type and privilege fields.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_descriptor.
//
//  The output interface includes o_base, o_limit, o_data_or_code_present,
//  o_data_or_code_privilege_level, o_available_field, o_segment_type,
//  o_data_or_code_granularity, among others.
//
//  Continuous assignments include o_base_15__0 = i_descriptor[63: 48];
//  o_base_23_16 = i_descriptor[ 7: 0]; o_base_31_24 = i_descriptor[31: 24];
//  o_limit_15__0 = i_descriptor[47: 32]; o_limit_19_16 = i_descriptor[19: 16].
// ============================================================================

/* ref:
Intel486(TM) DX MICROPROCESSOR 32-BIT CHMOS MICROPROCESSOR WITH INTEGRATED MEMORY MANAGEMENT
4.3.4 Descriptors
4.3.4.1 DESCRIPTOR ATTRIBUTE BITS
The object to which the segment selector points to
is called a descriptor. Descriptors are eight byte
quantities which contain attributes about a given region of linear address space (i.e. a segment). These
attributes include the 32-bit o_base linear address of
the segment, the 20-bit length and granularity of the
segment, the protection level, read, write or execute
privileges, the default size of the operands (16-bit or
32-bit), and the type of segment. All of the attribute
information about a segment is contained in 12 bits
in the segment descriptor. Figure 4-5 shows the general format of a i_descriptor. All segments on the Intel486 DX have three attribute fields in common: the
P bit, the DPL bit, and the S bit. The o_data_or_code_present P bit is
1 if the segment is loaded in physical memory, if
Pe0 then any attempt to access this segment causes a not o_data_or_code_present exception (exception 11). The Descriptor Privilege Level DPL is a two-bit field which
specifies the protection level 0–3 associated with a
segment
*/

module segment_descriptor_decode (
    // =========================
    // decoded descriptor fields (8-byte code/data segment descriptor)
    // =========================
    output logic [31: 0] o_base, // Base
    output logic [19: 0] o_limit, // Limit
    output logic         o_data_or_code_present, // Data or code present
    output logic [1: 0]  o_data_or_code_privilege_level, // Data or code privilege level
    output logic         o_available_field, // Available field
    output logic         o_segment_type, // Segment type
    output logic         o_data_or_code_granularity, // Data or code granularity
    output logic         o_data_or_code_default_operation_size, // Data or code default operation size
    output logic         o_data_or_code_executable, // Data or code executable
    output logic         o_data_expansion_direction, // Data expansion direction
    output logic         o_data_writable, // Data writable
    output logic         o_code_conforming, // Code conforming
    output logic         o_code_readable, // Code readable
    output logic         o_data_or_code_accessed, // Data or code accessed

    // =========================
    // input
    // =========================
    input  logic [63: 0] i_descriptor // Descriptor
);

    // ============================================================
    // system segment TYPE enumeration (from manual)
    // ============================================================
    typedef enum logic [ 3: 0] {
    SYS_SEG_TYPE_INVALID_80286 = 4'h0,
    SYS_SEG_TYPE_AVAILABLE_80286_TSS = 4'h1,
    SYS_SEG_TYPE_LDT = 4'h2,
    SYS_SEG_TYPE_BUSY_80286_TSS = 4'h3,
    SYS_SEG_TYPE_80286_CALL_GATE = 4'h4,
    SYS_SEG_TYPE_TASK_GATE = 4'h5,
    SYS_SEG_TYPE_80286_INTERRUPT_GATE = 4'h6,
    SYS_SEG_TYPE_80286_TRAP_GATE = 4'h7,
    SYS_SEG_TYPE_INVALID_80386 = 4'h8,
    SYS_SEG_TYPE_AVAILABLE_80386_TSS = 4'h9,
    SYS_SEG_TYPE_UNDEFINED_0 = 4'hA,
    SYS_SEG_TYPE_BUSY_80386_TSS = 4'hB,
    SYS_SEG_TYPE_80386_CALL_GATE = 4'hC,
    SYS_SEG_TYPE_UNDEFINED_1 = 4'hD,
    SYS_SEG_TYPE_80386_INTERRUPT_GATE = 4'hE,
    SYS_SEG_TYPE_80386_TRAP_GATE = 4'hF
} system_segment_type_t;

    // ============================================================
    // descriptor field fragments (corresponding to Fig 4-5 bit fields)
    // ============================================================
    wire logic [15: 0] o_base_15__0 = i_descriptor[63: 48];
    wire logic [ 7: 0] o_base_23_16 = i_descriptor[ 7: 0];
    wire logic [ 7: 0] o_base_31_24 = i_descriptor[31: 24];

    wire logic [15: 0] o_limit_15__0 = i_descriptor[47: 32];
    wire logic [ 3: 0] o_limit_19_16 = i_descriptor[19: 16];


assign o_base                                = {o_base_31_24, o_base_23_16, o_base_15__0};
assign o_limit                               = {o_limit_19_16, o_limit_15__0};
assign o_data_or_code_present                = i_descriptor[15];
assign o_data_or_code_privilege_level        = i_descriptor[14: 13];
assign o_available_field                     = i_descriptor[20];
assign o_segment_type                        = i_descriptor[12];
assign o_data_or_code_granularity            = i_descriptor[23];
assign o_data_or_code_default_operation_size = i_descriptor[22];
assign o_data_or_code_executable             = i_descriptor[11];
assign o_data_expansion_direction            = i_descriptor[10];
assign o_data_writable                      = i_descriptor[9];
assign o_code_conforming                     = i_descriptor[10];
assign o_code_readable                       = i_descriptor[9];
assign o_data_or_code_accessed               = i_descriptor[8];

endmodule
