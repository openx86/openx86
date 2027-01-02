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
//  File       : exu_issue_control.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Check execution permissions and track x87 exception state.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_fpu_exception_r, i_cr0_data, i_fpu_fsw,
//  i_iopl, i_protected_mode, i_segment_descriptor, i_vm, among others.
//
//  The output interface includes o_issue_valid, o_mmx_nm, o_mmx_ud,
//  o_pipe_hlt, o_reg_uop_is_misc, o_stack_addr_32, o_v86_trap_gp, among
//  others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates x87_exception_source_valid_r and x87_exception_source_eip_r.
//
//  Continuous assignments include o_issue_valid = i_reg_stage_valid &
//  ~(o_x87_nm | o_x87_pending | o_mmx_ud | o_mmx_nm); o_reg_uop_is_misc =
//  (i_reg_uop.uop_opcode == `UOP_MISC); o_stack_addr_32 = i_protected_mode &&
//  !i_vm && i_segment_descriptor[`index_reg_seg__SS][22]; o_pipe_hlt =
//  (o_reg_uop_is_misc) & (i_reg_uop.uop_immediate[ 7: 0] == `MISC_SUB_HLT) &
//  i_reg_stage_valid; o_mmx_ud = i_reg_stage_valid & mmx_op & i_cr0_data[2].
//
//  Clocked updates include x87_exception_source_eip_r <=
//  i_reg_uop.uop_insn_eip.
//
//  The module instantiates v86_sensitive_check (u_v86_sensitive) and
//  x87_cr0_gate (u_x87_cr0_gate).
// ============================================================================

