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
//  File       : exu_x87_fcmov_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Self-checking exu_x87_fcmov test
// ----------------------------------------------------------------------------
//  Description:
//  Self-checking exu_x87_fcmov test
// ============================================================================

module exu_x87_fcmov_tb;

    logic [10: 0] i_opcode;
    logic i_cf;
    logic i_pf;
    logic i_zf;
    logic o_move;

    exu_x87_fcmov u_dut (
        .i_opcode (i_opcode),
        .i_cf     (i_cf),
        .i_pf     (i_pf),
        .i_zf     (i_zf),
        .o_move   (o_move)
    );

    initial begin
        i_cf = 1'b1;
        i_pf = 1'b0;
        i_zf = 1'b0;
        i_opcode = 11'h200;
        #1;
        if (!o_move) $fatal(1, "Condition mismatch");
        i_opcode = 11'h300;
        #1;
        if (o_move) $fatal(1, "Inverse condition mismatch");
        $display("PASS exu_x87_fcmov_tb");
        $finish;
    end

endmodule
