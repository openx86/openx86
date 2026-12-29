// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, and to permit persons to whom the Software is
//  furnished to do so, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : ide_controller.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Overview    : ATA task file and PIO disk controller.
//  Description : The controller sequences sector reads and writes through the disk backend, exposes the ATA task file and signals completion with a maskable interrupt. Data words advance after each read or write strobe. Software reset aborts the current command and restores the device signature.
// ============================================================================

module ide_controller #(
    parameter int P_SECTOR_BYTES   = 512,
    parameter int P_SECTOR_COUNT   = 2048,
    parameter bit P_USE_SDIO_DISK  = 1'b0,
    parameter bit P_ENABLE_DMA     = 1'b0
) (
    // =========================
    // ISA-style interface
    // =========================
    input  logic         i_cs_n,
    input  logic         i_rd_n,
    input  logic         i_wr_n,
    input  logic [15: 0] i_addr,
    input  logic [15: 0] i_wdata,
    output logic [15: 0] o_rdata,

    // =========================
    // SDIO PHY interface
    // =========================
    output logic         o_sdio_clk,
    output logic         o_sdio_cmd_out,
    output logic         o_sdio_cmd_oe,
    input  logic         i_sdio_cmd_in,
    output logic [3: 0]  o_sdio_dat_out,
    output logic         o_sdio_dat_oe,
    input  logic [3: 0]  i_sdio_dat_in,

    // =========================
    // clock and reset
    // =========================
    output logic         o_irq,
    output logic         o_command_busy,
    output logic         o_dma_request,
    output logic         o_dma_error,
    output logic         o_dma_to_memory,
    output logic [23: 0] o_dma_bytes,
    output logic         o_dma_disk_valid,
    output logic [15: 0] o_dma_disk_word,
    input  logic         i_dma_disk_ready,
    input  logic         i_dma_memory_valid,
    input  logic [15: 0] i_dma_memory_word,
    output logic         o_dma_memory_ready,
    input  logic         i_dma_fault,
    input  logic         clk,
    input  logic         rst_n
);

    // ============================================================
    // ATA PIO read transaction state machine
    // ============================================================
    typedef enum logic [ 2: 0] {
        ST_IDLE,
        ST_WAIT_SECTOR,
        ST_DRQ,
        ST_WRITE_DRQ,
        ST_COMMIT_SECTOR,
        ST_VERIFY_WAIT,
        ST_VERIFY_GAP
    } ide_state_t;

    ide_state_t state;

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
    logic [31: 0] disk_waddr;
    logic [ 7: 0] disk_wdata;
    logic [ 7: 0] disk_wdata_hi;
    logic         disk_we;
    logic         disk_we_hi;
    logic         wr_data_d;
    logic         rd_data_d;
    logic [ 8: 0] sectors_left;

    // ============================================================
    // disk backend interface
    // ============================================================
    logic [31: 0] disk_raddr;
    logic [ 7: 0] disk_rdata;
    logic [ 7: 0] disk_rdata_next;
    logic         disk_sector_ready;
    logic         disk_sector_error;
    logic         disk_sector_req;

    // ============================================================
    // localparams and address calculation
    // ============================================================
    localparam logic [ 7: 0] LP_ST_RDY = 8'h40;
    localparam logic [ 7: 0] LP_ST_DRQ  = 8'h08;
    localparam logic [ 7: 0] LP_ST_BSY  = 8'h80;
    localparam logic [ 7: 0] LP_ST_ERR  = 8'h01;
    localparam logic [ 7: 0] LP_ERR_IDNF = 8'h10;
    localparam logic [ 7: 0] LP_ERR_ABRT = 8'h04;

    localparam int LP_DISK_BYTES = P_SECTOR_BYTES * P_SECTOR_COUNT;
    localparam int LP_CYLINDERS = ((P_SECTOR_COUNT + 1007) / 1008 > 16383) ?
                                  16383 : ((P_SECTOR_COUNT + 1007) / 1008);

    logic         async_on;
    logic [31: 0] mem_bytes;
    logic [31: 0] byte_addr;
    logic [31: 0] command_lba;
    logic         command_address_valid;
    logic [15: 0] command_cylinder;
    logic [ 8: 0] command_count;
    logic         command_in_range;
    logic         state_is_wait_sector;
    logic         state_is_commit_sector;
    logic [ 7: 0] wdata_low;
    logic         data_port_write_event;
    logic         irq_pending;
    logic         interrupt_disable;
    logic         software_reset;
    logic [7: 0]  features;
    logic state_is_drq;
    logic state_is_write_drq;
    logic dma_active;
    logic dma_read;
    logic [23: 0] dma_bytes;
    logic dma_read_step;
    logic dma_write_step;
    logic [15: 0] data_write_word;
    logic dma_mode_selected;
    logic multiple_enabled;

    assign async_on         = P_USE_SDIO_DISK;
    assign mem_bytes        = P_SECTOR_BYTES * P_SECTOR_COUNT;
    assign byte_addr        = mem_off * 32'(P_SECTOR_BYTES) + { 23'h0, buf_ptr };
    assign disk_raddr       = byte_addr;
    assign disk_waddr       = byte_addr;
    assign dma_read_step = dma_active && dma_read && state_is_drq && i_dma_disk_ready;
    assign dma_write_step = dma_active && !dma_read && state_is_write_drq && i_dma_memory_valid;
    assign o_command_busy = state != ST_IDLE;
    assign o_dma_request = dma_active;
    assign o_dma_error = status_r[0];
    assign o_dma_to_memory = dma_read;
    assign o_dma_bytes = dma_bytes;
    assign o_dma_disk_valid = dma_active && dma_read && state_is_drq;
    assign o_dma_disk_word = {disk_rdata_next, disk_rdata};
    assign o_dma_memory_ready = dma_active && !dma_read && state_is_write_drq;
    assign data_write_word = dma_active ? i_dma_memory_word : i_wdata;
    assign disk_we          = data_port_write_event || dma_write_step;
    assign disk_we_hi       = disk_we;
    assign disk_wdata       = data_write_word[7: 0];
    assign disk_wdata_hi    = data_write_word[15: 8];
    assign disk_sector_req  = async_on && (state_is_wait_sector || state_is_commit_sector);
    assign command_cylinder = {lba_hi, lba_mid};
    assign command_lba = drv_head[6] ? {4'h0, drv_head[3: 0], lba_hi, lba_mid, lba_lo} :
                         (32'(command_cylinder) * 32'd1008) +
                         (32'(drv_head[3: 0]) * 32'd63) + 32'(lba_lo) - 32'd1;
    assign command_address_valid = drv_head[6] ||
                                   ((lba_lo >= 8'd1) && (lba_lo <= 8'd63));
    assign command_count    = sector_cnt == 8'd0 ? 9'd256 : {1'b0, sector_cnt};
    assign command_in_range = command_address_valid &&
                              ({1'b0, command_lba} + 33'(command_count)) <= 33'(P_SECTOR_COUNT);

    logic         io_write_strobe;
    logic         io_read_strobe;
    logic         addr_is_data_port;
    logic         cmd_is_read;
    logic         cmd_is_write;
    logic         cmd_is_identify;
    logic         data_port_read_event;

    assign io_write_strobe = !i_cs_n && !i_wr_n;
    assign io_read_strobe = !i_cs_n && !i_rd_n;
    assign addr_is_data_port      = (i_addr == 16'h01F0);
    assign state_is_drq           = (state == ST_DRQ);
    assign state_is_write_drq     = (state == ST_WRITE_DRQ);
    assign state_is_wait_sector   = (state == ST_WAIT_SECTOR || state == ST_VERIFY_WAIT);
    assign state_is_commit_sector = (state == ST_COMMIT_SECTOR);
    assign wdata_low              = i_wdata[ 7: 0];
    assign o_irq = irq_pending && !interrupt_disable && !software_reset;
    assign cmd_is_read = (wdata_low == 8'h20) || (wdata_low == 8'h21) ||
                         (P_ENABLE_DMA && wdata_low == 8'hC8) ||
                         (multiple_enabled && wdata_low == 8'hC4);
    assign cmd_is_write = (wdata_low == 8'h30) || (wdata_low == 8'h31) ||
                          (P_ENABLE_DMA && wdata_low == 8'hCA) ||
                          (multiple_enabled && wdata_low == 8'hC5);
    assign cmd_is_identify        = (wdata_low == 8'hEC);
    assign data_port_read_event   = io_read_strobe & addr_is_data_port & state_is_drq & !dma_active;
    assign data_port_write_event  = io_write_strobe & addr_is_data_port & state_is_write_drq & !dma_active;

    // ============================================================
    // disk backend: BRAM image or SDIO sector buffer
    // ============================================================
    sdcard_controller #(
        .P_BYTE_DEPTH    (LP_DISK_BYTES),
        .P_USE_SDIO_DISK (P_USE_SDIO_DISK)
    ) u_disk (
        .i_disk_raddr                    (disk_raddr),
        .o_disk_rdata                    (disk_rdata),
        .o_disk_rdata_next               (disk_rdata_next),
        .i_disk_waddr                    (disk_waddr),
        .i_disk_wdata                    (disk_wdata),
        .i_disk_wdata_hi                 (disk_wdata_hi),
        .i_disk_we                       (disk_we),
        .i_disk_we_hi                    (disk_we_hi),
        .i_disk_sector_req               (disk_sector_req),
        .i_disk_sector_write             (state_is_commit_sector),
        .o_disk_sector_ready             (disk_sector_ready),
        .o_disk_sector_error             (disk_sector_error),
        .o_sdcard_controller_phy_clk     (o_sdio_clk),
        .o_sdcard_controller_phy_cmd_out (o_sdio_cmd_out),
        .o_sdcard_controller_phy_cmd_oe  (o_sdio_cmd_oe),
        .i_sdcard_controller_phy_cmd_in  (i_sdio_cmd_in),
        .o_sdcard_controller_phy_dat_out (o_sdio_dat_out),
        .o_sdcard_controller_phy_dat_oe  (o_sdio_dat_oe),
        .i_sdcard_controller_phy_dat_in  (i_sdio_dat_in),
        .clk                             (clk),
        .rst_n                           (rst_n)
    );

    // Registers and ATA state: writes update LBA/command; data-port reads advance the buffer pointer; SDIO waits for sector readiness
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            state             <= ST_IDLE;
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
                    state <= ST_IDLE;
                    status_r <= LP_ST_BSY;
                    irq_pending <= 1'b0;
                    identify_active <= 1'b0;
                    dma_active <= 1'b0;
                    dma_mode_selected <= 1'b0;
                    multiple_enabled <= 1'b0;
                    rd_data_d <= 1'b0;
                    wr_data_d <= 1'b0;
                end else if (software_reset) begin
                    state <= ST_IDLE;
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
                state <= ST_IDLE;
                status_r <= LP_ST_BSY;
            end else if (dma_active && i_dma_fault) begin
                dma_active <= 1'b0;
                state <= ST_IDLE;
                status_r <= LP_ST_RDY | LP_ST_ERR;
                error_r <= LP_ERR_ABRT;
                irq_pending <= 1'b1;
            end else if (async_on && (state_is_wait_sector || state_is_commit_sector) && disk_sector_error) begin
                state    <= ST_IDLE;
                status_r <= LP_ST_RDY | LP_ST_ERR;
                error_r  <= LP_ERR_ABRT;
                dma_active <= 1'b0;
                irq_pending <= 1'b1;
            end else if (state == ST_VERIFY_WAIT && disk_sector_ready) begin
                if (sectors_left <= 9'd1) begin
                    state <= ST_IDLE;
                    status_r <= LP_ST_RDY;
                    sector_cnt <= 8'h00;
                    irq_pending <= 1'b1;
                end else begin
                    sectors_left <= sectors_left - 9'd1;
                    sector_cnt <= sector_cnt - 8'd1;
                    mem_off <= mem_off + 32'd1;
                    state <= ST_VERIFY_GAP;
                end
            end else if (state == ST_VERIFY_GAP) begin
                state <= ST_VERIFY_WAIT;
            end else if (async_on && (state_is_wait_sector) && disk_sector_ready) begin
                state    <= ST_DRQ;
                buf_ptr  <= '0;
                status_r <= LP_ST_DRQ | LP_ST_RDY;
                if (!dma_active) irq_pending <= 1'b1;
            end else if (async_on && state_is_commit_sector && disk_sector_ready) begin
                buf_ptr <= '0;
                if (!dma_active || sectors_left <= 9'd1) irq_pending <= 1'b1;
                if (sectors_left <= 9'd1) begin
                    dma_active <= 1'b0;
                    sector_cnt <= 8'h00;
                    state    <= ST_IDLE;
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
                    state        <= ST_WRITE_DRQ;
                    status_r     <= LP_ST_DRQ | LP_ST_RDY;
                end
            end else if (io_write_strobe) begin
                unique case (i_addr)
                    16'h01F1: features <= wdata_low;
                    16'h01F2: sector_cnt <= wdata_low;
                    16'h01F3: lba_lo  <= wdata_low;
                    16'h01F4: lba_mid <= wdata_low;
                    16'h01F5: lba_hi  <= wdata_low;
                    16'h01F6: drv_head <= wdata_low;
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
                                state        <= ST_IDLE;
                                status_r     <= LP_ST_RDY | LP_ST_ERR;
                                error_r      <= LP_ERR_IDNF;
                                irq_pending  <= 1'b1;
                                sectors_left <= 9'd0;
                            end else begin
                                mem_off      <= command_lba;
                                sectors_left <= command_count;
                                error_r      <= 8'h00;
                                if (cmd_is_write) begin
                                    state    <= ST_WRITE_DRQ;
                                    status_r <= LP_ST_DRQ | LP_ST_RDY;
                                end else if (async_on) begin
                                    state    <= ST_WAIT_SECTOR;
                                    status_r <= LP_ST_BSY;
                                end else begin
                                    state    <= ST_DRQ;
                                    status_r <= LP_ST_DRQ | LP_ST_RDY;
                                    if (!(P_ENABLE_DMA && wdata_low == 8'hC8)) irq_pending <= 1'b1;
                                end
                            end
                        end else if (wdata_low == 8'h40 || wdata_low == 8'h41) begin
                            if (!command_in_range) begin
                                state <= ST_IDLE;
                                status_r <= LP_ST_RDY | LP_ST_ERR;
                                error_r <= LP_ERR_IDNF;
                                irq_pending <= 1'b1;
                            end else if (async_on) begin
                                mem_off <= command_lba;
                                sectors_left <= command_count;
                                state <= ST_VERIFY_WAIT;
                                status_r <= LP_ST_BSY;
                                error_r <= 8'h00;
                            end else begin
                                state <= ST_IDLE;
                                status_r <= LP_ST_RDY;
                                sector_cnt <= 8'h00;
                                error_r <= 8'h00;
                                irq_pending <= 1'b1;
                            end
                        end else if ((wdata_low == 8'hC6 && (sector_cnt == 0 || sector_cnt == 1)) ||
                                     wdata_low == 8'h90 ||
                                     (wdata_low == 8'h91 && sector_cnt == 8'd63 && drv_head[3: 0] == 4'd15)) begin
                            state <= ST_IDLE;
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
                            state           <= ST_DRQ;
                            status_r        <= LP_ST_DRQ | LP_ST_RDY;
                            error_r         <= 8'h00;
                            irq_pending     <= 1'b1;
                        end else if ((wdata_low == 8'hE7) || (wdata_low == 8'hE5) ||
                                     ((wdata_low == 8'hEF) && (features == 8'h82)) ||
                                     (P_ENABLE_DMA && wdata_low == 8'hEF && features == 8'h03 &&
                                      (sector_cnt == 8'h20 || sector_cnt == 8'h00 || sector_cnt == 8'h08))) begin
                            state <= ST_IDLE;
                            status_r <= LP_ST_RDY;
                            error_r <= 8'h00;
                            irq_pending <= 1'b1;
                            if (wdata_low == 8'hE5)
                                sector_cnt <= 8'hFF;
                            if (wdata_low == 8'hEF && features == 8'h03)
                                dma_mode_selected <= sector_cnt == 8'h20;
                        end else begin
                            state <= ST_IDLE;
                            status_r <= LP_ST_RDY | LP_ST_ERR;
                            error_r <= LP_ERR_ABRT;
                            irq_pending <= 1'b1;
                        end
                    end
                    16'h03F6: ;
                    default: ;
                endcase
            end

            // Falling edge of data-port read advances the sector cursor.
            // Each CPU IN transaction produces exactly one strobe pulse (word I/O is no longer split into two
            // same-address byte reads), so no cooldown window is needed; back-to-back reads (REP INSW / tight loops)
            // advance word by word per the ATA DRQ protocol.
            if ((rd_data_d && !data_port_read_event) || dma_read_step) begin
                if (identify_active) begin
                    if (identify_words >= 9'd255) begin
                        state           <= ST_IDLE;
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
                        state    <= ST_IDLE;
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
                            state    <= ST_WAIT_SECTOR;
                            status_r <= LP_ST_BSY;
                        end else begin
                            state    <= ST_DRQ;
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
                        state    <= ST_COMMIT_SECTOR;
                        status_r <= LP_ST_BSY;
                        buf_ptr  <= '0;
                    end else if (sectors_left <= 9'd1) begin
                        dma_active <= 1'b0;
                        sector_cnt <= 8'h00;
                        state    <= ST_IDLE;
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
                        state        <= ST_WRITE_DRQ;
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
            9'd0:  f_identify_word = 16'h0040;  // fixed disk
            9'd1:  f_identify_word = 16'(LP_CYLINDERS); // cylinders
            9'd3:  f_identify_word = 16'd16;    // heads
            9'd6:  f_identify_word = 16'd63;    // sectors/track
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
            9'd55: f_identify_word = 16'd16;
            9'd56: f_identify_word = 16'd63;
            9'd57: f_identify_word = 16'(LP_CYLINDERS * 1008);
            9'd58: f_identify_word = 16'((LP_CYLINDERS * 1008) >> 16);
            9'd60: f_identify_word = 16'(P_SECTOR_COUNT);
            9'd61: f_identify_word = 16'(P_SECTOR_COUNT >> 16);
            9'd63: f_identify_word = P_ENABLE_DMA ?
                                      (dma_mode_selected ? 16'h0101 : 16'h0001) : 16'h0000;
            9'd80: f_identify_word = 16'h0010;  // ATA-4
            9'd83: f_identify_word = 16'h0000;  // no LBA48
            default: f_identify_word = 16'h0000;
        endcase
    endfunction

    // Combinational read path: default FF; decode register ports and the data port (1F0 = 16-bit little-endian)
    always_comb begin
        o_rdata = 16'hFFFF;
        if (io_read_strobe && !drv_head[4]) begin
            unique case (i_addr)
                16'h01F0: begin
                    if (state_is_drq) begin
                        if (identify_active)
                            o_rdata = f_identify_word(identify_words);
                        else if (byte_addr < mem_bytes)
                            o_rdata = {disk_rdata_next, disk_rdata};
                        else
                            o_rdata = 16'h0000;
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
                default: o_rdata = 16'hFFFF; // unimplemented port
            endcase
        end
    end

endmodule
