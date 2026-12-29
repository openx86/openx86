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
//  File       : sdram_controller_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for the SDRAM controller checking behavioral and
//  PHY access paths against the SDRAM device model.
// ----------------------------------------------------------------------------
//  Description:
//  SDRAM behavioral and PHY access verification
// ============================================================================

`timescale 1ns/1ns
`include "devices_model/sdram/is42s16320b_model.svh"

module sdram_controller_tb;
    logic         clk;
    logic         rst_n;
    logic         en;
    logic         we;
    logic [23: 0] addr;
    logic [31: 0] wdata;
    logic [ 3: 0] be_n;
    logic [31: 0] rdata;
    logic         ready;
    logic         busy;
    logic [31: 0] phy_rdata;
    logic         phy_ready;
    logic         phy_busy;
    logic [31: 0] small_rdata;
    logic         small_ready;
    logic         small_busy;
    logic         phy_clk;
    logic         cke;
    logic         cs_n;
    logic         ras_n;
    logic         cas_n;
    logic         we_n;
    logic [ 1: 0] ba;
    logic [12: 0] a;
    logic [ 1: 0] dqm;
    logic [15: 0] dq_out;
    logic [15: 0] dq_in;
    logic         dq_oe;
    logic [ 1: 0] model_oe;
    logic [ 7: 0] expected_mem [0: 16777215];
    logic         check_small;
    int           refresh_count;
    int           refresh_age;
    int           transactions;
    int           active_count;

    always #5 clk = ~clk;

    sdram_controller #(
        .P_INIT_WAIT_CYCLES (4),
        .P_BEHAVIORAL_MEM   (1'b1),
        .P_BEHAVIORAL_WORDS (4194304),
        .P_T_RP             (4),
        .P_T_RCD            (3),
        .P_T_WR             (3),
        .P_CAS              (3),
        .P_REFRESH_CYCLES   (80)
    ) behavioral (
        .i_en                          (en),
        .i_we                          (we),
        .i_addr_off                    (addr),
        .i_wdata                       (wdata),
        .i_be_n                        (be_n),
        .o_rdata                       (rdata),
        .o_ready                       (ready),
        .o_busy                        (busy),
        .o_sdram_controller_phy_clk    (),
        .o_sdram_controller_phy_cke    (),
        .o_sdram_controller_phy_cs_n   (),
        .o_sdram_controller_phy_ras_n  (),
        .o_sdram_controller_phy_cas_n  (),
        .o_sdram_controller_phy_we_n   (),
        .o_sdram_controller_phy_ba     (),
        .o_sdram_controller_phy_a      (),
        .o_sdram_controller_phy_dqm    (),
        .o_sdram_controller_phy_dq_out (),
        .o_sdram_controller_phy_dq_oe  (),
        .i_sdram_controller_phy_dq_in  (16'h0000),
        .clk                           (clk),
        .rst_n                         (rst_n)
    );

    sdram_controller #(
        .P_INIT_WAIT_CYCLES (4),
        .P_BEHAVIORAL_MEM   (1'b0),
        .P_T_RP             (4),
        .P_T_RCD            (3),
        .P_T_WR             (3),
        .P_CAS              (3),
        .P_REFRESH_CYCLES   (80)
    ) physical (
        .i_en                          (en),
        .i_we                          (we),
        .i_addr_off                    (addr),
        .i_wdata                       (wdata),
        .i_be_n                        (be_n),
        .o_rdata                       (phy_rdata),
        .o_ready                       (phy_ready),
        .o_busy                        (phy_busy),
        .o_sdram_controller_phy_clk    (phy_clk),
        .o_sdram_controller_phy_cke    (cke),
        .o_sdram_controller_phy_cs_n   (cs_n),
        .o_sdram_controller_phy_ras_n  (ras_n),
        .o_sdram_controller_phy_cas_n  (cas_n),
        .o_sdram_controller_phy_we_n   (we_n),
        .o_sdram_controller_phy_ba     (ba),
        .o_sdram_controller_phy_a      (a),
        .o_sdram_controller_phy_dqm    (dqm),
        .o_sdram_controller_phy_dq_out (dq_out),
        .o_sdram_controller_phy_dq_oe  (dq_oe),
        .i_sdram_controller_phy_dq_in  (dq_in),
        .clk                           (clk),
        .rst_n                         (rst_n)
    );

    // A non-power-of-two depth also checks bounds and truncated indices.
    sdram_controller #(
        .P_INIT_WAIT_CYCLES (4),
        .P_BEHAVIORAL_MEM   (1'b1),
        .P_BEHAVIORAL_WORDS (5),
        .P_T_RP             (4),
        .P_T_RCD            (3),
        .P_T_WR             (3),
        .P_CAS              (3),
        .P_REFRESH_CYCLES   (80)
    ) small_dut (
        .i_en                          (en),
        .i_we                          (we),
        .i_addr_off                    (addr),
        .i_wdata                       (wdata),
        .i_be_n                        (be_n),
        .o_rdata                       (small_rdata),
        .o_ready                       (small_ready),
        .o_busy                        (small_busy),
        .o_sdram_controller_phy_clk    (),
        .o_sdram_controller_phy_cke    (),
        .o_sdram_controller_phy_cs_n   (),
        .o_sdram_controller_phy_ras_n  (),
        .o_sdram_controller_phy_cas_n  (),
        .o_sdram_controller_phy_we_n   (),
        .o_sdram_controller_phy_ba     (),
        .o_sdram_controller_phy_a      (),
        .o_sdram_controller_phy_dqm    (),
        .o_sdram_controller_phy_dq_out (),
        .o_sdram_controller_phy_dq_oe  (),
        .i_sdram_controller_phy_dq_in  (16'h0000),
        .clk                           (clk),
        .rst_n                         (rst_n)
    );

    is42s16320b_model #(
        .P_TRCD (3),
        .P_TRP  (4),
        .P_TRAS (5),
        .P_TRC  (8),
        .P_TRFC (3),
        .P_TWR  (3),
        .P_TMRD (2)
    ) memory (
        .i_addr  (a),
        .i_ba    (ba),
        .i_cke   (cke),
        .i_cs_n  (cs_n),
        .i_ras_n (ras_n),
        .i_cas_n (cas_n),
        .i_we_n  (we_n),
        .i_dqm   (dqm),
        .i_dq    (dq_out),
        .i_dq_oe (dq_oe),
        .o_dq    (dq_in),
        .o_dq_oe (model_oe),
        .clk     (phy_clk),
        .rst_n   (rst_n)
    );

    // Lane 2/3 at an odd halfword precedes lane 0/1 of the next dword.
    // Bit 0 is represented by the byte enable and does not select a burst.
    function automatic int unsigned lane_address(
        input logic [23: 0] address,
        input int unsigned lane
    );
        return (int'(address) & 32'h00FF_FFFC) + lane +
               ((address[1] && lane < 2) ? 4 : 0);
    endfunction

    function automatic logic [31: 0] expected_read(
        input logic [23: 0] address,
        input int unsigned depth
    );
        logic [31: 0] result;
        int unsigned index;
        result = 32'h0000_0000;
        for (int unsigned lane = 0; lane < 4; lane++) begin
            index = lane_address(address, lane);
            if (index < depth * 4)
                result[lane * 8 +: 8] = expected_mem[index];
        end
        return result;
    endfunction

    always @(posedge clk) begin
        if (!rst_n) begin
            refresh_age   = 0;
            refresh_count = 0;
            active_count  = 0;
        end else begin
            if (busy !== phy_busy || ready !== phy_ready ||
                busy !== small_busy || ready !== small_ready)
                $fatal(1, "Controller handshakes differ");
            if (dq_oe && model_oe != 2'b00)
                $fatal(1, "SDRAM bus contention");
            refresh_age = refresh_age + 1;
            if (!cs_n && {ras_n, cas_n, we_n} == 3'b001) begin
                refresh_age   = 0;
                refresh_count = refresh_count + 1;
            end
            if (!cs_n && {ras_n, cas_n, we_n} == 3'b011)
                active_count = active_count + 1;
            if (memory.mode_loaded && refresh_age > 80)
                $fatal(1, "SDRAM refresh interval exceeded");
        end
    end

    task automatic transfer(
        input  logic         write_access,
        input  logic [23: 0] address,
        input  logic [31: 0] data,
        input  logic [3: 0]  mask,
        input  logic         change_host
    );
        int unsigned index;
        int timeout;
        logic changed;
        logic [31: 0] expected;
        @(negedge clk);
        while (busy || ready) @(negedge clk);
        en    = 1'b1;
        we    = write_access;
        addr  = address;
        wdata = data;
        be_n  = mask;
        timeout = 0;
        changed = 1'b0;
        do begin
            @(negedge clk);
            timeout++;
            if (change_host && !changed && !cs_n && {ras_n, cas_n, we_n} == 3'b011) begin
                addr    = ~address;
                wdata   = ~data;
                be_n    = ~mask;
                we      = ~write_access;
                changed = 1'b1;
            end
        end while (!ready && timeout < 300);
        if (!ready)
            $fatal(1, "Transaction timed out at %06h", address);
        if (change_host && !changed)
            $fatal(1, "No ACTIVE command observed");
        if (write_access) begin
            for (int unsigned lane = 0; lane < 4; lane++) begin
                index = lane_address(address, lane);
                if (!mask[lane] && index < 16777216)
                    expected_mem[index] = data[lane * 8 +: 8];
            end
        end else begin
            expected = expected_read(address, 4194304);
            if (rdata !== expected || phy_rdata !== expected)
                $fatal(1, "Read %06h expected %08h behavioral %08h PHY %08h",
                       address, expected, rdata, phy_rdata);
            if (check_small) begin
                expected = expected_read(address, 5);
                if (small_rdata !== expected)
                    $fatal(1, "Depth-5 read %06h expected %08h got %08h", address, expected, small_rdata);
            end
        end
        transactions++;
        @(negedge clk);
        en = 1'b0;
    endtask

    task automatic write_word(input logic [23: 0] address, input logic [31: 0] data);
        transfer(1'b1, address, data, 4'b0000, 1'b0);
    endtask

    task automatic read_word(input logic [23: 0] address);
        transfer(1'b0, address, 32'h0000_0000, 4'b0000, 1'b0);
    endtask

    task automatic boundary_test(input logic [23: 0] base);
        write_word(base - 24'd4, 32'h1020_3040);
        write_word(base,         32'h5060_7080);
        write_word(base + 24'd4, 32'h90A0_B0C0);
        transfer(1'b1, base - 24'd2, 32'hABCD_EF12, 4'b0101, 1'b1);
        read_word(base - 24'd4);
        read_word(base - 24'd2);
        read_word(base);
        read_word(base + 24'd4);
    endtask

    task automatic traffic_test;
        logic [31: 0] random_state;
        logic [23: 0] address;
        logic [31: 0] data;
        logic [ 3: 0] mask;
        random_state = 32'h6D2B_79F5;
        for (int unsigned word = 0; word < 17; word++)
            write_word(24'h002000 + 24'(word * 4), 32'hA5A5_0000 + word);
        for (int unsigned iteration = 0; iteration < 256; iteration++) begin
            random_state = {random_state[30: 0],
                            random_state[31] ^ random_state[21] ^ random_state[1] ^ random_state[0]};
            address = 24'h002000 + 24'({random_state[5: 0]});
            data    = random_state ^ 32'hC3D2_E1F0;
            mask    = random_state[11: 8];
            transfer(1'b1, address, data, mask, iteration[0]);
            read_word(address);
            read_word({address[23: 2], 2'b00});
        end
        for (int unsigned word = 0; word < 16; word++)
            read_word(24'h002000 + 24'(word * 4 + 2));
    endtask

    initial begin
        clk         = 1'b0;
        rst_n       = 1'b0;
        en          = 1'b0;
        we          = 1'b0;
        addr        = 24'h000000;
        wdata       = 32'h0000_0000;
        be_n        = 4'b1111;
        check_small = 1'b0;
        transactions = 0;
        repeat (4) @(negedge clk);
        rst_n = 1'b1;

        // Initialize the low words, including the small instance's boundary.
        for (int unsigned word = 0; word < 7; word++)
            write_word(24'(word * 4), 32'h1020_3040 + word * 32'h0101_0101);
        check_small = 1'b1;
        for (int unsigned offset = 0; offset < 24; offset++)
            read_word(24'(offset));
        transfer(1'b1, 24'd18, 32'hAABB_CCDD, 4'b0000, 1'b1);
        read_word(24'd16);
        read_word(24'd18);
        read_word(24'd20);

        // Exhaust all byte enables and all four byte offsets. Reinitialize
        // neighbors for each case and check both views of the same bytes.
        for (int unsigned offset = 0; offset < 4; offset++) begin
            for (int unsigned mask = 0; mask < 16; mask++) begin
                write_word(24'h001000, 32'h1122_3344);
                write_word(24'h001004, 32'h5566_7788);
                transfer(1'b1, 24'h001000 + 24'(offset), 32'hAABB_CCDD, 4'(mask), 1'b1);
                transfer(1'b0, 24'h001000 + 24'(offset), 32'h0000_0000, 4'(mask), 1'b0);
                read_word(24'h001000);
                read_word(24'h001001);
                read_word(24'h001002);
                read_word(24'h001003);
                read_word(24'h001004);
            end
        end

        // Cross column, bank and row boundaries without aliasing.
        boundary_test(24'h000200);
        boundary_test(24'h000400);
        boundary_test(24'h000800);
        boundary_test(24'h100000);
        traffic_test();
        read_word(24'h001000);
        read_word(24'h100000);
        for (int unsigned word = 0; word < 5; word++)
            read_word(24'(word * 4));
        write_word(24'hFFFFFC, 32'h1234_5678);
        transfer(1'b1, 24'hFFFFFE, 32'hAABB_CCDD, 4'b0000, 1'b1);
        read_word(24'hFFFFFC);
        read_word(24'hFFFFFE);
        if (refresh_count <= 8 || active_count < transactions)
            $fatal(1, "Missing refresh or activation coverage");

        // Reset during a read. The backing store must retain its contents.
        @(negedge clk);
        while (busy || ready) @(negedge clk);
        en   = 1'b1;
        we   = 1'b0;
        addr = 24'h001002;
        do @(negedge clk); while (cs_n || {ras_n, cas_n, we_n} != 3'b011);
        en    = 1'b0;
        rst_n = 1'b0;
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        read_word(24'h001000);
        read_word(24'h001002);
        read_word(24'hFFFFFE);
        $display("PASS sdram_controller_tb (%0d transactions)", transactions);
        $finish;
    end

    initial begin
        #10000000;
        $fatal(1, "SDRAM test timed out");
    end
endmodule
