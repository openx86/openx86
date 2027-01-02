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
//  File       : exu_segment_control.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Coordinate segment loads and far return state.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_eiu_cs_selector, i_eiu_cs_valid,
//  i_eiu_new_eip, i_exu_far_ret_new_esp, i_exu_seg_load_far_offset,
//  i_exu_seg_load_far_selector, i_exu_seg_load_op_type, among others.
//
//  The output interface includes o_slu_bus_addr, o_slu_bus_valid,
//  o_slu_bus_wdata, o_slu_bus_we, o_slu_busy, o_slu_far_ret_esp_we,
//  o_slu_far_ret_new_esp_r, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates slu_active_r, slu_op_type_r, o_slu_far_ret_new_esp_r and
//  o_slu_far_ret_esp_we.
//
//  Continuous assignments include o_slu_busy = slu_active_r | slu_start_pulse;
//  idu_slu_req = i_eiu_cs_valid & i_protected_mode; slu_req_op_type =
//  idu_slu_req ? 2'b01 : i_exu_seg_load_op_type; slu_req_far_offset =
//  idu_slu_req ? i_eiu_new_eip : i_exu_seg_load_far_offset;
//  slu_req_far_selector = idu_slu_req ? i_eiu_cs_selector :
//  i_exu_seg_load_far_selector.
//
//  Latch segment-load requests and far-return state for the segment-load unit
//  handshake.
//
//  Clocked updates include slu_op_type_r <= slu_req_op_type;
//  o_slu_far_ret_new_esp_r <= i_exu_far_ret_new_esp.
//
//  The module instantiates segment_load_unit (u_seg_load).
//
//  Latch segment-load requests and far-return state for the segment-load unit
//  handshake.
// ============================================================================

