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
//  File       : chip_82077_fdc.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  PC/AT 82077-compatible floppy controller implementing the command/result
//  FIFO, drive geometry model, DMA channel handshakes and a sector-oriented
//  media backend interface.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cs_n, i_rd_n, i_wr_n, i_a, i_d, i_dack,
//  i_tc, among others.
//
//  The output interface includes o_d, o_irq, o_drq, o_dma_data, o_media_req,
//  o_media_we, o_media_lba, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates fdc_state, dor, tape, command, position, sensed_status,
//  reset_sense_count, sense_pending, disk_changed, cylinder, among others.
//
//  Selection logic uses case decoding on i_a, fdc_state, opcode and
//  command[4:0].
//
//  Continuous assignments include o_drq = (fdc_state == FDC_DMA) && dor[3] &&
//  dma_mode; o_dma_data = i_media_rdata; o_media_we = fdc_state ==
//  FDC_WRITE_REQ; o_media_byte_addr = byte_index; o_media_byte_we = o_drq &&
//  i_dack && write_data.
//
//  Helper functions used by the module include f_parameter_count.
//
//  Clocked updates include fdc_state <= FDC_IDLE; end_sector <= LP_SECTORS;
//  tape <= i_d; dor <= i_d; o_irq <= dor[3]; o_irq <= i_d[3].
// ============================================================================

