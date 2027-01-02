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
//  File       : parallel_nor_flash.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Byte-mode parallel NOR flash controller with AMD-compatible unlock, CFI
//  query, program, sector erase and status polling sequences driving the NOR
//  PHY pins.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_req, i_op, i_addr, i_wdata,
//  i_parallel_nor_flash_phy_d and i_parallel_nor_flash_phy_ready.
//
//  The output interface includes o_ready, o_writable, o_done, o_error,
//  o_rdata, o_parallel_nor_flash_phy_addr, o_parallel_nor_flash_phy_d, among
//  others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates ready_meta, ready_sync, pins_state, pins_addr, pins_wdata,
//  pins_rdata, pins_we and pins_count.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates nor_state, wait_count, query_index, command_step, erase_byte,
//  request_addr, request_data, request_erase, o_done, o_error, among others.
//
//  Selection logic uses case decoding on nor_state, command_step, index and
//  pins_state.
//
//  Continuous assignments include o_ready = nor_state == NOR_IDLE;
//  o_parallel_nor_flash_phy_addr = pins_addr; o_parallel_nor_flash_phy_d =
//  pins_wdata; o_parallel_nor_flash_phy_d_oe = pins_we && (pins_state ==
//  PINS_SETUP || pins_state == PINS_ACCESS || pins_state == PINS_HOLD);
//  o_parallel_nor_flash_phy_ce_n = !(pins_state == PINS_ACCESS).
//
//  Helper functions used by the module include f_cfi_address.
//
//  Clocked updates include pins_state <= PINS_IDLE; ready_meta <=
//  i_parallel_nor_flash_phy_ready; ready_sync <= ready_meta; pins_addr <=
//  cycle_addr; pins_wdata <= cycle_wdata; pins_we <= cycle_we.
// ============================================================================

