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
//  File       : exu_data_xadd_lane_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_data_xadd_lane test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_data_xadd_lane test
// ============================================================================

`include "exu_common.h.sv"

module exu_data_xadd_lane_tb;
    logic [31: 0] a, b;
    logic byte_mode, word_mode;
    logic [ 4: 0] sign_index;
    exu_result_t result;
    logic equal;

    exu_data_xadd_lane u_dut (
        .i_a          (a),
        .i_b          (b),
        .i_byte       (byte_mode),
        .i_word       (word_mode),
        .i_sign_index (sign_index),
        .o_result     (result),
        .o_equal      (equal)
    );

    initial begin
        for (int width = 0; width < 3; width++) begin
            for (int n = 0; n < 64; n++) begin
                logic [32: 0] sum;
                byte_mode = width == 0;
                word_mode = width == 1;
                sign_index = width == 0 ? 5'd7 : width == 1 ? 5'd15 : 5'd31;
                a = $urandom;
                b = $urandom;
                if (byte_mode) begin
                    a = {24'd0, a[7: 0]};
                    b = {24'd0, b[7: 0]};
                end else if (word_mode) begin
                    a = {16'd0, a[15: 0]};
                    b = {16'd0, b[15: 0]};
                end
                if (n == 0) b = a;
                sum = {1'b0, a} + {1'b0, b};
                #1;
                if (result.result !== sum[31: 0] || equal !== (a == b) ||
                    result.cf !== (width == 0 ? sum[8] : width == 1 ? sum[16] : sum[32]) ||
                    result.af !== (a[4] ^ b[4] ^ sum[4]) ||
                    result.sf !== sum[sign_index] ||
                    result.of !== ((a[sign_index] == b[sign_index]) &&
                                  (sum[sign_index] != a[sign_index])) ||
                    result.zf !== (width == 0 ? sum[7: 0] == 0 :
                                  width == 1 ? sum[15: 0] == 0 : sum[31: 0] == 0) ||
                    result.pf !== (~^sum[7: 0])) $fatal(1, "Lane mismatch");
            end
        end
        $display("PASS exu_data_xadd_lane_tb");
        $finish;
    end
endmodule
