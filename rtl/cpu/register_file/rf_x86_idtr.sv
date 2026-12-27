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
//  File        : rf_x86_idtr.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : rf_x86_idtr module
// ----------------------------------------------------------------------------
//  Module Overview:
//  Interrupt descriptor table register (IDTR) storing the table limit and
//  linear base address.
// ============================================================================

module rf_x86_idtr (
    input  logic         idtr_write_enable,      // IDTR write enable
    input  logic [15: 0] idtr_write_data_limit,  // Write: IDT limit
    input  logic [31: 0] idtr_write_data_base,   // Write: IDT linear base address
    output logic [15: 0] idtr_limit,             // Current IDT limit
    output logic [31: 0] idtr_base,              // Current IDT base address
    input  logic         clk,                    // clock signal
    input  logic         rst_n                   // reset signal
);

// Architectural register snapshot for SIDT read / LIDT write
always_ff @(posedge clk or negedge rst_n) begin
    if (~rst_n) begin  // Reset: real-mode default IDTR base=0, limit=3FFh
        idtr_limit <= 16'h03FF;
        idtr_base  <= 32'h0;
    end else if (idtr_write_enable) begin  // Load IDTR (typically from LIDT)
        idtr_limit <= idtr_write_data_limit;
        idtr_base  <= idtr_write_data_base;
    end
end

endmodule
