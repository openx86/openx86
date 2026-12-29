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
//  File       : exu_misc_system_effect.h.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Shared system execution effects.
// ----------------------------------------------------------------------------
//  Description:
//  The packed structure collects side effects of miscellaneous system
//  operations. It includes instruction pointer writes, memory requests,
//  control register writes and page invalidation requests.
//
//  Additional fields describe software interrupts, interrupt returns, segment
//  loads and selectors, exception indications, and debug or test register
//  writes. Each effect has associated control and data fields. The declaration
//  contains no clocked logic or state machine.
// ============================================================================

`ifndef EXU_MISC_SYSTEM_EFFECT_H
`define EXU_MISC_SYSTEM_EFFECT_H

typedef struct packed {
    logic [31: 0] tmp_result;
    logic         new_zf;
    logic         write_gpr;
    logic         write_flags;
    logic         write_ip;
    logic [31: 0] ip_data;
    logic [31: 0] mem_address;
    logic         mem_valid;
    logic         mem_write_enable;
    logic [31: 0] mem_write_data;
    logic         cr_we;
    logic [2: 0]  cr_index;
    logic [31: 0] cr_data;
    logic         invlpg_cmd;
    logic [31: 0] invlpg_linear;
    logic         data_io_access;
    logic         software_int_valid;
    logic [7: 0]  software_int_vector;
    logic [31: 0] software_int_eip;
    logic         iret_valid;
    logic         seg_load_valid;
    logic [1: 0]  seg_load_op_type;
    logic [2: 0]  seg_load_target_index;
    logic [15: 0] seg_load_selector;
    logic [31: 0] seg_load_far_offset;
    logic [15: 0] seg_load_far_selector;
    logic         exc_ud_valid;
    logic         exc_gp_valid;
    logic         far_ret_new_esp_valid;
    logic [31: 0] far_ret_new_esp;
    logic         mov_seg_real_enable;
    logic [2: 0]  mov_seg_real_index;
    logic [15: 0] mov_seg_real_selector;
    logic         ldt_we;
    logic [15: 0] ldt_wdata;
    logic         tr_sel_we;
    logic [15: 0] tr_sel_wdata;
    logic         dr_we;
    logic [2: 0]  dr_widx;
    logic [31: 0] dr_wdata;
    logic         testreg_we;
    logic [2: 0]  testreg_widx;
    logic [31: 0] testreg_wdata;
} exu_misc_system_effect_t;
`endif
