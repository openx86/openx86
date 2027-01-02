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
//  File       : ata_controller.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  ATA task file, command state machine and PIO/DMA data path.
// ----------------------------------------------------------------------------
//  Description:
//  The ATA state machine sequences commands and transfers words through a
//  disk byte interface. Sector requests wait for backend completion in SDIO
//  mode. PIO and DMA share the data path, with interrupt and software reset
//  support.
// ============================================================================

module ata_controller #(
    parameter int P_SECTOR_BYTES   = 512, // Sector bytes
    parameter int P_SECTOR_COUNT   = 2048, // Number of sector entries
    parameter bit P_USE_SDIO_DISK  = 1'b0, // Selects the SDIO disk interface
    parameter bit P_ENABLE_DMA     = 1'b0, // Enables DMA support
    parameter int P_CHS_HEADS      = P_SECTOR_COUNT == 2880 ? 2 : 16, // Chs heads
    parameter int P_CHS_SECTORS    = P_SECTOR_COUNT == 2880 ? 18 : 63 // Chs sectors
) (
    input  logic         i_cs_n, // Chip select (active-low)
    input  logic         i_rd_n, // Read (active-low)
    input  logic         i_wr_n, // Write (active-low)
    input  logic [15: 0] i_addr, // Address
    input  logic [15: 0] i_wdata, // Write data
    output logic [15: 0] o_rdata, // Read data
    output logic         o_irq, // Interrupt
    output logic         o_command_busy, // Indicates command is busy
    output logic         o_dma_request, // DMA request
    output logic         o_dma_error, // DMA error
    output logic         o_dma_to_memory, // DMA to memory
    output logic [23: 0]  o_dma_bytes, // Number of bytes for DMA
    output logic         o_dma_disk_valid, // Indicates a valid DMA disk transfer
    output logic [15: 0] o_dma_disk_word, // DMA disk word
    input  logic         i_dma_disk_ready, // Indicates readiness for DMA disk
    input  logic         i_dma_memory_valid, // Indicates a valid DMA memory transfer
    input  logic [15: 0] i_dma_memory_word, // DMA memory word
    output logic         o_dma_memory_ready, // Indicates readiness for DMA memory
    input  logic         i_dma_fault, // DMA fault
    output logic [31: 0] o_disk_raddr, // Disk read address
    input  logic [7: 0]  i_disk_rdata, // Disk read data
    input  logic [7: 0]  i_disk_rdata_next, // Disk read data next
    output logic [31: 0] o_disk_waddr, // Disk write address
    output logic [7: 0]  o_disk_wdata, // Disk write data
    output logic [7: 0]  o_disk_wdata_hi, // Disk write data hi
    output logic         o_disk_we, // Disk write enable
    output logic         o_disk_we_hi, // Disk write enable hi
    output logic         o_disk_sector_req, // Disk sector request
    output logic         o_disk_sector_write, // Disk sector write
    input  logic         i_disk_sector_ready, // Indicates readiness for disk sector
    input  logic         i_disk_sector_error, // Disk sector error
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    // ============================================================
    // ATA command state machine
    // ============================================================
    typedef enum logic [ 2: 0] {
        ST_IDLE,
        ST_WAIT_SECTOR,
        ST_DRQ,
        ST_WRITE_DRQ,
        ST_COMMIT_SECTOR,
        ST_VERIFY_WAIT,
        ST_VERIFY_GAP
    } ata_state_t;

    ata_state_t ata_state;

    // ============================================================
    // ATA register mirrors
    // ============================================================
    logic [ 7: 0] sector_cnt;
    logic [ 7: 0] lba_lo, lba_mid, lba_hi;
    logic [ 7: 0] drv_head;
    logic [ 7: 0] status_r;
    logic [ 7: 0] error_r;
    logic         identify_active;
    logic [ 8: 0] identify_words;

    // ============================================================
    // data path signals
    // ============================================================
    logic [ 8: 0] buf_ptr;
    logic [31: 0] mem_off;
    logic         wr_data_d;
    logic         rd_data_d;
    logic [ 8: 0] sectors_left;

    // ============================================================
    // disk backend interface
    // ============================================================

    // ============================================================
    // localparams and address calculation
    // ============================================================
    localparam logic [ 7: 0] LP_ST_RDY = 8'h40; // Status rdy encoding
    localparam logic [ 7: 0] LP_ST_DRQ  = 8'h08; // Status drq encoding
    localparam logic [ 7: 0] LP_ST_BSY  = 8'h80; // Status bsy encoding
    localparam logic [ 7: 0] LP_ST_ERR  = 8'h01; // Status err encoding
    localparam logic [ 7: 0] LP_ERR_IDNF = 8'h10; // Err idnf encoding
    localparam logic [ 7: 0] LP_ERR_ABRT = 8'h04; // Err abrt encoding

    localparam int LP_TRACKS_PER_CYLINDER = P_CHS_HEADS * P_CHS_SECTORS; // Tracks per cylinder constant
    localparam int LP_CYLINDERS =
        ((P_SECTOR_COUNT + LP_TRACKS_PER_CYLINDER - 1) / LP_TRACKS_PER_CYLINDER > 16383) ?
        16383 : ((P_SECTOR_COUNT + LP_TRACKS_PER_CYLINDER - 1) / LP_TRACKS_PER_CYLINDER); // Cylinders constant

    wire logic         async_on = P_USE_SDIO_DISK;
    wire logic [31: 0] mem_bytes = P_SECTOR_BYTES * P_SECTOR_COUNT;
    wire logic [31: 0] byte_addr = mem_off * 32'(P_SECTOR_BYTES) + { 23'h0, buf_ptr };
    logic [31: 0] command_lba;
    wire logic         command_address_valid = drv_head[6] ||
                                   ((lba_lo >= 8'd1) && (lba_lo <= 8'(P_CHS_SECTORS)) &&
                                    (32'(drv_head[3: 0]) < 32'(P_CHS_HEADS)));
    wire logic [15: 0] command_cylinder = {lba_hi, lba_mid};
    wire logic [ 8: 0] command_count = sector_cnt == 8'd0 ? 9'd256 : {1'b0, sector_cnt};
    wire logic         command_in_range = command_address_valid &&
                              ({1'b0, command_lba} + 33'(command_count)) <= 33'(P_SECTOR_COUNT);
    wire logic         state_is_wait_sector = (ata_state == ST_WAIT_SECTOR || ata_state == ST_VERIFY_WAIT);
    wire logic         state_is_commit_sector = (ata_state == ST_COMMIT_SECTOR);
    wire logic [ 7: 0] wdata_low = i_wdata[ 7: 0];
    logic         data_port_write_event;
    logic         irq_pending;
    logic         interrupt_disable;
    logic         software_reset;
    logic [7: 0]  features;
    wire logic state_is_drq = (ata_state == ST_DRQ);
    wire logic state_is_write_drq = (ata_state == ST_WRITE_DRQ);
    logic dma_active;
    logic dma_read;
    logic [23: 0] dma_bytes;
    wire logic dma_read_step = dma_active && dma_read && state_is_drq && i_dma_disk_ready;
    wire logic dma_write_step = dma_active && !dma_read && state_is_write_drq && i_dma_memory_valid;
    wire logic [15: 0] data_write_word = dma_active ? i_dma_memory_word : i_wdata;
    logic dma_mode_selected;
    logic multiple_enabled;

    assign o_disk_raddr       = byte_addr;
    assign o_disk_waddr       = byte_addr;
    assign o_command_busy = ata_state != ST_IDLE;
    assign o_dma_request = dma_active;
    assign o_dma_error = status_r[0];
    assign o_dma_to_memory = dma_read;
    assign o_dma_bytes = dma_bytes;
    assign o_dma_disk_valid = dma_active && dma_read && state_is_drq;
    assign o_dma_disk_word = {i_disk_rdata_next, i_disk_rdata};
    assign o_dma_memory_ready = dma_active && !dma_read && state_is_write_drq;
    assign o_disk_we          = data_port_write_event || dma_write_step;
    assign o_disk_we_hi       = o_disk_we;
    assign o_disk_wdata       = data_write_word[7: 0];
    assign o_disk_wdata_hi    = data_write_word[15: 8];
    assign o_disk_sector_write = state_is_commit_sector;
    assign o_disk_sector_req  = async_on && (state_is_wait_sector || state_is_commit_sector);
    assign command_lba = drv_head[6] ? {4'h0, drv_head[3: 0], lba_hi, lba_mid, lba_lo} :
                         (32'(command_cylinder) * 32'(LP_TRACKS_PER_CYLINDER)) +
                         (32'(drv_head[3: 0]) * 32'(P_CHS_SECTORS)) + 32'(lba_lo) - 32'd1;

    wire logic         io_write_strobe = !i_cs_n && !i_wr_n;
    wire logic         io_read_strobe = !i_cs_n && !i_rd_n;
    wire logic         addr_is_data_port = (i_addr == 16'h01F0);
    wire logic         cmd_is_read = (wdata_low == 8'h20) || (wdata_low == 8'h21) ||
                         (P_ENABLE_DMA && wdata_low == 8'hC8) ||
                         (multiple_enabled && wdata_low == 8'hC4);
    wire logic         cmd_is_write = (wdata_low == 8'h30) || (wdata_low == 8'h31) ||
                          (P_ENABLE_DMA && wdata_low == 8'hCA) ||
                          (multiple_enabled && wdata_low == 8'hC5);
    wire logic         cmd_is_identify = (wdata_low == 8'hEC);
    wire logic         data_port_read_event = io_read_strobe & addr_is_data_port & state_is_drq & !dma_active;

    assign o_irq = irq_pending && !interrupt_disable && !software_reset;
    assign data_port_write_event  = io_write_strobe & addr_is_data_port & state_is_write_drq & !dma_active;

    // ATA registers and state: writes update LBA/command; data-port reads advance the buffer pointer; SDIO waits for sector readiness
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            ata_state             <= ST_IDLE;
            sector_cnt        <= 8'h01;
            lba_lo            <= '0;
            lba_mid           <= '0;
            lba_hi            <= '0;
            drv_head          <= 8'hE0;
            status_r          <= LP_ST_RDY;
            error_r           <= 8'h00;
            buf_ptr           <= '0;
            mem_off           <= '0;
            rd_data_d         <= 1'b0;
            wr_data_d         <= 1'b0;
            sectors_left      <= 9'd0;
            identify_active   <= 1'b0;
            identify_words    <= '0;
            irq_pending       <= 1'b0;
            interrupt_disable <= 1'b0;
            software_reset    <= 1'b0;
            features          <= 8'h00;
            dma_active        <= 1'b0;
            dma_read          <= 1'b0;
            dma_bytes         <= 24'd0;
            dma_mode_selected <= 1'b0;
            multiple_enabled <= 1'b0;
        end else begin
            if (io_read_strobe && i_addr == 16'h01F7 && !drv_head[4])
                irq_pending <= 1'b0;
            if (io_write_strobe && i_addr == 16'h03F6) begin
                interrupt_disable <= wdata_low[1];
                software_reset <= wdata_low[2];
                if (wdata_low[2]) begin
                    ata_state <= ST_IDLE;
                    status_r <= LP_ST_BSY;
                    irq_pending <= 1'b0;
                    identify_active <= 1'b0;
                    dma_active <= 1'b0;
                    dma_mode_selected <= 1'b0;
                    multiple_enabled <= 1'b0;
                    rd_data_d <= 1'b0;
                    wr_data_d <= 1'b0;
                end else if (software_reset) begin
                    ata_state <= ST_IDLE;
                    status_r <= LP_ST_RDY;
                    error_r <= 8'h01;
                    sector_cnt <= 8'h01;
                    lba_lo <= 8'h01;
                    lba_mid <= 8'h00;
                    lba_hi <= 8'h00;
                    drv_head <= 8'hE0;
                    buf_ptr <= '0;
                    irq_pending <= 1'b0;
                end
            end else if (software_reset) begin
                ata_state <= ST_IDLE;
                status_r <= LP_ST_BSY;
            end else if (dma_active && i_dma_fault) begin
                dma_active <= 1'b0;
                ata_state <= ST_IDLE;
                status_r <= LP_ST_RDY | LP_ST_ERR;
                error_r <= LP_ERR_ABRT;
                irq_pending <= 1'b1;
            end else if (async_on && (state_is_wait_sector || state_is_commit_sector) && i_disk_sector_error) begin
                ata_state    <= ST_IDLE;
                status_r <= LP_ST_RDY | LP_ST_ERR;
                error_r  <= LP_ERR_ABRT;
                dma_active <= 1'b0;
                irq_pending <= 1'b1;
            end else if (ata_state == ST_VERIFY_WAIT && i_disk_sector_ready) begin
                if (sectors_left <= 9'd1) begin
                    ata_state <= ST_IDLE;
                    status_r <= LP_ST_RDY;
                    sector_cnt <= 8'h00;
                    irq_pending <= 1'b1;
                end else begin
                    sectors_left <= sectors_left - 9'd1;
                    sector_cnt <= sector_cnt - 8'd1;
                    mem_off <= mem_off + 32'd1;
                    ata_state <= ST_VERIFY_GAP;
                end
            end else if (ata_state == ST_VERIFY_GAP) begin
                ata_state <= ST_VERIFY_WAIT;
            end else if (async_on && (state_is_wait_sector) && i_disk_sector_ready) begin
                ata_state    <= ST_DRQ;
                buf_ptr  <= '0;
                status_r <= LP_ST_DRQ | LP_ST_RDY;
                if (!dma_active) irq_pending <= 1'b1;
            end else if (async_on && state_is_commit_sector && i_disk_sector_ready) begin
                buf_ptr <= '0;
                if (!dma_active || sectors_left <= 9'd1) irq_pending <= 1'b1;
                if (sectors_left <= 9'd1) begin
                    dma_active <= 1'b0;
                    sector_cnt <= 8'h00;
                    ata_state    <= ST_IDLE;
                    status_r <= LP_ST_RDY;
                end else begin
                    sectors_left <= sectors_left - 9'd1;
                    sector_cnt <= sector_cnt - 8'd1;
                    if (drv_head[6]) begin
                        {drv_head[3: 0], lba_hi, lba_mid, lba_lo} <=
                            {drv_head[3: 0], lba_hi, lba_mid, lba_lo} + 28'd1;
                    end else if (lba_lo == 8'd63) begin
                        lba_lo <= 8'd1;
                        if (drv_head[3: 0] == 4'd15) begin
                            drv_head[3: 0] <= 4'd0;
                            {lba_hi, lba_mid} <= {lba_hi, lba_mid} + 16'd1;
                        end else
                            drv_head[3: 0] <= drv_head[3: 0] + 4'd1;
                    end else
                        lba_lo <= lba_lo + 8'd1;
                    mem_off <= mem_off + 32'd1;
                    ata_state        <= ST_WRITE_DRQ;
                    status_r     <= LP_ST_DRQ | LP_ST_RDY;
                end
            end else if (io_write_strobe) begin
                unique case (i_addr)
                    16'h01F1: features   <= wdata_low;
                    16'h01F2: sector_cnt <= wdata_low;
                    16'h01F3: lba_lo     <= wdata_low;
                    16'h01F4: lba_mid    <= wdata_low;
                    16'h01F5: lba_hi     <= wdata_low;
                    16'h01F6: drv_head   <= wdata_low;
                    16'h01F7: if (!drv_head[4]) begin
                        irq_pending <= 1'b0;
                        if (cmd_is_read || cmd_is_write) begin
                            buf_ptr         <= '0;
                            identify_active <= 1'b0;
                            dma_active <= P_ENABLE_DMA && (wdata_low == 8'hC8 || wdata_low == 8'hCA);
                            dma_read <= cmd_is_read;
                            dma_bytes <= 24'(command_count) << 9;
                            if (!command_in_range) begin
                                dma_active   <= 1'b0;
                                ata_state        <= ST_IDLE;
                                status_r     <= LP_ST_RDY | LP_ST_ERR;
                                error_r      <= LP_ERR_IDNF;
                                irq_pending  <= 1'b1;
                                sectors_left <= 9'd0;
                            end else begin
                                mem_off      <= command_lba;
                                sectors_left <= command_count;
                                error_r      <= 8'h00;
                                if (cmd_is_write) begin
                                    ata_state    <= ST_WRITE_DRQ;
                                    status_r <= LP_ST_DRQ | LP_ST_RDY;
                                end else if (async_on) begin
                                    ata_state    <= ST_WAIT_SECTOR;
                                    status_r <= LP_ST_BSY;
                                end else begin
                                    ata_state    <= ST_DRQ;
                                    status_r <= LP_ST_DRQ | LP_ST_RDY;
                                    if (!(P_ENABLE_DMA && wdata_low == 8'hC8)) irq_pending <= 1'b1;
                                end
                            end
                        end else if (wdata_low == 8'h40 || wdata_low == 8'h41) begin
                            if (!command_in_range) begin
                                ata_state <= ST_IDLE;
                                status_r <= LP_ST_RDY | LP_ST_ERR;
                                error_r <= LP_ERR_IDNF;
                                irq_pending <= 1'b1;
                            end else if (async_on) begin
                                mem_off <= command_lba;
                                sectors_left <= command_count;
                                ata_state <= ST_VERIFY_WAIT;
                                status_r <= LP_ST_BSY;
                                error_r <= 8'h00;
                            end else begin
                                ata_state <= ST_IDLE;
                                status_r <= LP_ST_RDY;
                                sector_cnt <= 8'h00;
                                error_r <= 8'h00;
                                irq_pending <= 1'b1;
                            end
                        end else if ((wdata_low == 8'hC6 && (sector_cnt == 0 || sector_cnt == 1)) ||
                                     wdata_low == 8'h90 ||
                                     (wdata_low == 8'h91 && sector_cnt == 8'd63 && drv_head[3: 0] == 4'd15)) begin
                            ata_state <= ST_IDLE;
                            status_r <= LP_ST_RDY;
                            error_r <= wdata_low == 8'h90 ? 8'h01 : 8'h00;
                            irq_pending <= 1'b1;
                            if (wdata_low == 8'hC6)
                                multiple_enabled <= sector_cnt == 8'd1;
                        end else if (cmd_is_identify) begin
                            // IDENTIFY DEVICE — 256 words of canned geometry
                            buf_ptr         <= '0;
                            identify_words  <= '0;
                            identify_active <= 1'b1;
                            sectors_left    <= 9'd1;
                            ata_state           <= ST_DRQ;
                            status_r        <= LP_ST_DRQ | LP_ST_RDY;
                            error_r         <= 8'h00;
                            irq_pending     <= 1'b1;
                        end else if ((wdata_low == 8'hE7) || (wdata_low == 8'hE5) ||
                                     ((wdata_low == 8'hEF) && (features == 8'h82)) ||
                                     (P_ENABLE_DMA && wdata_low == 8'hEF && features == 8'h03 &&
                                      (sector_cnt == 8'h20 || sector_cnt == 8'h00 || sector_cnt == 8'h08))) begin
                            ata_state <= ST_IDLE;
                            status_r <= LP_ST_RDY;
                            error_r <= 8'h00;
                            irq_pending <= 1'b1;
                            if (wdata_low == 8'hE5)
                                sector_cnt <= 8'hFF;
                            if (wdata_low == 8'hEF && features == 8'h03)
                                dma_mode_selected <= sector_cnt == 8'h20;
                        end else begin
                            ata_state <= ST_IDLE;
                            status_r <= LP_ST_RDY | LP_ST_ERR;
                            error_r <= LP_ERR_ABRT;
                            irq_pending <= 1'b1;
                        end
                    end
                    16'h03F6: ;
                    default : ;
                endcase
            end

            // Falling edge of data-port read advances the sector cursor.
            // Each CPU IN transaction produces exactly one strobe pulse (word I/O is no longer split into two
            // same-address byte reads), so no cooldown window is needed; back-to-back reads (REP INSW / tight loops)
            // advance word by word per the ATA DRQ protocol.
            if ((rd_data_d && !data_port_read_event) || dma_read_step) begin
                if (identify_active) begin
                    if (identify_words >= 9'd255) begin
                        ata_state           <= ST_IDLE;
                        status_r        <= LP_ST_RDY;
                        identify_active <= 1'b0;
                        identify_words  <= '0;
                        buf_ptr         <= '0;
                    end else
                        identify_words <= identify_words + 9'd1;
                end else if (buf_ptr >= (9'(P_SECTOR_BYTES) - 9'd2)) begin
                    if (sectors_left <= 9'd1) begin
                        if (dma_active) begin
                            dma_active <= 1'b0;
                            irq_pending <= 1'b1;
                        end
                        sector_cnt <= 8'h00;
                        ata_state    <= ST_IDLE;
                        status_r <= LP_ST_RDY;
                        buf_ptr  <= '0;
                    end else begin
                        sectors_left <= sectors_left - 9'd1;
                        sector_cnt <= sector_cnt - 8'd1;
                        if (drv_head[6]) begin
                            {drv_head[3: 0], lba_hi, lba_mid, lba_lo} <=
                                {drv_head[3: 0], lba_hi, lba_mid, lba_lo} + 28'd1;
                        end else if (lba_lo == 8'd63) begin
                            lba_lo <= 8'd1;
                            if (drv_head[3: 0] == 4'd15) begin
                                drv_head[3: 0] <= 4'd0;
                                {lba_hi, lba_mid} <= {lba_hi, lba_mid} + 16'd1;
                            end else
                                drv_head[3: 0] <= drv_head[3: 0] + 4'd1;
                        end else
                            lba_lo <= lba_lo + 8'd1;
                        mem_off <= mem_off + 32'd1;
                        buf_ptr      <= '0;
                        if (async_on) begin
                            ata_state    <= ST_WAIT_SECTOR;
                            status_r <= LP_ST_BSY;
                        end else begin
                            ata_state    <= ST_DRQ;
                            status_r <= LP_ST_DRQ | LP_ST_RDY;
                            if (!dma_active) irq_pending <= 1'b1;
                        end
                    end
                end else
                    buf_ptr <= buf_ptr + 9'd2;
            end

            if ((wr_data_d && !data_port_write_event) || dma_write_step) begin
                if (buf_ptr >= (9'(P_SECTOR_BYTES) - 9'd2)) begin
                    if (!async_on && (!dma_active || sectors_left <= 9'd1))
                        irq_pending <= 1'b1;
                    if (async_on) begin
                        ata_state    <= ST_COMMIT_SECTOR;
                        status_r <= LP_ST_BSY;
                        buf_ptr  <= '0;
                    end else if (sectors_left <= 9'd1) begin
                        dma_active <= 1'b0;
                        sector_cnt <= 8'h00;
                        ata_state    <= ST_IDLE;
                        status_r <= LP_ST_RDY;
                        buf_ptr  <= '0;
                    end else begin
                        sectors_left <= sectors_left - 9'd1;
                        sector_cnt <= sector_cnt - 8'd1;
                        if (drv_head[6]) begin
                            {drv_head[3: 0], lba_hi, lba_mid, lba_lo} <=
                                {drv_head[3: 0], lba_hi, lba_mid, lba_lo} + 28'd1;
                        end else if (lba_lo == 8'd63) begin
                            lba_lo <= 8'd1;
                            if (drv_head[3: 0] == 4'd15) begin
                                drv_head[3: 0] <= 4'd0;
                                {lba_hi, lba_mid} <= {lba_hi, lba_mid} + 16'd1;
                            end else
                                drv_head[3: 0] <= drv_head[3: 0] + 4'd1;
                        end else
                            lba_lo <= lba_lo + 8'd1;
                        mem_off <= mem_off + 32'd1;
                        buf_ptr      <= '0;
                        ata_state        <= ST_WRITE_DRQ;
                        status_r     <= LP_ST_DRQ | LP_ST_RDY;
                    end
                end else
                    buf_ptr <= buf_ptr + 9'd2;
            end

            rd_data_d <= data_port_read_event;
            wr_data_d <= data_port_write_event;
        end
    end

    // Minimal ATA IDENTIFY DEVICE payload (little-endian words on the wire).
    function automatic logic [15: 0] f_identify_word(input logic [ 8: 0] idx);
        unique case (idx)
            9'd0 : f_identify_word = 16'h0040;  // fixed disk
            9'd1 : f_identify_word = 16'(LP_CYLINDERS); // cylinders
            9'd3 : f_identify_word = 16'(P_CHS_HEADS);
            9'd6 : f_identify_word = 16'(P_CHS_SECTORS);
            9'd10: f_identify_word = 16'h4f50;
            9'd11: f_identify_word = 16'h454e;
            9'd12: f_identify_word = 16'h5838;
            9'd13: f_identify_word = 16'h362d;
            9'd14: f_identify_word = 16'h3030;
            9'd15: f_identify_word = 16'h3030;
            9'd16: f_identify_word = 16'h3030;
            9'd17: f_identify_word = 16'h3030;
            9'd18: f_identify_word = 16'h3030;
            9'd19: f_identify_word = 16'h3031;
            9'd23: f_identify_word = 16'h312e;
            9'd24: f_identify_word = 16'h3020;
            9'd25: f_identify_word = 16'h2020;
            9'd26: f_identify_word = 16'h2020;
            9'd27: f_identify_word = 16'h4f70;
            9'd28: f_identify_word = 16'h656e;
            9'd29: f_identify_word = 16'h5838;
            9'd30: f_identify_word = 16'h3620;
            9'd31: f_identify_word = 16'h5344;
            9'd32: f_identify_word = 16'h2041;
            9'd33: f_identify_word = 16'h5441;
            9'd34: f_identify_word = 16'h2044;
            9'd35: f_identify_word = 16'h6973;
            9'd36: f_identify_word = 16'h6b20;
            9'd37: f_identify_word = 16'h2020;
            9'd38: f_identify_word = 16'h2020;
            9'd39: f_identify_word = 16'h2020;
            9'd40: f_identify_word = 16'h2020;
            9'd41: f_identify_word = 16'h2020;
            9'd42: f_identify_word = 16'h2020;
            9'd43: f_identify_word = 16'h2020;
            9'd44: f_identify_word = 16'h2020;
            9'd45: f_identify_word = 16'h2020;
            9'd46: f_identify_word = 16'h2020;
            9'd47: f_identify_word = 16'h8001;
            9'd49: f_identify_word = P_ENABLE_DMA ? 16'h0300 : 16'h0200;  // LBA supported
            9'd53: f_identify_word = 16'h0001;  // fields valid
            9'd59: f_identify_word = multiple_enabled ? 16'h0101 : 16'h0000;
            9'd54: f_identify_word = 16'(LP_CYLINDERS);
            9'd55: f_identify_word = 16'(P_CHS_HEADS);
            9'd56: f_identify_word = 16'(P_CHS_SECTORS);
            9'd57: f_identify_word = 16'(LP_CYLINDERS * LP_TRACKS_PER_CYLINDER);
            9'd58: f_identify_word = 16'((LP_CYLINDERS * LP_TRACKS_PER_CYLINDER) >> 16);
            9'd60: f_identify_word = 16'(P_SECTOR_COUNT);
            9'd61: f_identify_word = 16'(P_SECTOR_COUNT >> 16);
            9'd63: f_identify_word = P_ENABLE_DMA ?
                                      (dma_mode_selected ? 16'h0101 : 16'h0001) : 16'h0000;
            9'd80  : f_identify_word = 16'h0010;  // ATA-4
            9'd83  : f_identify_word = 16'h0000;  // no LBA48
            default: f_identify_word = 16'h0000;
        endcase
    endfunction

    // Combinational read path: default FF; decode register ports and the data port (1F0 = 16-bit little-endian)
    wire logic cond_io_read_strobe_and = io_read_strobe && !drv_head[4];
    wire logic cond_byte_addr_lt = byte_addr < mem_bytes;
    wire logic cond_io_read_strobe_eq = io_read_strobe && drv_head[4] && (i_addr == 16'h01F7 || i_addr == 16'h03F6);

    always_comb begin
        o_rdata = 16'hFFFF;
        if (cond_io_read_strobe_and) begin
            unique case (i_addr)
                16'h01F0: begin
                    if (state_is_drq) begin
                        o_rdata = ((|(identify_active)) === 1'b1)       ? f_identify_word(identify_words)   :
                                  ((|(cond_byte_addr_lt)) === 1'b1) ? {i_disk_rdata_next, i_disk_rdata} :
                                                                          16'h0000;
                    end else if (state_is_write_drq) begin
                        o_rdata = 16'h0000;
                    end else
                        o_rdata = 16'h0000;
                end
                16'h01F1: o_rdata = {8'hFF, error_r};
                16'h01F2: o_rdata = {8'hFF, sector_cnt};
                16'h01F3: o_rdata = {8'hFF, lba_lo};
                16'h01F4: o_rdata = {8'hFF, lba_mid};
                16'h01F5: o_rdata = {8'hFF, lba_hi};
                16'h01F6: o_rdata = {8'hFF, drv_head};
                16'h01F7: o_rdata = {status_r, status_r}; // both lanes (odd-port IN)
                16'h03F6: o_rdata = {status_r, status_r}; // alternate status
                default : o_rdata = 16'hFFFF; // unimplemented port
            endcase
        end
        // An absent slave reports zero status so firmware can select the master.
        if (cond_io_read_strobe_eq)
            o_rdata = 16'h0000;
    end

endmodule
