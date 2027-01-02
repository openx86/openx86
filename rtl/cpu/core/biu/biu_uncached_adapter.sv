// ============================================================================
//  Copyright (c) 2026 OpenX86
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//
// ----------------------------------------------------------------------------
//  File       : biu_uncached_adapter.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Adapter between the CPU code/data request ports and the single-beat BIU
//  port without any cache. Memory reads are issued as aligned dword beats
//  (splitting crossing operands and assembling them low-aligned), memory
//  writes crossing a dword boundary are split into byte beats, and I/O
//  accesses pass through as single unshifted beats.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_code_valid, i_code_address, i_data_valid,
//  i_data_write_enable, i_data_io_access, i_data_size, i_data_address, among
//  others.
//
//  The output interface includes o_code_ready, o_code_data, o_data_ready,
//  o_data_rdata, o_mem_valid, o_mem_write, o_mem_io, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates busy_r, req_code_r, req_write_r, req_io_r, req_size_r,
//  req_addr_r, req_wdata_r, beat_idx_r, first_dword_r, code_data_r, among
//  others.
//
//  Selection logic uses case decoding on index.
//
//  Continuous assignments include o_code_ready = code_ready_r; o_code_data =
//  code_data_r; o_data_ready = data_ready_r; o_data_rdata = data_rdata_r;
//  req_off = req_addr_r[1: 0].
//
//  Helper functions used by the module include f_byte_lane.
//
//  Extract one byte lane from a 32-bit word by index.
//
//  Uncached adapter FSM: sequence code/data beats, buffer wide accesses, and
//  discard orphan completions.
//
//  Clocked updates include req_addr_r <= i_code_address; req_write_r <=
//  i_data_write_enable; req_io_r <= i_data_io_access; req_size_r <=
//  i_data_size; req_addr_r <= i_data_address; req_wdata_r <= i_data_wdata.
//
//  Uncached adapter FSM: sequence code/data beats, buffer wide accesses, and
//  discard orphan completions.
// ============================================================================

module biu_uncached_adapter (
    // =========================
    // CPU-side code port
    // =========================
    input  logic         i_code_valid, // Indicates a valid code transfer
    output logic         o_code_ready, // Indicates readiness for code
    input  logic [31: 0] i_code_address, // Code address
    output logic [31: 0] o_code_data, // Code data
    // =========================
    // CPU-side data port
    // =========================
    input  logic         i_data_valid, // Indicates a valid data transfer
    output logic         o_data_ready, // Indicates readiness for data
    input  logic         i_data_write_enable, // Enables data write
    input  logic         i_data_io_access, // Data I/O access
    input  logic [1: 0]  i_data_size, // Data size
    input  logic [31: 0] i_data_address, // Data address
    input  logic [31: 0] i_data_wdata, // Data write data
    output logic [31: 0] o_data_rdata, // Data read data
    // =========================
    // BIU single-beat port
    // =========================
    output logic         o_mem_valid, // Indicates a valid memory transfer
    input  logic         i_mem_ready, // Indicates readiness for memory
    output logic         o_mem_write, // Memory write
    output logic         o_mem_io, // Memory I/O
    output logic [1: 0]  o_mem_size, // Memory size
    output logic [31: 0] o_mem_address, // Memory address
    output logic [31: 0] o_mem_wdata, // Memory write data
    input  logic [31: 0] i_mem_rdata, // Memory read data
    // =========================
    // clock and reset
    // =========================
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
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
    wire logic [ 1: 0] req_off = req_addr_r[1: 0];
    wire logic [ 2: 0] req_nbytes = (req_size_r == 2'b00) ? 3'd1 :
                         (req_size_r == 2'b01) ? 3'd2 : 3'd4;
    wire logic [ 2: 0] req_off_sum = {1'b0, req_off} + req_nbytes;
    wire logic         req_crosses = ~req_io_r & (req_off_sum > 3'd4);
    wire logic [31: 0] aligned_addr = {req_addr_r[31: 2], 2'b00};
    wire logic [31: 0] next_dword_addr = aligned_addr + 32'd4;
    wire logic [31: 0] beat_address = req_addr_r + {29'h0, beat_idx_r};
    wire logic [31: 0] beat_write_data = req_wdata_r >> {beat_idx_r[1:0], 3'b000};
    wire logic [ 2: 0] beat_bytes = (!beat_address[0] && req_nbytes - beat_idx_r >= 3'd2) ? 3'd2 : 3'd1;
    wire logic [63: 0] cross_read_wide = {i_mem_rdata, first_dword_r} >> {req_off, 3'b000};
    wire logic [31: 0] cross_read_data = cross_read_wide[31: 0];
    wire logic         can_accept = ~busy_r & ~code_ready_r & ~data_ready_r;
    wire logic         accept_data = can_accept & i_data_valid &
                         (~i_code_valid | prefer_data_r);
    wire logic         accept_code = can_accept & i_code_valid & ~accept_data;
    wire logic         last_cross_beat = beat_idx_r + beat_bytes == req_nbytes;


    assign o_code_ready = code_ready_r;
    assign o_code_data  = code_data_r;
    assign o_data_ready = data_ready_r;
    assign o_data_rdata = data_rdata_r;

    // BIU beat selection: code and I/O are single beats, memory reads are
    // always aligned dword reads, and crossing writes use aligned byte/word beats.
    always_comb begin
        o_mem_valid   = busy_r;
        o_mem_write   = req_write_r;
        o_mem_io      = req_io_r;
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
            o_mem_size    = (beat_bytes == 3'd2) ? 2'b01 : 2'b00;
            o_mem_address = beat_address;
            o_mem_wdata   = (beat_bytes == 3'd2) ? {16'h0, beat_write_data[15:0]} :
                                                   {24'h0, beat_write_data[7:0]};
        end
    end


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

            // Orphan transaction handling (code port only): an IFU far jump or exception flush cancels the fetch
            // batch while an in-flight request has already been accepted here; forwarding its completion pulse would be mistakenly claimed by
            // word0 of the new batch (observed to skew the fetch byte stream, corrupt decoding, and cause a #NP hang),
            // therefore a code request whose requester drops valid while in flight is treated as an orphan and its completion pulse is swallowed.
            // The data port does not swallow orphan completions: the pipeline mux temporarily hides
            // in-flight EXU requests during EIU/SLU preemption (legal; EXU retries later), and swallowing the pulse here would
            // permanently lose the final beat of pusha/INT sequences (observed to drop SP updates,
            // misalign stack frames, and make the FreeDOS boot sector read an all-zero DAP).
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
                    // A flush coincident with completion is also an orphan.
                    code_ready_r <= !orphan_r && i_code_valid;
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
                        beat_idx_r <= beat_idx_r + beat_bytes;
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
