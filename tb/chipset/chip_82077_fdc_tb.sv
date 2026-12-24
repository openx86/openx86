// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : chip_82077_fdc_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : FDC register, command, DMA, and write-completion regression
// ============================================================================

module chip_82077_fdc_tb;

    logic clk, rst_n, cs_n, rd_n, wr_n;
    logic [ 2: 0] addr;
    logic [ 7: 0] wdata, rdata, dma_d, dma_q, media_d, media_q;
    logic irq, drq, dack, tc, media_req, media_we, media_ready, media_done, byte_we;
    logic media_present, media_writable;
    logic [12: 0] media_lba;
    logic [ 8: 0] byte_addr;
    logic [ 7: 0] write_buffer [0:511];
    int read_requests, write_requests, irq_count;

    chip_82077_fdc dut (
        .i_cs_n            (cs_n),
        .i_rd_n            (rd_n),
        .i_wr_n            (wr_n),
        .i_a               (addr),
        .i_d               (wdata),
        .o_d               (rdata),
        .o_irq             (irq),
        .o_drq             (drq),
        .o_dma_data        (dma_q),
        .i_dack            (dack),
        .i_tc              (tc),
        .i_dma_data        (dma_d),
        .o_media_req       (media_req),
        .o_media_we        (media_we),
        .o_media_lba       (media_lba),
        .i_media_ready     (media_ready),
        .i_media_present   (media_present),
        .i_media_writable  (media_writable),
        .i_media_done      (media_done),
        .i_media_error     (1'b0),
        .o_media_byte_addr (byte_addr),
        .o_media_byte_we   (byte_we),
        .o_media_wdata     (media_d),
        .i_media_rdata     (media_q),
        .clk               (clk),
        .rst_n             (rst_n)
    );

    logic [12: 0] large_media_lba;
    logic         large_media_req;

    chip_82077_fdc #(
        .P_SECTORS_PER_TRACK (8'd36)
    ) dut_large (
        .i_cs_n            (cs_n),
        .i_rd_n            (rd_n),
        .i_wr_n            (wr_n),
        .i_a               (addr),
        .i_d               (wdata),
        .o_d               (),
        .o_irq             (),
        .o_drq             (),
        .o_dma_data        (),
        .i_dack            (dack),
        .i_tc              (tc),
        .i_dma_data        (dma_d),
        .o_media_req       (large_media_req),
        .o_media_we        (),
        .o_media_lba       (large_media_lba),
        .i_media_ready     (media_ready),
        .i_media_present   (media_present),
        .i_media_writable  (media_writable),
        .i_media_done      (media_done),
        .i_media_error     (1'b0),
        .o_media_byte_addr (),
        .o_media_byte_we   (),
        .o_media_wdata     (),
        .i_media_rdata     (media_q),
        .clk               (clk),
        .rst_n             (rst_n)
    );

    assign media_q = byte_addr[7:0] ^ 8'hA3;
    always #5 clk = !clk;
    always @(posedge clk) begin
        if (rst_n) begin
            if (media_req && media_we)
                write_requests <= write_requests + 1;
            if (media_req && !media_we)
                read_requests <= read_requests + 1;
            if (byte_we)
                write_buffer[byte_addr] <= media_d;
            if (irq)
                irq_count <= irq_count + 1;
        end
    end

    task automatic write_port(input logic [ 2: 0] port_num, input logic [ 7: 0] data);
        @(negedge clk);
        cs_n  = 1'b0;
        wr_n  = 1'b0;
        addr  = port_num;
        wdata = data;
        @(negedge clk);
        cs_n = 1'b1;
        wr_n = 1'b1;
    endtask

    task automatic read_port(input logic [ 2: 0] port_num, input logic [ 7: 0] expected);
        @(negedge clk);
        cs_n = 1'b0;
        rd_n = 1'b0;
        addr = port_num;
        #1;
        if (rdata != expected)
            $fatal(1, "port=%0d data=%h expected=%h", port_num, rdata, expected);
        @(negedge clk);
        cs_n = 1'b1;
        rd_n = 1'b1;
    endtask

    task automatic issue_data(input logic [ 7: 0] command);
        write_port(3'd5, command);
        read_port(3'd4, 8'h90);
        write_port(3'd5, 8'h04);
        write_port(3'd5, 8'h00);
        write_port(3'd5, 8'h01);
        write_port(3'd5, 8'h02);
        write_port(3'd5, 8'h02);
        write_port(3'd5, 8'h02);
        write_port(3'd5, 8'h1B);
        write_port(3'd5, 8'hFF);
    endtask

    task automatic complete_media();
        @(negedge clk);
        media_done = 1'b1;
        @(negedge clk);
        media_done = 1'b0;
    endtask

    task automatic transfer(input bit is_write);
        for (int i = 0; i < 512; i++) begin
            @(negedge clk);
            if (!drq || byte_addr != 9'(i) || (!is_write && dma_q != (8'(i) ^ 8'hA3)))
                $fatal(1, "DMA byte %0d missing or incorrect", i);
            dma_d = 8'(i) ^ 8'hB5;
            dack  = 1'b1;
            tc    = i == 511;
            @(negedge clk);
            dack = 1'b0;
            tc   = 1'b0;
        end
    endtask

    task automatic result(input logic [ 7: 0] st0, input logic [ 7: 0] st1);
        read_port(3'd4, 8'hD0);
        read_port(3'd5, st0);
        read_port(3'd5, st1);
        read_port(3'd5, 8'h00);
        read_port(3'd5, 8'h00);
        read_port(3'd5, 8'h01);
        read_port(3'd5, 8'h02);
        read_port(3'd5, 8'h02);
        read_port(3'd4, 8'h80);
    endtask

    initial begin
        int irq_before;
        clk = 1'b0;
        rst_n = 1'b0;
        cs_n = 1'b1;
        rd_n = 1'b1;
        wr_n = 1'b1;
        addr = 3'd0;
        wdata = 8'h00;
        dack = 1'b0;
        tc = 1'b0;
        dma_d = 8'h00;
        media_done = 1'b0;
        media_ready = 1'b1;
        media_present = 1'b1;
        media_writable = 1'b1;
        read_requests = 0;
        write_requests = 0;
        irq_count = 0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        write_port(3'd2, 8'h1C);
        for (int i = 0; i < 4; i++) begin
            write_port(3'd5, 8'h08);
            repeat (2) @(negedge clk);
            read_port(3'd5, 8'hC0 | 8'(i));
            read_port(3'd5, 8'h00);
        end
        issue_data(8'hE6);
        wait (read_requests == 1);
        if (media_lba != 13'd16 || drq)
            $fatal(1, "FDC issued incorrect CHS request or asserted DRQ before data");
        complete_media();
        transfer(1'b0);
        repeat (2) @(negedge clk);
        result(8'h04, 8'h00);

        issue_data(8'hC5);
        wait (drq);
        irq_before = irq_count;
        transfer(1'b1);
        wait (write_requests == 1);
        repeat (4) @(negedge clk);
        if (irq_count != irq_before || drq || write_buffer[511] != (8'hFF ^ 8'hB5))
            $fatal(1, "Write reported completion before medium commit");
        complete_media();
        repeat (2) @(negedge clk);
        if (irq_count != irq_before + 1)
            $fatal(1, "Committed write did not interrupt");
        result(8'h04, 8'h00);

        media_writable = 1'b0;
        issue_data(8'hC5);
        repeat (3) @(negedge clk);
        result(8'h44, 8'h02);
        if (write_requests != 1)
            $fatal(1, "Write-protected medium received a write");
        write_port(3'd5, 8'h0F);
        write_port(3'd5, 8'h00);
        write_port(3'd5, 8'd79);
        repeat (2) @(negedge clk);
        write_port(3'd5, 8'hE6);
        write_port(3'd5, 8'h04);
        write_port(3'd5, 8'd79);
        write_port(3'd5, 8'h01);
        write_port(3'd5, 8'd36);
        write_port(3'd5, 8'h02);
        write_port(3'd5, 8'd36);
        write_port(3'd5, 8'h1B);
        write_port(3'd5, 8'hFF);
        wait (large_media_req);
        if (large_media_lba != 13'd5759)
            $fatal(1, "Incorrect 2.88 MB last sector LBA: %0d", large_media_lba);
        $display("PASS chip_82077_fdc_tb");
        $finish;
    end

    initial begin
        #40000;
        $fatal(1, "FDC test timed out");
    end

endmodule