`include "openx86_defs.h.sv"

module exu_issue_control (
    input  logic                    i_fpu_exception_r, // Floating-point unit exception read
    input  logic      [31: 0]       i_cr0_data, // CR0 data
    input  logic      [15: 0]       i_fpu_fsw, // Floating-point unit fsw
    input  logic      [1: 0]        i_iopl, // I/O privilege level
    input  logic                    i_protected_mode, // Protected mode
    input  logic      [5: 0][63: 0] i_segment_descriptor, // Segment descriptor
    input  logic                    i_vm, // Virtual 8086 mode flag
    input  logic      [15: 0]       i_fpu_fsw_wdata, // Floating-point unit fsw write data
    input  logic                    i_fpu_fsw_we, // Floating-point unit fsw write enable
    input  logic                    i_reg_stage_valid, // Indicates a valid register stage transfer
    input  micro_op_t               i_reg_uop, // Register micro-operation
    output logic                    o_issue_valid, // Indicates a valid issue transfer
    output logic                    o_mmx_nm, // MMX nm
    output logic                    o_mmx_ud, // MMX ud
    output logic                    o_pipe_hlt, // Pipe hlt
    output logic                    o_reg_uop_is_misc, // Register micro-operation is misc
    output logic                    o_stack_addr_32, // Stack address 32
    output logic                    o_v86_trap_gp, // V86 trap gp
    output logic                    o_x87_nm, // X87 nm
    output logic                    o_x87_pending, // X87 pending
    input  logic                    clk, // Module clock
    input  logic                    rst_n // Active-low reset
);

    logic                     fx_op;
    logic                     mmx_op;
    wire logic                     reg_stage_misc_valid = i_reg_stage_valid & o_reg_uop_is_misc;
    logic                     v86_op_cli;
    logic                     v86_op_in;
    logic                     v86_op_int;
    logic                     v86_op_iret;
    logic                     v86_op_out;
    logic                     v86_op_popf;
    logic                     v86_op_pushf;
    logic                     v86_op_sti;
    logic [31: 0]             x87_exception_source_eip_r;
    logic                     x87_exception_source_valid_r;
    logic                     x87_nm_raw;
    logic                     x87_wait;

    assign o_issue_valid        = i_reg_stage_valid & ~(o_x87_nm | o_x87_pending | o_mmx_ud | o_mmx_nm);
    assign o_reg_uop_is_misc    = (i_reg_uop.uop_opcode == `UOP_MISC);
    assign o_stack_addr_32      = i_protected_mode && !i_vm &&
                           i_segment_descriptor[`index_reg_seg__SS][22];
    assign o_pipe_hlt           = (o_reg_uop_is_misc) &
                              (i_reg_uop.uop_immediate[ 7: 0] == `MISC_SUB_HLT) &
                              i_reg_stage_valid;
    // V86 sensitive-opcode checker driven from current REG-stage uop
    assign v86_op_cli   = i_reg_stage_valid & (i_reg_uop.uop_opcode == `UOP_FLAG_CTRL) &
                        (i_reg_uop.uop_immediate[ 7: 0] == 8'h06);
    assign v86_op_sti   = i_reg_stage_valid & (i_reg_uop.uop_opcode == `UOP_FLAG_CTRL) &
                        (i_reg_uop.uop_immediate[ 7: 0] == 8'h07);
    assign v86_op_pushf = i_reg_stage_valid & (i_reg_uop.uop_opcode == `UOP_PUSH) &
                          (i_reg_uop.uop_immediate[ 7: 0] == `UOP_TAG_PUSHF);
    assign v86_op_popf  = i_reg_stage_valid & (i_reg_uop.uop_opcode == `UOP_POP) &
                          (i_reg_uop.uop_immediate[ 7: 0] == `UOP_TAG_POPF);
    assign v86_op_int   = reg_stage_misc_valid &
                         (i_reg_uop.uop_immediate[ 7: 0] == `MISC_SUB_INT);
    assign v86_op_iret  = reg_stage_misc_valid &
                         (i_reg_uop.uop_immediate[ 7: 0] == `MISC_SUB_IRET);
    assign v86_op_in    = reg_stage_misc_valid &
                         (i_reg_uop.uop_immediate[ 7: 0] == `MISC_SUB_IN);
    assign v86_op_out   = reg_stage_misc_valid &
                         (i_reg_uop.uop_immediate[ 7: 0] == `MISC_SUB_OUT);
    v86_sensitive_check u_v86_sensitive (
        .i_vm       (i_vm),
        .i_iopl     (i_iopl),
        .i_op_cli   (v86_op_cli),
        .i_op_sti   (v86_op_sti),
        .i_op_pushf (v86_op_pushf),
        .i_op_popf  (v86_op_popf),
        .i_op_int   (v86_op_int),
        .i_op_iret  (v86_op_iret),
        .i_op_in    (v86_op_in),
        .i_op_out   (v86_op_out),
        .o_trap_gp  (o_v86_trap_gp)
    );

    assign fx_op    = i_reg_uop.uop_opcode == `UOP_MISC &&
                   (i_reg_uop.uop_immediate[7: 0] == `MISC_SUB_FXSAVE ||
                    i_reg_uop.uop_immediate[7: 0] == `MISC_SUB_FXRSTOR);
    assign mmx_op   = (i_reg_uop.uop_opcode == `UOP_MMX || i_reg_uop.uop_opcode == `UOP_EMMS);
    assign o_mmx_ud = i_reg_stage_valid & mmx_op & i_cr0_data[2];
    assign o_mmx_nm = i_reg_stage_valid & mmx_op & ~o_mmx_ud & i_cr0_data[3];

    assign x87_wait      = i_reg_uop.uop_opcode == `UOP_X87 && i_reg_uop.uop_eee == `EXE_X87_FWAIT;
    assign o_x87_pending = i_reg_stage_valid &
                         (((i_reg_uop.uop_opcode == `UOP_X87) & ~o_x87_nm &
                           (i_reg_uop.uop_eee != `EXE_X87_FCLEX) &
                           (i_reg_uop.uop_eee != `EXE_X87_FINIT) &
                           (i_reg_uop.uop_eee != `EXE_X87_FSTCW) &
                           (i_reg_uop.uop_eee != `EXE_X87_FSTSW) &
                           !(i_reg_uop.uop_eee == `EXE_X87_ENV && i_reg_uop.uop_mem_access &&
                             (i_reg_uop.uop_immediate[10: 8] == 3'd1 || i_reg_uop.uop_immediate[10: 8] == 3'd5) &&
                             i_reg_uop.uop_immediate[5: 3] == 3'b110)) |
                          (mmx_op & ~o_mmx_ud & ~o_mmx_nm)) &
                         i_cr0_data[5] & (i_fpu_fsw_we ? i_fpu_fsw_wdata[7] : i_fpu_fsw[7]) &
                         ~(x87_exception_source_valid_r &&
                           i_reg_uop.uop_insn_eip == x87_exception_source_eip_r);
    // A memory instruction can remain in the execute stage after it sets ES.
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x87_exception_source_valid_r <= 1'b0;
            x87_exception_source_eip_r   <= 32'd0;
        end else if (i_fpu_exception_r) begin
            x87_exception_source_valid_r <= 1'b1;
            x87_exception_source_eip_r   <= i_reg_uop.uop_insn_eip;
        end else if (i_reg_stage_valid && i_reg_uop.uop_insn_eip != x87_exception_source_eip_r) begin
            x87_exception_source_valid_r <= 1'b0;
        end
    end
    // WAIT checks TS only when MP is set. Other x87 instructions also check EM.
    assign o_x87_nm = x87_nm_raw | (i_reg_stage_valid & x87_wait & i_cr0_data[1] & i_cr0_data[3]);
    x87_cr0_gate u_x87_cr0_gate (
        .i_x87_op       (i_reg_stage_valid & (((i_reg_uop.uop_opcode == `UOP_X87) & ~x87_wait) | fx_op)),
        .i_cr0_em       (i_cr0_data[2]),
        .i_cr0_ts       (i_cr0_data[3]),
        .o_nm_exception (x87_nm_raw)
    );

endmodule
