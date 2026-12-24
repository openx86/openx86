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
//  File        : zt3232e_model.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Digital representation of a two-channel RS-232 transceiver
// ============================================================================

`ifndef OPENX86_ZT3232E_MODEL
`define OPENX86_ZT3232E_MODEL
module zt3232e_model (
    input  logic [ 1: 0] i_ttl_tx,
    input  logic [ 1: 0] i_rs232_rx,
    output logic [ 1: 0] o_rs232_tx,
    output logic [ 1: 0] o_ttl_rx,
    input  logic         clk,
    input  logic         rst_n
);

    // A high digital RS-232 level represents positive line voltage.
    assign o_rs232_tx = ~i_ttl_tx;
    assign o_ttl_rx   = ~i_rs232_rx;

endmodule
`endif
