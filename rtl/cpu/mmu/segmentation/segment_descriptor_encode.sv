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
//  File       : segment_descriptor_encode.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Combinational encoder packing base, limit, type, privilege and flag fields
//  into a 64-bit segment descriptor.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_base, i_limit, i_present, i_privilege_level,
//  i_available_field, i_descriptor_type, i_data_or_code_granularity, among
//  others.
//
//  The output interface includes o_descriptor.
// ============================================================================

/* ref:
Intel486(TM) DX MICROPROCESSOR 32-BIT CHMOS MICROPROCESSOR WITH INTEGRATED MEMORY MANAGEMENT
4.3.4 Descriptors
4.3.4.1 DESCRIPTOR ATTRIBUTE BITS
The object to which the segment selector points to
is called a descriptor. Descriptors are eight byte
quantities which contain attributes about a given region of linear address space (i.e. a segment). These
attributes include the 32-bit base linear address of
the segment, the 20-bit length and granularity of the
segment, the protection level, read, write or execute
privileges, the default size of the operands (16-bit or
32-bit), and the type of segment. All of the attribute
information about a segment is contained in 12 bits
in the segment descriptor. Figure 4-5 shows the general format of a descriptor. All segments on the Intel486 DX have three attribute fields in common: the
P bit, the DPL bit, and the S bit. The Present P bit is
1 if the segment is loaded in physical memory, if
Pe0 then any attempt to access this segment causes a not present exception (exception 11). The Descriptor Privilege Level DPL is a two-bit field which
specifies the protection level 0–3 associated with a
segment
*/

module segment_descriptor_encode (
    // =========================
    // structured attributes to pack into 64-bit descriptor
    // =========================
    input  logic [31: 0] i_base, // Base
    input  logic [19: 0] i_limit, // Limit
    input  logic         i_present, // Present
    input  logic [1: 0]  i_privilege_level, // Privilege level
    input  logic         i_available_field, // Available field
    input  logic         i_descriptor_type, // Descriptor type
    input  logic         i_data_or_code_granularity, // Data or code granularity
    input  logic         i_data_or_code_default_operation_size, // Data or code default operation size
    input  logic         i_data_or_code_executable, // Data or code executable
    input  logic         i_data_expansion_direction_code_conforming, // Data expansion direction code conforming
    input  logic         i_data_writable_code_readable, // Data writable code readable
    input  logic         i_data_or_code_accessed, // Data or code accessed

    // =========================
    // output
    // =========================
    output logic [63: 0] o_descriptor // Descriptor
);

    // ============================================================
    // pack according to manual bit order (including AVL/G/D/B attribute bits)
    // ============================================================
    assign o_descriptor = {
    i_base[15: 0],
    i_limit[15: 0],
    i_base[31: 24],
    i_data_or_code_granularity,
    i_data_or_code_default_operation_size,
    1'b0,
    i_available_field,
    i_limit[19: 16],
    i_present,
    i_privilege_level,
    i_descriptor_type,
    i_data_or_code_executable,
    i_data_expansion_direction_code_conforming,
    i_data_writable_code_readable,
    i_data_or_code_accessed,
    i_base[23: 16]
};

endmodule
