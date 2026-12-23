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
//  File        : chip_82077_fdc.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : 82077-compatible FDC register stub, no drives attached
// ----------------------------------------------------------------------------
//  Module Overview:
//  Register-level stub of the 82077-compatible floppy disk controller.
//  Returns fixed idle status values and ignores commands so firmware probing
//  completes without an attached drive.
// ============================================================================

// ============================================================================
// 82077-compatible floppy controller register stub. No floppy drive is
// attached; disk storage is accessed through IDE/SDIO instead.
//   base+0 (0x3F0) Status A : read-only, fixed at 0x00
//   base+1 (0x3F1) Status B : read-only, fixed at 0x00
//   base+2 (0x3F2) DOR      : read/write byte latch, reset to 0x00
//   base+3 (0x3F3) Tape     : read/write byte latch
//   base+4 (0x3F4) MSR      : reads 0x80 (RQM=1, idle); writes ignored
//   base+5 (0x3F5) FIFO     : reads 0xFF; writes ignored. No command engine
//                              is present, so the driver eventually times out.
//   base+6 (0x3F6)          : IDE device-control register, not decoded here
//   base+7 (0x3F7) DIR/CCR  : reads 0x80 (DSKCHG=1); CCR writes ignored
// With no drive, commands never enter execution or result phases, and the MSR
// never reports command or data busy.
// ============================================================================

module chip_82077_fdc (
    // =========================
    // CPU bus interface
    // =========================
    input  logic         i_cs_n,
    input  logic         i_rd_n,
    input  logic         i_wr_n,
    input  logic [ 2: 0] i_a,
    input  logic [ 7: 0] i_d,
    output logic [ 7: 0] o_d,

    // =========================
    // clock and reset
    // =========================
    input  logic         clk,
    input  logic         rst_n
);

    localparam logic [2: 0] LP_A_STAT_A = 3'd0;
    localparam logic [2: 0] LP_A_STAT_B = 3'd1;
    localparam logic [2: 0] LP_A_DOR    = 3'd2;
    localparam logic [2: 0] LP_A_TAPE   = 3'd3;
    localparam logic [2: 0] LP_A_MSR    = 3'd4;
    localparam logic [2: 0] LP_A_DIR    = 3'd7;

    // ============================================================
    // bus transaction signals
    // ============================================================
    logic io_write_strobe;
    logic io_read_strobe;

    assign io_write_strobe = !i_cs_n && !i_wr_n;
    assign io_read_strobe = !i_cs_n && !i_rd_n;

    // ============================================================
    // latched registers
    // ============================================================
    logic [ 7: 0] dor;
    logic [ 7: 0] tape;

    // Read fixed status values: MSR always reports RQM, DIR reports DSKCHG,
    // and the FIFO and status registers return their no-drive defaults.
    always_comb begin
        o_d = 8'hFF;
        if (io_read_strobe) begin
            unique case (i_a)
                LP_A_STAT_A: o_d = 8'h00;
                LP_A_STAT_B: o_d = 8'h00;
                LP_A_DOR:    o_d = dor;
                LP_A_TAPE:   o_d = tape;
                LP_A_MSR:    o_d = 8'h80;
                LP_A_DIR:    o_d = 8'h80;
                default:     o_d = 8'hFF;
            endcase
        end
    end

    // Functional block: Write the DOR and tape registers from the data bus when the decoded port is addressed.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dor  <= 8'h00;
            tape <= 8'h00;
        end else begin
            if (io_write_strobe) begin
                unique case (i_a)
                    LP_A_DOR:  dor <= i_d;
                    LP_A_TAPE: tape <= i_d;
                    default: ;
                endcase
            end
        end
    end

endmodule
