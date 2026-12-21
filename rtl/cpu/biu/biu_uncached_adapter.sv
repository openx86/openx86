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
//  File        : biu_uncached_adapter.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Direct (uncached) CPU-to-BIU request adapter with unaligned split
// ----------------------------------------------------------------------------
//  Module Overview:
//  Adapter between the CPU code/data request ports and the single-beat BIU
//  port without any cache. Memory reads are issued as aligned dword beats
//  (splitting crossing operands and assembling them low-aligned), memory
//  writes crossing a dword boundary are split into byte beats, and I/O
//  accesses pass through as single unshifted beats.
// ============================================================================

module biu_uncached_adapter (
    // =========================
    // CPU-side code port
    // =========================
    input  logic         i_code_valid,
    output logic         o_code_ready,
    input  logic [31: 0] i_code_address,
    output logic [31: 0] o_code_data,
    // =========================
    // CPU-side data port
    // =========================
    input  logic         i_data_valid,
    output logic         o_data_ready,
    input  logic         i_data_write_enable,
    input  logic         i_data_io_access,
    input  logic [ 1: 0] i_data_size,
    input  logic [31: 0] i_data_address,
    input  logic [31: 0] i_data_wdata,
    output logic [31: 0] o_data_rdata,
    // =========================
    // BIU single-beat port
    // =========================
    output logic         o_mem_valid,
    input  logic         i_mem_ready,
    output logic         o_mem_write,
    output logic         o_mem_io,
    output logic         o_mem_code,
    output logic [ 1: 0] o_mem_size,
    output logic [31: 0] o_mem_address,
    output logic [31: 0] o_mem_wdata,
    input  logic [31: 0] i_mem_rdata,
    // =========================
    // clock and reset
    // =========================
    input  logic         clk,
    input  logic         rst_n
);

    logic         busy_r;
    logic         req_code_r;
    logic         req_write_r;
    logic         req_io_r;
    logic [ 1: 0] req_size_r;
    logic [31: 0] req_addr_r;
    logic [31: 0] req_wdata_r;
    logic [ 2: 0] beat_idx_r;
    logic [31: 0] first_dword_r;
    logic [31: 0] code_data_r;
    logic [31: 0] data_rdata_r;
    logic         code_ready_r;
    logic         data_ready_r;
    logic         prefer_data_r;
    logic         orphan_r;
    logic [ 1: 0] req_off;
    logic [ 2: 0] req_nbytes;
    logic [ 2: 0] req_off_sum;
    logic         req_crosses;
    logic [31: 0] aligned_addr;
    logic [31: 0] next_dword_addr;
    logic [ 7: 0] beat_write_byte;
    logic [63: 0] cross_read_wide;
    logic [31: 0] cross_read_data;
    logic         can_accept;
    logic         accept_data;
    logic         accept_code;
    logic         last_cross_beat;

    // Functional block: Extract one byte lane from a 32-bit word by index.
    function automatic logic [ 7: 0] f_byte_lane (
        input logic [31: 0] word,
        input logic [ 2: 0] index
    );
        unique case (index)
            3'd0:    f_byte_lane = word[ 7: 0];
            3'd1:    f_byte_lane = word[15: 8];
            3'd2:    f_byte_lane = word[23: 16];
            default: f_byte_lane = word[31: 24];
        endcase
    endfunction

    assign req_off     = req_addr_r[1: 0];
    assign req_nbytes  = (req_size_r == 2'b00) ? 3'd1 :
                         (req_size_r == 2'b01) ? 3'd2 : 3'd4;
    assign req_off_sum = {1'b0, req_off} + req_nbytes;
    assign req_crosses = ~req_io_r & (req_off_sum > 3'd4);
    assign aligned_addr    = {req_addr_r[31: 2], 2'b00};
    assign next_dword_addr = aligned_addr + 32'd4;
    assign last_cross_beat = (beat_idx_r == (req_nbytes - 3'd1));
    assign beat_write_byte = f_byte_lane(req_wdata_r, beat_idx_r);
    assign cross_read_wide = {i_mem_rdata, first_dword_r} >> {req_off, 3'b000};
    assign cross_read_data = cross_read_wide[31: 0];

    assign o_code_ready = code_ready_r;
    assign o_code_data  = code_data_r;
    assign o_data_ready = data_ready_r;
    assign o_data_rdata = data_rdata_r;

    // BIU beat selection: code and I/O are single beats, memory reads are
    // always aligned dword reads, and crossing writes emit byte beats.
    always_comb begin
        o_mem_valid   = busy_r;
        o_mem_write   = req_write_r;
        o_mem_io      = req_io_r;
        o_mem_code    = req_code_r;
        o_mem_size    = req_size_r;
        o_mem_address = req_addr_r;
        o_mem_wdata   = req_wdata_r;
        if (req_code_r) begin
            o_mem_size    = 2'b10;
            o_mem_address = aligned_addr;
            o_mem_wdata   = 32'h0;
        end else if (req_io_r) begin
            o_mem_size    = req_size_r;
            o_mem_address = req_addr_r;
            o_mem_wdata   = req_wdata_r;
        end else if (~req_write_r) begin
            o_mem_size    = 2'b10;
            o_mem_address = (beat_idx_r == 3'd1) ? next_dword_addr : aligned_addr;
            o_mem_wdata   = 32'h0;
        end else if (req_crosses) begin
            o_mem_size    = 2'b00;
            o_mem_address = req_addr_r + {29'h0, beat_idx_r};
            o_mem_wdata   = {24'h0, beat_write_byte};
        end
    end

    assign can_accept  = ~busy_r & ~code_ready_r & ~data_ready_r;
    assign accept_data = can_accept & i_data_valid &
                         (~i_code_valid | prefer_data_r);
    assign accept_code = can_accept & i_code_valid & ~accept_data;

    // Functional block: Uncached adapter FSM: sequence code/data beats, buffer wide accesses, and discard orphan completions.
    always_ff @(posedge clk or negedge rst_n) begin : ff_adapter
        if (~rst_n) begin
            busy_r       <= 1'b0;
            req_code_r   <= 1'b0;
            req_write_r  <= 1'b0;
            req_io_r     <= 1'b0;
            req_size_r   <= 2'b10;
            req_addr_r   <= 32'h0;
            req_wdata_r  <= 32'h0;
            beat_idx_r   <= 3'd0;
            first_dword_r <= 32'h0;
            code_data_r  <= 32'h0;
            data_rdata_r <= 32'h0;
            code_ready_r <= 1'b0;
            data_ready_r <= 1'b0;
            prefer_data_r <= 1'b0;
            orphan_r     <= 1'b0;
        end else begin
            code_ready_r <= 1'b0;
            data_ready_r <= 1'b0;

            // 孤儿事务处理（仅代码端口）：IFU 的 far jump/异常冲刷会杀死取指
            // 批次，而在途请求已被本模块接收——其完成脉冲若外发会被新批次的
            // word0 误领（实测导致取指字节流错位 → 解码出错 → #NP 死循环），
            // 因此 code 请求在途期间请求方撤回 valid 即孤儿，完成时吞掉脉冲。
            // 数据端口不做孤儿吞脉冲：流水线 mux 会在 EIU/SLU 抢占时暂时隐藏
            // EXU 的在途请求（合法行为，EXU 稍后重发），若在此吞掉完成脉冲会
            // 永久丢失 pusha/INT 等序列的最后一拍完成（实测导致 SP 更新丢失、
            // 栈帧错位、FreeDOS 引导扇区读到全零 DAP）。
            if (accept_code) begin
                busy_r      <= 1'b1;
                req_code_r  <= 1'b1;
                req_write_r <= 1'b0;
                req_io_r    <= 1'b0;
                req_size_r  <= 2'b10;
                req_addr_r  <= i_code_address;
                req_wdata_r <= 32'h0;
                beat_idx_r  <= 3'd0;
                prefer_data_r <= 1'b1;
                orphan_r    <= 1'b0;
            end else if (accept_data) begin
                busy_r      <= 1'b1;
                req_code_r  <= 1'b0;
                req_write_r <= i_data_write_enable;
                req_io_r    <= i_data_io_access;
                req_size_r  <= i_data_size;
                req_addr_r  <= i_data_address;
                req_wdata_r <= i_data_wdata;
                beat_idx_r  <= 3'd0;
                prefer_data_r <= 1'b0;
                orphan_r    <= 1'b0;
            end else if (busy_r & i_mem_ready) begin
                if (req_code_r) begin
                    code_data_r  <= i_mem_rdata;
                    code_ready_r <= ~orphan_r;
                    busy_r       <= 1'b0;
                end else if (req_io_r) begin
                    data_rdata_r <= i_mem_rdata;
                    data_ready_r <= 1'b1;
                    busy_r       <= 1'b0;
                end else if (~req_write_r) begin
                    if (~req_crosses) begin
                        data_rdata_r <= i_mem_rdata;
                        data_ready_r <= 1'b1;
                        busy_r       <= 1'b0;
                    end else if (beat_idx_r == 3'd0) begin
                        first_dword_r <= i_mem_rdata;
                        beat_idx_r    <= 3'd1;
                    end else begin
                        data_rdata_r <= cross_read_data;
                        data_ready_r <= 1'b1;
                        busy_r       <= 1'b0;
                    end
                end else begin
                    if (~req_crosses | last_cross_beat) begin
                        data_ready_r <= 1'b1;
                        busy_r       <= 1'b0;
                    end else begin
                        beat_idx_r <= beat_idx_r + 3'd1;
                    end
                end
            end else if (busy_r) begin
                if (req_code_r) begin
                    if (~i_code_valid)
                        orphan_r <= 1'b1;
                end
            end
        end
    end

endmodule
