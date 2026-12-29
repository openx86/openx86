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
//  File       : bus_controller_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Integration testbench for bus_controller covering PC/AT floppy port
//  decoding, IRQ6 routing and bidirectional DMA transfers to memory.
// ----------------------------------------------------------------------------
//  Description:
//  PC/AT floppy port decode, IRQ6 and bidirectional DMA integration
// ============================================================================

module bus_controller_tb;

    logic clk, rst_n, bus_valid, bus_we, bus_ready, intr, inta;
    logic bus_io, ext_bios_we, sys_bios_we;
    logic [3: 0] bus_be_n, ext_bios_wstrb;
    logic [16: 0] ext_bios_addr;
    logic [31: 0] ext_bios_wdata;
    logic [31: 0] bus_addr, bus_wdata, bus_rdata;
    logic [ 7: 0] vector;
    logic mem_en, mem_we, mem_ready, mem_busy;
    logic [23: 0] mem_addr;
    logic [31: 0] mem_wdata, mem_rdata;
    logic [ 3: 0] mem_be_n;
    logic floppy_req, floppy_we, floppy_byte_we, floppy_done;
    logic [12: 0] floppy_lba;
    logic [ 8: 0] floppy_byte_addr;
    logic [ 7: 0] floppy_wdata;
    logic [31: 0] memory [0:8191];
    logic [ 7: 0] written [0:511];
    int read_requests, write_requests;

    bus_controller #(
        .P_ENABLE_FLOPPY (1'b1)
    ) dut (
        .i_bus_address      (bus_addr),
        .i_bus_data_write   (bus_wdata),
        .o_bus_data_read    (bus_rdata),
        .i_bus_valid        (bus_valid),
        .i_bus_write_enable (bus_we),
        .i_bus_io_access    (bus_io),
        .i_bus_be_n         (bus_be_n),
        .o_bus_ready        (bus_ready),
        .o_bus_busy         (),
        .i_bios_rdata       (32'h0),
        .i_bios_ready       (1'b1),
        .o_bios_addr        (),
        .o_bios_req         (),
        .o_bios_we          (sys_bios_we),
        .o_bios_wstrb       (),
        .o_bios_wdata       (),
        .i_ext_bios_rdata   (32'h0),
        .i_ext_bios_ready   (1'b1),
        .o_ext_bios_addr    (ext_bios_addr),
        .o_ext_bios_req     (),
        .o_ext_bios_rom (),
        .o_ext_bios_we      (ext_bios_we),
        .o_ext_bios_wstrb   (ext_bios_wstrb),
        .o_ext_bios_wdata   (ext_bios_wdata),
        .i_sdram_rdata      (mem_rdata),
        .i_sdram_ready      (mem_ready),
        .i_sdram_busy       (mem_busy),
        .o_sdram_en         (mem_en),
        .o_sdram_we         (mem_we),
        .o_sdram_addr_off   (mem_addr),
        .o_sdram_wdata      (mem_wdata),
        .o_sdram_be_n       (mem_be_n),
        .o_vga_mem_en_w     (),
        .o_vga_mem_en_r     (),
        .o_vga_mem_addr     (),
        .o_vga_mem_data_w   (),
        .i_vga_mem_data_r   (8'h0),
        .o_vga_io_en_w      (),
        .o_vga_io_en_r      (),
        .o_vga_io_addr      (),
        .o_vga_io_data_w    (),
        .i_vga_io_data_r    (8'h0),
        .o_pci_vga_active   (),
        .o_pci_vga_rgb      (),
        .o_pci_vga_hsync    (),
        .o_pci_vga_vsync    (),
        .o_ps2_kbd_clk_out  (),
        .o_ps2_kbd_clk_oe   (),
        .i_ps2_kbd_clk_in   (1'b1),
        .o_ps2_kbd_dat_out  (),
        .o_ps2_kbd_dat_oe   (),
        .i_ps2_kbd_dat_in   (1'b1),
        .o_ps2_aux_clk_out  (),
        .o_ps2_aux_clk_oe   (),
        .i_ps2_aux_clk_in   (1'b1),
        .o_ps2_aux_dat_out  (),
        .o_ps2_aux_dat_oe   (),
        .i_ps2_aux_dat_in   (1'b1),
        .o_sdio_clk         (),
        .o_sdio_cmd_o       (),
        .o_sdio_cmd_oe      (),
        .i_sdio_cmd_i       (1'b1),
        .o_sdio_dat_o       (),
        .o_sdio_dat_oe      (),
        .i_sdio_dat_i       (4'hF),
        .o_pic_intr         (intr),
        .i_pic_inta         (inta),
        .o_floppy_req       (floppy_req),
        .o_floppy_we        (floppy_we),
        .o_floppy_lba       (floppy_lba),
        .i_floppy_ready     (1'b1),
        .i_floppy_present   (1'b1),
        .i_floppy_writable  (1'b1),
        .i_floppy_done      (floppy_done),
        .i_floppy_error     (1'b0),
        .o_floppy_byte_addr (floppy_byte_addr),
        .o_floppy_byte_we   (floppy_byte_we),
        .o_floppy_wdata     (floppy_wdata),
        .i_floppy_rdata     (floppy_byte_addr[7:0] ^ 8'hD6),
        .i_nmi_ext          (1'b0),
        .o_nmi              (),
        .o_speaker          (),
        .o_fast_reset       (),
        .o_pic_inta_vector  (vector),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    always #5 clk = !clk;
    always @(posedge clk) begin
        if (!rst_n) begin
            mem_busy       <= 1'b0;
            mem_ready      <= 1'b0;
            mem_rdata      <= 32'h0;
            floppy_done    <= 1'b0;
            read_requests  <= 0;
            write_requests <= 0;
        end else begin
            mem_busy  <= 1'b0;
            mem_ready <= mem_busy;
            if (mem_en && !mem_busy && !mem_ready) begin
                mem_busy  <= 1'b1;
                mem_rdata <= memory[mem_addr[14:2]];
                if (mem_we)
                    for (int i = 0; i < 4; i++)
                        if (!mem_be_n[i])
                            memory[mem_addr[14:2]][8*i +: 8] <= mem_wdata[8*i +: 8];
            end
            floppy_done <= floppy_req;
            if (floppy_req) begin
                if (floppy_lba != 13'd0)
                    $fatal(1, "Unexpected flash sector %0d", floppy_lba);
                if (floppy_we)
                    write_requests <= write_requests + 1;
                else
                    read_requests <= read_requests + 1;
            end
            if (floppy_byte_we)
                written[floppy_byte_addr] <= floppy_wdata;
        end
    end

    task automatic io_write(input logic [15: 0] port_num, input logic [ 7: 0] data);
        @(negedge clk);
        bus_addr  = {16'h0, port_num};
        bus_wdata = {24'h0, data};
        bus_we    = 1'b1;
        bus_valid = 1'b1;
        do @(posedge clk); while (!bus_ready);
        @(negedge clk);
        bus_valid = 1'b0;
    endtask

    task automatic io_read(input logic [15: 0] port_num, input logic [ 7: 0] expected);
        @(negedge clk);
        bus_addr  = {16'h0, port_num};
        bus_we    = 1'b0;
        bus_io    = 1'b1;
        bus_be_n  = 4'b1110;
        bus_valid = 1'b1;
        do @(posedge clk); while (!bus_ready);
        if (bus_rdata[7:0] != expected)
            $fatal(1, "Port %h read %h expected %h", port_num, bus_rdata[7:0], expected);
        @(negedge clk);
        bus_valid = 1'b0;
    endtask

    task automatic irq6();
        wait (intr);
        repeat (3) @(negedge clk);
        if (!intr || vector != 8'h0E)
            $fatal(1, "Expected the PIC to hold vector 0E until INTA");
        inta = 1'b1;
        @(negedge clk);
        inta = 1'b0;
        io_write(16'h0020, 8'h20);
    endtask

    task automatic dma_sector(input logic [ 7: 0] mode, input logic [ 7: 0] command);
        io_write(16'h000A, 8'h06);
        io_write(16'h000C, 8'h00);
        io_write(16'h0004, 8'h01);
        io_write(16'h0004, 8'h7C);
        io_write(16'h0081, 8'h00);
        io_write(16'h0005, 8'hFF);
        io_write(16'h0005, 8'h01);
        io_write(16'h000B, mode);
        io_write(16'h000A, 8'h02);
        io_write(16'h03F5, command);
        io_write(16'h03F5, 8'h00);
        io_write(16'h03F5, 8'h00);
        io_write(16'h03F5, 8'h00);
        io_write(16'h03F5, 8'h01);
        io_write(16'h03F5, 8'h02);
        io_write(16'h03F5, 8'h01);
        io_write(16'h03F5, 8'h1B);
        io_write(16'h03F5, 8'hFF);
        irq6();
        io_read(16'h03F5, 8'h00);
        io_read(16'h03F5, 8'h00);
        io_read(16'h03F5, 8'h00);
        io_read(16'h03F5, 8'h00);
        io_read(16'h03F5, 8'h00);
        io_read(16'h03F5, 8'h01);
        io_read(16'h03F5, 8'h02);
    endtask

    initial begin
        int index;
        clk       = 1'b0;
        rst_n     = 1'b0;
        bus_valid = 1'b0;
        bus_we    = 1'b0;
        bus_addr  = 32'h0;
        bus_wdata = 32'h0;
        inta      = 1'b0;
        for (int i = 0; i < 8192; i++)
            memory[i] = 32'h1717_1717;
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        @(negedge clk);
        bus_io    = 1'b0;
        bus_be_n  = 4'b1010;
        bus_addr  = 32'h000c_0010;
        bus_wdata = 32'h1234_5678;
        bus_we    = 1'b1;
        bus_valid = 1'b1;
        #1;
        if (!bus_ready || !ext_bios_we || sys_bios_we || ext_bios_addr != 17'h00010 ||
            ext_bios_wstrb != 4'b0101 || ext_bios_wdata != 32'h1234_5678)
            $fatal(1, "VGA ROM shadow write decode failed");
        @(negedge clk);
        bus_valid = 1'b0;
        bus_io    = 1'b1;
        bus_be_n  = 4'b1110;
        io_write(16'h0020, 8'h13);
        io_write(16'h0021, 8'h08);
        io_write(16'h0021, 8'h01);
        io_write(16'h0021, 8'hBF);
        io_write(16'h0070, 8'h10);
        io_read(16'h0071, 8'h40);
        io_write(16'h03F2, 8'h1C);
        irq6();
        for (int i = 0; i < 4; i++) begin
            io_write(16'h03F5, 8'h08);
            repeat (2) @(negedge clk);
            io_read(16'h03F5, 8'hC0 | 8'(i));
            io_read(16'h03F5, 8'h00);
        end
        // Accessing ATA alternate status must leave the FDC out of the result phase.
        io_write(16'h03F6, 8'h00);
        io_read(16'h03F4, 8'h80);
        dma_sector(8'h46, 8'h46);
        for (int i = 0; i < 512; i++) begin
            index = 'h7C01 + i;
            if (memory[index >> 2][8*(index % 4) +: 8] != (8'(i) ^ 8'hD6))
                $fatal(1, "Incorrect floppy-to-memory byte %0d", i);
        end
        if (memory['h7C00 >> 2][7:0] != 8'h17 || memory['h7E00 >> 2][15:8] != 8'h17)
            $fatal(1, "DMA changed an adjacent byte lane");
        dma_sector(8'h4A, 8'h45);
        if (read_requests != 1 || write_requests != 1)
            $fatal(1, "Expected one sector read and one sector write");
        for (int i = 0; i < 512; i++)
            if (written[i] != (8'(i) ^ 8'hD6))
                $fatal(1, "Incorrect memory-to-floppy byte %0d", i);
        $display("PASS bus_controller_tb");
        $finish;
    end

    initial begin
        #130000;
        $fatal(1, "Floppy bus integration timed out");
    end

endmodule
