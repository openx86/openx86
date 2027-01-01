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
//  File       : x87_cr0_gate.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Raises #NM when an x87 operation is attempted while CR0.EM or CR0.TS is
//  set.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_x87_op, i_cr0_em and i_cr0_ts.
//
//  The output interface includes o_nm_exception.
//
//  Continuous assignments include o_nm_exception = i_x87_op & (i_cr0_em |
//  i_cr0_ts).
// ============================================================================

module x87_cr0_gate (
    input  logic  i_x87_op, // X87 operation
    input  logic  i_cr0_em, // CR0 em
    input  logic  i_cr0_ts, // CR0 ts
    output logic  o_nm_exception // Nm exception
);

    assign o_nm_exception = i_x87_op & (i_cr0_em | i_cr0_ts);

endmodule
