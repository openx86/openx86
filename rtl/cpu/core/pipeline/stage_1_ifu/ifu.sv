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
//  File       : ifu.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Instruction fetch unit that issues code reads through the MMU, assembles
//  the instruction byte stream and feeds the decoder.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_code_ready, i_code_data_read,
//  i_mmu_req_ready, i_mmu_physical_address, i_mmu_segment_fault,
//  i_mmu_page_fault, i_mmu_fault_present, among others.
//
//  The output interface includes o_code_valid, o_code_address,
//  o_mmu_req_valid, o_mmu_effective_address, o_instruction,
//  o_instruction_valid, o_segment_fault, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates eip_r, started_r, fetch_active_r, fetch_code_phase,
//  fetch_word_idx_r, fetch_instruction_ready_r, fetch_instruction,
//  fetch_skip_r, fetch_eip_r, fetch_push_bytes_r, among others.
//
//  Selection logic uses case decoding on fetch_word_idx_r.
//
//  Continuous assignments include o_mmu_req_valid = fetch_need_mmu;
//  o_mmu_effective_address = fetch_linear_addr; o_code_valid = fetch_active_r
//  & fetch_code_phase; o_code_address = i_mmu_physical_address; o_instruction
//  = fifo_window.
//
//  Instruction fetch FSM: advance EIP, assemble the fetch window, and latch
//  segment/page fault state.
//
//  Clocked updates include eip_r <= i_reload_eip_value; fetch_eip_r <=
//  {i_reload_eip_value[31: 2], 2'b00}; eip_r <= i_initial_eip; fetch_eip_r <=
//  fetch_eip_next; fetch_skip_r <= fetch_eip_next[ 1: 0]; fetch_push_bytes_r
//  <= fetch_push_bytes.
//
//  The module instantiates fifo (u_stage_1_ifu_fifo).
//
//  Instruction fetch FSM: advance EIP, assemble the fetch window, and latch
//  segment/page fault state.
//
//  Interface control equations include o_instruction_valid = ifu_valid.
// ============================================================================

