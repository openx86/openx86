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
//  File       : rf_x87_fpu_bank_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:11 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify the physical x87 register bank.
// ----------------------------------------------------------------------------
//  Description:
//  Checks reset state, selective stack writes and independent FCW/FSW writes.
// ============================================================================

`timescale 1ns/1ps
module rf_x87_fpu_bank_tb;
    logic clk, rst_n, fcw_we, fsw_we;
    logic [7: 0] st_we;
    logic [7: 0][79: 0] st_wdata, st_data;
    logic [15: 0] fcw_wdata, fsw_wdata, fcw, fsw;

    rf_x87_fpu_bank dut (
        .i_st_we     (st_we),
        .i_st_wdata  (st_wdata),
        .o_st_data   (st_data),
        .i_fcw_we    (fcw_we),
        .i_fcw_wdata (fcw_wdata),
        .o_fcw       (fcw),
        .i_fsw_we    (fsw_we),
        .i_fsw_wdata (fsw_wdata),
        .o_fsw       (fsw),
        .clk         (clk),
        .rst_n       (rst_n)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;
    initial begin
        rst_n = 1'b0;
        st_we = '0;
        st_wdata = '0;
        fcw_we = 1'b0;
        fsw_we = 1'b0;
        fcw_wdata = 16'h027F;
        fsw_wdata = 16'h3800;
        repeat (2) @(negedge clk);
        if (st_data !== '0 || fcw !== 16'h037F || fsw !== 16'h0000)
            $fatal(1, "FAIL: FPU reset");
        rst_n = 1'b1;
        for (int i = 0; i < 8; i++)
            st_wdata[i] = 80'h4000_8000_0000_0000_0000 + 80'(i);
        st_we = 8'hA5;
        fcw_we = 1'b1;
        fsw_we = 1'b1;
        @(negedge clk);
        for (int i = 0; i < 8; i++)
            if (st_data[i] !== (st_we[i] ? st_wdata[i] : 80'h0))
                $fatal(1, "FAIL: stack register selection %0d", i);
        if (fcw !== fcw_wdata || fsw !== fsw_wdata)
            $fatal(1, "FAIL: independent FCW/FSW update");
        $display("rf_x87_fpu_bank_tb PASS");
        $finish;
    end
endmodule
