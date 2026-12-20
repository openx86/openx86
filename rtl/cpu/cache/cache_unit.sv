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
//  File        : cache_unit.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : 80486-style 8KB unified write-through cache (4-way, 32B line)
// ----------------------------------------------------------------------------
//  Module Overview:
//  80486-style 8-KiB unified write-through cache, 4-way set associative with
//  32-byte lines, tag/valid storage and hit/miss handling.
// ============================================================================

module cache_unit (
    // =========================
    // CPU-side CODE port
    // =========================
    input  logic         i_code_valid,
    output logic         o_code_ready,
    input  logic [31: 0] i_code_address,
    output logic [31: 0] o_code_data,
    // =========================
    // CPU-side DATA port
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
    // Downstream BIU (single beat)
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
    // Cache maintenance
    // =========================
    input  logic i_invalidate_all,
    input  logic i_wbinvd,
    input  logic clk,
    input  logic rst_n
);

    localparam int LP_LINE_BYTES  = 32;
    localparam int LP_NUM_SETS    = 64;
    localparam int LP_NUM_WAYS    = 4;
    localparam int LP_INDEX_BITS  = 6;
    localparam int LP_OFFSET_BITS = 5;
    localparam int LP_TAG_BITS    = 32 - LP_INDEX_BITS - LP_OFFSET_BITS;

    logic [LP_NUM_SETS - 1: 0][LP_NUM_WAYS - 1: 0][LP_TAG_BITS - 1: 0] tag_mem;
    logic [LP_NUM_SETS - 1: 0][LP_NUM_WAYS - 1: 0]                      valid_mem;
    logic [LP_NUM_SETS - 1: 0][LP_NUM_WAYS - 1: 0][LP_LINE_BYTES * 8 - 1: 0] data_mem;
    logic [ 1: 0] lru_ptr [LP_NUM_SETS - 1: 0];

    logic                           code_hit;
    logic [ 1: 0]                   code_hit_way;
    logic [31: 0]                   code_hit_data;
    logic                           data_hit;
    logic [ 1: 0]                   data_hit_way;
    logic [31: 0]                   data_hit_data;
    logic [LP_INDEX_BITS - 1: 0]    code_index;
    logic [LP_OFFSET_BITS - 1: 0]   code_offset;
    logic [LP_TAG_BITS - 1: 0]      code_tag;
    logic [LP_INDEX_BITS - 1: 0]    data_index;
    logic [LP_OFFSET_BITS - 1: 0]   data_offset;
    logic [LP_TAG_BITS - 1: 0]      data_tag;

    typedef enum logic [ 2: 0] {
        S_IDLE,
        S_FILL_WAIT,
        S_FILL_GAP,
        S_RESP,
        S_WR_SPAN2,
        S_RD_SPAN_FIRST,
        S_RD_SPAN_GAP
    } cache_state_e;

    cache_state_e state;
    logic [ 1: 0] fill_way;
    logic [ 4: 0] fill_beat;
    logic [31: 0] fill_base_addr;
    logic [LP_INDEX_BITS - 1: 0] fill_index;
    logic [LP_TAG_BITS - 1: 0]   fill_tag;
    logic         pending_code;
    logic         pending_data;
    logic         pending_write;
    logic [31: 0] pending_addr;
    logic [ 1: 0] pending_size;
    logic [31: 0] pending_wdata;
    logic [31: 0] span2_pend_addr;
    logic [31: 0] span2_pend_wdata;
    logic [ 2: 0] span2_remaining_r;
    logic         code_hit_accept_r;
    logic [ 1: 0] fill_gap_r;
    logic [31: 0] fill_resp_data;
    logic         fill_resp_active;
    logic [31: 0] io_rdata_r;
    logic         io_rdata_valid_r;
    logic         io_req_accept_r;
    logic         mem_ready_q;
    logic         mem_ready_rise;
    logic         read_spans_line;
    logic         data_size_byte;
    logic         data_size_word;
    logic         data_size_dword;
    logic         pending_size_word;
    logic         pending_size_dword;
    logic         data_sized_read;
    logic         pending_sized_read;
    logic         fill_gap_done;
    logic         split_read_r;
    logic [31: 0] split_read_first_r;
    logic [31: 0] split_read_data;
    // 事务归属寄存器：S_IDLE 服务请求时锁存其地址与写标志，S_RESP 排空完成时
    // 与当前挂起请求比对——cache 忙碌（排空上一写直达/fill）期间新请求只能
    // 等待，旧实现的排空完成 ready 脉冲会被 lsu_access_memory 误认领为下一事务
    // 的完成，导致该 store/load 被静默丢弃（实测：warn_fn 返回地址 store 丢失
    // → ret 弹栈 0 → 重定向 0x0001 → #GP 死循环）。
    logic [31: 0] served_addr_r;
    logic         served_we_r;
    logic         served_data_match;

    function automatic logic [31: 0] f_extract_word (
        input  logic [LP_LINE_BYTES * 8 - 1: 0] line_data,
        input  logic [LP_OFFSET_BITS - 1: 0]    byte_off
    );
        logic [LP_OFFSET_BITS - 3: 0] word_idx;
        word_idx = byte_off[LP_OFFSET_BITS - 1: 2];
        return line_data[word_idx * 32 +: 32];
    endfunction

    // Size-aware extract into low bits (handles odd halfword / unaligned dword
    // within a cache line — e.g. FreeDOS BPB bytes/sector at 7C0B).
    function automatic logic [31: 0] f_extract_sized (
        input  logic [LP_LINE_BYTES * 8 - 1: 0] line_data,
        input  logic [LP_OFFSET_BITS - 1: 0]    byte_off,
        input  logic [ 1: 0]                    size
    );
        logic [LP_LINE_BYTES * 8 - 1: 0] shifted;
        shifted = line_data >> (byte_off * 8);
        unique case (size)
            2'b00:   return {24'h0, shifted[ 7: 0]};
            2'b01:   return {16'h0, shifted[15: 0]};
            default: return shifted[31: 0];
        endcase
    endfunction

    logic [31: 0] write_mask;
    logic [63: 0] aligned_write_mask;
    logic [63: 0] aligned_write_data;
    logic         write_spans_word;
    logic [31: 0] next_word_addr;
    logic [LP_INDEX_BITS - 1: 0] next_word_index;
    logic [LP_TAG_BITS - 1: 0]   next_word_tag;
    logic [LP_OFFSET_BITS - 1: 0] next_word_offset;
    logic [ 2: 0] write_byte_count;
    logic [ 2: 0] first_write_bytes;
    logic [ 2: 0] split_beat_bytes;

    assign data_size_byte      = (i_data_size == 2'b00);
    assign data_size_word      = (i_data_size == 2'b01);
    assign data_size_dword     = (i_data_size == 2'b10);
    assign pending_size_word   = (pending_size == 2'b01);
    assign pending_size_dword  = (pending_size == 2'b10);
    assign data_sized_read     = ~i_data_write_enable &
                                 ((data_size_word & (i_data_address[ 1: 0] == 2'b11)) |
                                  (data_size_dword & (i_data_address[ 1: 0] != 2'b00)));
    assign pending_sized_read  = (pending_size_word & (pending_addr[ 1: 0] == 2'b11)) |
                                 (pending_size_dword & (pending_addr[ 1: 0] != 2'b00));
    assign fill_gap_done       = (fill_gap_r == 2'd2);
    assign write_mask = data_size_byte ? 32'h0000_00FF :
                        data_size_word ? 32'h0000_FFFF : 32'hFFFF_FFFF;
    assign write_byte_count = data_size_byte ? 3'd1 :
                              data_size_word ? 3'd2 : 3'd4;
    assign aligned_write_mask = {32'd0, write_mask} << {i_data_address[ 1: 0], 3'b000};
    assign aligned_write_data = {32'd0, i_data_wdata & write_mask} << {i_data_address[ 1: 0], 3'b000};
    assign write_spans_word   = i_data_write_enable && !i_data_io_access &&
                              (aligned_write_mask[63: 32] != 32'd0);
    assign next_word_addr   = {i_data_address[31: 2], 2'b00} + 32'd4;
    assign next_word_index  = next_word_addr[LP_INDEX_BITS + LP_OFFSET_BITS - 1: LP_OFFSET_BITS];
    assign next_word_tag    = next_word_addr[31: LP_INDEX_BITS + LP_OFFSET_BITS];
    assign next_word_offset = next_word_addr[LP_OFFSET_BITS - 1: 0];
    // Offset two permits two aligned halfwords. Odd dwords use byte beats.
    assign first_write_bytes = (i_data_address[ 1: 0] == 2'b10) ? 3'd2 : 3'd1;
    assign split_beat_bytes  = (o_mem_size == 2'b01) ? 3'd2 : 3'd1;
    always_comb begin
        code_index    = i_code_address[LP_INDEX_BITS + LP_OFFSET_BITS - 1: LP_OFFSET_BITS];
        code_offset   = i_code_address[LP_OFFSET_BITS - 1: 0];
        code_tag      = i_code_address[31: LP_INDEX_BITS + LP_OFFSET_BITS];
        data_index    = i_data_address[LP_INDEX_BITS + LP_OFFSET_BITS - 1: LP_OFFSET_BITS];
        data_offset   = i_data_address[LP_OFFSET_BITS - 1: 0];
        data_tag      = i_data_address[31: LP_INDEX_BITS + LP_OFFSET_BITS];
        code_hit      = 1'b0;
        code_hit_way  = 2'b00;
        code_hit_data = 32'h0;
        for (int w = 0; w < LP_NUM_WAYS; w++) begin
            if (valid_mem[code_index][w] & (tag_mem[code_index][w] == code_tag)) begin
                code_hit      = 1'b1;
                code_hit_way  = w[ 1: 0];
                code_hit_data = f_extract_word(data_mem[code_index][w], code_offset);
            end
        end
        data_hit      = 1'b0;
        data_hit_way  = 2'b00;
        data_hit_data = 32'h0;
        for (int w = 0; w < LP_NUM_WAYS; w++) begin
            if (valid_mem[data_index][w] & (tag_mem[data_index][w] == data_tag)) begin
                data_hit     = 1'b1;
                data_hit_way = w[ 1: 0];
                // Size-aware extract only when the operand is not dword-aligned
                // in a way f_extract_word + EXU lane-select cannot recover:
                //  - halfword with EA[1:0]==11 (spans two dwords)
                //  - dword with EA[1:0]!=00 (e.g. LES far ptr at BP+0x5A)
                // Aligned hits keep returning the containing dword for EXU lanes.
                if (data_sized_read)
                    data_hit_data = f_extract_sized(
                        data_mem[data_index][w], data_offset, i_data_size);
                else
                    data_hit_data = f_extract_word(data_mem[data_index][w], data_offset);
            end
        end
    end

    // Post-fill response must use pending_addr — live IFU/EXU addresses can change.
    // IO responses forward BIU rdata (never the hit mux, which would be 0).
    assign fill_resp_active = (state == S_RESP) & ~o_mem_valid;
    assign fill_resp_data   =
        ((!pending_code) && pending_sized_read) ?
        f_extract_sized(
            data_mem[fill_index][fill_way],
            pending_addr[LP_OFFSET_BITS - 1: 0],
            pending_size
        ) :
        f_extract_word(
            data_mem[fill_index][fill_way],
            pending_addr[LP_OFFSET_BITS - 1: 0]
        );
    assign o_code_data  = (fill_resp_active & pending_code) ? fill_resp_data : code_hit_data;
    assign o_data_rdata = (state == S_RESP && o_mem_valid) ? i_mem_rdata :
                          io_rdata_valid_r ? io_rdata_r :
                          (fill_resp_active & pending_data) ? fill_resp_data : data_hit_data;
    // BIU ready is a 1-cycle pulse; sample on rise so a leftover level from the
    // previous beat cannot corrupt fill beat0.
    assign mem_ready_rise  = i_mem_ready & ~mem_ready_q;
    assign read_spans_line = !i_data_write_enable && !i_data_io_access &&
                             ((data_size_word && data_offset == 5'd31) ||
                              (data_size_dword && data_offset >= 5'd29));
    assign split_read_data   = 32'({i_mem_rdata, split_read_first_r} >> {pending_addr[ 1: 0], 3'b000});
    assign served_data_match = i_data_valid && (served_addr_r == i_data_address) &&
                               (served_we_r == i_data_write_enable) && (o_mem_io == i_data_io_access);

    always_ff @(posedge clk or negedge rst_n) begin : ff_cache_ctrl
        integer s, w;
        if (~rst_n) begin
            state              <= S_IDLE;
            o_code_ready       <= 1'b0;
            o_data_ready       <= 1'b0;
            o_mem_valid        <= 1'b0;
            o_mem_write        <= 1'b0;
            o_mem_io           <= 1'b0;
            o_mem_code         <= 1'b0;
            o_mem_address      <= 32'h0;
            o_mem_wdata        <= 32'h0;
            o_mem_size         <= 2'b10;
            fill_beat          <= 5'd0;
            fill_way           <= 2'b00;
            fill_base_addr     <= 32'h0;
            fill_index         <= {LP_INDEX_BITS{1'b0}};
            fill_tag           <= {LP_TAG_BITS{1'b0}};
            pending_code       <= 1'b0;
            pending_data       <= 1'b0;
            pending_write      <= 1'b0;
            pending_addr       <= 32'h0;
            pending_size       <= 2'b10;
            pending_wdata      <= 32'h0;
            span2_pend_addr    <= 32'h0;
            span2_pend_wdata   <= 32'h0;
            span2_remaining_r  <= 3'd0;
            code_hit_accept_r  <= 1'b0;
            fill_gap_r         <= 2'd0;
            io_rdata_r         <= 32'h0;
            io_rdata_valid_r   <= 1'b0;
            io_req_accept_r    <= 1'b0;
            mem_ready_q        <= 1'b0;
            split_read_r       <= 1'b0;
            split_read_first_r <= 32'h0;
            served_addr_r      <= 32'h0;
            served_we_r        <= 1'b0;
            for (s = 0; s < LP_NUM_SETS; s = s + 1) begin
                lru_ptr[s] <= 2'b00;
                for (w = 0; w < LP_NUM_WAYS; w = w + 1) begin
                    valid_mem[s][w] <= 1'b0;
                    tag_mem[s][w]   <= {LP_TAG_BITS{1'b0}};
                end
            end
        end else begin
            o_code_ready <= 1'b0;
            o_data_ready <= 1'b0;
            mem_ready_q  <= i_mem_ready;
            if (i_invalidate_all | i_wbinvd) begin
                for (s = 0; s < LP_NUM_SETS; s = s + 1) begin
                    for (w = 0; w < LP_NUM_WAYS; w = w + 1) begin
                        valid_mem[s][w] <= 1'b0;
                    end
                end
            end
            if (~i_code_valid)
                code_hit_accept_r <= 1'b0;
            // New IO request only after master drops valid (level-held start).
            if (~i_data_valid)
                io_req_accept_r <= 1'b0;
            if (io_rdata_valid_r & o_data_ready)
                io_rdata_valid_r <= 1'b0;
            unique case (state)
                S_IDLE: begin
                    o_mem_valid <= 1'b0;
                    // 非 fill 事务（hit 写/write-miss 直达/IO）不携带 fill 归属——
                    // 默认清除，fill 分支随后覆盖；否则写事务排空完成时残留的
                    // pending_code 会误触发 code-fill 语义（见 S_RESP ready 门控）。
                    pending_code <= 1'b0;
                    pending_data <= 1'b0;
                    split_read_r <= 1'b0;
                    // Independent code/data hit checks: after code_hit_accept_r,
                    // fall through must NOT reuse code hit_data for a data load.
                    if (i_code_valid & code_hit & ~code_hit_accept_r) begin
                        o_code_ready        <= 1'b1;
                        code_hit_accept_r   <= 1'b1;
                        lru_ptr[code_index] <= code_hit_way;
                    end else if (i_data_valid && read_spans_line) begin
                        // Both aligned words are current in backing memory because writes are write-through.
                        if (!o_data_ready) begin
                            served_addr_r <= i_data_address;
                            served_we_r   <= 1'b0;
                            pending_addr  <= i_data_address;
                            pending_size  <= i_data_size;
                            split_read_r  <= 1'b1;
                            o_mem_valid   <= 1'b1;
                            o_mem_write   <= 1'b0;
                            o_mem_io      <= 1'b0;
                            o_mem_code    <= 1'b0;
                            o_mem_size    <= 2'b10;
                            o_mem_address <= {i_data_address[31: 2], 2'b00};
                            mem_ready_q   <= 1'b1;
                            state         <= S_RD_SPAN_FIRST;
                        end
                    end else if (i_data_valid && write_spans_word) begin
                        if (!o_data_ready) begin
                            if (data_hit)
                                data_mem[data_index][data_hit_way][data_offset[ 4: 2] * 32 +: 32] <=
                                    (f_extract_word(data_mem[data_index][data_hit_way], data_offset) &
                                     ~aligned_write_mask[31: 0]) | aligned_write_data[31: 0];
                            for (int way = 0; way < LP_NUM_WAYS; way++) begin
                                if (valid_mem[next_word_index][way] && tag_mem[next_word_index][way] == next_word_tag)
                                    data_mem[next_word_index][way][next_word_offset[ 4: 2] * 32 +: 32] <=
                                        (f_extract_word(data_mem[next_word_index][way], next_word_offset) &
                                         ~aligned_write_mask[63: 32]) | aligned_write_data[63: 32];
                            end
                            served_addr_r     <= i_data_address;
                            served_we_r       <= 1'b1;
                            o_mem_valid       <= 1'b1;
                            o_mem_write       <= 1'b1;
                            o_mem_io          <= 1'b0;
                            o_mem_code        <= 1'b0;
                            o_mem_size        <= (first_write_bytes == 3'd2) ? 2'b01 : 2'b00;
                            o_mem_address     <= i_data_address;
                            o_mem_wdata       <= i_data_wdata;
                            span2_pend_addr   <= i_data_address + {29'd0, first_write_bytes};
                            span2_pend_wdata  <= i_data_wdata >> {first_write_bytes, 3'b000};
                            span2_remaining_r <= write_byte_count - first_write_bytes;
                            fill_gap_r        <= 2'd0;
                            mem_ready_q       <= 1'b1;
                            state             <= S_WR_SPAN2;
                        end
                    end else if (i_data_valid & ~i_data_io_access & data_hit) begin
                        lru_ptr[data_index] <= data_hit_way;
                        if (i_data_write_enable) begin
                            served_addr_r <= i_data_address;
                            served_we_r   <= 1'b1;
                            data_mem[data_index][data_hit_way][data_offset[ 4: 2] * 32 +: 32] <=
                                (f_extract_word(data_mem[data_index][data_hit_way], data_offset) &
                                 ~aligned_write_mask[31: 0]) | aligned_write_data[31: 0];
                            o_mem_valid   <= 1'b1;
                            o_mem_write   <= 1'b1;
                            o_mem_io      <= 1'b0;
                            o_mem_code    <= 1'b0;
                            o_mem_size    <= i_data_size;
                            o_mem_address <= i_data_address;
                            o_mem_wdata   <= i_data_wdata;
                            mem_ready_q   <= 1'b1;
                            state         <= S_RESP;
                        end else begin
                            o_data_ready <= 1'b1;
                        end
                    end else if (i_data_valid & i_data_io_access & ~io_req_accept_r) begin
                        served_addr_r <= i_data_address;
                        served_we_r   <= i_data_write_enable;
                        o_mem_valid   <= 1'b1;
                        o_mem_write   <= i_data_write_enable;
                        o_mem_io      <= 1'b1;
                        o_mem_code    <= 1'b0;
                        o_mem_size    <= i_data_size;
                        o_mem_address <= i_data_address;
                        // IO devices sample low bytes of wdata; do not lane-shift.
                        o_mem_wdata     <= i_data_wdata;
                        io_req_accept_r <= 1'b1;
                        mem_ready_q     <= 1'b1;
                        state           <= S_RESP;
                    end else if (i_code_valid & ~code_hit) begin
                        served_addr_r  <= i_code_address;
                        served_we_r    <= 1'b0;
                        fill_way       <= lru_ptr[code_index];
                        fill_beat      <= 5'd0;
                        fill_base_addr <= {i_code_address[31: LP_OFFSET_BITS], {LP_OFFSET_BITS{1'b0}}};
                        fill_index     <= code_index;
                        fill_tag       <= code_tag;
                        pending_code   <= 1'b1;
                        pending_data   <= 1'b0;
                        pending_write  <= 1'b0;
                        pending_addr   <= i_code_address;
                        pending_size   <= 2'b10;
                        pending_wdata  <= 32'h0;
                        o_mem_valid    <= 1'b1;
                        o_mem_write    <= 1'b0;
                        o_mem_io       <= 1'b0;
                        o_mem_code     <= 1'b1;
                        o_mem_size     <= 2'b10;
                        o_mem_address  <= {i_code_address[31: LP_OFFSET_BITS], {LP_OFFSET_BITS{1'b0}}};
                        // Suppress leftover ready-rise from the prior BIU beat.
                        mem_ready_q <= 1'b1;
                        state       <= S_FILL_WAIT;
                    end else if (i_data_valid & ~i_data_io_access & i_data_write_enable) begin
                        served_addr_r <= i_data_address;
                        served_we_r   <= 1'b1;
                        // Write miss: write-through only (no allocate). Allocating a
                        // single dword and marking the line valid left sibling
                        // dwords stale (e.g. IVT[0x4C] after a store to 0x40).
                        o_mem_valid   <= 1'b1;
                        o_mem_write   <= 1'b1;
                        o_mem_io      <= 1'b0;
                        o_mem_code    <= 1'b0;
                        o_mem_size    <= i_data_size;
                        o_mem_address <= i_data_address;
                        o_mem_wdata   <= i_data_wdata;
                        mem_ready_q   <= 1'b1;
                        state         <= S_RESP;
                    end else if (i_data_valid & ~i_data_io_access & ~data_hit) begin
                        served_addr_r  <= i_data_address;
                        served_we_r    <= 1'b0;
                        fill_way       <= lru_ptr[data_index];
                        fill_beat      <= 5'd0;
                        fill_base_addr <= {i_data_address[31: LP_OFFSET_BITS], {LP_OFFSET_BITS{1'b0}}};
                        fill_index     <= data_index;
                        fill_tag       <= data_tag;
                        pending_code   <= 1'b0;
                        pending_data   <= 1'b1;
                        pending_write  <= 1'b0;
                        pending_addr   <= i_data_address;
                        pending_size   <= i_data_size;
                        pending_wdata  <= 32'h0;
                        o_mem_valid    <= 1'b1;
                        o_mem_write    <= 1'b0;
                        o_mem_io       <= 1'b0;
                        o_mem_code     <= 1'b0;
                        o_mem_size     <= 2'b10;
                        o_mem_address  <= {i_data_address[31: LP_OFFSET_BITS], {LP_OFFSET_BITS{1'b0}}};
                        mem_ready_q    <= 1'b1;
                        state          <= S_FILL_WAIT;
                    end
                end
                // Hold mem_valid until a rising ready for THIS request (ignores
                // leftover ready level from the previous BIU beat / hold cycle).
                S_FILL_WAIT: begin
                    o_mem_valid <= 1'b1;
                    if (mem_ready_rise) begin
                        data_mem[fill_index][fill_way][fill_beat * 32 +: 32] <= i_mem_rdata;
                        o_mem_valid                                          <= 1'b0;
                        if (fill_beat == 5'd7) begin
                            valid_mem[fill_index][fill_way] <= 1'b1;
                            tag_mem[fill_index][fill_way]   <= fill_tag;
                            lru_ptr[fill_index]             <= fill_way;
                            state                           <= S_RESP;
                        end else begin
                            fill_beat     <= fill_beat + 5'd1;
                            o_mem_address <= fill_base_addr + (({27'h0, fill_beat} + 32'd1) << 2);
                            fill_gap_r    <= 2'd0;
                            state         <= S_FILL_GAP;
                        end
                    end
                end
                S_FILL_GAP: begin
                    o_mem_valid <= 1'b0;
                    fill_gap_r  <= fill_gap_r + 2'd1;
                    if (fill_gap_done) begin
                        o_mem_valid <= 1'b1;
                        mem_ready_q <= 1'b1;
                        state       <= S_FILL_WAIT;
                    end
                end
                S_WR_SPAN2: begin
                    if (fill_gap_r != 2'd0) begin
                        fill_gap_r <= fill_gap_r + 2'd1;
                        if (fill_gap_done) begin
                            o_mem_valid       <= 1'b1;
                            o_mem_address     <= span2_pend_addr;
                            o_mem_wdata       <= span2_pend_wdata;
                            span2_pend_addr   <= span2_pend_addr + {29'd0, split_beat_bytes};
                            span2_pend_wdata  <= span2_pend_wdata >> {split_beat_bytes, 3'b000};
                            span2_remaining_r <= span2_remaining_r - split_beat_bytes;
                            mem_ready_q       <= 1'b1;
                            fill_gap_r        <= 2'd0;
                            if (span2_remaining_r == split_beat_bytes)
                                state <= S_RESP;
                        end
                    end else if (mem_ready_rise) begin
                        o_mem_valid <= 1'b0;
                        fill_gap_r  <= 2'd1;
                    end
                end
                S_RD_SPAN_FIRST: begin
                    if (mem_ready_rise) begin
                        split_read_first_r <= i_mem_rdata;
                        o_mem_valid        <= 1'b0;
                        fill_gap_r         <= 2'd0;
                        state              <= S_RD_SPAN_GAP;
                    end
                end
                S_RD_SPAN_GAP: begin
                    fill_gap_r <= fill_gap_r + 2'd1;
                    if (fill_gap_done) begin
                        o_mem_address <= o_mem_address + 32'd4;
                        o_mem_valid   <= 1'b1;
                        mem_ready_q   <= 1'b1;
                        state         <= S_RESP;
                    end
                end
                S_RESP: begin
                    // Same rise-only handshake as fill: a leftover ready level
                    // from the previous BIU beat must not complete this request.
                    if (o_mem_valid) begin
                        if (mem_ready_rise) begin
                            // Only latch rdata for reads. Store completion used to
                            // set io_rdata_valid with BIU write rdata (often 0), and
                            // that sticky value poisoned the next load (RET popped 0
                            // while stack[6ffc] still held the CALL return address).
                            if (~o_mem_write && served_data_match) begin
                                io_rdata_r       <= split_read_r ?
                                                    (pending_size_word ? {16'h0, split_read_data[15: 0]} :
                                                     split_read_data) : i_mem_rdata;
                                io_rdata_valid_r <= 1'b1;
                            end
                            // ready 归属修正（事务匹配）：排空完成只属「锁存时
                            // 所服务的那个请求」——cache 忙碌期间新请求只能等待，
                            // 旧实现无条件脉冲 o_data_ready 会被 lsu_access_memory
                            // 误认领为下一事务的完成，该 store/load 被静默丢弃
                            //（实测：warn_fn 返回地址 store 丢失 → ret 弹栈 0 →
                            // 重定向 0x0001 → #GP 死循环）。code fill 与地址/写
                            // 标志不匹配的排空一律不发数据侧 ready。
                            if (served_data_match && !pending_code) begin
                                o_data_ready     <= 1'b1;
                            end
                            o_mem_valid <= 1'b0;
                            state       <= S_IDLE;
                        end
                    end else begin
                        // Latch fill word so data ready is still valid after
                        // leaving S_RESP (fill_resp_active drops in IDLE).
                        if (pending_data) begin
                            io_rdata_r       <= fill_resp_data;
                            io_rdata_valid_r <= 1'b1;
                        end
                        if (pending_code) begin
                            o_code_ready      <= 1'b1;
                            code_hit_accept_r <= 1'b1;
                        end else if (i_data_valid &
                                     (served_addr_r == i_data_address) &
                                     (served_we_r == i_data_write_enable)) begin
                            o_data_ready <= 1'b1;
                        end
                        state <= S_IDLE;
                    end
                end
                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
