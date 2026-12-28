// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File   : x87_cr0_gate.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Raises #NM when an x87 operation is attempted while CR0.EM or CR0.TS is
//  set.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_x87_op, i_cr0_em and i_cr0_ts.
//
//  The output interface includes o_nm_exception.
//
//  Continuous assignments include o_nm_exception = i_x87_op & (i_cr0_em |
//  i_cr0_ts).
// ============================================================================

module x87_cr0_gate (
    input  logic  i_x87_op,
    input  logic  i_cr0_em,
    input  logic  i_cr0_ts,
    output logic  o_nm_exception
);

    assign o_nm_exception = i_x87_op & (i_cr0_em | i_cr0_ts);

endmodule
