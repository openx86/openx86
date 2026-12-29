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
//  File       : wbu.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Combinational write-back aggregator that forwards EXU/MEM/EIU write ports
//  without adding a pipeline register.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_stage4_valid, i_stage5_ready,
//  i_gpr_write_enable, i_gpr_write_index, i_gpr_write_data,
//  i_sreg_write_enable, i_sreg_write_index, among others.
//
//  The output interface includes o_stage_valid, o_stage4_ready,
//  o_gpr_write_enable, o_gpr_write_index, o_gpr_write_data,
//  o_sreg_write_enable, o_sreg_write_index, among others.
//
//  Continuous assignments include o_stage_valid = i_stage4_valid;
//  o_stage4_ready = i_stage5_ready; o_gpr_write_enable = i_gpr_write_enable;
//  o_gpr_write_index = i_gpr_write_index; o_gpr_write_data = i_gpr_write_data.
//
//  Interface control equations include o_mem_valid = i_mem_valid.
// ============================================================================

module wbu (
    input  logic         i_stage4_valid,
    output logic         o_stage_valid,
    input  logic         i_stage5_ready,
    output logic         o_stage4_ready,

    input  logic         i_gpr_write_enable,
    input  logic [2: 0]  i_gpr_write_index,
    input  logic [31: 0] i_gpr_write_data,
    output logic         o_gpr_write_enable,
    output logic [2: 0]  o_gpr_write_index,
    output logic [31: 0] o_gpr_write_data,

    input  logic         i_sreg_write_enable,
    input  logic [2: 0]  i_sreg_write_index,
    input  logic [15: 0] i_sreg_write_selector,
    input  logic [63: 0] i_sreg_write_descriptor,
    output logic         o_sreg_write_enable,
    output logic [2: 0]  o_sreg_write_index,
    output logic [15: 0] o_sreg_write_selector,
    output logic [63: 0] o_sreg_write_descriptor,

    input  logic         i_flags_write_enable,
    input  logic [31: 0] i_flags_write_data,
    output logic         o_flags_write_enable,
    output logic [31: 0] o_flags_write_data,

    input  logic         i_ip_write_enable,
    input  logic [31: 0] i_ip_write_data,
    output logic         o_ip_write_enable,
    output logic [31: 0] o_ip_write_data,

    input  logic         i_cr_write_enable,
    input  logic [2: 0]  i_cr_write_index,
    input  logic [31: 0] i_cr_write_data,
    output logic         o_cr_write_enable,
    output logic [2: 0]  o_cr_write_index,
    output logic [31: 0] o_cr_write_data,

    input  logic         i_dr_write_enable,
    input  logic [2: 0]  i_dr_write_index,
    input  logic [31: 0] i_dr_write_data,
    output logic         o_dr_write_enable,
    output logic [2: 0]  o_dr_write_index,
    output logic [31: 0] o_dr_write_data,

    input  logic         i_tr_write_enable,
    input  logic [2: 0]  i_tr_write_index,
    input  logic [31: 0] i_tr_write_data,
    output logic         o_tr_write_enable,
    output logic [2: 0]  o_tr_write_index,
    output logic [31: 0] o_tr_write_data,

    input  logic         i_gdtr_write_enable,
    input  logic [15: 0] i_gdtr_write_limit,
    input  logic [31: 0] i_gdtr_write_base,
    output logic         o_gdtr_write_enable,
    output logic [15: 0] o_gdtr_write_limit,
    output logic [31: 0] o_gdtr_write_base,

    input  logic         i_idtr_write_enable,
    input  logic [15: 0] i_idtr_write_limit,
    input  logic [31: 0] i_idtr_write_base,
    output logic         o_idtr_write_enable,
    output logic [15: 0] o_idtr_write_limit,
    output logic [31: 0] o_idtr_write_base,

    input  logic         i_mem_valid,
    input  logic         i_mem_write_enable,
    input  logic [31: 0] i_mem_address,
    input  logic [31: 0] i_mem_write_data,
    output logic         o_mem_valid,
    output logic         o_mem_write_enable,
    output logic [31: 0] o_mem_address,
    output logic [31: 0] o_mem_write_data,

    input  logic         clk,
    input  logic         rst_n
);

    assign o_stage_valid          = i_stage4_valid;
    assign o_stage4_ready         = i_stage5_ready;
    assign o_gpr_write_enable     = i_gpr_write_enable;
    assign o_gpr_write_index      = i_gpr_write_index;
    assign o_gpr_write_data       = i_gpr_write_data;
    assign o_sreg_write_enable    = i_sreg_write_enable;
    assign o_sreg_write_index     = i_sreg_write_index;
    assign o_sreg_write_selector  = i_sreg_write_selector;
    assign o_sreg_write_descriptor = i_sreg_write_descriptor;
    assign o_flags_write_enable   = i_flags_write_enable;
    assign o_flags_write_data       = i_flags_write_data;
    assign o_ip_write_enable      = i_ip_write_enable;
    assign o_ip_write_data        = i_ip_write_data;
    assign o_cr_write_enable      = i_cr_write_enable;
    assign o_cr_write_index       = i_cr_write_index;
    assign o_cr_write_data        = i_cr_write_data;
    assign o_dr_write_enable      = i_dr_write_enable;
    assign o_dr_write_index       = i_dr_write_index;
    assign o_dr_write_data        = i_dr_write_data;
    assign o_tr_write_enable      = i_tr_write_enable;
    assign o_tr_write_index       = i_tr_write_index;
    assign o_tr_write_data        = i_tr_write_data;
    assign o_gdtr_write_enable    = i_gdtr_write_enable;
    assign o_gdtr_write_limit     = i_gdtr_write_limit;
    assign o_gdtr_write_base      = i_gdtr_write_base;
    assign o_idtr_write_enable    = i_idtr_write_enable;
    assign o_idtr_write_limit     = i_idtr_write_limit;
    assign o_idtr_write_base      = i_idtr_write_base;
    assign o_mem_valid            = i_mem_valid;
    assign o_mem_write_enable     = i_mem_write_enable;
    assign o_mem_address          = i_mem_address;
    assign o_mem_write_data       = i_mem_write_data;

endmodule
