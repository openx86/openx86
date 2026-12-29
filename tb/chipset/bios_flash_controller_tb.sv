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
//  File       : bios_flash_controller_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:07:46 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Implements the external BIOS chip interface of openx86_soc_top using a
//  shared 8-bit parallel NOR flash plus on-chip PAM shadow RAM. BIOS reads
//  fetch 4 consecutive bytes from the top of the flash when the shadow bytes
//  are invalid; writes from the CPU update only the shadow bytes.
// ----------------------------------------------------------------------------
//  Description:
//  External BIOS chip backed by parallel NOR flash and PAM shadow RAM
// ============================================================================

module bios_flash_controller_tb;
    logic clk, rst_n;
    logic [16: 0] sys_addr, ext_addr;
    logic sys_req, ext_req, sys_we, sys_ready, ext_ready;
    logic [3: 0] sys_wstrb;
    logic [31: 0] sys_rdata, ext_rdata, sys_wdata;
    logic flash_req, grant, idle;
    logic [22: 0] flash_addr;
    logic [7: 0] flash_data, flash_out;
    logic ext_we, ext_rom;
    logic flash_oe, ce_n, oe_n, we_n, flash_rst_n, wp_n;

    always #5 clk = ~clk;
    assign flash_data = flash_addr[7: 0] ^ 8'hA5 ^ (flash_addr[16] ? 8'h40 : 8'h00);

    bios_flash_controller #(
        .P_ACCESS_CYCLES (2),
        .P_SEPARATE_VGA_ROM (1'b1)
    ) dut (
        .i_sys_bios_byte_off                   (sys_addr),
        .i_sys_bios_req                        (sys_req),
        .o_sys_bios_rdata                      (sys_rdata),
        .o_sys_bios_ready                      (sys_ready),
        .i_sys_bios_we                         (sys_we),
        .i_sys_bios_wstrb                      (sys_wstrb),
        .i_sys_bios_wdata                      (sys_wdata),
        .i_ext_bios_byte_off                   (ext_addr),
        .i_ext_bios_req                        (ext_req),
        .i_ext_bios_we                         (ext_we),
        .i_ext_bios_rom                        (ext_rom),
        .i_ext_bios_wstrb                      (4'hF),
        .i_ext_bios_wdata                      (32'h89AB_CDEF),
        .o_ext_bios_rdata                      (ext_rdata),
        .o_ext_bios_ready                      (ext_ready),
        .o_flash_req                           (flash_req),
        .i_flash_grant                         (grant),
        .i_floppy_idle                         (idle),
        .o_bios_flash_controller_phy_addr      (flash_addr),
        .o_bios_flash_controller_phy_d         (flash_out),
        .o_bios_flash_controller_phy_d_oe      (flash_oe),
        .i_bios_flash_controller_phy_d         (flash_data),
        .i_bios_flash_controller_phy_ready     (1'b1),
        .o_bios_flash_controller_phy_ce_n      (ce_n),
        .o_bios_flash_controller_phy_oe_n      (oe_n),
        .o_bios_flash_controller_phy_we_n      (we_n),
        .o_bios_flash_controller_phy_rst_n     (flash_rst_n),
        .o_bios_flash_controller_phy_wp_n      (wp_n),
        .clk                                   (clk),
        .rst_n                                 (rst_n)
    );

    task automatic read_word(input logic ext, input logic [16: 0] addr,
                             input logic [31: 0] expected);
        @(negedge clk);
        if (ext) begin
            ext_addr = addr;
            ext_req = 1'b1;
        end else begin
            sys_addr = addr;
            sys_req = 1'b1;
        end
        for (int timeout = 0; timeout < 100; timeout++) begin
            @(negedge clk);
            if (ext ? ext_ready : sys_ready) begin
                if ((ext ? ext_rdata : sys_rdata) !== expected)
                    $fatal(1, "BIOS read mismatch at %h: got %h expected %h",
                           addr, ext ? ext_rdata : sys_rdata, expected);
                sys_req = 1'b0;
                ext_req = 1'b0;
                @(negedge clk);
                return;
            end
        end
        $fatal(1, "BIOS read timed out");
    endtask

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        sys_addr = 17'd0;
        ext_addr = 17'd0;
        sys_req = 1'b0;
        ext_req = 1'b0;
        ext_we = 1'b0;
        ext_rom = 1'b0;
        sys_we = 1'b0;
        sys_wstrb = 4'b1111;
        sys_wdata = 32'd0;
        grant = 1'b0;
        idle = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        repeat (32770) @(negedge clk);
        sys_addr = 17'h01234;
        sys_wdata = 32'h12345678;
        sys_we = 1'b1;
        #1;
        if (!sys_ready) $fatal(1, "BIOS shadow write was not ready");
        @(negedge clk);
        sys_we = 1'b0;
        read_word(1'b0, 17'h01234, 32'h12345678);
        grant = 1'b1;
        idle = 1'b1;
        read_word(1'b1, 17'h01234, 32'hD2D3D0D1);
        @(negedge clk);
        ext_addr = 17'h01234;
        ext_we = 1'b1;
        @(negedge clk);
        ext_we = 1'b0;
        read_word(1'b1, 17'h01234, 32'h89ABCDEF);
        ext_rom = 1'b1;
        read_word(1'b1, 17'h01234, 32'hD2D3D0D1);
        ext_rom = 1'b0;
        read_word(1'b0, 17'h01234, 32'h12345678);
        @(negedge clk);
        sys_addr = 17'h00020;
        sys_wdata = 32'h00001200;
        sys_wstrb = 4'b0010;
        sys_we = 1'b1;
        @(negedge clk);
        sys_we = 1'b0;
        grant = 1'b1;
        idle = 1'b1;
        read_word(1'b0, 17'h00020, 32'h86871285);
        grant = 1'b0;
        idle = 1'b0;
        fork
            read_word(1'b1, 17'h00024, 32'hC2C3C0C1);
            begin
                wait (flash_req);
                repeat (3) @(negedge clk);
                if (!ce_n) $fatal(1, "Flash accessed without grant");
                idle = 1'b1;
                grant = 1'b1;
            end
        join
        if (flash_oe || !we_n || !wp_n || !flash_rst_n)
            $fatal(1, "BIOS flash pin direction mismatch");
        rst_n = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        repeat (32770) @(negedge clk);
        read_word(1'b0, 17'h01234, 32'h92939091);
        $display("PASS bios_flash_controller_tb");
        $finish;
    end
endmodule
