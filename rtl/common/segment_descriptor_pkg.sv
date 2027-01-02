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
//  File       : segment_descriptor_pkg.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-02 08:59:27 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Convert between the internal segment descriptor layout and its fields.
// ----------------------------------------------------------------------------
//  Description:
//  The functions perform combinational bit selection and concatenation.
//  Code and data attributes share their descriptor bits. Encoding clears
//  the reserved bit at position 21, matching the original encoder.
// ============================================================================
package segment_descriptor_pkg;
    typedef struct packed {
        logic [31: 0] base;
        logic [19: 0] limit;
        logic         present;
        logic [ 1: 0] privilege_level;
        logic         available_field;
        logic         segment_type;
        logic         granularity;
        logic         default_operation_size;
        logic         executable;
        logic         direction_conforming;
        logic         writable_readable;
        logic         accessed;
    } segment_descriptor_t;

    function automatic segment_descriptor_t decode_segment_descriptor(input logic [63: 0] descriptor);
        segment_descriptor_t fields;
        fields.base                   = {descriptor[31: 24], descriptor[ 7: 0], descriptor[63: 48]};
        fields.limit                  = {descriptor[19: 16], descriptor[47: 32]};
        fields.present                = descriptor[15];
        fields.privilege_level        = descriptor[14: 13];
        fields.available_field        = descriptor[20];
        fields.segment_type           = descriptor[12];
        fields.granularity            = descriptor[23];
        fields.default_operation_size = descriptor[22];
        fields.executable             = descriptor[11];
        fields.direction_conforming   = descriptor[10];
        fields.writable_readable      = descriptor[ 9];
        fields.accessed               = descriptor[ 8];
        return fields;
    endfunction

    function automatic logic [63: 0] encode_segment_descriptor(input segment_descriptor_t fields);
        return {
            fields.base[15: 0], fields.limit[15: 0], fields.base[31: 24],
            fields.granularity, fields.default_operation_size, 1'b0, fields.available_field,
            fields.limit[19: 16], fields.present, fields.privilege_level, fields.segment_type,
            fields.executable, fields.direction_conforming, fields.writable_readable,
            fields.accessed, fields.base[23: 16]
        };
    endfunction
endpackage
