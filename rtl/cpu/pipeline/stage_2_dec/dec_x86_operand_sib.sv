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
//  File       : dec_x86_operand_sib.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Decodes the SIB byte into scale, index, base and displacement-size
//  information.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_sib_byte and i_mod_from_modrm.
//
//  The output interface includes o_scale, o_seg_reg_index, o_index_reg_valid,
//  o_index_reg_index, o_base_reg_valid, o_base_reg_index, o_disp_size_1b,
//  among others.
//
//  Continuous assignments include o_seg_reg_index = seg_SS_mod_xx ?
//  `index_reg_seg__SS : `index_reg_seg__DS; o_scale = sib_7_6;
//  o_index_reg_index = sib_5_3; o_base_reg_index = sib_2_0; o_index_reg_valid
//  = (o_index_reg_index != 3'b100).
//
//  Interface control equations include o_index_reg_valid = (o_index_reg_index
//  != 3'b100); o_base_reg_valid = ~sib_no_base_disp32.
// ============================================================================

/* ref:
Intel486(TM) DX MICROPROCESSOR 32-BIT CHMOS MICROPROCESSOR WITH INTEGRATED MEMORY MANAGEMENT
6.2.3.4 ENCODING OF ADDRESS MODE
*/

`include "openx86_defs.h.sv"

module dec_x86_operand_sib (
    input  logic [7: 0] i_sib_byte, // Sib byte
    input  logic [1: 0] i_mod_from_modrm, // Mod from modrm
    output logic [1: 0] o_scale, // Scale
    output logic [2: 0] o_seg_reg_index, // Segment register index
    output logic        o_index_reg_valid, // Indicates a valid index register transfer
    output logic [2: 0] o_index_reg_index, // Index register index
    output logic        o_base_reg_valid, // Indicates a valid base register transfer
    output logic [2: 0] o_base_reg_index, // Base register index
    output logic        o_disp_size_1b, // Displacement size 1b
    output logic        o_disp_size_4b, // Displacement size 4b
    output logic        o_ea_undefined // Ea undefined
);

    logic sib_base_stack_group;

    wire logic [ 1: 0] sib_7_6       = i_sib_byte[7: 6];
    wire logic [ 2: 0] sib_5_3       = i_sib_byte[5: 3];
    wire logic [ 2: 0] sib_2_0       = i_sib_byte[2: 0];
    wire logic         mod_00        = (i_mod_from_modrm == 2'b00);
    wire logic         mod_01        = (i_mod_from_modrm == 2'b01);
    wire logic         mod_10        = (i_mod_from_modrm == 2'b10);
    wire logic         base_100      = (sib_2_0 == 3'b100);
    wire logic         base_101      = (sib_2_0 == 3'b101);
    wire logic         seg_SS_mod_00 = mod_00 & base_100;
    wire logic         seg_SS_mod_01 = mod_01 & sib_base_stack_group;
    wire logic         seg_SS_mod_10 = mod_10 & sib_base_stack_group;
    wire logic         seg_SS_mod_xx = seg_SS_mod_00 | seg_SS_mod_01 | seg_SS_mod_10;

    assign o_seg_reg_index = seg_SS_mod_xx ? `index_reg_seg__SS : `index_reg_seg__DS;

    assign sib_base_stack_group   = base_100 | base_101;
    wire logic sib_no_base_disp32 = mod_00 & base_101;
    wire logic index_reg_none     = (o_index_reg_index == 3'b100);

    assign o_scale           = sib_7_6;
    assign o_index_reg_index = sib_5_3;
    assign o_base_reg_index  = sib_2_0;

    assign o_index_reg_valid = (o_index_reg_index != 3'b100);
    assign o_base_reg_valid  = ~sib_no_base_disp32;

    // displacement
    assign o_disp_size_1b = mod_01;
    assign o_disp_size_4b = mod_10 | sib_no_base_disp32;

/*
    **IMPORTANT NOTE:
    When index field is 100, indicating ``no index register,'' then
    ss field MUST equal 00. If index is 100 and ss does not
    equal 00, the effective address is undefined.
    */
    assign o_ea_undefined = index_reg_none & (o_scale != 2'b00);

endmodule
