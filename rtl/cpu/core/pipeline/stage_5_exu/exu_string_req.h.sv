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
//  File       : exu_string_req.h.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Shared string memory request.
// ----------------------------------------------------------------------------
//  Description:
//  The packed request bundles a 32-bit address and data word with valid,
//  write_enable and io_access qualifiers. It carries the information needed to
//  distinguish memory and I/O accesses and reads from writes in string
//  operations.
//
//  The type has no storage or timing behavior of its own. The producer and
//  consumer determine the transfer timing through their surrounding control
//  logic.
// ============================================================================

`ifndef EXU_STRING_REQ_H
`define EXU_STRING_REQ_H

typedef struct packed {
    logic [31: 0] address;
    logic [31: 0] data;
    logic         valid;
    logic         write_enable;
    logic         io_access;
} exu_string_req_t;
`endif
