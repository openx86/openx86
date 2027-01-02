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
//  File       : rf_x86_msr_sysenter_esp_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-30 20:04:30 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking rf_x86_msr_sysenter_esp test.
// ----------------------------------------------------------------------------
//  Description:
//  Checks reset, write, hold and readback of the register.
// ============================================================================

module rf_x86_msr_sysenter_esp_tb;
    logic clk, rst_n, i_write_enable;
    logic [63: 0] i_write_data, o_data;
    rf_x86_msr_sysenter_esp dut (.*);
    task automatic tick;
        #1; clk = 1'b1;
        #1; clk = 1'b0;
        #1;
    endtask
    initial begin
        clk = 0; rst_n = 0; i_write_enable = 0; i_write_data = '0;
        tick();
        if (o_data !== 64'h0) $fatal(1, "reset");
        rst_n = 1; i_write_enable = 1; i_write_data = '1;
        tick();
        if (o_data !== '1) $fatal(1, "write");
        i_write_enable = 0; i_write_data = '0;
        tick();
        if (o_data !== '1) $fatal(1, "hold");
        $display("rf_x86_msr_sysenter_esp_tb PASS");
        $finish;
    end
endmodule
