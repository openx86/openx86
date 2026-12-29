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
//  File       : sdram_controller.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  SDRAM controller implementing initialization, refresh, row activation and
//  read/write transactions over the memory bus. Host data and byte enables use
//  dword lanes. With address bit 1 set, lanes 2/3 address the starting
//  halfword and lanes 0/1 address the next halfword. Address bit 0 is
//  represented by the byte enables on writes. Reads return all lanes
//  regardless of byte enables. Bytes beyond the configured behavioral depth
//  read as zero and writes are ignored. Reset restarts the controller and
//  preserves the behavioral backing store.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_en, i_we, i_addr_off, i_wdata, i_be_n and
//  i_sdram_controller_phy_dq_in.
//
//  The output interface includes o_rdata, o_ready, o_busy, o_sdram_controller_phy_clk,
//  o_sdram_controller_phy_cke, o_sdram_controller_phy_cs_n, o_sdram_controller_phy_ras_n, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates refresh_ctr.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates sdram_state, ctr, init_refresh_count, init_done, cmd, o_ready,
//  o_rdata, lat_we, lat_wdata, lat_be_n, among others.
//
//  Selection logic uses case decoding on cmd, cas_lat and sdram_state.
//
//  Continuous assignments include o_sdram_controller_phy_clk = clk; o_sdram_controller_phy_cke = 1'b1;
//  o_sdram_controller_phy_dqm = (lat_we && dq_oe_r) ? ((sdram_state == ST_WRITE_BEAT0) ? beat0_mask :
//  beat1_mask) : 2'b00; o_sdram_controller_phy_dq_out = dq_out_r; o_sdram_controller_phy_dq_oe = dq_oe_r.
//
//  Helper functions used by the module include mode_reg_value.
//
//  The state encoding declares ST_INIT_WAIT, ST_INIT_PRE, ST_INIT_TRP,
//  ST_INIT_AR1, ST_INIT_TRFC1, ST_INIT_MRS, ST_INIT_TMRD, ST_IDLE, ST_REFRESH,
//  ST_REFRESH_TRFC, ST_ACTIVATE, ST_TRCD, ST_RW_CMD and ST_READ_WAIT.
//
//  Clocked updates include refresh_ctr <= refresh_ctr + 1; sdram_state <= ST_INIT_WAIT;
//  cmd <= CMD_NOP; sdram_state <= ST_INIT_PRE; ctr <= ctr + 1; cmd <=
//  CMD_PRECHARGE_ALL.
//
//  Interface control equations include o_busy = (sdram_state != ST_IDLE).
// ============================================================================

