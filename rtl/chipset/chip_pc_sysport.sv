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
//  File        : chip_pc_sysport.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : PC/AT system control ports: Port B (0x61) and Port A (0x92)
// ----------------------------------------------------------------------------
//  Module Overview:
//  PC/AT system control port model implementing Port B (0x61) speaker/timer
//  gate/parity bits and Port A (0x92) fast-reset and A20 control.
// ============================================================================

// ============================================================================
// 主板系统控制端口（IBM PC/AT 语义，QEMU pc 机型等价功能）：
//   0x92 System Control Port A: bit1=A20 门控使能（复位默认 1），bit0=fast reset；
//        仅 bit1:0 可写（其余位读出 0，QEMU 行为）
//   0x61 Port B: bit0=PIT CH2 GATE 锁存，bit1=扬声器数据使能，bit2/3 锁存，
//        bit4=refresh 翻转（每次读翻转），bit5=T2 OUT 回读；bit6/7 锁存
//   o_speaker = T2 OUT & PortB.bit1；o_fast_reset 为锁存电平（由上层决定用途）
// ============================================================================

module chip_pc_sysport (
    // =========================
    // CPU bus interface
    // =========================
    input  logic         i_cs_n,
    input  logic         i_rd_n,
    input  logic         i_wr_n,
    input  logic [15: 0] i_addr,
    input  logic [ 7: 0] i_d,
    output logic [ 7: 0] o_d,

    // =========================
    // speaker / A20 / fast reset
    // =========================
    input  logic         i_pit_out2,
    output logic         o_a20_en,
    output logic         o_fast_reset,
    output logic         o_speaker,

    // =========================
    // clock and reset
    // =========================
    input  logic         clk,
    input  logic         rst_n
);

    localparam logic [15: 0] LP_PORT_B   = 16'h0061;
    localparam logic [15: 0] LP_PORT_A92 = 16'h0092;

    // ============================================================
    // bus transaction signals
    // ============================================================
    logic io_write_strobe;
    logic io_read_strobe;
    logic wr_port_b;
    logic rd_port_b;
    logic wr_port_a92;
    logic rd_port_a92;

    assign io_write_strobe = !i_cs_n && !i_wr_n;
    assign io_read_strobe = !i_cs_n && !i_rd_n;

    assign wr_port_b   = io_write_strobe && (i_addr == LP_PORT_B);
    assign rd_port_b   = io_read_strobe && (i_addr == LP_PORT_B);
    assign wr_port_a92 = io_write_strobe && (i_addr == LP_PORT_A92);
    assign rd_port_a92 = io_read_strobe && (i_addr == LP_PORT_A92);

    // ============================================================
    // latched registers
    // ============================================================
    logic [ 7: 0] port_b_latch;
    logic [ 1: 0] port_a92_latch;
    logic         refresh_toggle;

    assign o_a20_en     = port_a92_latch[1];
    assign o_fast_reset = port_a92_latch[0];
    assign o_speaker    = i_pit_out2 && port_b_latch[1];

    // 读数据：0x61 合成 refresh 翻转位（bit4）与 T2 OUT（bit5）；未命中端口返回 0xFF
    always_comb begin
        o_d = 8'hFF;
        if (rd_port_b)
            o_d = {port_b_latch[ 7: 6], i_pit_out2, refresh_toggle, port_b_latch[ 3: 0]};
        else if (rd_port_a92)
            o_d = {6'h00, port_a92_latch};
    end

    // Functional block: Latch Port B and Port 0x92 writes; toggle the refresh state on each Port B read.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            port_b_latch   <= 8'h00;
            port_a92_latch <= 2'b10;  // A20 默认启用
            refresh_toggle <= 1'b0;
        end else begin
            if (wr_port_b)
                port_b_latch <= i_d;
            if (wr_port_a92)
                port_a92_latch <= i_d[1: 0];
            if (rd_port_b)
                refresh_toggle <= ~refresh_toggle;
        end
    end

endmodule