`include "openx86_defs.h.sv"

module ifu (
    // =========================
    // instruction fetch bus interface
    // =========================
    output logic               o_code_valid, // Indicates a valid code transfer
    input  logic               i_code_ready, // Indicates readiness for code
    output logic [31: 0]       o_code_address, // Code address
    input  logic [31: 0]       i_code_data_read, // Code read data

    // =========================
    // MMU translation interface
    // =========================
    output logic               o_mmu_req_valid, // Indicates a valid MMU request transfer
    output logic [31: 0]       o_mmu_effective_address, // MMU effective address
    input  logic               i_mmu_req_ready, // Indicates readiness for MMU request
    input  logic [31: 0]       i_mmu_physical_address, // MMU physical address
    input  logic               i_mmu_segment_fault, // MMU segment fault
    input  logic               i_mmu_page_fault, // MMU page fault
    input  logic               i_mmu_fault_present, // MMU fault present
    input  logic [31: 0]       i_mmu_fault_linear_address, // MMU fault linear address

    // =========================
    // CPU execution context
    // =========================
    input  logic               i_protected_mode, // Protected mode
    input  logic [5: 0][63: 0] i_segment_descriptor, // Segment descriptor

    // =========================
    // IFU control
    // =========================
    input  logic               i_start, // Start
    input  logic [31: 0]       i_initial_eip, // Initial instruction pointer
    input  logic               i_reload_eip, // Reload instruction pointer
    input  logic [31: 0]       i_reload_eip_value, // Reload instruction pointer value

    // =========================
    // IFU to DEC handshake
    // =========================
    output logic [15: 0][7: 0] o_instruction, // Instruction
    output logic               o_instruction_valid, // Indicates a valid instruction transfer
    output logic               o_segment_fault, // Segment fault
    output logic               o_page_fault, // Page fault
    output logic [31: 0]       o_fault_linear_address, // Fault linear address
    output logic [5: 0]        o_fifo_count, // FIFO count
    output logic [31: 0]       o_eip, // Instruction pointer
    input  logic               i_dec_ready, // Indicates readiness for decode
    input  logic               i_dec_fire, // Decode fire
    input  logic [3: 0]        i_dec_consume_bytes, // Number of bytes for decode consume
    input  logic               i_dec_error, // Decode error
    input  logic               i_stall, // Stall

    // =========================
    // clock and reset
    // =========================
    input  logic               clk, // Module clock
    input  logic               rst_n // Active-low reset
);

    // Clear prefetch on control-flow redirect so decode does not drain stale bytes.

    // ============================================================
    // IFU state registers
    // ============================================================
    logic [31: 0] eip_r;
    logic         started_r;
    logic         fetch_active_r;
    logic         fetch_code_phase;
    logic [ 2: 0] fetch_word_idx_r;
    logic         fetch_instruction_ready_r;
    logic         segment_fault_r;
    logic         page_fault_r;
    logic [31: 0] fault_linear_r;

    // ============================================================
    // fetch control signals
    // ============================================================

    logic [31: 0][ 7: 0] fetch_instruction;
    logic                fetch_instruction_ready;
    logic [ 1: 0]        fetch_skip_r;
    wire logic [ 2: 0]        fetch_last_word = (|fetch_skip_r) ? 3'd5 : 3'd3;
    logic [ 4: 0]        fetch_push_bytes_r;
    logic [31: 0][ 7: 0] fetch_push_data;
    logic [31: 0]        fetch_eip_r;
    // 16-bit code segment (real mode or protected-mode D=0 segment): EIP wraps within the 64 KB segment (8086/286 behavior).
    // Otherwise execution would run past 0xFFFF into out-of-segment garbage (the root cause of the FreeDOS boot sector runaway).
    wire logic                 eip_wrap16 = ~(i_protected_mode &
                          i_segment_descriptor[`index_reg_seg__CS][22]);

    // ============================================================
    // FIFO signals
    // ============================================================
    logic [15: 0][ 7: 0] fifo_window;
    logic [ 5: 0]        fifo_count;
    logic                fifo_push_ready;
    logic                fifo_pop_ready;
    logic                fifo_full;
    logic                fifo_empty;
    logic                fifo_refill_clear;

    // ============================================================
    // decode interface signals
    // ============================================================
    wire logic                ifu_valid = (fifo_count >= 6'd15);
    wire logic [ 5: 0]        dec_consume_bytes_ext = {2'b0, i_dec_consume_bytes};

    // ============================================================
    // MMU request gating and signals
    // ============================================================
    wire logic         fetch_need_mmu = fetch_active_r & ~fetch_code_phase;
    wire logic [31: 0] fetch_base_aligned = {fetch_eip_r[31: 2], 2'b00};

    // Prefetch appends at eip+fifo_count. Do not clear leftovers — they remain
    // a valid prefix of the instruction stream.
    // skip=0 → 4 dwords (16B) so EIP=FFF0 does not fetch past BIOS at 0x100000.
    // skip!=0 → 6 dwords (24B raw).
    wire logic [15: 0] fetch_eip_next_16 = eip_r[15: 0] + {10'h0, fifo_count};
    wire logic [ 5: 0] fifo_free_count = 6'd32 - fifo_count;
    wire logic [ 4: 0] fetch_empty_push_bytes = (|eip_r[ 1: 0]) ?
                                    (5'd24 - {3'b0, eip_r[ 1: 0]}) : 5'd16;
    wire logic [ 4: 0] fetch_append_push_bytes = (fifo_free_count < 6'd16) ?
                                     fifo_free_count[ 4: 0] : 5'd16;
    wire logic [31: 0]        fetch_eip_next = eip_wrap16 ? {16'h0, fetch_eip_next_16} :
                                                            (eip_r + {26'h0, fifo_count});
    wire logic [31: 0] fetch_linear_addr = fetch_base_aligned + {27'h0, fetch_word_idx_r, 2'b00};
    assign o_mmu_req_valid         = fetch_need_mmu;
    assign o_mmu_effective_address = fetch_linear_addr;
    // Empty fill: take all useful bytes from the burst. Append fill: up to 16B.
    wire logic [ 4: 0] fetch_push_bytes = fifo_empty ? fetch_empty_push_bytes :
                                                       fetch_append_push_bytes;

    always_comb begin
        for (int unsigned i = 0; i < 32; i++) begin
            fetch_push_data[i] = fetch_instruction[{4'b0, fetch_skip_r} + 6'(i)];
        end
    end

    // ============================================================
    // fetch control assignments
    // ============================================================
    // Append when the window may run short and the FIFO has room.
    // Wait for ~stall so IFU refill does not contend with EXU data loads.
    // Fetch initiation is blocked on a reload cycle: eip_r/fifo_count still hold old values, and fetch_eip_r would be
    // poisoned by the stale sum (the later assignment overrides the reload branch), pushing stale bytes into the FIFO and skewing decode
    // (the INT10 stub once started decoding at 0x9203 instead of 0x9200 for this reason).
    wire logic         fetch_request = started_r & i_start & ~fetch_active_r &
                                     ~fetch_instruction_ready_r & ~i_stall &
                                     ~i_reload_eip &
                                     (fifo_empty | (fifo_count < 6'd15)) &
                                     (fifo_free_count >= 6'd4);
    assign fifo_refill_clear       = 1'b0;
    assign fetch_instruction_ready = fetch_instruction_ready_r;

    assign o_code_valid   = fetch_active_r & fetch_code_phase;
    assign o_code_address = i_mmu_physical_address;

    // ============================================================
    // decode interface assignments
    // ============================================================

    assign o_instruction          = fifo_window;
    assign o_instruction_valid    = ifu_valid;
    assign o_segment_fault        = segment_fault_r;
    assign o_page_fault           = page_fault_r;
    assign o_fault_linear_address = fault_linear_r;
    assign o_fifo_count           = fifo_count;
    assign o_eip                  = eip_r;

    // Functional block: Instruction fetch FSM: advance EIP, assemble the fetch window, and latch segment/page fault state.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            eip_r                     <= 32'h0000_0000;
            started_r                 <= 1'b0;
            fetch_active_r            <= 1'b0;
            fetch_code_phase          <= 1'b0;
            fetch_word_idx_r          <= 3'b000;
            fetch_instruction_ready_r <= 1'b0;
            fetch_instruction         <= '0;
            fetch_skip_r              <= 2'b00;
            fetch_eip_r               <= 32'h0;
            fetch_push_bytes_r        <= 5'd0;
            segment_fault_r           <= 1'b0;
            page_fault_r              <= 1'b0;
            fault_linear_r            <= 32'h0;
        end else if (i_reload_eip) begin
            eip_r                     <= i_reload_eip_value;
            started_r                 <= 1'b1;
            fetch_active_r            <= 1'b0;
            fetch_code_phase          <= 1'b0;
            fetch_word_idx_r          <= 3'b000;
            fetch_instruction_ready_r <= 1'b0;
            fetch_skip_r              <= 2'b00;
            // fetch_eip_r must follow the reload EIP: clearing it to 0 makes the first burst after reload fetch from
            // PA 0 (IVT zero bytes), shifting the FIFO head by 3 bytes so the handler is decoded mid-instruction.
            fetch_eip_r        <= {i_reload_eip_value[31: 2], 2'b00};
            fetch_push_bytes_r <= 5'd0;
            segment_fault_r    <= 1'b0;
            page_fault_r       <= 1'b0;
            fault_linear_r     <= 32'h0;
        end else begin
            fetch_instruction_ready_r <= 1'b0;

            if (~started_r && i_start) begin
                eip_r     <= i_initial_eip;
                started_r <= 1'b1;
            end else if (i_dec_fire) begin
                // EIP advance and instruction FIFO pop (gated by i_dec_fire & ~reload) must share the same
                // consumption event; previously an extra ~i_stall gate was added only to EIP advance, so on a stalled fire cycle EIP
                // lagged behind the pop and the next EIP calculation lost the current instruction's byte count.
                eip_r <= eip_wrap16 ?
                         {16'h0, eip_r[15: 0] + {12'h0, i_dec_consume_bytes}} :
                         (eip_r + {28'h0, i_dec_consume_bytes});
            end

            if (fetch_request) begin
                fetch_active_r     <= 1'b1;
                fetch_code_phase   <= 1'b0;
                fetch_word_idx_r   <= 3'b000;
                fetch_eip_r        <= fetch_eip_next;
                fetch_skip_r       <= fetch_eip_next[ 1: 0];
                fetch_push_bytes_r <= fetch_push_bytes;
                fetch_instruction  <= '0;
            end

            if (fetch_active_r) begin
                if (~fetch_code_phase) begin
                    if (i_mmu_req_ready) begin
                        if (i_mmu_segment_fault) begin
                            fetch_active_r            <= 1'b0;
                            fetch_instruction_ready_r <= 1'b0;
                            segment_fault_r           <= 1'b1;
                            fault_linear_r            <= i_mmu_fault_linear_address;
                        end else if (i_mmu_page_fault) begin
                            fetch_active_r            <= 1'b0;
                            fetch_instruction_ready_r <= 1'b0;
                            page_fault_r              <= 1'b1;
                            fault_linear_r            <= i_mmu_fault_linear_address;
                        end else begin
                            fetch_code_phase <= 1'b1;
                        end
                    end
                end else if (i_code_ready) begin
                    fetch_code_phase <= 1'b0;
                    unique case (fetch_word_idx_r)
                    3'd0: begin
                        fetch_instruction[0] <= i_code_data_read[ 7: 0];
                        fetch_instruction[1] <= i_code_data_read[15: 8];
                        fetch_instruction[2] <= i_code_data_read[23: 16];
                        fetch_instruction[3] <= i_code_data_read[31: 24];
                    end
                    3'd1: begin
                        fetch_instruction[4] <= i_code_data_read[ 7: 0];
                        fetch_instruction[5] <= i_code_data_read[15: 8];
                        fetch_instruction[6] <= i_code_data_read[23: 16];
                        fetch_instruction[7] <= i_code_data_read[31: 24];
                    end
                    3'd2: begin
                        fetch_instruction[8]  <= i_code_data_read[ 7: 0];
                        fetch_instruction[9]  <= i_code_data_read[15: 8];
                        fetch_instruction[10] <= i_code_data_read[23: 16];
                        fetch_instruction[11] <= i_code_data_read[31: 24];
                    end
                    3'd3: begin
                        fetch_instruction[12] <= i_code_data_read[ 7: 0];
                        fetch_instruction[13] <= i_code_data_read[15: 8];
                        fetch_instruction[14] <= i_code_data_read[23: 16];
                        fetch_instruction[15] <= i_code_data_read[31: 24];
                    end
                    3'd4: begin
                        fetch_instruction[16] <= i_code_data_read[ 7: 0];
                        fetch_instruction[17] <= i_code_data_read[15: 8];
                        fetch_instruction[18] <= i_code_data_read[23: 16];
                        fetch_instruction[19] <= i_code_data_read[31: 24];
                    end
                    3'd5: begin
                        fetch_instruction[20] <= i_code_data_read[ 7: 0];
                        fetch_instruction[21] <= i_code_data_read[15: 8];
                        fetch_instruction[22] <= i_code_data_read[23: 16];
                        fetch_instruction[23] <= i_code_data_read[31: 24];
                    end
                    3'd6: begin
                        fetch_instruction[24] <= i_code_data_read[ 7: 0];
                        fetch_instruction[25] <= i_code_data_read[15: 8];
                        fetch_instruction[26] <= i_code_data_read[23: 16];
                        fetch_instruction[27] <= i_code_data_read[31: 24];
                    end
                    default: begin
                        fetch_instruction[28] <= i_code_data_read[ 7: 0];
                        fetch_instruction[29] <= i_code_data_read[15: 8];
                        fetch_instruction[30] <= i_code_data_read[23: 16];
                        fetch_instruction[31] <= i_code_data_read[31: 24];
                    end
                    endcase

                    if (fetch_word_idx_r == fetch_last_word) begin
                        fetch_active_r            <= 1'b0;
                        fetch_instruction_ready_r <= 1'b1;
                        segment_fault_r           <= 1'b0;
                        page_fault_r              <= 1'b0;
                    end else begin
                        fetch_word_idx_r <= fetch_word_idx_r + 3'd1;
                    end
                end
            end
        end
    end

    fifo #(
        .P_DEPTH      (32),
        .P_WINDOW     (16),
        .P_PUSH_MAX   (32),
        .P_DATA_WIDTH (8)
    ) u_stage_1_ifu_fifo (
        .i_push_valid  (fetch_instruction_ready & ~i_reload_eip),
        .i_push_data   (fetch_push_data),
        .i_push_bytes  ({1'b0, fetch_push_bytes_r}),
        .o_push_ready  (fifo_push_ready),
        .i_pop_valid   (i_dec_fire & ~i_reload_eip & ~fifo_refill_clear),
        .i_pop_bytes   (dec_consume_bytes_ext),
        .o_pop_ready   (fifo_pop_ready),
        .o_window_data (fifo_window),
        .o_count       (fifo_count),
        .o_full        (fifo_full),
        .o_empty       (fifo_empty),
        .i_clear       (i_reload_eip | fifo_refill_clear),
        .clk           (clk),
        .rst_n         (rst_n)
    );

    /* verilator lint_off UNUSEDSIGNAL */
    wire logic unused_ifu = fifo_push_ready ^ fifo_pop_ready ^ fifo_full ^ i_dec_ready ^ i_dec_error ^
        i_mmu_fault_present;
    /* verilator lint_on UNUSEDSIGNAL */

endmodule