`include "openx86_defs.h.sv"

module exu_segment_control (
    input  logic [15: 0] i_eiu_cs_selector, // Interrupt delivery unit chip select selector
    input  logic         i_eiu_cs_valid, // Indicates a valid interrupt delivery unit chip select transfer
    input  logic [31: 0] i_eiu_new_eip, // Interrupt delivery unit new instruction pointer
    input  logic [31: 0] i_exu_far_ret_new_esp, // Execution unit far return new esp
    input  logic [31: 0] i_exu_seg_load_far_offset, // Execution unit segment load far offset
    input  logic [15: 0] i_exu_seg_load_far_selector, // Execution unit segment load far selector
    input  logic [1: 0]  i_exu_seg_load_op_type, // Execution unit segment load operation type
    input  logic [15: 0] i_exu_seg_load_selector, // Execution unit segment load selector
    input  logic [2: 0]  i_exu_seg_load_target_index, // Execution unit segment load target index
    input  logic         i_exu_seg_load_valid, // Indicates a valid execution unit segment load transfer
    input  logic [1: 0]  i_cpl, // Current privilege level
    input  logic [31: 0] i_data_data_read, // Data read data
    input  logic         i_data_ready, // Indicates readiness for data
    input  logic [31: 0] i_gdtr_base, // GDTR base
    input  logic [15: 0] i_gdtr_limit, // GDTR limit
    input  logic         i_protected_mode, // Protected mode
    output logic [31: 0] o_slu_bus_addr, // Slu bus address
    output logic         o_slu_bus_valid, // Indicates a valid slu bus transfer
    output logic [31: 0] o_slu_bus_wdata, // Slu bus write data
    output logic         o_slu_bus_we, // Slu bus write enable
    output logic         o_slu_busy, // Indicates slu is busy
    output logic         o_slu_idu_busy, // Indicates slu idu is busy
    output logic         o_slu_far_ret_esp_we, // Slu far return esp write enable
    output logic [31: 0] o_slu_far_ret_new_esp_r, // Slu far return new esp read
    output logic [31: 0] o_slu_ip_write_data, // Slu instruction pointer write data
    output logic         o_slu_ip_write_enable, // Enables slu instruction pointer write
    output logic         o_slu_ready, // Indicates readiness for slu
    output logic         o_slu_seg_gp_fault, // Slu segment gp fault
    output logic         o_slu_seg_np_fault, // Slu segment np fault
    output logic         o_slu_seg_ss_fault, // Slu segment ss fault
    output logic [63: 0] o_slu_seg_write_descriptor, // Slu segment write descriptor
    output logic         o_slu_seg_write_enable, // Enables slu segment write
    output logic [2: 0]  o_slu_seg_write_index, // Slu segment write index
    output logic [15: 0] o_slu_seg_write_selector, // Slu segment write selector
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    wire logic                     idu_slu_req = i_eiu_cs_valid & i_protected_mode;
    logic                     slu_active_r;
    logic                     slu_idu_owner_r;
    logic [ 1: 0]             slu_op_type_r;
    wire logic [31: 0]             slu_req_far_offset = idu_slu_req ? i_eiu_new_eip : i_exu_seg_load_far_offset;
    wire logic [15: 0]             slu_req_far_selector = idu_slu_req ? i_eiu_cs_selector : i_exu_seg_load_far_selector;
    wire logic [ 1: 0]             slu_req_op_type = idu_slu_req ? 2'b01 : i_exu_seg_load_op_type;
    wire logic [15: 0]             slu_req_selector = idu_slu_req ? i_eiu_cs_selector : i_exu_seg_load_selector;
    logic [ 2: 0]             slu_req_target_index;
    logic                     slu_start_pulse;

    // Present live EXU/EIU request on the start pulse — SLU latches on rise;
    // delayed slu_*_r would feed stale op/selector/offset (often 0 → #GP/null).
    assign slu_req_target_index = idu_slu_req ? `sreg_index_CS : i_exu_seg_load_target_index;
    assign slu_start_pulse      = ((i_exu_seg_load_valid & i_protected_mode) |
                              idu_slu_req) & ~slu_active_r;
    // Include start pulse so bus mux/ready see SLU on the latch cycle.
    assign o_slu_busy = slu_active_r | slu_start_pulse;
    // Retain interrupt ownership until its segment transaction finishes.
    assign o_slu_idu_busy = (slu_active_r & slu_idu_owner_r) | idu_slu_req;

    // Functional block: Latch segment-load requests and far-return state for the segment-load unit handshake.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            slu_active_r            <= 1'b0;
            slu_idu_owner_r         <= 1'b0;
            slu_op_type_r           <= 2'b00;
            o_slu_far_ret_new_esp_r <= 32'h0;
            o_slu_far_ret_esp_we    <= 1'b0;
        end else begin
            o_slu_far_ret_esp_we <= 1'b0;
            if (slu_start_pulse) begin
                slu_active_r  <= 1'b1;
                slu_idu_owner_r <= idu_slu_req;
                slu_op_type_r <= slu_req_op_type;
                if (slu_req_op_type == 2'b11) begin
                    o_slu_far_ret_new_esp_r <= i_exu_far_ret_new_esp;
                end
            end else if (slu_active_r & o_slu_ready) begin
                slu_active_r <= 1'b0;
                if (slu_op_type_r == 2'b11) begin
                    o_slu_far_ret_esp_we <= 1'b1;
                end
            end
        end
    end

    segment_load_unit u_seg_load (
        .i_valid                (slu_start_pulse),
        .o_ready                (o_slu_ready),
        .i_op_type              (slu_req_op_type),
        .i_protected_mode       (i_protected_mode),
        .i_cpl                  (i_cpl),
        .i_selector             (slu_req_selector),
        .i_target_seg_index     (slu_req_target_index),
        .i_gdtr_base            (i_gdtr_base),
        .i_gdtr_limit           (i_gdtr_limit),
        .i_ldtr_selector        (16'h0),
        .i_ldtr_descriptor      (64'h0),
        .i_far_offset           (slu_req_far_offset),
        .i_far_selector         (slu_req_far_selector),
        .o_seg_write_enable     (o_slu_seg_write_enable),
        .o_seg_write_index      (o_slu_seg_write_index),
        .o_seg_write_selector   (o_slu_seg_write_selector),
        .o_seg_write_descriptor (o_slu_seg_write_descriptor),
        .o_ip_write_enable      (o_slu_ip_write_enable),
        .o_ip_write_data        (o_slu_ip_write_data),
        .o_segment_not_present  (o_slu_seg_np_fault),
        .o_stack_segment_fault  (o_slu_seg_ss_fault),
        .o_segment_fault        (o_slu_seg_gp_fault),
        .o_bus_valid            (o_slu_bus_valid),
        .i_bus_ready            (i_data_ready & o_slu_busy),
        .o_bus_write_enable     (o_slu_bus_we),
        .o_bus_address          (o_slu_bus_addr),
        .i_bus_data_read        (i_data_data_read),
        .o_bus_data_write       (o_slu_bus_wdata),
        .clk                    (clk),
        .rst_n                  (rst_n)
    );

endmodule
