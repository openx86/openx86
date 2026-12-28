// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File   : exu_string_req.h.sv
//  Author : Chang Wei <changwei1006@gmail.com>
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
