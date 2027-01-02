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
//  File       : exu_lsu_store_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_lsu_store test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_lsu_store test
// ============================================================================

module exu_lsu_store_tb;
    logic [31: 0] base, displacement, address;
    logic valid, write_enable;
    logic [31: 0] data, out_data;

    exu_lsu_store u_dut (
        .i_base         (base),
        .i_displacement (displacement),
        .i_data         (data),
        .o_address      (address),
        .o_valid        (valid),
        .o_write        (write_enable),
        .o_data         (out_data)
    );

    initial begin
        base = 32'hffff_fff0;
        displacement = 32'h0000_0020;
        data = 32'h1234_5678;
        #1;
        if (address !== 32'h10 || !valid || !write_enable || out_data !== data) $fatal(1, "Store mismatch");
        $display("PASS exu_lsu_store_tb");
        $finish;
    end
endmodule