module sdram_controller #(
    // Clock frequency (Hz) used for init delay and refresh period
    parameter int P_CLK_HZ           = 50_000_000,
    // Wait 200 us after reset before issuing initialization commands.
    parameter int P_INIT_WAIT_CYCLES = P_CLK_HZ / 5000,
    // When set, host read/write data is backed by an on-chip array so
    // simulation works without a physical SDRAM device on DQ.
    parameter bit P_BEHAVIORAL_MEM   = 1'b1,
    parameter int P_BEHAVIORAL_WORDS = 262144, // 1MiB by default; valid range 1 to 4194304
    // SDRAM timing (in clock cycles @ P_CLK_HZ)
    parameter int P_T_RP             = int'((64'(P_CLK_HZ) * 64'd2 + 64'd49_999_999) / 64'd50_000_000),   // precharge time
    parameter int P_T_RCD            = int'((64'(P_CLK_HZ) * 64'd2 + 64'd49_999_999) / 64'd50_000_000),   // activate to read/write
    parameter int P_T_RFC            = int'((64'(P_CLK_HZ) * 64'd7 + 64'd49_999_999) / 64'd50_000_000),   // refresh cycle time
    parameter int P_T_MRD            = 2,   // mode register set to command delay
    parameter int P_T_WR             = int'((64'(P_CLK_HZ) * 64'd2 + 64'd49_999_999) / 64'd50_000_000),   // write recovery
    parameter int P_CAS              = 2,   // P_CAS latency (2 or 3 typical)
    // Refresh period cycles (typical: 7.8us -> 390 cycles @ 50MHz)
    parameter int P_REFRESH_CYCLES   = int'((64'(P_CLK_HZ) * 64'd78) / 64'd10_000_000)
) (
    // Host (in the SoC driven only by bus_controller o_sdram_*; the CPU accesses SDRAM through bus_controller)
    input  logic         i_en,            // host request: paired with handshake to initiate one 32-bit access
    input  logic         i_we,            // 1 = write, 0 = read (latched when i_en is asserted)
    input  logic [23: 0] i_addr_off,      // byte offset; bit 1 selects the starting halfword
    input  logic [31: 0] i_wdata,         // write data (32 bits, sent to DQ as two 16-bit beats)
    input  logic [3: 0]  i_be_n,          // active-low byte enables (0 = write that byte)
    output logic [31: 0] o_rdata,         // readback data (assembled from two 16-bit beats)
    output logic         o_ready,         // one-cycle completion pulse: transaction finished and ready for a new request
    output logic         o_busy,          // not idle: initialization, refresh, or transfer in progress
    // SDRAM PHY
    output logic         o_sdram_controller_phy_clk,     // clock sent to the device (tied directly to clk in this implementation)
    output logic         o_sdram_controller_phy_cke,     // clock enable (tied high)
    output logic         o_sdram_controller_phy_cs_n,    // chip select# (combined with RAS/P_CAS/WE to form commands)
    output logic         o_sdram_controller_phy_ras_n,   // row address strobe#
    output logic         o_sdram_controller_phy_cas_n,   // column address strobe#
    output logic         o_sdram_controller_phy_we_n,    // write enable#
    output logic [1: 0]  o_sdram_controller_phy_ba,      // bank select
    output logic [12: 0] o_sdram_controller_phy_a,       // address/mode field (including A10 auto-precharge semantics)
    output logic [1: 0]  o_sdram_controller_phy_dqm,     // active-high byte masks for write beats
    output logic [15: 0] o_sdram_controller_phy_dq_out,  // write data driven onto the DQ bus
    output logic         o_sdram_controller_phy_dq_oe,   // DQ output enable (asserted on write beats)
    input  logic [15: 0] i_sdram_controller_phy_dq_in,   // sampled from the DQ bus (read data)
    input  logic         clk,
    input  logic         rst_n
);

    // SDRAM clk is the same as system clk for bring-up
    assign o_sdram_controller_phy_clk = clk;
    assign o_sdram_controller_phy_cke = 1'b1;

    // ------------------------------------------------------------------------
    // Command encoding (active low)
    // ------------------------------------------------------------------------
    typedef enum logic [ 2: 0] {
        CMD_NOP,             // no operation: keep the bus idle
        CMD_PRECHARGE_ALL, // precharge all banks
        CMD_AUTO_REFRESH,  // auto refresh
        CMD_LOAD_MODE,     // load mode register
        CMD_ACTIVE,        // row activate (open a row)
        CMD_READ_AP,       // read command with auto-precharge
        CMD_WRITE_AP       // write command with auto-precharge
    } cmd_t;

    // Command issued to SDRAM in the current cycle (decoded combinationally to RAS/P_CAS/WE/CS)
    cmd_t cmd;

    // Decode logical commands into RAS#/P_CAS#/WE# pin combinations (default NOP)
    always_comb begin
        // Defaults: NOP (CS# asserted, RAS/P_CAS/WE deasserted)
        o_sdram_controller_phy_cs_n  = 1'b0;
        o_sdram_controller_phy_ras_n = 1'b1;
        o_sdram_controller_phy_cas_n = 1'b1;
        o_sdram_controller_phy_we_n  = 1'b1;

        unique case (cmd)
            CMD_NOP: begin end // no additional pins pulled low
            CMD_PRECHARGE_ALL: begin
                o_sdram_controller_phy_ras_n = 1'b0;
                o_sdram_controller_phy_cas_n = 1'b1;
                o_sdram_controller_phy_we_n  = 1'b0;
            end
            CMD_AUTO_REFRESH: begin
                o_sdram_controller_phy_ras_n = 1'b0;
                o_sdram_controller_phy_cas_n = 1'b0;
                o_sdram_controller_phy_we_n  = 1'b1;
            end
            CMD_LOAD_MODE: begin
                o_sdram_controller_phy_ras_n = 1'b0;
                o_sdram_controller_phy_cas_n = 1'b0;
                o_sdram_controller_phy_we_n  = 1'b0;
            end
            CMD_ACTIVE: begin
                o_sdram_controller_phy_ras_n = 1'b0;
                o_sdram_controller_phy_cas_n = 1'b1;
                o_sdram_controller_phy_we_n  = 1'b1;
            end
            CMD_READ_AP: begin // READ: P_CAS# asserted, WE# high for read
                o_sdram_controller_phy_ras_n = 1'b1;
                o_sdram_controller_phy_cas_n = 1'b0;
                o_sdram_controller_phy_we_n  = 1'b1;
            end
            CMD_WRITE_AP: begin // WRITE: P_CAS# and WE# asserted together
                o_sdram_controller_phy_ras_n = 1'b1;
                o_sdram_controller_phy_cas_n = 1'b0;
                o_sdram_controller_phy_we_n  = 1'b0;
            end
            default: begin end // fallback keeps NOP decoding
        endcase
    end

    // ------------------------------------------------------------------------
    // Address mapping helpers
    // ------------------------------------------------------------------------
    logic [22: 0] halfword_addr; // halfword linear address (byte offset shifted right by 1)
    logic [23: 0] lat_addr_off; // latched host byte offset (for behavioral memory)
    logic         dq_oe_r;
    logic [22: 0] phy_halfword_addr;
    logic         split_second;

    logic [12: 0] row;   // row address (for ACTIVE)
    logic [ 1: 0] bank;  // bank number
    logic [ 8: 0] col;   // starting column address (first column of BL=2 burst)

    assign halfword_addr     = lat_addr_off[23: 1];
    assign phy_halfword_addr = halfword_addr + 23'(split_second);
    assign row               = phy_halfword_addr[22: 10];
    assign bank              = phy_halfword_addr[ 9: 8];
    assign col               = {1'b0, phy_halfword_addr[ 7: 0]};

    // ------------------------------------------------------------------------
    // Mode register value: BL=2, burst sequential, P_CAS=P_CAS, write burst=programmed
    // A[ 2: 0]=BL, A[3]=BT, A[ 6:  4]=P_CAS, A[9]=WB
    // ------------------------------------------------------------------------
    function automatic logic [12: 0] mode_reg_value(input int cas_lat);
        logic [12: 0] mr;
        begin
            mr = 13'b0;
            // BL=2
            mr[ 2: 0] = 3'b001;
            // BT=0 (sequential)
            mr[3]   = 1'b0;
            // P_CAS
            unique case (cas_lat)
                2: mr[ 6: 4] = 3'b010; // P_CAS latency = 2
                3: mr[ 6: 4] = 3'b011; // P_CAS latency = 3
                default: mr[ 6: 4] = 3'b010; // illegal value falls back to 2
            endcase
            // WB=0 (programmed burst length)
            mr[9]          = 1'b0;
            mode_reg_value = mr;
        end
    endfunction

    // ------------------------------------------------------------------------
    // Init + refresh + transaction FSM
    // ------------------------------------------------------------------------
    typedef enum logic [ 4: 0] {
        ST_INIT_WAIT,      // wait at least 200 us after power-up/reset
        ST_INIT_PRE,       // issue precharge-all banks
        ST_INIT_TRP,       // wait for tRP
        ST_INIT_AR1,       // issue an initialization auto-refresh
        ST_INIT_TRFC1,     // wait for tRFC before the next command
        ST_INIT_MRS,       // load mode register
        ST_INIT_TMRD,      // wait for tMRD
        ST_IDLE,           // idle: accepts host requests or schedules refresh
        ST_REFRESH,        // issue periodic refresh
        ST_REFRESH_TRFC,   // wait for tRFC after refresh
        ST_ACTIVATE,       // row activate
        ST_TRCD,           // wait for tRCD
        ST_RW_CMD,         // issue read or write (with auto-precharge)
        ST_READ_WAIT,      // read: wait for P_CAS latency
        ST_READ_BEAT0,     // read burst beat 0 (low 16 bits)
        ST_READ_BEAT1,     // read burst beat 1 (high 16 bits)
        ST_WRITE_BEAT0,    // write burst beat 0
        ST_WRITE_BEAT1,    // write burst beat 1
        ST_TWR,            // wait for write recovery tWR
        ST_PRECHARGE_WAIT,  // wait for auto-precharge before the next command
        ST_DONE            // transaction complete, assert o_ready for one cycle
    } sdram_state_t;

    // current state of the main FSM
    sdram_state_t sdram_state;
    // shared wait counter (reused across states)
    int unsigned ctr;
    logic [ 3: 0] init_refresh_count;

    logic         lat_we;      // latched read/write direction
    logic [31: 0] lat_wdata;  // latched write data
    logic [ 3: 0] lat_be_n;   // latched byte enables (active low)
    // Host data and enables use dword lanes. At an odd halfword, lanes 2/3
    // precede lanes 0/1 of the next dword. BL=2 wraps within a column pair,
    // so use a second command and mask the unwanted beat of each burst.
    logic         lat_halfword_odd;
    logic         split_available;
    assign lat_halfword_odd = lat_addr_off[1];
    assign split_available  = lat_halfword_odd && (halfword_addr != 23'h7F_FFFF);
    logic [ 1: 0] beat0_mask;
    logic [ 1: 0] beat1_mask;
    assign beat0_mask = lat_halfword_odd ? (split_second ? lat_be_n[1: 0] : lat_be_n[3: 2]) : lat_be_n[1: 0];
    assign beat1_mask = lat_halfword_odd ? 2'b11 : lat_be_n[3: 2];
    // DQM masks the two byte lanes of the current 16-bit write beat.
    assign o_sdram_controller_phy_dqm = (lat_we && dq_oe_r) ?
                         ((sdram_state == ST_WRITE_BEAT0) ? beat0_mask : beat1_mask) : 2'b00;
    // Optional on-chip backing store for host data (Verilator / no PHY DRAM).
    localparam int LP_BEHAVIORAL_DEPTH = P_BEHAVIORAL_MEM ? P_BEHAVIORAL_WORDS : 1;
    localparam int LP_BEHAVIORAL_INDEX_WIDTH = LP_BEHAVIORAL_DEPTH > 1 ? $clog2(LP_BEHAVIORAL_DEPTH) : 1;
    logic [31: 0]                          behav_mem [0: LP_BEHAVIORAL_DEPTH - 1];
    logic [LP_BEHAVIORAL_INDEX_WIDTH - 1: 0] behav_word_idx0;
    logic [LP_BEHAVIORAL_INDEX_WIDTH - 1: 0] behav_word_idx1;
    logic                                  behav_valid0;
    logic                                  behav_valid1;
    logic [31: 0]                          behav_rdata0;
    logic [31: 0]                          behav_rdata1;
    logic [31: 0]                          behav_mask0;
    logic [31: 0]                          behav_mask1;
    assign behav_word_idx0  = LP_BEHAVIORAL_INDEX_WIDTH'(lat_addr_off[23: 2]);
    assign behav_word_idx1  = LP_BEHAVIORAL_INDEX_WIDTH'(lat_addr_off[23: 2] + 23'(lat_halfword_odd));
    assign behav_valid0     = {10'd0, lat_addr_off[23: 2]} < 32'(LP_BEHAVIORAL_DEPTH);
    assign behav_valid1     = 32'(lat_addr_off[23: 2] + 23'(lat_halfword_odd)) < 32'(LP_BEHAVIORAL_DEPTH);
    assign behav_rdata0     = behav_valid0 ? behav_mem[behav_word_idx0] : 32'h0;
    assign behav_rdata1     = behav_valid1 ? behav_mem[behav_word_idx1] : 32'h0;
    assign behav_mask0      = lat_halfword_odd ?
                              {{8{~lat_be_n[3]}}, {8{~lat_be_n[2]}}, {16{1'b0}}} :
                              {{16{1'b0}}, {8{~lat_be_n[1]}}, {8{~lat_be_n[0]}}};
    assign behav_mask1      = lat_halfword_odd ?
                              {{16{1'b0}}, {8{~lat_be_n[1]}}, {8{~lat_be_n[0]}}} :
                              {{8{~lat_be_n[3]}}, {8{~lat_be_n[2]}}, {16{1'b0}}};

    // Reserve time for the longest in-flight transfer before its refresh deadline.
    localparam int LP_REFRESH_MARGIN = 2 * (P_T_RCD + P_CAS + P_T_WR + P_T_RP + 8);
    localparam int LP_REFRESH_TRIGGER = P_REFRESH_CYCLES > LP_REFRESH_MARGIN ?
                                        P_REFRESH_CYCLES - LP_REFRESH_MARGIN : 1;
    logic refresh_due;
    logic init_done;
    int unsigned refresh_ctr;

    assign refresh_due = (refresh_ctr >= LP_REFRESH_TRIGGER);

    // Write path: DQ output register and output enable
    logic [15: 0] dq_out_r;
    assign o_sdram_controller_phy_dq_out = dq_out_r;
    assign o_sdram_controller_phy_dq_oe  = dq_oe_r;

    // ST_DONE raises ready as the FSM returns to idle.
    assign o_busy = (sdram_state != ST_IDLE);

    // Drive BA/A by the current command (default all zeros; commands override relevant bits)
    always_comb begin
        o_sdram_controller_phy_ba = 2'b00;
        o_sdram_controller_phy_a  = 13'b0;

        unique case (cmd)
            CMD_PRECHARGE_ALL: begin
                // A10=1: precharge-all-banks semantics
                o_sdram_controller_phy_a[10] = 1'b1;
            end
            CMD_LOAD_MODE: begin
                o_sdram_controller_phy_a  = mode_reg_value(P_CAS); // mode word driven onto A[12: 0]
                o_sdram_controller_phy_ba = 2'b00;
            end
            CMD_ACTIVE: begin
                o_sdram_controller_phy_ba = bank;
                o_sdram_controller_phy_a  = row; // row address
            end
            CMD_READ_AP,
            CMD_WRITE_AP: begin
                o_sdram_controller_phy_ba       = bank;
                o_sdram_controller_phy_a[ 8: 0] = col;
                // A10=1: auto-precharge the row after this read/write
                o_sdram_controller_phy_a[10] = 1'b1;
            end
            default: begin end // other commands leave BA/A unchanged
        endcase
    end

    // Count elapsed cycles during transactions as well as idle cycles.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            refresh_ctr <= 0;
        end else if (!init_done || sdram_state == ST_REFRESH) begin
            refresh_ctr <= 0;
        end else if (refresh_ctr < P_REFRESH_CYCLES) begin
            refresh_ctr <= refresh_ctr + 1;
        end
    end

    // Main FSM: power-up initialization, periodic refresh, host read/write bursts (BL=2), and handshaking
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sdram_state           <= ST_INIT_WAIT;
            ctr          <= 0;
            init_refresh_count <= 4'h0;
            init_done    <= 1'b0;
            cmd          <= CMD_NOP;
            o_ready      <= 1'b0;
            o_rdata      <= 32'h0;
            lat_we       <= 1'b0;
            lat_wdata    <= 32'h0;
            lat_be_n     <= 4'h0;
            lat_addr_off <= 24'h0;
            split_second <= 1'b0;
            dq_out_r     <= 16'h0;
            dq_oe_r      <= 1'b0;
        end else begin
            o_ready <= 1'b0;
            dq_oe_r <= 1'b0;
            cmd     <= CMD_NOP;

            unique case (sdram_state)
                // ----------------------------------------------------------------
                // Init: wait >= 200us after power-up before first command.
                // For reset-based bring-up, treat rst_n deassert (1) as "power stable".
                // ----------------------------------------------------------------
                ST_INIT_WAIT: begin
                    if (ctr >= P_INIT_WAIT_CYCLES) begin
                        ctr <= 0;
                        sdram_state  <= ST_INIT_PRE;
                    end else begin
                        ctr <= ctr + 1;
                    end
                end
                ST_INIT_PRE: begin
                    cmd <= CMD_PRECHARGE_ALL;
                    ctr <= 0;
                    sdram_state  <= ST_INIT_TRP;
                end
                ST_INIT_TRP: begin
                    if (ctr >= P_T_RP-1) begin
                        ctr <= 0;
                        sdram_state  <= ST_INIT_AR1;
                    end else ctr <= ctr + 1;
                end
                ST_INIT_AR1: begin
                    cmd <= CMD_AUTO_REFRESH;
                    ctr <= 0;
                    sdram_state  <= ST_INIT_TRFC1;
                end
                ST_INIT_TRFC1: begin
                    if (ctr >= P_T_RFC-1) begin
                        ctr <= 0;
                        if (init_refresh_count == 4'd7)
                            sdram_state <= ST_INIT_MRS;
                        else begin
                            init_refresh_count <= init_refresh_count + 4'd1;
                            sdram_state <= ST_INIT_AR1;
                        end
                    end else ctr <= ctr + 1;
                end
                ST_INIT_MRS: begin
                    cmd <= CMD_LOAD_MODE;
                    ctr <= 0;
                    sdram_state  <= ST_INIT_TMRD;
                end
                ST_INIT_TMRD: begin
                    if (ctr >= P_T_MRD-1) begin
                        ctr <= 0;
                        init_done <= 1'b1;
                        sdram_state  <= ST_IDLE;
                    end else ctr <= ctr + 1;
                end

                // ----------------------------------------------------------------
                // Idle: accept request or do refresh
                // ----------------------------------------------------------------
                ST_IDLE: begin
                    if (refresh_due) begin // refresh due: insert a refresh and block new transactions
                        sdram_state  <= ST_REFRESH;
                        ctr <= 0;
                    // Ignore i_en on the cycle o_ready is high: the SoC bridge
                    // still holds valid through that beat and would otherwise
                    // double-start a second transaction with a stale address.
                    end else if (i_en & ~o_ready) begin
                        lat_we       <= i_we;
                        lat_wdata    <= i_wdata;
                        lat_be_n     <= i_be_n;
                        lat_addr_off <= i_addr_off;
                        split_second <= 1'b0;
                        sdram_state           <= ST_ACTIVATE;
                        ctr          <= 0;
                    end
                end

                ST_REFRESH: begin
                    cmd <= CMD_AUTO_REFRESH;
                    ctr <= 0;
                    sdram_state  <= ST_REFRESH_TRFC;
                end
                ST_REFRESH_TRFC: begin
                    if (ctr >= P_T_RFC-1) begin
                        ctr <= 0;
                        sdram_state  <= ST_IDLE;
                    end else ctr <= ctr + 1;
                end

                // ----------------------------------------------------------------
                // Transaction: ACTIVE -> tRCD -> READ/WRITE (burst=2) -> done
                // ----------------------------------------------------------------
                ST_ACTIVATE: begin
                    cmd <= CMD_ACTIVE;
                    ctr <= 0;
                    sdram_state  <= ST_TRCD;
                end
                ST_TRCD: begin
                    if (ctr >= P_T_RCD-1) begin
                        ctr <= 0;
                        sdram_state  <= ST_RW_CMD;
                    end else ctr <= ctr + 1;
                end
                ST_RW_CMD: begin
                    if (lat_we) begin // write transaction: two beats of DQ output
                        cmd <= CMD_WRITE_AP;
                        dq_out_r <= lat_halfword_odd && !split_second ? lat_wdata[31: 16] : lat_wdata[15: 0];
                        dq_oe_r  <= 1'b1;
                        sdram_state  <= ST_WRITE_BEAT0;
                    end else begin // read transaction: wait for P_CAS latency then sample two beats
                        cmd <= CMD_READ_AP;
                        ctr <= 0;
                        sdram_state  <= ST_READ_WAIT;
                    end
                end

                // Read path: wait P_CAS then sample 2 beats (16-bit each)
                ST_READ_WAIT: begin
                    if (ctr >= P_CAS) begin
                        sdram_state  <= ST_READ_BEAT0;
                        ctr <= 0;
                    end else ctr <= ctr + 1;
                end
                ST_READ_BEAT0: begin
                    if (lat_halfword_odd && !split_second)
                        o_rdata[31: 16] <= P_BEHAVIORAL_MEM ? behav_rdata0[31: 16] : i_sdram_controller_phy_dq_in;
                    else
                        o_rdata[15: 0] <= P_BEHAVIORAL_MEM ?
                            (split_second ? behav_rdata1[15: 0] : behav_rdata0[15: 0]) : i_sdram_controller_phy_dq_in;
                    sdram_state <= ST_READ_BEAT1;
                end
                ST_READ_BEAT1: begin
                    if (!lat_halfword_odd)
                        o_rdata[31: 16] <= P_BEHAVIORAL_MEM ? behav_rdata0[31: 16] : i_sdram_controller_phy_dq_in;
                    if (lat_halfword_odd && !split_available)
                        o_rdata[15: 0] <= 16'h0000;
                    ctr <= 0;
                    sdram_state  <= ST_PRECHARGE_WAIT;
                end

                // Write path: drive 2 beats then wait tWR
                ST_WRITE_BEAT0: begin
                    dq_out_r <= lat_halfword_odd ? 16'h0000 : lat_wdata[31: 16];
                    dq_oe_r  <= 1'b1;
                    if (P_BEHAVIORAL_MEM && !split_second && behav_valid0)
                        behav_mem[behav_word_idx0] <=
                            (behav_mem[behav_word_idx0] & ~behav_mask0) |
                            (lat_wdata & behav_mask0);
                    if (P_BEHAVIORAL_MEM && split_second && behav_valid1)
                        behav_mem[behav_word_idx1] <=
                            (behav_mem[behav_word_idx1] & ~behav_mask1) |
                            (lat_wdata & behav_mask1);
                    sdram_state       <= ST_WRITE_BEAT1;
                end
                ST_WRITE_BEAT1: begin
                    if (P_BEHAVIORAL_MEM && !lat_halfword_odd && behav_valid1)
                        behav_mem[behav_word_idx1] <=
                            (behav_mem[behav_word_idx1] & ~behav_mask1) |
                            (lat_wdata & behav_mask1);
                    ctr <= 0;
                    sdram_state  <= ST_TWR;
                end
                ST_TWR: begin
                    if (ctr >= P_T_WR-1) begin
                        ctr <= 0;
                        sdram_state  <= ST_PRECHARGE_WAIT;
                    end else ctr <= ctr + 1;
                end
                ST_PRECHARGE_WAIT: begin
                    if (ctr >= P_T_RP-1) begin
                        ctr <= 0;
                        if (split_available && !split_second) begin
                            split_second <= 1'b1;
                            sdram_state           <= ST_ACTIVATE;
                        end else begin
                            sdram_state <= ST_DONE;
                        end
                    end else ctr <= ctr + 1;
                end

                ST_DONE: begin
                    o_ready <= 1'b1;
                    sdram_state      <= ST_IDLE;
                end

                default: sdram_state <= ST_IDLE;
            endcase
        end
    end

endmodule