module parallel_nor_flash #(
    parameter int P_ACCESS_CYCLES = 8, // Number of clock cycles for access
    parameter int P_RESET_CYCLES = 2_500, // Number of clock cycles for reset
    parameter int P_TIMEOUT_CYCLES = 225_000_000, // Number of clock cycles for timeout
    parameter logic [22: 0] P_WRITE_BASE = 23'h23_0000, // Write base
    parameter logic [22: 0] P_WRITE_END  = 23'h7D_0000 // Write end
) (
    input  logic         i_req, //  request
    input  logic [1: 0]  i_op, // Operation
    input  logic [22: 0] i_addr, // Address
    input  logic [7: 0]  i_wdata, // Write data
    output logic         o_ready, // Indicates readiness for a transfer
    output logic         o_writable, // Writable
    output logic         o_done, // Done
    output logic         o_error, // Error
    output logic [7: 0]  o_rdata, // Read data
    output logic [22: 0] o_parallel_nor_flash_phy_addr, // Address
    output logic [7: 0]  o_parallel_nor_flash_phy_d, // Data
    output logic         o_parallel_nor_flash_phy_d_oe, // Data output enable
    input  logic [7: 0]  i_parallel_nor_flash_phy_d, // Data
    input  logic         i_parallel_nor_flash_phy_ready, // Indicates readiness for a transfer
    output logic         o_parallel_nor_flash_phy_ce_n, // Ce (active-low)
    output logic         o_parallel_nor_flash_phy_oe_n, // Output enable (active-low)
    output logic         o_parallel_nor_flash_phy_we_n, // Write enable (active-low)
    output logic         o_parallel_nor_flash_phy_rst_n, // Reset (active-low)
    output logic         o_parallel_nor_flash_phy_wp_n, // Wp (active-low)
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    localparam logic [22: 0] LP_UNLOCK_ADDR1 = 23'h000AAA; // Unlock addr1 constant
    localparam logic [22: 0] LP_UNLOCK_ADDR2 = 23'h000555; // Unlock addr2 constant

    typedef enum logic [ 3: 0] {
        NOR_RESET, NOR_RELEASE, NOR_QUERY, NOR_READ_CFI, NOR_EXIT_QUERY, NOR_IDLE,
        NOR_READ, NOR_PROGRAM, NOR_ERASE, NOR_POLL, NOR_ERASE_CHECK, NOR_ABORT, NOR_RECOVER
    } nor_state_t;

    typedef enum logic [ 2: 0] {
        PINS_IDLE, PINS_SETUP, PINS_ACCESS, PINS_HOLD, PINS_DONE
    } pins_state_t;

    nor_state_t nor_state;
    pins_state_t pins_state;
    logic        ready_meta, ready_sync;
    logic [31: 0] wait_count, pins_count;
    logic [ 4: 0] query_index;
    logic [ 7: 0] cfi [ 0:14];
    logic [ 2: 0] command_step;
    logic [15: 0] erase_byte;
    logic [22: 0] request_addr, pins_addr, cycle_addr;
    logic [ 7: 0] request_data, pins_wdata, pins_rdata, cycle_wdata;
    logic        request_erase, cycle_start, cycle_we, pins_we;
    logic        query_ok, uniform_geometry, boot_geometry;
    logic        write_in_range, polling_match;

    assign o_ready = nor_state == NOR_IDLE;
    assign o_parallel_nor_flash_phy_addr = pins_addr;
    assign o_parallel_nor_flash_phy_d = pins_wdata;
    assign o_parallel_nor_flash_phy_d_oe = pins_we &&
        (pins_state == PINS_SETUP || pins_state == PINS_ACCESS || pins_state == PINS_HOLD);
    assign o_parallel_nor_flash_phy_ce_n = !(pins_state == PINS_ACCESS);
    assign o_parallel_nor_flash_phy_oe_n = !(pins_state == PINS_ACCESS && !pins_we);
    assign o_parallel_nor_flash_phy_we_n = !(pins_state == PINS_ACCESS && pins_we);
    assign o_parallel_nor_flash_phy_rst_n = rst_n && nor_state != NOR_RESET && nor_state != NOR_ABORT;
    // The validated journal lies in the central uniform region, away from the protected end sectors.
    assign o_parallel_nor_flash_phy_wp_n = 1'b0;
    assign write_in_range = i_addr >= P_WRITE_BASE && i_addr < P_WRITE_END &&
                            (i_op != 2'd2 || i_addr[15:0] == 16'd0);
    assign polling_match = pins_rdata == (request_erase ? 8'hFF : request_data);

    // QRY, primary command set 0002h, 2^23 bytes, and known central 64 KiB erase blocks.
    // CFI entries are word-indexed even though the board address port is byte-indexed.
    assign query_ok = {cfi[0], cfi[1], cfi[2], cfi[4], cfi[3], cfi[5]} ==
                      {8'h51, 8'h52, 8'h59, 16'h0002, 8'h17};
    assign uniform_geometry = cfi[6] == 8'h01 &&
        {cfi[8], cfi[7], cfi[10], cfi[9]} == {16'd127, 16'd256};
    assign boot_geometry = cfi[6] == 8'h02 &&
        (({cfi[8], cfi[7], cfi[10], cfi[9], cfi[12], cfi[11], cfi[14], cfi[13]} ==
          {16'd126, 16'd256, 16'd7, 16'd32}) ||
         ({cfi[8], cfi[7], cfi[10], cfi[9], cfi[12], cfi[11], cfi[14], cfi[13]} ==
          {16'd7, 16'd32, 16'd126, 16'd256}));

    function automatic logic [22: 0] f_cfi_address(input logic [ 4: 0] index);
        case (index)
            5'd0, 5'd1, 5'd2, 5'd3, 5'd4: f_cfi_address = 23'h20 + (23'(index) << 1);
            5'd5                        : f_cfi_address = 23'h4E;
            default                     : f_cfi_address = 23'h58 + ((23'(index) - 23'd6) << 1);
        endcase
    endfunction

    // All command and array accesses use the same pin timing.
    wire logic cond_nor_state_eq = nor_state == NOR_PROGRAM && command_step == 3'd3;

    always_comb begin
        cycle_start = 1'b1;
        cycle_we    = 1'b0;
        cycle_addr  = request_addr;
        cycle_wdata = request_data;
        case (nor_state)
            NOR_QUERY: begin
                cycle_we    = 1'b1;
                cycle_addr  = 23'h0000AA;
                cycle_wdata = 8'h98;
            end
            NOR_READ_CFI: cycle_addr = f_cfi_address(query_index);
            NOR_EXIT_QUERY: begin
                cycle_we    = 1'b1;
                cycle_addr  = 23'd0;
                cycle_wdata = 8'hF0;
            end
            NOR_READ, NOR_POLL: ;
            NOR_ERASE_CHECK   : cycle_addr = request_addr + 23'(erase_byte);
            NOR_PROGRAM, NOR_ERASE: begin
                cycle_we = 1'b1;
                case (command_step)
                    3'd0, 3'd3: begin
                        if (cond_nor_state_eq) begin
                            cycle_addr  = request_addr;
                            cycle_wdata = request_data;
                        end else begin
                            cycle_addr  = LP_UNLOCK_ADDR1;
                            cycle_wdata = 8'hAA;
                        end
                    end
                    3'd1, 3'd4: begin
                        cycle_addr  = LP_UNLOCK_ADDR2;
                        cycle_wdata = 8'h55;
                    end
                    3'd2: begin
                        cycle_addr  = LP_UNLOCK_ADDR1;
                        cycle_wdata = nor_state == NOR_PROGRAM ? 8'hA0 : 8'h80;
                    end
                    default: cycle_wdata = 8'h30;
                endcase
            end
            default: cycle_start = 1'b0;
        endcase
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ready_meta <= 1'b0;
            ready_sync <= 1'b0;
            pins_state <= PINS_IDLE;
            pins_addr  <= 23'd0;
            pins_wdata <= 8'h00;
            pins_rdata <= 8'hFF;
            pins_we    <= 1'b0;
            pins_count <= 32'd0;
        end else begin
            ready_meta <= i_parallel_nor_flash_phy_ready;
            ready_sync <= ready_meta;
            case (pins_state)
                PINS_IDLE: if (cycle_start) begin
                    pins_addr  <= cycle_addr;
                    pins_wdata <= cycle_wdata;
                    pins_we    <= cycle_we;
                    pins_count <= 32'(P_ACCESS_CYCLES - 1);
                    pins_state <= PINS_SETUP;
                end
                PINS_SETUP: pins_state <= PINS_ACCESS;
                PINS_ACCESS: if (pins_count == 32'd0) begin
                    if (!pins_we)
                        pins_rdata <= i_parallel_nor_flash_phy_d;
                    pins_state <= PINS_HOLD;
                end else begin
                    pins_count <= pins_count - 32'd1;
                end
                PINS_HOLD: pins_state <= PINS_DONE;
                PINS_DONE: pins_state <= PINS_IDLE;
                default  : pins_state <= PINS_IDLE;
            endcase
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            nor_state     <= NOR_RESET;
            wait_count    <= 32'd0;
            query_index   <= 5'd0;
            command_step  <= 3'd0;
            erase_byte    <= 16'd0;
            request_addr  <= 23'd0;
            request_data  <= 8'h00;
            request_erase <= 1'b0;
            o_done        <= 1'b0;
            o_error       <= 1'b0;
            o_rdata       <= 8'hFF;
            o_writable    <= 1'b0;
            for (int i = 0; i < 15; i++)
                cfi[i] <= 8'h00;
        end else begin
            o_done <= 1'b0;
            case (nor_state)
                NOR_RESET: if (wait_count == 32'(P_RESET_CYCLES - 1)) begin
                    wait_count <= 32'd0;
                    nor_state  <= NOR_RELEASE;
                end else begin
                    wait_count <= wait_count + 32'd1;
                end
                NOR_RELEASE: if (wait_count == 32'(P_RESET_CYCLES - 1)) begin
                    wait_count <= 32'd0;
                    nor_state  <= NOR_QUERY;
                end else begin
                    wait_count <= wait_count + 32'd1;
                end
                NOR_QUERY: if (pins_state == PINS_DONE)
                    nor_state <= NOR_READ_CFI;
                NOR_READ_CFI: if (pins_state == PINS_DONE) begin
                    cfi[query_index[3:0]] <= pins_rdata;
                    if (query_index == 5'd14)
                        nor_state <= NOR_EXIT_QUERY;
                    else
                        query_index <= query_index + 5'd1;
                end
                NOR_EXIT_QUERY: if (pins_state == PINS_DONE) begin
                    o_writable <= query_ok && (uniform_geometry || boot_geometry) &&
                                  P_WRITE_BASE >= 23'h01_0000 && P_WRITE_END <= 23'h7F_0000 &&
                                  P_WRITE_BASE[15:0] == 16'd0 && P_WRITE_END[15:0] == 16'd0;
                    nor_state <= NOR_IDLE;
                end
                NOR_IDLE: if (i_req) begin
                    request_addr  <= i_addr;
                    request_data  <= i_wdata;
                    request_erase <= i_op == 2'd2;
                    command_step  <= 3'd0;
                    o_error       <= 1'b0;
                    if (i_op == 2'd0)
                        nor_state <= NOR_READ;
                    else if (o_writable && write_in_range && i_op != 2'd3)
                        nor_state <= i_op == 2'd1 ? NOR_PROGRAM : NOR_ERASE;
                    else begin
                        o_error <= 1'b1;
                        o_done  <= 1'b1;
                    end
                end
                NOR_READ: if (pins_state == PINS_DONE) begin
                    o_rdata   <= pins_rdata;
                    o_done    <= 1'b1;
                    nor_state <= NOR_IDLE;
                end
                NOR_PROGRAM, NOR_ERASE: if (pins_state == PINS_DONE) begin
                    if ((nor_state == NOR_PROGRAM && command_step == 3'd3) ||
                        (nor_state == NOR_ERASE && command_step == 3'd5)) begin
                        wait_count <= 32'd0;
                        nor_state  <= NOR_POLL;
                    end else begin
                        command_step <= command_step + 3'd1;
                    end
                end
                NOR_POLL: begin
                    if (pins_state == PINS_DONE && ready_sync && polling_match) begin
                        if (request_erase) begin
                            erase_byte <= 16'd0;
                            nor_state  <= NOR_ERASE_CHECK;
                        end else begin
                            o_done    <= 1'b1;
                            nor_state <= NOR_IDLE;
                        end
                    end else if (pins_state == PINS_DONE && wait_count >= 32'(P_TIMEOUT_CYCLES - 1)) begin
                        o_error    <= 1'b1;
                        wait_count <= 32'd0;
                        nor_state  <= NOR_ABORT;
                    end else if (wait_count < 32'(P_TIMEOUT_CYCLES))
                        wait_count <= wait_count + 32'd1;
                end
                NOR_ERASE_CHECK: if (pins_state == PINS_DONE) begin
                    if (pins_rdata != 8'hFF || erase_byte == 16'hFFFF) begin
                        o_error   <= pins_rdata != 8'hFF;
                        o_done    <= 1'b1;
                        nor_state <= NOR_IDLE;
                    end else begin
                        erase_byte <= erase_byte + 16'd1;
                    end
                end
                NOR_ABORT: if (wait_count == 32'(P_RESET_CYCLES - 1)) begin
                    wait_count <= 32'd0;
                    nor_state  <= NOR_RECOVER;
                end else begin
                    wait_count <= wait_count + 32'd1;
                end
                NOR_RECOVER: if (wait_count == 32'(P_RESET_CYCLES - 1)) begin
                    nor_state <= NOR_IDLE;
                    o_done    <= 1'b1;
                end else begin
                    wait_count <= wait_count + 32'd1;
                end
                default: nor_state <= NOR_RESET;
            endcase
        end
    end

endmodule
