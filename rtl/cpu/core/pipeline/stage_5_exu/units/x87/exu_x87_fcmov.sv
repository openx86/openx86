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
//  File       : exu_x87_fcmov.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Evaluate the x87 conditional move predicate.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_opcode, i_cf, i_pf and i_zf.
//
//  The output interface includes o_move.
//
//  Selection logic uses case decoding on i_opcode[4: 3].
// ============================================================================

module exu_x87_fcmov (
    input  logic [10: 0] i_opcode, // Opcode
    input  logic         i_cf, // Carry flag
    input  logic         i_pf, // Parity flag
    input  logic         i_zf, // Zero flag
    output logic         o_move // Move
);

    wire logic cond_i_opcode_eq = i_opcode[10: 8] == 3'd3;

    always_comb begin
        case (i_opcode[4: 3])
            2'b00  : o_move = i_cf;
            2'b01  : o_move = i_zf;
            2'b10  : o_move = i_cf || i_zf;
            default: o_move = i_pf;
        endcase
        if (cond_i_opcode_eq)
            o_move = !o_move;
    end

endmodule
