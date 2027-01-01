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
//  File       : tss_privilege_stack.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Reads SS:ESP for the target privilege level from the 386 TSS
//  privilege-stack fields.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_start, i_tss_base, i_target_cpl, i_bus_ready
//  and i_bus_data_read.
//
//  The output interface includes o_busy, o_done, o_new_esp, o_new_ss,
//  o_bus_valid, o_bus_write_enable, o_bus_address, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates state, esp_r, ss_r, o_done, o_bus_valid and o_bus_address.
//
//  Selection logic uses case decoding on i_target_cpl and state.
//
//  Continuous assignments include o_busy = (state != S_IDLE) & (state !=
//  S_DONE); o_bus_write_enable = 1'b0; o_bus_data_write = 32'h0; o_new_esp =
//  esp_r; o_new_ss = ss_r.
//
//  Select the TSS ESP and SS field addresses for the target privilege level.
//
//  Privilege-stack FSM: read ESP and SS from the TSS and present them to the
//  exception delivery path.
//
//  Clocked updates include state <= S_IDLE; state <= S_RD_ESP; o_bus_address
//  <= esp_addr; state <= S_RD_ESP_WAIT; esp_r <= i_bus_data_read; state <=
//  S_RD_SS.
//
//  Privilege-stack FSM: read ESP and SS from the TSS and present them to the
//  exception delivery path.
// ============================================================================

`include "openx86_defs.h.sv"

module tss_privilege_stack (
    input  logic         i_start, // Start
    input  logic [31: 0] i_tss_base, // TSS base
    input  logic [1: 0]  i_target_cpl, // Target current privilege level
    output logic         o_busy, // Indicates the module is busy
    output logic         o_done, // Done
    output logic [31: 0] o_new_esp, // New esp
    output logic [15: 0] o_new_ss, // New ss
    output logic         o_bus_valid, // Indicates a valid bus transfer
    input  logic         i_bus_ready, // Indicates readiness for bus
    output logic         o_bus_write_enable, // Enables bus write
    output logic [31: 0] o_bus_address, // Bus address
    input  logic [31: 0] i_bus_data_read, // Bus read data
    output logic [31: 0] o_bus_data_write, // Bus write data
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    // 386 TSS layout: ESP0@+4, SS0@+8, ESP1@+12, SS1@+16, ESP2@+20, SS2@+24
    typedef enum logic [ 2: 0] {
        S_IDLE,
        S_RD_ESP,
        S_RD_ESP_WAIT,
        S_RD_SS,
        S_RD_SS_WAIT,
        S_DONE
    } tss_stack_state_t;

    tss_stack_state_t state;
    logic [31: 0] esp_r;
    logic [15: 0] ss_r;
    logic [31: 0] esp_addr;
    logic [31: 0] ss_addr;

    // Functional block: Select the TSS ESP and SS field addresses for the target privilege level.
    always_comb begin
        unique case (i_target_cpl)
            2'd0: begin
                esp_addr = i_tss_base + 32'd4;
                ss_addr  = i_tss_base + 32'd8;
            end
            2'd1: begin
                esp_addr = i_tss_base + 32'd12;
                ss_addr  = i_tss_base + 32'd16;
            end
            default: begin
                esp_addr = i_tss_base + 32'd20;
                ss_addr  = i_tss_base + 32'd24;
            end
        endcase
    end

    assign o_busy             = (state != S_IDLE) & (state != S_DONE);
    assign o_bus_write_enable = 1'b0;
    assign o_bus_data_write   = 32'h0;
    assign o_new_esp          = esp_r;
    assign o_new_ss           = ss_r;

    // Functional block: Privilege-stack FSM: read ESP and SS from the TSS and present them to the exception delivery path.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            state       <= S_IDLE;
            esp_r       <= 32'h0;
            ss_r        <= 16'h0;
            o_done      <= 1'b0;
            o_bus_valid <= 1'b0;
            o_bus_address <= 32'h0;
        end else begin
            o_done      <= 1'b0;
            o_bus_valid <= 1'b0;
            unique case (state)
                S_IDLE: begin
                    if (i_start) begin
                        state <= S_RD_ESP;
                    end
                end
                S_RD_ESP: begin
                    o_bus_valid   <= 1'b1;
                    o_bus_address <= esp_addr;
                    state         <= S_RD_ESP_WAIT;
                end
                S_RD_ESP_WAIT: begin
                    if (i_bus_ready) begin
                        esp_r <= i_bus_data_read;
                        state <= S_RD_SS;
                    end
                end
                S_RD_SS: begin
                    o_bus_valid   <= 1'b1;
                    o_bus_address <= ss_addr;
                    state         <= S_RD_SS_WAIT;
                end
                S_RD_SS_WAIT: begin
                    if (i_bus_ready) begin
                        ss_r  <= i_bus_data_read[15: 0];
                        state <= S_DONE;
                    end
                end
                S_DONE: begin
                    o_done <= 1'b1;
                    state  <= S_IDLE;
                end
                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
