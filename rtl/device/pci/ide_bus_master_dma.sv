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
//  File       : ide_bus_master_dma.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PCI IDE bus master and physical region descriptor engine.
// ----------------------------------------------------------------------------
//  Description:
//  The register interface implements the command, status and PRDT registers.
//  An ATA request and the start bit launch descriptor fetches. Aligned memory
//  transactions and 16-bit ATA transfers use independent ready handshakes.
//  Each descriptor is checked for alignment, 64 KiB boundaries and agreement
//  with the requested transfer length. The caller connects memory to a
//  coherent system RAM path.
// ============================================================================

module ide_bus_master_dma (
    input  logic          i_reg_valid, // Indicates a valid register transfer
    input  logic          i_reg_write, // Register write
    input  logic          i_reg_select, // Register select
    input  logic [3: 0]   i_reg_be, // Register byte enable
    input  logic [31: 0]  i_reg_wdata, // Register write data
    output logic [31: 0]  o_reg_rdata, // Register read data
    input  logic          i_bus_master_enable, // Enables bus master
    input  logic          i_ata_request, // Ata request
    input  logic          i_ata_to_memory, // Ata to memory
    input  logic [23: 0]  i_ata_bytes, // Number of bytes for ata
    input  logic          i_ata_irq, // Ata interrupt
    input  logic          i_ata_error, // Ata error
    input  logic          i_disk_word_valid, // Indicates a valid disk word transfer
    input  logic [15: 0] i_disk_word, // Disk word
    output logic          o_disk_word_ready, // Indicates readiness for disk word
    output logic          o_memory_word_valid, // Indicates a valid memory word transfer
    output logic [15: 0] o_memory_word, // Memory word
    input  logic          i_memory_word_ready, // Indicates readiness for memory word
    output logic          o_disk_to_memory, // Disk to memory
    output logic          o_done, // Done
    output logic          o_fault, // Fault
    output logic          o_mem_valid, // Indicates a valid memory transfer
    output logic          o_mem_write, // Memory write
    output logic [31: 0] o_mem_addr, // Memory address
    output logic [31: 0] o_mem_wdata, // Memory write data
    output logic [3: 0]   o_mem_be, // Memory byte enable
    input  logic          i_mem_ready, // Indicates readiness for memory
    input  logic          i_mem_error, // Memory error
    input  logic [31: 0] i_mem_rdata, // Memory read data
    input  logic          clk, // Module clock
    input  logic          rst_n // Active-low reset
);
    typedef enum logic [2: 0] {
        ST_IDLE,
        ST_FETCH_ADDR,
        ST_FETCH_COUNT,
        ST_TRANSFER,
        ST_DELIVER
    } dma_state_t;
    dma_state_t dma_state;
    logic start_bit;
    logic direction;
    logic error_status;
    logic interrupt_status;
    logic irq_d;
    logic [31: 0] prdt;
    logic [31: 0] descriptor;
    logic [31: 0] data_addr;
    logic [31: 0] descriptor_addr;
    logic [16: 0] region_left;
    logic [23: 0] transfer_left;
    logic end_table;
    logic [15: 0] read_word;
    wire logic [16: 0] count_value = i_mem_rdata[15:1] == 15'h0000 && !i_mem_rdata[0] ?
                         17'd65536 : {1'b0, i_mem_rdata[15:1], 1'b0};
    wire logic [16: 0] boundary_end = {1'b0, descriptor_addr[15:0]} + count_value;
    wire logic active = dma_state != ST_IDLE;
    wire logic transfer_step = (dma_state == ST_TRANSFER && direction && i_disk_word_valid &&
                            i_mem_ready && !i_mem_error) ||
                           (dma_state == ST_DELIVER && i_memory_word_ready);
    wire logic stop_request = i_reg_valid && i_reg_write && !i_reg_select &&
                          i_reg_be[0] && !i_reg_wdata[0];
    wire logic descriptor_bad = descriptor_addr[0] || i_mem_rdata[0] ||
                            boundary_end > 17'd65536 ||
                            (25'(count_value) > {1'b0, transfer_left}) ||
                            (i_mem_rdata[31] && 25'(count_value) != {1'b0, transfer_left}) ||
                            (!i_mem_rdata[31] && 25'(count_value) == {1'b0, transfer_left});
    logic abort_pending;
    logic abort_fault;

    assign o_disk_to_memory = direction;
    assign o_mem_valid = (dma_state == ST_FETCH_ADDR || dma_state == ST_FETCH_COUNT) ||
                         (dma_state == ST_TRANSFER && (!direction || i_disk_word_valid));
    assign o_mem_write = dma_state == ST_TRANSFER && direction;
    assign o_mem_addr = dma_state == ST_FETCH_ADDR  ? descriptor         :
                        dma_state == ST_FETCH_COUNT ? descriptor + 32'd4 :
                                                      {data_addr[31: 2], 2'b00};
    assign o_mem_wdata = data_addr[1] ? {i_disk_word, 16'h0000} : {16'h0000, i_disk_word};
    assign o_mem_be = dma_state != ST_TRANSFER ? 4'hF : data_addr[1] ? 4'b1100 : 4'b0011;
    assign o_disk_word_ready = dma_state == ST_TRANSFER && direction && i_mem_ready && !i_mem_error;
    assign o_memory_word_valid = dma_state == ST_DELIVER;
    assign o_memory_word = read_word;

    always_comb begin
        o_reg_rdata = 32'h0000_0000;
        if (i_reg_select)
            o_reg_rdata = prdt;
        else begin
            o_reg_rdata[7: 0] = {4'b0000, direction, 2'b00, start_bit};
            o_reg_rdata[23: 16] = {5'b00000, (interrupt_status || (i_ata_irq && !irq_d)), error_status, active};
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dma_state <= ST_IDLE;
            start_bit <= 1'b0;
            direction <= 1'b0;
            error_status <= 1'b0;
            interrupt_status <= 1'b0;
            irq_d <= 1'b0;
            prdt <= 32'h0000_0000;
            descriptor <= 32'h0000_0000;
            descriptor_addr <= 32'h0000_0000;
            data_addr <= 32'h0000_0000;
            region_left <= 17'd0;
            transfer_left <= 24'd0;
            end_table <= 1'b0;
            read_word <= 16'h0000;
            o_done <= 1'b0;
            o_fault <= 1'b0;
            abort_pending <= 1'b0;
            abort_fault <= 1'b0;
        end else begin
            irq_d <= i_ata_irq;
            o_done <= 1'b0;
            o_fault <= 1'b0;
            if (i_ata_irq && !irq_d)
                interrupt_status <= 1'b1;
            if (i_reg_valid && i_reg_write) begin
                if (i_reg_select) begin
                    if (!active) begin
                        for (int lane = 0; lane < 4; lane++)
                            if (i_reg_be[lane])
                                prdt[lane * 8 +: 8] <= i_reg_wdata[lane * 8 +: 8];
                        prdt[1: 0] <= 2'b00;
                    end
                end else begin
                    if (i_reg_be[0]) begin
                        start_bit <= i_reg_wdata[0];
                        if (!active)
                            direction <= i_reg_wdata[3];
                    end
                    if (i_reg_be[2]) begin
                        if (i_reg_wdata[17]) error_status <= 1'b0;
                        if (i_reg_wdata[18] && !(i_ata_irq && !irq_d)) interrupt_status <= 1'b0;
                    end
                end
            end
            if (abort_pending) begin
                if (!o_mem_valid || i_mem_ready) begin
                    dma_state <= ST_IDLE;
                    abort_pending <= 1'b0;
                    if (abort_fault) begin
                        error_status <= 1'b1;
                        o_fault <= 1'b1;
                    end
                end
            end else if (active && (!i_bus_master_enable || i_ata_error || stop_request)) begin
                if (o_mem_valid && !i_mem_ready) begin
                    abort_pending <= 1'b1;
                    abort_fault <= !i_bus_master_enable || i_ata_error;
                end else begin
                    dma_state <= ST_IDLE;
                    if (!i_bus_master_enable || i_ata_error) begin
                        error_status <= 1'b1;
                        o_fault <= 1'b1;
                    end
                end
            end else if (o_mem_valid && i_mem_ready && i_mem_error) begin
                dma_state <= ST_IDLE;
                error_status <= 1'b1;
                o_fault <= 1'b1;
            end else begin
                unique case (dma_state)
                    ST_IDLE: if (start_bit && !o_done && !o_fault && i_bus_master_enable && i_ata_request) begin
                        if (i_ata_bytes == 0 || i_ata_bytes[0] || direction != i_ata_to_memory) begin
                            error_status <= 1'b1;
                            o_fault <= 1'b1;
                        end else begin
                            descriptor <= prdt;
                            transfer_left <= i_ata_bytes;
                            dma_state <= ST_FETCH_ADDR;
                        end
                    end
                    ST_FETCH_ADDR: if (i_mem_ready) begin
                        descriptor_addr <= i_mem_rdata;
                        dma_state <= ST_FETCH_COUNT;
                    end
                    ST_FETCH_COUNT: if (i_mem_ready) begin
                        if (descriptor_bad) begin
                            dma_state <= ST_IDLE;
                            error_status <= 1'b1;
                            o_fault <= 1'b1;
                        end else begin
                            data_addr <= descriptor_addr;
                            region_left <= count_value;
                            end_table <= i_mem_rdata[31];
                            dma_state <= ST_TRANSFER;
                        end
                    end
                    ST_TRANSFER: if (!direction && i_mem_ready) begin
                        read_word <= data_addr[1] ? i_mem_rdata[31: 16] : i_mem_rdata[15: 0];
                        dma_state <= ST_DELIVER;
                    end
                    default: begin end
                endcase
                if (transfer_step) begin
                    data_addr <= data_addr + 32'd2;
                    region_left <= region_left - 17'd2;
                    transfer_left <= transfer_left - 24'd2;
                    if (region_left == 17'd2) begin
                        if (end_table) begin
                            dma_state <= ST_IDLE;
                            o_done <= 1'b1;
                        end else begin
                            descriptor <= descriptor + 32'd8;
                            dma_state <= ST_FETCH_ADDR;
                        end
                    end else
                        dma_state <= ST_TRANSFER;
                end
            end
            if (o_done || o_fault)
                start_bit <= 1'b0;
        end
    end
endmodule
