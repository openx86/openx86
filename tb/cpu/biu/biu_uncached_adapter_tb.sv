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
//  File       : biu_uncached_adapter_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Testbench: verifies direct code/data transactions, I/O pass-through and
//  unaligned/crossing memory read/write splitting of biu_uncached_adapter.
// ----------------------------------------------------------------------------
//  Description:
//  Verify uncached adapter reads/writes including unaligned splits
// ----------------------------------------------------------------------------
//  Test Objectives:
//    - Verify direct forwarding of code/data transactions by the uncached adapter
//    - Verify I/O pass-through and splitting of unaligned/crossing reads and writes
//  Test Flow:
//    1. Issue code and data read transactions and wait for completion
//    2. Verify byte/word/dword reads and crossing split beat counts
//    3. Verify aligned/unaligned write splitting and I/O write pass-through
//  Key Checkpoints:
//    - Split byte order and data are correct
//    - Code/data/I/O transactions have no timeouts
// ============================================================================

`timescale 1ns/1ns

module biu_uncached_adapter_tb;

    logic         clk;
    logic         rst_n;
    logic         code_valid;
    logic         code_ready;
    logic [31: 0] code_address;
    logic [31: 0] code_data;
    logic         data_valid;
    logic         data_ready;
    logic         data_write;
    logic         data_io;
    logic [ 1: 0] data_size;
    logic [31: 0] data_address;
    logic [31: 0] data_wdata;
    logic [31: 0] data_rdata;
    logic         mem_valid;
    logic         mem_ready;
    logic         mem_write;
    logic         mem_io;
    logic [ 1: 0] mem_size;
    logic [31: 0] mem_address;
    logic [31: 0] mem_wdata;
    logic [31: 0] mem_rdata;

    logic [ 7: 0] memory [0: 63];
    int           beat_count;
    logic         mem_ready_r;
    logic [31: 0] last_io_wdata;
    logic [31: 0] bus_dword;
    logic [31: 0] bus_lanes;
    logic [ 3: 0] bus_be_n;
    logic [31: 0] aligned_word_addr;

    // Free-running clock generator with a 1 ns half period.
    // Toggles clk continuously after each delay so synchronous stimulus and DUT sampling
    // are driven at a stable, deterministic rate throughout the simulation.
    always #1 clk = ~clk;

    biu_uncached_adapter dut (
        .i_code_valid        (code_valid),
        .o_code_ready        (code_ready),
        .i_code_address      (code_address),
        .o_code_data         (code_data),
        .i_data_valid        (data_valid),
        .o_data_ready        (data_ready),
        .i_data_write_enable (data_write),
        .i_data_io_access    (data_io),
        .i_data_size         (data_size),
        .i_data_address      (data_address),
        .i_data_wdata        (data_wdata),
        .o_data_rdata        (data_rdata),
        .o_mem_valid         (mem_valid),
        .i_mem_ready         (mem_ready),
        .o_mem_write         (mem_write),
        .o_mem_io            (mem_io),
        .o_mem_size          (mem_size),
        .o_mem_address       (mem_address),
        .o_mem_wdata         (mem_wdata),
        .i_mem_rdata         (mem_rdata),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    assign mem_ready = mem_ready_r;
    assign aligned_word_addr = {26'h0, mem_address[5: 2], 2'b00};
    assign bus_dword = {memory[aligned_word_addr + 32'd3],
                        memory[aligned_word_addr + 32'd2],
                        memory[aligned_word_addr + 32'd1],
                        memory[aligned_word_addr + 32'd0]};

    // Replicate the BIU burst controller lane/BE steering for memory writes.
    // Operation:
    //   - When mem_io, execute the guarded control/verification logic.
    always_comb begin
        if (mem_io) begin
            unique case (mem_size)
                2'b00:   bus_be_n = 4'b1110;
                2'b01:   bus_be_n = 4'b1100;
                default: bus_be_n = 4'b0000;
            endcase
        end else begin
            unique case (mem_size)
                2'b00: begin
                    unique case (mem_address[1: 0])
                        2'b00:   bus_be_n = 4'b1110;
                        2'b01:   bus_be_n = 4'b1101;
                        2'b10:   bus_be_n = 4'b1011;
                        default: bus_be_n = 4'b0111;
                    endcase
                end
                2'b01: begin
                    unique case (mem_address[1: 0])
                        2'b00:   bus_be_n = 4'b1100;
                        2'b01:   bus_be_n = 4'b1001;
                        2'b10:   bus_be_n = 4'b0011;
                        default: bus_be_n = 4'b0111;
                    endcase
                end
                default: bus_be_n = 4'b0000;
            endcase
        end
        if (mem_io) begin
            unique case (mem_size)
                2'b00:   bus_lanes = {24'h0, mem_wdata[7: 0]};
                2'b01:   bus_lanes = {16'h0, mem_wdata[15: 0]};
                default: bus_lanes = mem_wdata;
            endcase
        end else begin
            unique case (mem_size)
                2'b00:   bus_lanes = {24'h0, mem_wdata[7: 0]} << {mem_address[1: 0], 3'b000};
                2'b01:   bus_lanes = {16'h0, mem_wdata[15: 0]} << {mem_address[1: 0], 3'b000};
                default: bus_lanes = mem_wdata;
            endcase
        end
    end

    // BIU-style low-aligned read extraction.
    // Sensitivity: posedge clk or negedge rst_n.
    // Operation:
    //   - Evaluate ~rst_n and drive the corresponding conditional behavior.
    //   - Drive mem_rdata from 32'h0.
    //   - Drive last_io_wdata from 32'h0.
    //   - Evaluate mem_valid & ~mem_ready_r and drive the corresponding conditional behavior.
    //   - Drive beat_count from beat_count + 1.
    //   - Evaluate mem_write and drive the corresponding conditional behavior.
    always_ff @(posedge clk or negedge rst_n) begin : ff_mem_model
        if (~rst_n) begin
            mem_ready_r   <= 1'b0;
            mem_rdata     <= 32'h0;
            last_io_wdata <= 32'h0;
            beat_count    <= 0;
        end else begin
            mem_ready_r <= 1'b0;
            if (mem_valid & ~mem_ready_r) begin
                mem_ready_r <= 1'b1;
                beat_count  <= beat_count + 1;
                if (mem_write) begin
                    if (mem_io) begin
                        last_io_wdata <= bus_lanes;
                        mem_rdata     <= bus_lanes;
                    end else begin

                        // For block: Iterate over int lane = 0; lane < 4; lane++ to apply and verify each directed vector or element.
                        for (int lane = 0; lane < 4; lane++) begin
                            if (~bus_be_n[lane])
                                memory[aligned_word_addr + 32'(lane)] <= bus_lanes[lane * 8 +: 8];
                        end
                        mem_rdata <= bus_lanes;
                    end
                end else if (mem_io) begin
                    mem_rdata <= last_io_wdata;
                end else begin
                    unique case (mem_size)
                        2'b00: begin
                            unique case (mem_address[1: 0])
                                2'b00:   mem_rdata <= {24'h0, bus_dword[ 7: 0]};
                                2'b01:   mem_rdata <= {24'h0, bus_dword[15: 8]};
                                2'b10:   mem_rdata <= {24'h0, bus_dword[23: 16]};
                                default: mem_rdata <= {24'h0, bus_dword[31: 24]};
                            endcase
                        end
                        2'b01: begin
                            unique case (mem_address[1: 0])
                                2'b00:   mem_rdata <= {16'h0, bus_dword[15: 0]};
                                2'b01:   mem_rdata <= {16'h0, bus_dword[23: 8]};
                                2'b10:   mem_rdata <= {16'h0, bus_dword[31: 16]};
                                default: mem_rdata <= {24'h0, bus_dword[31: 24]};
                            endcase
                        end
                        default: mem_rdata <= bus_dword;
                    endcase
                end
            end
        end
    end

    // Wait for the code-port transaction to complete and capture its data.
    // Operation:
    //   - Loop while !code_ready && guard < 100 holds, stepping through the operation until completion.
    //   - Drive guard from guard + 1.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL code transaction timeout).
    //   - Advance to the next rising edge of the clock.
    task automatic wait_code_done(output logic [31: 0] value);
        int guard;
        begin
            guard = 0;

            // While block: Repeat the loop body while !code_ready && guard < 100 holds, advancing state each iteration until it fails.
            while (!code_ready && guard < 100) begin
                @(posedge clk);
                guard = guard + 1;
            end
            if (!code_ready)
                $fatal(1, "FAIL code transaction timeout");
            value = code_data;
            @(posedge clk);
        end
    endtask

    // Wait for the data-port transaction to complete and capture its data.
    // Operation:
    //   - Loop while !data_ready && guard < 100 holds, stepping through the operation until completion.
    //   - Drive guard from guard + 1.
    //   - Abort the simulation with $fatal when a protocol or data check fails (FAIL data transaction timeout).
    //   - Advance to the next rising edge of the clock.
    task automatic wait_data_done(output logic [31: 0] value);
        int guard;
        begin
            guard = 0;

            // While block: Repeat the loop body while !data_ready && guard < 100 holds, advancing state each iteration until it fails.
            while (!data_ready && guard < 100) begin
                @(posedge clk);
                guard = guard + 1;
            end
            if (!data_ready)
                $fatal(1, "FAIL data transaction timeout");
            value = data_rdata;
            @(posedge clk);
        end
    endtask

    // Main stimulus: verify byte/word/dword transfers and code/data port precedence.
    // Verification objectives:
    //   - Verify direct forwarding of code/data transactions by the uncached adapter
    //   - Verify I/O pass-through and splitting of unaligned/crossing reads and writes
    // Key checkpoints:
    //   - Split byte order and data are correct
    //   - Code/data/I/O transactions have no timeouts
    // Test sequence:
    //   - Drive the stimulus/control signals clk, rst_n, code_valid to their programmed values.
    //   - Drive code_address from 32'h0.
    //   - Drive the stimulus/control signals data_valid, data_write, data_io to their programmed values.
    //   - Drive data_size from 2'b00.
    //   - Drive data_address from 32'h0.
    //   - Drive data_wdata from 32'h0.
    //   - Iterate over int i = 0; i < 64; i++ to apply/check each directed vector or index.
    //   - Drive memory[0] from 8'hAA.
    //   - Drive memory[1] from 8'hBB.
    //   - Drive memory[2] from 8'hCC.
    initial begin
        logic [31: 0] result;
        int beat_start;
        clk          = 1'b0;
        rst_n        = 1'b0;
        code_valid   = 1'b0;
        code_address = 32'h0;
        data_valid   = 1'b0;
        data_write   = 1'b0;
        data_io      = 1'b0;
        data_size    = 2'b00;
        data_address = 32'h0;
        data_wdata   = 32'h0;

        // For block: Iterate over int i = 0; i < 64; i++ to apply and verify each directed vector or element.
        for (int i = 0; i < 64; i++)
            memory[i] = 8'h00;
        memory[0]  = 8'hAA;
        memory[1]  = 8'hBB;
        memory[2]  = 8'hCC;
        memory[3]  = 8'hDD;
        memory[4]  = 8'h11;
        memory[5]  = 8'h22;
        memory[6]  = 8'h33;
        memory[7]  = 8'h44;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk);

        // Code read returns the aligned dword.
        code_valid   = 1'b1;
        code_address = 32'h0000_0000;
        wait_code_done(result);
        code_valid = 1'b0;
        if (result !== 32'hDDCCBBAA)
            $fatal(1, "FAIL code read got=%h", result);

        // Byte read at offset 1 requests one aligned dword beat and returns it raw.
        beat_start   = beat_count;
        data_valid   = 1'b1;
        data_size    = 2'b00;
        data_address = 32'h0000_0001;
        wait_data_done(result);
        data_valid = 1'b0;
        if (result !== 32'hDDCCBBAA || (beat_count - beat_start) != 1)
            $fatal(1, "FAIL byte read result=%h beats=%0d", result, beat_count - beat_start);

        // Word read at offset 3 spans two dwords and returns low-aligned word.
        beat_start   = beat_count;
        data_valid   = 1'b1;
        data_size    = 2'b01;
        data_address = 32'h0000_0003;
        wait_data_done(result);
        data_valid = 1'b0;
        if (result[15: 0] !== 16'h11DD || (beat_count - beat_start) != 2)
            $fatal(1, "FAIL word crossing result=%h beats=%0d", result, beat_count - beat_start);

        // Unaligned dword read at offset 1 returns low-aligned dword.
        beat_start   = beat_count;
        data_valid   = 1'b1;
        data_size    = 2'b10;
        data_address = 32'h0000_0001;
        wait_data_done(result);
        data_valid = 1'b0;
        if (result !== 32'h11DDCCBB || (beat_count - beat_start) != 2)
            $fatal(1, "FAIL dword crossing result=%h beats=%0d", result, beat_count - beat_start);

        // Aligned word write at offset 2 stays a single beat.
        beat_start   = beat_count;
        data_valid   = 1'b1;
        data_write   = 1'b1;
        data_size    = 2'b01;
        data_address = 32'h0000_0022;
        data_wdata   = 32'h0000_BEEF;
        wait_data_done(result);
        data_valid = 1'b0;
        data_write = 1'b0;
        if (memory[34] !== 8'hEF || memory[35] !== 8'hBE || (beat_count - beat_start) != 1)
            $fatal(1, "FAIL aligned word write mem=%h,%h beats=%0d",
                   memory[34], memory[35], beat_count - beat_start);

        // Word write at offset 3 splits into two byte beats.
        beat_start   = beat_count;
        data_valid   = 1'b1;
        data_write   = 1'b1;
        data_size    = 2'b01;
        data_address = 32'h0000_0003;
        data_wdata   = 32'h0000_1234;
        wait_data_done(result);
        data_valid = 1'b0;
        data_write = 1'b0;
        if (memory[3] !== 8'h34 || memory[4] !== 8'h12 || (beat_count - beat_start) != 2)
            $fatal(1, "FAIL word split write mem=%h,%h beats=%0d",
                   memory[3], memory[4], beat_count - beat_start);

        // Unaligned dword write at offset 1 uses byte/word/byte beats.
        beat_start   = beat_count;
        data_valid   = 1'b1;
        data_write   = 1'b1;
        data_size    = 2'b10;
        data_address = 32'h0000_0015;
        data_wdata   = 32'h89AB_CDEF;
        wait_data_done(result);
        data_valid = 1'b0;
        data_write = 1'b0;

        // If block: Validate memory[21] !== 8'hEF || memory[22] !== 8'hCD || memory[23] !== 8'hAB || memory[24] !== 8'h89 || (beat_count - beat_start) != 3; abort or report an error when the condition is violated.
        if (memory[21] !== 8'hEF || memory[22] !== 8'hCD ||
            memory[23] !== 8'hAB || memory[24] !== 8'h89 || (beat_count - beat_start) != 3)
            $fatal(1, "FAIL dword split write mem=%h,%h,%h,%h beats=%0d",
                   memory[21], memory[22], memory[23], memory[24], beat_count - beat_start);

        // Dword writes starting at offsets 2 and 3 use two and three beats.
        for (int offset = 2; offset <= 3; offset++) begin
            beat_start   = beat_count;
            data_valid   = 1'b1;
            data_write   = 1'b1;
            data_size    = 2'b10;
            data_address = 32'd40 + 32'(offset);
            data_wdata   = 32'h7654_3210;
            wait_data_done(result);
            data_valid = 1'b0;
            data_write = 1'b0;
            if ({memory[43 + offset], memory[42 + offset], memory[41 + offset], memory[40 + offset]} !== data_wdata ||
                (beat_count - beat_start) != offset)
                $fatal(1, "FAIL: crossing dword offset=%0d beats=%0d", offset, beat_count - beat_start);
        end

        // I/O pass-through keeps payload in low bytes and does not split.
        beat_start   = beat_count;
        data_valid   = 1'b1;
        data_write   = 1'b1;
        data_io      = 1'b1;
        data_size    = 2'b01;
        data_address = 32'h0000_01F7;
        data_wdata   = 32'h0000_5A5A;
        wait_data_done(result);
        data_valid = 1'b0;
        data_write = 1'b0;
        data_io    = 1'b0;
        if (last_io_wdata !== 32'h0000_5A5A || (beat_count - beat_start) != 1)
            $fatal(1, "FAIL io write wdata=%h beats=%0d", last_io_wdata, beat_count - beat_start);

        // An IFU flush on the completion cycle must not acknowledge the old
        // fetch or allow its data to be consumed by the next fetch.
        @(negedge clk);
        code_valid   = 1'b1;
        code_address = 32'h0000_0000;
        repeat (10) begin
            @(negedge clk);
            if (mem_ready)
                break;
        end
        if (!mem_ready || mem_address != 32'h0000_0000)
            $fatal(1, "FAIL: missing outstanding fetch");
        code_valid = 1'b0;
        @(negedge clk);
        if (code_ready)
            $fatal(1, "FAIL: canceled fetch acknowledged on completion");
        code_valid   = 1'b1;
        code_address = 32'h0000_0004;
        wait_code_done(result);
        code_valid = 1'b0;
        if (result !== 32'h44332212)
            $fatal(1, "FAIL: new fetch after cancellation got=%h", result);

        $display("PASS biu_uncached_adapter_tb");
        $finish;
    end

endmodule
