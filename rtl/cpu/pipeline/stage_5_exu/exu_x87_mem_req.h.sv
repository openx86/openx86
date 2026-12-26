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
//  File        : exu_x87_mem_req.h.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Shared x87 memory and state request
// ============================================================================

`ifndef EXU_X87_MEM_REQ_H
`define EXU_X87_MEM_REQ_H

typedef struct packed {
    logic [79: 0] stack_value;
    logic          load;
    logic          store;
    logic          pop;
    logic          real80;
    logic          int16;
    logic          int_mode;
    logic          bcd;
    logic          fldcw;
    logic          fstcw;
    logic          fstsw;
    logic          finit;
    logic          fclex;
    logic          inc_top;
    logic          dec_top;
    logic          fld_sti;
} exu_x87_mem_req_t;
`endif
