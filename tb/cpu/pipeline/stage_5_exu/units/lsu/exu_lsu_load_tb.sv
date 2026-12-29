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
//  File       : exu_lsu_load_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_lsu_load test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_lsu_load test
// ============================================================================

module exu_lsu_load_tb;
    logic [31: 0] base, displacement, address;
    logic valid, write_enable;
    logic pending, complete;

    exu_lsu_load u_dut (
        .i_base         (base),
        .i_displacement (displacement),
        .i_pending      (pending),
        .i_complete     (complete),
        .o_address      (address),
        .o_valid        (valid),
        .o_write        (write_enable)
    );

    initial begin
        base = 32'hffff_fff0;
        displacement = 32'h0000_0020;
        pending = 1'b0;
        complete = 1'b0;
        #1;
        if (address !== 32'h10 || !valid || write_enable) $fatal(1, "Load mismatch");
        pending = 1'b1;
        #1;
        if (valid) $fatal(1, "Pending load mismatch");
        pending = 1'b0;
        complete = 1'b1;
        #1;
        if (valid) $fatal(1, "Complete load mismatch");
        $display("PASS exu_lsu_load_tb");
        $finish;
    end
endmodule
