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
//  File        : exu_x87_arith_req.h.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Shared x87 arithmetic request type
// ============================================================================

`ifndef EXU_X87_ARITH_REQ_H
`define EXU_X87_ARITH_REQ_H
typedef struct packed {
    logic [79: 0] lhs;
    logic [79: 0] rhs;
    logic         add;
    logic         sub;
    logic         mul;
    logic         div;
    logic         sqrt;
    logic         round;
    logic         rem;
    logic         rem_nearest;
    logic         scale;
    logic         dst_sti;
    logic         pop;
} exu_x87_arith_req_t;
`endif
