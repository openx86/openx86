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
//  File       : exu_cmpxchg8b_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:35:19 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_cmpxchg8b test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_cmpxchg8b test
// ============================================================================

module exu_cmpxchg8b_tb;
    logic [63: 0] accumulator, source_data, memory_data, store_data;
    logic equal;

    exu_cmpxchg8b u_dut (
        .i_accumulator (accumulator),
        .i_source      (source_data),
        .i_memory      (memory_data),
        .o_equal       (equal),
        .o_store_data  (store_data)
    );

    initial begin
        accumulator = 64'h1234_5678_9abc_def0;
        source_data = 64'hfedc_ba98_7654_3210;
        memory_data = accumulator;
        #1;
        if (!equal || store_data !== source_data) $fatal(1, "Equal case mismatch");
        memory_data = accumulator ^ 64'h0000_0001_0000_0000;
        #1;
        if (equal || store_data !== memory_data) $fatal(1, "Unequal case mismatch");
        $display("PASS exu_cmpxchg8b_tb");
        $finish;
    end
endmodule
