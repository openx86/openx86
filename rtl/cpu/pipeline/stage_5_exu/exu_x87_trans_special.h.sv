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
//  File        : exu_x87_trans_special.h.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Shared x87 transcendental special-case result
// ============================================================================

`ifndef EXU_X87_TRANS_SPECIAL_H
`define EXU_X87_TRANS_SPECIAL_H

typedef struct packed {
    logic         special;
    logic [79: 0] result;
    logic [79: 0] aux;
    logic [ 5: 0] flags;
    logic         range_error;
    logic [179: 0] angle;
} exu_x87_trans_special_t;
`endif