module chip_82077_fdc #(
    parameter bit P_ENABLE = 1'b1,
    parameter logic [ 7: 0] P_SECTORS_PER_TRACK = 8'd18
) (
    input  logic         i_cs_n,
    input  logic         i_rd_n,
    input  logic         i_wr_n,
    input  logic [2: 0]  i_a,
    input  logic [7: 0]  i_d,
    output logic [7: 0]  o_d,
    output logic         o_irq,
    output logic         o_drq,
    output logic [7: 0]  o_dma_data,
    input  logic         i_dack,
    input  logic         i_tc,
    input  logic [7: 0]  i_dma_data,
    output logic         o_media_req,
    output logic         o_media_we,
    output logic [12: 0] o_media_lba,
    input  logic         i_media_ready,
    input  logic         i_media_present,
    input  logic         i_media_writable,
    input  logic         i_media_done,
    input  logic         i_media_error,
    output logic [8: 0]  o_media_byte_addr,
    output logic         o_media_byte_we,
    output logic [7: 0]  o_media_wdata,
    input  logic [7: 0]  i_media_rdata,
    input  logic         clk,
    input  logic         rst_n
);

    localparam logic [ 7: 0] LP_CYLINDERS = 8'd80;
    localparam logic [ 7: 0] LP_SECTORS   = P_SECTORS_PER_TRACK;

    typedef enum logic [ 3: 0] {
        FDC_IDLE, FDC_PARAMS, FDC_DECODE, FDC_READ_REQ, FDC_READ_WAIT,
        FDC_DMA, FDC_WRITE_REQ, FDC_WRITE_WAIT, FDC_ADVANCE, FDC_RESULT
    } fdc_state_t;

    fdc_state_t fdc_state;
    logic [ 7: 0] dor, tape;
    logic [ 7: 0] command, position, sensed_status;
    logic [ 7: 0] params [ 0: 7];
    logic [ 7: 0] result [ 0: 6];
    logic [ 2: 0] param_index, last_param, result_index, last_result;
    logic [ 2: 0] reset_sense_count;
    logic         sense_pending, disk_changed;
    logic [ 7: 0] cylinder, sector, end_sector;
    logic         head, write_data, terminal_count, dma_mode;
    logic [ 8: 0] byte_index;
    logic         rd_strobe, wr_strobe, fifo_read, fifo_write;

    assign rd_strobe = !i_cs_n && !i_rd_n;
    assign wr_strobe = !i_cs_n && !i_wr_n;
    assign fifo_read = rd_strobe && (i_a == 3'd5);
    assign fifo_write = wr_strobe && (i_a == 3'd5);
    assign o_drq = (fdc_state == FDC_DMA) && dor[3] && dma_mode;
    assign o_dma_data = i_media_rdata;
    assign o_media_req = (fdc_state == FDC_READ_REQ || fdc_state == FDC_WRITE_REQ) &&
                         i_media_ready && i_media_present && (fdc_state == FDC_WRITE_REQ ? i_media_writable :
                         (!write_data && dor[4] && params[0][1:0] == 2'd0 && dma_mode && dor[3] &&
                          cylinder < LP_CYLINDERS && position == cylinder && params[2] <= 8'd1 &&
                          params[4] == 8'd2 && sector != 8'd0 && sector <= end_sector && end_sector <= LP_SECTORS));
    assign o_media_we = fdc_state == FDC_WRITE_REQ;
    assign o_media_lba = 13'(cylinder) * (13'(LP_SECTORS) * 13'd2) +
                         (head ? 13'(LP_SECTORS) : 13'd0) + 13'(sector) - 13'd1;
    assign o_media_byte_addr = byte_index;
    assign o_media_byte_we = o_drq && i_dack && write_data;
    assign o_media_wdata = i_dma_data;

    function automatic logic [ 3: 0] f_parameter_count(input logic [ 4: 0] opcode);
        case (opcode)
            5'h03, 5'h0F: f_parameter_count = 4'd2;
            5'h04, 5'h07, 5'h0A: f_parameter_count = 4'd1;
            5'h05, 5'h06: f_parameter_count = 4'd8;
            5'h13: f_parameter_count = 4'd3;
            default: f_parameter_count = 4'd0;
        endcase
    endfunction

    task automatic finish_data(
        input  logic [7: 0] status0,
        input  logic [7: 0] status1
    );
        result[0]    <= status0 | {5'b0, head, 2'b0};
        result[1]    <= status1;
        result[2]    <= 8'h00;
        result[3]    <= cylinder;
        result[4]    <= {7'b0, head};
        result[5]    <= sector;
        result[6]    <= 8'h02;
        result_index <= 3'd0;
        last_result  <= 3'd6;
        fdc_state    <= FDC_RESULT;
        o_irq        <= dor[3];
    endtask

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fdc_state         <= FDC_IDLE;
            dor               <= 8'h00;
            tape              <= 8'h00;
            command           <= 8'h00;
            position          <= 8'h00;
            sensed_status     <= 8'h80;
            reset_sense_count <= 3'd0;
            sense_pending     <= 1'b0;
            disk_changed      <= 1'b1;
            cylinder          <= 8'h00;
            sector            <= 8'h01;
            end_sector        <= LP_SECTORS;
            head              <= 1'b0;
            write_data        <= 1'b0;
            terminal_count    <= 1'b0;
            dma_mode          <= 1'b1;
            byte_index        <= 9'd0;
            param_index       <= 3'd0;
            last_param        <= 3'd0;
            result_index      <= 3'd0;
            last_result       <= 3'd0;
            o_irq             <= 1'b0;
            for (int i = 0; i < 8; i++)
                params[i] <= 8'h00;
            for (int i = 0; i < 7; i++)
                result[i] <= 8'h00;
        end else begin
            o_irq <= 1'b0;
            if (wr_strobe && i_a == 3'd3)
                tape <= i_d;
            if (wr_strobe && i_a == 3'd2)
                dor <= i_d;
            if (P_ENABLE) begin
                if (wr_strobe && ((i_a == 3'd2 && !i_d[2]) || (i_a == 3'd4 && i_d[7]))) begin
                    fdc_state         <= FDC_IDLE;
                    reset_sense_count <= 3'd0;
                    sense_pending     <= 1'b0;
                    disk_changed      <= 1'b1;
                    dma_mode          <= 1'b1;
                    if (i_a == 3'd4 && dor[2]) begin
                        reset_sense_count <= 3'd4;
                        o_irq             <= dor[3];
                    end
                end else if (wr_strobe && i_a == 3'd2 && i_d[2] && !dor[2]) begin
                    position          <= 8'h00;
                    reset_sense_count <= 3'd4;
                    o_irq             <= i_d[3];
                end else if (dor[2]) begin
                    case (fdc_state)
                        FDC_IDLE: if (fifo_write) begin
                            command     <= i_d;
                            param_index <= 3'd0;
                            last_param  <= 3'(f_parameter_count(i_d[4:0]) - 4'd1);
                            fdc_state   <= f_parameter_count(i_d[4:0]) == 4'd0 ? FDC_DECODE : FDC_PARAMS;
                        end
                        FDC_PARAMS: if (fifo_write) begin
                            params[param_index] <= i_d;
                            param_index <= param_index + 3'd1;
                            if (param_index == last_param)
                                fdc_state <= FDC_DECODE;
                        end
                        FDC_DECODE: begin
                            result_index <= 3'd0;
                            last_result  <= 3'd0;
                            case (command[4:0])
                                5'h03: begin
                                    dma_mode  <= !params[1][0];
                                    fdc_state <= FDC_IDLE;
                                end
                                5'h04: begin
                                    // ST3: write protect, ready, track zero, and two-sided medium.
                                    result[0] <= {1'b0, !i_media_writable, i_media_present &&
                                                 (params[0][1:0] == 2'd0), position == 8'h00,
                                                 1'b1, params[0][2:0]};
                                    fdc_state <= FDC_RESULT;
                                end
                                5'h07, 5'h0F: begin
                                    if (params[0][1:0] == 2'd0 && i_media_present) begin
                                        position     <= command[4:0] == 5'h07 ? 8'h00 : params[1];
                                        disk_changed <= 1'b0;
                                        sensed_status <= 8'h20 | {5'b0, params[0][2:0]};
                                    end else begin
                                        sensed_status <= 8'h68 | {5'b0, params[0][2:0]};
                                    end
                                    sense_pending <= 1'b1;
                                    fdc_state     <= FDC_IDLE;
                                    o_irq         <= dor[3];
                                end
                                5'h08: begin
                                    if (reset_sense_count != 3'd0) begin
                                        result[0]         <= 8'hC0 | (8'd4 - 8'(reset_sense_count));
                                        result[1]         <= 8'h00;
                                        reset_sense_count <= reset_sense_count - 3'd1;
                                        last_result       <= 3'd1;
                                    end else if (sense_pending) begin
                                        result[0]     <= sensed_status;
                                        result[1]     <= position;
                                        sense_pending <= 1'b0;
                                        last_result   <= 3'd1;
                                    end else begin
                                        result[0] <= 8'h80;
                                    end
                                    fdc_state <= FDC_RESULT;
                                end
                                5'h0A: begin
                                    result[0]   <= (i_media_present && params[0][1:0] == 2'd0 ? 8'h00 : 8'h48) |
                                                   {5'b0, params[0][2:0]};
                                    result[1]   <= 8'h00;
                                    result[2]   <= 8'h00;
                                    result[3]   <= position;
                                    result[4]   <= {7'b0, params[0][2]};
                                    result[5]   <= 8'h01;
                                    result[6]   <= 8'h02;
                                    last_result <= 3'd6;
                                    fdc_state   <= FDC_RESULT;
                                    o_irq       <= dor[3];
                                end
                                5'h05, 5'h06: begin
                                    cylinder       <= params[1];
                                    head           <= params[2][0];
                                    sector         <= params[3];
                                    end_sector     <= params[5];
                                    write_data     <= command[4:0] == 5'h05;
                                    terminal_count <= 1'b0;
                                    byte_index     <= 9'd0;
                                    fdc_state      <= FDC_READ_REQ;
                                end
                                5'h10: begin
                                    result[0] <= 8'h90;
                                    fdc_state <= FDC_RESULT;
                                end
                                5'h13: fdc_state <= FDC_IDLE;
                                default: begin
                                    result[0] <= 8'h80;
                                    fdc_state <= FDC_RESULT;
                                end
                            endcase
                        end
                        FDC_READ_REQ: begin
                            if (!i_media_present || !dor[4] || params[0][1:0] != 2'd0)
                                finish_data(8'h48, 8'h04);
                            else if (!dma_mode || !dor[3] || cylinder >= LP_CYLINDERS ||
                                     position != cylinder || params[2] > 8'd1 || params[4] != 8'd2 ||
                                     sector == 8'd0 || sector > end_sector || end_sector > LP_SECTORS)
                                finish_data(8'h40, 8'h04);
                            else if (write_data && !i_media_writable)
                                finish_data(8'h40, 8'h02);
                            else if (i_media_ready)
                                fdc_state <= write_data ? FDC_DMA : FDC_READ_WAIT;
                        end
                        FDC_READ_WAIT: if (i_media_done) begin
                            if (i_media_error)
                                finish_data(8'h40, 8'h20);
                            else
                                fdc_state <= FDC_DMA;
                        end
                        FDC_DMA: if (i_dack) begin
                            if (i_tc && byte_index != 9'd511) begin
                                finish_data(8'h40, 8'h10);
                            end else if (byte_index == 9'd511) begin
                                terminal_count <= i_tc;
                                fdc_state      <= write_data ? FDC_WRITE_REQ : FDC_ADVANCE;
                            end else begin
                                byte_index <= byte_index + 9'd1;
                            end
                        end
                        FDC_WRITE_REQ: begin
                            if (!i_media_present || !i_media_writable)
                                finish_data(8'h40, 8'h02);
                            else if (i_media_ready)
                                fdc_state <= FDC_WRITE_WAIT;
                        end
                        FDC_WRITE_WAIT: if (i_media_done) begin
                            if (i_media_error)
                                finish_data(8'h40, 8'h20);
                            else
                                fdc_state <= FDC_ADVANCE;
                        end
                        FDC_ADVANCE: begin
                            if (terminal_count) begin
                                finish_data(8'h00, 8'h00);
                            end else if (sector < end_sector || (command[7] && !head)) begin
                                byte_index <= 9'd0;
                                fdc_state  <= FDC_READ_REQ;
                                if (sector < end_sector) begin
                                    sector <= sector + 8'd1;
                                end else begin
                                    head   <= 1'b1;
                                    sector <= 8'd1;
                                end
                            end else begin
                                finish_data(8'h40, 8'h80);
                            end
                        end
                        FDC_RESULT: if (fifo_read) begin
                            if (result_index == last_result)
                                fdc_state <= FDC_IDLE;
                            else
                                result_index <= result_index + 3'd1;
                        end
                        default: fdc_state <= FDC_IDLE;
                    endcase
                end
            end
        end
    end

    always_comb begin
        o_d = 8'hFF;
        if (rd_strobe) begin
            case (i_a)
                3'd0, 3'd1: o_d = 8'h00;
                3'd2: o_d = dor;
                3'd3: o_d = tape;
                3'd4: begin
                    case (fdc_state)
                        FDC_IDLE: o_d = 8'h80;
                        FDC_PARAMS: o_d = 8'h90;
                        FDC_RESULT: o_d = 8'hD0;
                        default: o_d = 8'h10;
                    endcase
                end
                3'd5: if (fdc_state == FDC_RESULT) o_d = result[result_index];
                3'd7: o_d = {disk_changed || !i_media_present || !P_ENABLE, 7'b0};
                default: ;
            endcase
        end
    end

endmodule
