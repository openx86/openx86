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
//  File       : v86_sensitive_check.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Combinational check for virtual-8086 sensitive instructions against IOPL
//  and interrupt-flag state to raise #GP.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_vm, i_iopl, i_op_cli, i_op_sti, i_op_pushf,
//  i_op_popf, i_op_int, among others.
//
//  The output interface includes o_trap_gp.
//
//  Continuous assignments include o_trap_gp = i_vm & sensitive & iopl_lt_3;
//  sensitive = i_op_cli | i_op_sti | i_op_pushf | i_op_popf | i_op_int |
//  i_op_iret | i_op_in | i_op_out; iopl_lt_3 = (i_iopl < 2'd3).
// ============================================================================

module v86_sensitive_check (
    input  logic        i_vm,
    input  logic [1: 0] i_iopl,
    input  logic        i_op_cli,
    input  logic        i_op_sti,
    input  logic        i_op_pushf,
    input  logic        i_op_popf,
    input  logic        i_op_int,
    input  logic        i_op_iret,
    input  logic        i_op_in,
    input  logic        i_op_out,
    output logic        o_trap_gp
);

    logic sensitive;
    logic iopl_lt_3;

    assign sensitive  = i_op_cli | i_op_sti | i_op_pushf | i_op_popf |
                        i_op_int | i_op_iret | i_op_in | i_op_out;
    assign iopl_lt_3  = (i_iopl < 2'd3);
    // V86: IOPL < 3 makes listed ops trap to #GP (monitor)
    assign o_trap_gp  = i_vm & sensitive & iopl_lt_3;

endmodule
