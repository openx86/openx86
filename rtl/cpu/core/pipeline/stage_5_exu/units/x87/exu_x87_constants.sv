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
//  File       : exu_x87_constants.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Select the x87_constants execution request.
// ----------------------------------------------------------------------------
//  Description:
//  The decoded operation selects a combinational subunit result.
// ============================================================================

`include "openx86_defs.h.sv"
`include "exu_common.h.sv"

module exu_x87_constants (
    input  logic [5: 0]  i_subop,
    input  logic [1: 0]  i_round,
    output logic [79: 0] o_result
);

    logic [79: 0] r_fld1;
    logic [79: 0] r_fldl2t;
    logic [79: 0] r_fldl2e;
    logic [79: 0] r_fldpi;
    logic [79: 0] r_fldlg2;
    logic [79: 0] r_fldln2;
    logic [79: 0] r_fldz;
    exu_x87_fld1 u_fpu_stack_fld1 (
        .o_value (r_fld1)
    );
    exu_x87_fldl2t u_fpu_stack_fldl2t (
        .i_round (i_round),
        .o_value (r_fldl2t)
    );
    exu_x87_fldl2e u_fpu_stack_fldl2e (
        .i_round (i_round),
        .o_value (r_fldl2e)
    );
    exu_x87_fldpi u_fpu_stack_fldpi (
        .i_round (i_round),
        .o_value (r_fldpi)
    );
    exu_x87_fldlg2 u_fpu_stack_fldlg2 (
        .i_round (i_round),
        .o_value (r_fldlg2)
    );
    exu_x87_fldln2 u_fpu_stack_fldln2 (
        .i_round (i_round),
        .o_value (r_fldln2)
    );
    exu_x87_fldz u_fpu_stack_fldz (
        .o_value (r_fldz)
    );

    always_comb begin
        o_result = 80'd0;
        case (i_subop)
            `EXE_X87_FLD1  : o_result = r_fld1;
            `EXE_X87_FLDL2T: o_result = r_fldl2t;
            `EXE_X87_FLDL2E: o_result = r_fldl2e;
            `EXE_X87_FLDPI : o_result = r_fldpi;
            `EXE_X87_FLDLG2: o_result = r_fldlg2;
            `EXE_X87_FLDLN2: o_result = r_fldln2;
            `EXE_X87_FLDZ  : o_result = r_fldz;
            default        : ;
        endcase
    end
endmodule
