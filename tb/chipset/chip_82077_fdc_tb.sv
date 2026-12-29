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
//  File       : chip_82077_fdc_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-25 17:04:49 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking testbench for chip_82077_fdc running floppy commands against
//  the parallel NOR flash media model.
// ----------------------------------------------------------------------------
//  Description:
//  FDC command and parallel NOR media regression
// ============================================================================

`include "devices_model/flash/parallel_nor_flash_model.svh"
module chip_82077_fdc_tb;

    logic clk, rst_n, cs_n, rd_n, wr_n;
    logic [ 2: 0] addr;
    logic [ 7: 0] wdata, rdata, dma_d, dma_q, media_d, media_q;
    logic irq, drq, dack, tc, media_req, media_we, media_ready, media_done, byte_we;
    logic media_present, media_writable, media_error;
    logic [12: 0] media_lba;
    logic [ 8: 0] byte_addr;
    logic [ 7: 0] write_buffer [0:511];
    logic use_flash, flash_ready, flash_present, flash_writable, flash_done, flash_error;
    logic [ 7: 0] flash_rdata;
    logic nor_req, nor_ready, nor_writable, nor_done, nor_error;
    logic [ 1: 0] nor_op;
    logic [22: 0] nor_addr, phy_addr;
    logic [ 7: 0] nor_d, nor_q, phy_d, phy_q;
    logic phy_drive, phy_ready, ce_n, oe_n, we_n, reset_n, force_busy;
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
        .i_media_ready     (use_flash ? flash_ready : media_ready),
        .i_media_present   (use_flash ? flash_present : media_present),
        .i_media_writable  (use_flash ? flash_writable : media_writable),
        .i_media_done      (use_flash ? flash_done : media_done),
        .i_media_error     (use_flash ? flash_error : media_error),
        .o_media_byte_addr (byte_addr),
        .o_media_byte_we   (byte_we),
        .o_media_wdata     (media_d),
        .i_media_rdata     (use_flash ? flash_rdata : media_q),
        .clk               (clk),
        .rst_n             (rst_n)
    );

    floppy_flash_media media (
        .i_req          (use_flash && media_req),
        .i_we           (media_we),
        .i_lba          (media_lba),
        .o_ready        (flash_ready),
        .o_present      (flash_present),
        .o_writable     (flash_writable),
        .o_done         (flash_done),
        .o_error        (flash_error),
        .i_byte_addr    (byte_addr),
        .i_byte_we      (use_flash && byte_we),
        .i_wdata        (media_d),
        .o_rdata        (flash_rdata),
        .o_nor_req      (nor_req),
        .o_nor_op       (nor_op),
        .o_nor_addr     (nor_addr),
        .o_nor_wdata    (nor_d),
        .i_nor_ready    (nor_ready),
        .i_nor_writable (nor_writable),
        .i_nor_done     (nor_done),
        .i_nor_error    (nor_error),
        .i_nor_rdata    (nor_q),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    parallel_nor_flash #(
        .P_ACCESS_CYCLES  (4),
        .P_RESET_CYCLES   (4),
        .P_TIMEOUT_CYCLES (48)
    ) controller (
        .i_req                          (nor_req),
        .i_op                           (nor_op),
        .i_addr                         (nor_addr),
        .i_wdata                        (nor_d),
        .o_ready                        (nor_ready),
        .o_writable                     (nor_writable),
        .o_done                         (nor_done),
        .o_error                        (nor_error),
        .o_rdata                        (nor_q),
        .o_parallel_nor_flash_phy_addr  (phy_addr),
        .o_parallel_nor_flash_phy_d     (phy_d),
        .o_parallel_nor_flash_phy_d_oe  (phy_drive),
        .i_parallel_nor_flash_phy_d     (phy_q),
        .i_parallel_nor_flash_phy_ready (phy_ready),
        .o_parallel_nor_flash_phy_ce_n  (ce_n),
        .o_parallel_nor_flash_phy_oe_n  (oe_n),
        .o_parallel_nor_flash_phy_we_n  (we_n),
        .o_parallel_nor_flash_phy_rst_n (reset_n),
        .o_parallel_nor_flash_phy_wp_n  (),
        .clk                            (clk),
        .rst_n                          (rst_n)
    );

    parallel_nor_flash_model flash (
        .i_addr       (phy_addr),
        .i_data       (phy_d),
        .i_drive      (phy_drive),
        .i_ce_n       (ce_n),
        .i_oe_n       (oe_n),
        .i_we_n       (we_n),
        .i_rst_n      (reset_n),
        .i_wp_n       (1'b1),
        .i_force_busy (force_busy),
        .o_data       (phy_q),
        .o_ready      (phy_ready)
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
            $fatal(1, "port=%0d data=%h expected=%h state=%0d media_done=%b media_error=%b", port_num, rdata, expected, dut.fdc_state, media_done, media_error);
        @(negedge clk);
        cs_n = 1'b1;
        rd_n = 1'b1;
    endtask

    task automatic issue_data(input logic [ 7: 0] command);
        $display("FDC command %h at %0t", command, $time);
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

    task automatic transfer(input bit is_write, input logic [ 7: 0] read_xor = 8'hA3,
                            input bit terminate = 1'b1);
        for (int i = 0; i < 512; i++) begin
            @(negedge clk);
            if (!drq || byte_addr != 9'(i) || (!is_write && dma_q != (8'(i) ^ read_xor)))
                $fatal(1, "DMA byte %0d missing or incorrect", i);
            dma_d = 8'(i) ^ 8'hB5;
            dack  = 1'b1;
            tc    = terminate && i == 511;
            @(negedge clk);
            dack = 1'b0;
            tc   = 1'b0;
        end
    endtask

    task automatic result(input logic [ 7: 0] st0, input logic [ 7: 0] st1,
                          input logic [ 7: 0] cyl = 8'h00, input logic [ 7: 0] hd = 8'h01,
                          input logic [ 7: 0] sec = 8'h02);
        $display("FDC result %h %h at %0t", st0, st1, $time);
        read_port(3'd4, 8'hD0);
        read_port(3'd5, st0);
        read_port(3'd5, st1);
        read_port(3'd5, 8'h00);
        read_port(3'd5, cyl);
        read_port(3'd5, hd);
        read_port(3'd5, sec);
        read_port(3'd5, 8'h02);
        read_port(3'd4, 8'h80);
    endtask

    initial begin
        int irq_before;
        logic [63: 0] magic;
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
        media_error = 1'b0;
        use_flash = 1'b0;
        force_busy = 1'b0;
        read_requests = 0;
        write_requests = 0;
        irq_count = 0;
        magic = 64'h3143_4446_3638_584F;
        @(negedge clk);
        for (int i = 0; i < 8; i++)
            flash.mem[23'h01_0000 + 23'(i)] = magic[8*i +: 8];
        for (int i = 0; i < 512; i++)
            flash.mem[23'h01_2800 + 23'(i)] = 8'(i) ^ 8'hA3;
        for (int i = 0; i < 512; i++)
            flash.mem[23'h17_8000 + 23'(i)] = 8'(i) ^ 8'hA3;
        @(negedge clk);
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
        if (media_lba != 13'd19 || drq)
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
        media_writable = 1'b1;
        media_present = 1'b0;
        issue_data(8'hE6);
        repeat (3) @(negedge clk);
        result(8'h4C, 8'h04);
        media_present = 1'b1;
        issue_data(8'hE6);
        wait (media_req);
        wait (!media_req);
        media_error = 1'b1;
        complete_media();
        media_error = 1'b0;
        repeat (2) @(negedge clk);
        result(8'h44, 8'h20);
        write_port(3'd5, 8'hE6);
        write_port(3'd5, 8'h00);
        write_port(3'd5, 8'h00);
        write_port(3'd5, 8'h00);
        write_port(3'd5, 8'd18);
        write_port(3'd5, 8'h02);
        write_port(3'd5, 8'd18);
        write_port(3'd5, 8'h1B);
        write_port(3'd5, 8'hFF);
        wait (media_req);
        if (media_lba != 13'd17)
            $fatal(1, "Incorrect first track-end LBA");
        wait (!media_req);
        complete_media();
        transfer(1'b0, 8'hA3, 1'b0);
        wait (media_req);
        if (media_lba != 13'd18)
            $fatal(1, "Incorrect next-head LBA");
        wait (!media_req);
        complete_media();
        transfer(1'b0);
        repeat (2) @(negedge clk);
        result(8'h04, 8'h00, 8'h00, 8'h01, 8'h01);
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
        rst_n = 1'b0;
        use_flash = 1'b1;
        repeat (8) @(negedge clk);
        rst_n = 1'b1;
        wait (flash_ready);
        if (!flash_present || !flash_writable)
            $fatal(1, "NOR medium did not mount");
        write_port(3'd2, 8'h1C);
        for (int i = 0; i < 4; i++) begin
            write_port(3'd5, 8'h08);
            repeat (2) @(negedge clk);
            read_port(3'd5, 8'hC0 | 8'(i));
            read_port(3'd5, 8'h00);
        end
        issue_data(8'hE6);
        wait (drq);
        transfer(1'b0);
        repeat (2) @(negedge clk);
        result(8'h04, 8'h00);
        issue_data(8'hC5);
        wait (drq);
        transfer(1'b1);
        wait (irq);
        result(8'h04, 8'h00);
        rst_n = 1'b0;
        repeat (8) @(negedge clk);
        rst_n = 1'b1;
        wait (flash_ready);
        write_port(3'd2, 8'h1C);
        for (int i = 0; i < 4; i++) begin
            write_port(3'd5, 8'h08);
            repeat (2) @(negedge clk);
            read_port(3'd5, 8'hC0 | 8'(i));
            read_port(3'd5, 8'h00);
        end
        issue_data(8'hE6);
        wait (drq);
        transfer(1'b0, 8'hB5);
        repeat (2) @(negedge clk);
        result(8'h04, 8'h00);
        write_port(3'd5, 8'h0F);
        write_port(3'd5, 8'h00);
        write_port(3'd5, 8'd79);
        write_port(3'd5, 8'hE6);
        write_port(3'd5, 8'h04);
        write_port(3'd5, 8'd79);
        write_port(3'd5, 8'h01);
        write_port(3'd5, 8'd18);
        write_port(3'd5, 8'h02);
        write_port(3'd5, 8'd18);
        write_port(3'd5, 8'h1B);
        write_port(3'd5, 8'hFF);
        wait (media_req);
        if (media_lba != 13'd2879)
            $fatal(1, "Incorrect 1.44 MiB last sector LBA: %0d", media_lba);
        wait (drq);
        transfer(1'b0);
        repeat (2) @(negedge clk);
        result(8'h04, 8'h00, 8'd79, 8'h01, 8'd18);
        write_port(3'd5, 8'hC5);
        write_port(3'd5, 8'h04);
        write_port(3'd5, 8'd79);
        write_port(3'd5, 8'h01);
        write_port(3'd5, 8'd18);
        write_port(3'd5, 8'h02);
        write_port(3'd5, 8'd18);
        write_port(3'd5, 8'h1B);
        write_port(3'd5, 8'hFF);
        wait (drq);
        force_busy = 1'b1;
        transfer(1'b1);
        wait (flash_done);
        if (!flash_error)
            $fatal(1, "NOR timeout did not report a media error");
        repeat (2) @(negedge clk);
        force_busy = 1'b0;
        result(8'h44, 8'h20, 8'd79, 8'h01, 8'd18);
        // Missing media must report an error even while the backend is not ready.
        use_flash = 1'b0;
        write_port(3'd5, 8'h07);
        write_port(3'd5, 8'h00);
        repeat (3) @(negedge clk);
        media_present = 1'b0;
        media_ready = 1'b0;
        issue_data(8'hE6);
        wait (irq);
        result(8'h4C, 8'h04);
        media_present = 1'b1;
        media_ready = 1'b1;
        issue_data(8'hE6);
        wait (media_req);
        wait (!media_req);
        complete_media();
        wait (drq);
        @(negedge clk);
        dack = 1'b1;
        tc = 1'b1;
        @(negedge clk);
        dack = 1'b0;
        tc = 1'b0;
        result(8'h44, 8'h10);
        write_port(3'd5, 8'h1F);
        read_port(3'd5, 8'h80);
        // Decode every command byte with media absent, including all high-bit aliases.
        use_flash = 1'b0;
        media_present = 1'b0;
        media_ready = 1'b0;
        media_writable = 1'b1;
        for (int opcode = 0; opcode < 256; opcode++) begin
            int nparams;
            @(negedge clk);
            rst_n = 1'b0;
            repeat (2) @(negedge clk);
            rst_n = 1'b1;
            write_port(3'd2, 8'h1C);
            case (opcode & 31)
                3, 15: nparams = 2;
                4, 7, 10: nparams = 1;
                5, 6: nparams = 8;
                19: nparams = 3;
                default: nparams = 0;
            endcase
            write_port(3'd5, 8'(opcode));
            for (int p = 0; p < nparams; p++)
                write_port(3'd5, 8'h00);
            repeat (3) @(negedge clk);
            case (opcode & 31)
                3, 7, 15, 19: read_port(3'd4, 8'h80);
                4: begin read_port(3'd4, 8'hD0); read_port(3'd5, 8'h18); end
                5, 6: begin read_port(3'd4, 8'hD0); read_port(3'd5, 8'h48); end
                8: begin read_port(3'd4, 8'hD0); read_port(3'd5, 8'hC0); end
                10: begin read_port(3'd4, 8'hD0); read_port(3'd5, 8'h48); end
                16: begin read_port(3'd4, 8'hD0); read_port(3'd5, 8'h90); end
                default: begin read_port(3'd4, 8'hD0); read_port(3'd5, 8'h80); end
            endcase
        end
        $display("PASS chip_82077_fdc_tb");
        $finish;
    end

    initial begin
        #75000000;
        $fatal(1, "FDC test timed out");
    end

endmodule
