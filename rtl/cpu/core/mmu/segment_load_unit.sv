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
//  File       : segment_load_unit.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  State machine that loads segment descriptors from the GDT or LDT through
//  the memory bus.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_valid, i_op_type, i_protected_mode, i_cpl,
//  i_selector, i_target_seg_index, i_gdtr_base, among others.
//
//  The output interface includes o_ready, o_seg_write_enable,
//  o_seg_write_index, o_seg_write_selector, o_seg_write_descriptor,
//  o_ip_write_enable, o_ip_write_data, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates i_valid_r.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates seg_load_state, o_ready, latched_op_type, latched_cpl,
//  latched_selector, latched_target_seg_index, latched_gdtr_base,
//  latched_gdtr_limit, latched_ldtr_descriptor, latched_far_offset, among
//  others.
//
//  Selection logic uses case decoding on seg_load_state.
//
//  Continuous assignments include o_seg_write_enable = seg_write_enable_r;
//  o_seg_write_index = seg_write_index_r; o_seg_write_selector =
//  seg_write_selector_r; o_seg_write_descriptor = seg_write_descriptor_r;
//  o_ip_write_enable = ip_write_enable_r.
//
//  Helper functions used by the module include check_selector_faults and
//  real_mode_descriptor.
//
//  Check selector bounds and privilege for a segment load, reporting SS or GP
//  faults.
//
//  Validate the decoded descriptor against the requested segment operation and
//  report NP/SS/GP faults.
//
//  Drive bus requests to read descriptor halves and far-return offsets
//  according to the FSM seg_load_state.
//
//  Segment-load FSM: fetch descriptors and far pointers, validate access
//  rights, and latch faults.
//
//  The seg_load_state encoding declares STATE_IDLE, STATE_READ_DESC_LO,
//  STATE_READ_DESC_HI, STATE_READ_RET_LO, STATE_READ_RET_HI and STATE_DONE.
//
//  Explicit seg_load_state assignments include seg_load_state = STATE_IDLE; seg_load_state =
//  STATE_READ_RET_LO; seg_load_state = STATE_DONE; seg_load_state = STATE_READ_DESC_LO; seg_load_state =
//  STATE_READ_DESC_HI; seg_load_state = STATE_READ_RET_HI.
//
//  Clocked updates include i_valid_r <= i_valid; seg_load_state <= STATE_IDLE;
//  latched_op_type <= LP_OP_MOV_SEG; latched_op_type <= i_op_type; latched_cpl
//  <= i_cpl; latched_target_seg_index <= i_target_seg_index.
//
//  The module instantiates segment_descriptor_decode
//  (u_ldtr_descriptor_decode), segment_descriptor_decode
//  (u_segment_descriptor_decode) and segment_descriptor_decode
//  (u_entry_ldtr_decode).
//
//  Check selector bounds and privilege for a segment load, reporting SS or GP
//  faults.
//
//  Validate the decoded descriptor against the requested segment operation and
//  report NP/SS/GP faults.
//
//  Drive bus requests to read descriptor halves and far-return offsets
//  according to the FSM seg_load_state.
//
//  Segment-load FSM: fetch descriptors and far pointers, validate access
//  rights, and latch faults.
//
//  State transitions include STATE_IDLE to STATE_READ_RET_LO, STATE_DONE,
//  STATE_READ_DESC_LO; STATE_READ_DESC_LO to STATE_READ_DESC_HI;
//  STATE_READ_DESC_HI to STATE_DONE; STATE_READ_RET_LO to STATE_READ_RET_HI;
//  STATE_READ_RET_HI to STATE_DONE, STATE_READ_DESC_LO; STATE_DONE to
//  STATE_IDLE.
// ============================================================================

`include "openx86_defs.h.sv"

module segment_load_unit (
    // =========================
    // load request
    // =========================
    input  logic         i_valid, // Indicates a valid transfer
    output logic         o_ready, // Indicates readiness for a transfer
    input  logic [1: 0]  i_op_type, // Selects the type operation
    input  logic         i_protected_mode, // Protected mode
    input  logic [1: 0]  i_cpl, // Current privilege level
    input  logic [15: 0] i_selector, // Selector
    input  logic [2: 0]  i_target_seg_index, // Target segment index
    input  logic [31: 0] i_gdtr_base, // GDTR base
    input  logic [15: 0] i_gdtr_limit, // GDTR limit
    input  logic [15: 0] i_ldtr_selector, // Ldtr selector
    input  logic [63: 0] i_ldtr_descriptor, // Ldtr descriptor
    input  logic [31: 0] i_far_offset, // Far offset
    input  logic [15: 0] i_far_selector, // Far selector
    // =========================
    // segment register writeback
    // =========================
    output logic         o_seg_write_enable, // Enables segment write
    output logic [2: 0]  o_seg_write_index, // Segment write index
    output logic [15: 0] o_seg_write_selector, // Segment write selector
    output logic [63: 0] o_seg_write_descriptor, // Segment write descriptor
    output logic         o_ip_write_enable, // Enables instruction pointer write
    output logic [31: 0] o_ip_write_data, // Instruction pointer write data
    // =========================
    // fault outputs
    // =========================
    output logic         o_segment_not_present, // Segment not present
    output logic         o_stack_segment_fault, // Stack segment fault
    output logic         o_segment_fault, // Segment fault
    // =========================
    // memory bus for descriptor reads
    // =========================
    output logic         o_bus_valid, // Indicates a valid bus transfer
    input  logic         i_bus_ready, // Indicates readiness for bus
    output logic         o_bus_write_enable, // Enables bus write
    output logic [31: 0] o_bus_address, // Bus address
    input  logic [31: 0] i_bus_data_read, // Bus read data
    output logic [31: 0] o_bus_data_write, // Bus write data
    // =========================
    // clock and reset
    // =========================
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    wire logic real_mode_active = ~i_protected_mode;
    localparam logic [ 1: 0] LP_OP_MOV_SEG   = 2'b00; // Operation mov segment encoding
    localparam logic [ 1: 0] LP_OP_FAR_JMP  = 2'b01; // Operation far jump encoding
    localparam logic [ 1: 0] LP_OP_FAR_CALL = 2'b10; // Operation far call encoding
    localparam logic [ 1: 0] LP_OP_FAR_RET  = 2'b11; // Operation far return encoding

    typedef enum logic [ 2: 0] {
        STATE_IDLE,
        STATE_READ_DESC_LO,
        STATE_READ_DESC_HI,
        STATE_READ_RET_LO,
        STATE_READ_RET_HI,
        STATE_DONE
    } seg_load_state_t;

    seg_load_state_t seg_load_state;

    logic         i_valid_r;
    wire logic         i_valid_rise = i_valid & ~i_valid_r;
    logic [ 1: 0] latched_op_type;
    logic [ 1: 0] latched_cpl;
    logic [15: 0] latched_selector;
    logic [ 2: 0] latched_target_seg_index;
    logic [31: 0] latched_gdtr_base;
    logic [15: 0] latched_gdtr_limit;
    logic [63: 0] latched_ldtr_descriptor;
    logic [31: 0] latched_far_offset;

    logic [31: 0] ldtr_base;
    logic [19: 0] ldtr_limit;
    logic [31: 0] table_base;
    wire logic [12: 0] selector_index = latched_selector[15: 3];
    wire logic         selector_ti = latched_selector[2];
    wire logic [ 1: 0] selector_rpl = latched_selector[ 1: 0];
    wire logic [31: 0] descriptor_addr = table_base + (32'(selector_index) << 3);
    logic [31: 0] desc_lo_r;
    logic [31: 0] desc_hi_r;
    wire logic [31: 0] desc_hi_next = i_bus_data_read;
    logic [31: 0] ret_offset_r;
    wire logic [63: 0] assembled_descriptor = {
        desc_lo_r[31: 16],
        desc_lo_r[15: 0],
        desc_hi_r[31: 24],
        desc_hi_r[23: 16],
        desc_hi_r[15: 8],
        desc_hi_r[ 7: 0]
    };
    logic [63: 0] assembled_descriptor_next;

    logic         fault_np_r;
    logic         fault_ss_r;
    logic         fault_gp_r;
    logic         seg_write_enable_r;
    logic [ 2: 0] seg_write_index_r;
    logic [15: 0] seg_write_selector_r;
    logic [63: 0] seg_write_descriptor_r;
    logic         ip_write_enable_r;
    logic [31: 0] ip_write_data_r;

    logic [31: 0] dec_base;
    logic [19: 0] dec_limit;
    logic         dec_present;
    logic [ 1: 0] dec_dpl;
    logic         dec_segment_type;
    logic         dec_executable;
    logic         dec_writable;
    logic         dec_readable;
    logic         dec_conforming;

    wire logic [ 1: 0] effective_privilege = (latched_cpl > selector_rpl) ? latched_cpl : selector_rpl;
    logic         is_target_cs;
    logic         is_target_ss;
    wire logic         is_far_control = (latched_op_type == LP_OP_FAR_JMP) |
                            (latched_op_type == LP_OP_FAR_CALL) |
                            (latched_op_type == LP_OP_FAR_RET);
    wire logic         load_cs = is_far_control | is_target_cs;
    logic         entry_selector_fault_ss;
    logic         entry_selector_fault_gp;
    logic [15: 0] entry_selector;
    logic [ 2: 0] entry_target;
    logic         descriptor_valid;
    logic         descriptor_fault_np;
    logic         descriptor_fault_ss;
    logic         descriptor_fault_gp;

    // Each unused port occupies a distinct bit to avoid multiple drivers on the same net (Verilator MULTIDRIVEN)
    logic [15: 0] dec_unused;
    logic [ 1: 0] dec_unused_dpl;


    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            i_valid_r <= 1'b0;
        end else begin
            i_valid_r <= i_valid;
        end
    end


    wire segment_descriptor_pkg::segment_descriptor_t u_ldtr_descriptor_decode_fields =
        segment_descriptor_pkg::decode_segment_descriptor(latched_ldtr_descriptor);
    assign ldtr_base = u_ldtr_descriptor_decode_fields.base;
    assign ldtr_limit = u_ldtr_descriptor_decode_fields.limit;
    assign dec_unused[0] = u_ldtr_descriptor_decode_fields.present;
    assign dec_unused_dpl = u_ldtr_descriptor_decode_fields.privilege_level;
    assign dec_unused[1] = u_ldtr_descriptor_decode_fields.available_field;
    assign dec_unused[2] = u_ldtr_descriptor_decode_fields.segment_type;
    assign dec_unused[3] = u_ldtr_descriptor_decode_fields.granularity;
    assign dec_unused[4] = u_ldtr_descriptor_decode_fields.default_operation_size;
    assign dec_unused[5] = u_ldtr_descriptor_decode_fields.executable;
    assign dec_unused[6] = u_ldtr_descriptor_decode_fields.direction_conforming;
    assign dec_unused[7] = u_ldtr_descriptor_decode_fields.writable_readable;
    assign dec_unused[8] = u_ldtr_descriptor_decode_fields.direction_conforming;
    assign dec_unused[9] = u_ldtr_descriptor_decode_fields.writable_readable;
    assign dec_unused[10] = u_ldtr_descriptor_decode_fields.accessed;

    assign table_base      = selector_ti ? ldtr_base : latched_gdtr_base;
    wire logic [15: 0] table_limit = selector_ti ? ldtr_limit[15: 0] : latched_gdtr_limit;


    assign assembled_descriptor_next = {
        desc_lo_r[31: 16],
        desc_lo_r[15: 0],
        desc_hi_next[31: 24],
        desc_hi_next[23: 16],
        desc_hi_next[15: 8],
        desc_hi_next[ 7: 0]
    };

    assign is_target_cs   = (latched_target_seg_index == `sreg_index_CS);
    assign is_target_ss   = (latched_target_seg_index == `sreg_index_SS);


    wire segment_descriptor_pkg::segment_descriptor_t u_segment_descriptor_decode_fields =
        segment_descriptor_pkg::decode_segment_descriptor(assembled_descriptor_next);
    assign dec_base = u_segment_descriptor_decode_fields.base;
    assign dec_limit = u_segment_descriptor_decode_fields.limit;
    assign dec_present = u_segment_descriptor_decode_fields.present;
    assign dec_dpl = u_segment_descriptor_decode_fields.privilege_level;
    assign dec_unused[11] = u_segment_descriptor_decode_fields.available_field;
    assign dec_segment_type = u_segment_descriptor_decode_fields.segment_type;
    assign dec_unused[12] = u_segment_descriptor_decode_fields.granularity;
    assign dec_unused[13] = u_segment_descriptor_decode_fields.default_operation_size;
    assign dec_executable = u_segment_descriptor_decode_fields.executable;
    assign dec_unused[14] = u_segment_descriptor_decode_fields.direction_conforming;
    assign dec_writable = u_segment_descriptor_decode_fields.writable_readable;
    assign dec_conforming = u_segment_descriptor_decode_fields.direction_conforming;
    assign dec_readable = u_segment_descriptor_decode_fields.writable_readable;
    assign dec_unused[15] = u_segment_descriptor_decode_fields.accessed;

    // Functional block: Check selector bounds and privilege for a segment load, reporting SS or GP faults.
    function automatic void check_selector_faults(
        input  logic [15: 0] sel,
        input  logic [2: 0]  target,
        input  logic [1: 0]  op,
        input  logic [31: 0] tbl_base_in,
        input  logic [15: 0] tbl_limit_in,
        output logic         ss_fault,
        output logic         gp_fault
    );
        logic [12: 0] idx;
        logic         sel_null;
        logic         out_of_bounds;
        logic         target_is_cs;
        begin
            ss_fault = 1'b0;
            gp_fault = 1'b0;
            if (real_mode_active) begin
                return;
            end
            idx           = sel[15: 3];
            sel_null      = (sel[15: 3] == 13'b0);
            out_of_bounds = ({idx, 3'b0} > tbl_limit_in);
            target_is_cs  = (target == `sreg_index_CS);
            if ((op == LP_OP_MOV_SEG) && target_is_cs) begin
                gp_fault = 1'b1;
            end else if ((target == `sreg_index_SS) && sel_null) begin
                ss_fault = 1'b1;
            end else if (((op != LP_OP_MOV_SEG) || target_is_cs) && sel_null &&
                         ((op == LP_OP_FAR_JMP) || (op == LP_OP_FAR_CALL) || (op == LP_OP_FAR_RET) ||
                          target_is_cs)) begin
                gp_fault = 1'b1;
            end else if (out_of_bounds) begin
                if (target == `sreg_index_SS) begin
                    ss_fault = 1'b1;
                end else begin
                    gp_fault = 1'b1;
                end
            end
        end
    endfunction
    // Real-mode segment loads must fill the hidden descriptor cache so a later
    // PE=1 transition keeps selector<<4 base / 64K limit until a far reload.
    function automatic logic [63: 0] real_mode_descriptor(
        input  logic [15: 0] sel,
        input  logic         is_code
    );
        logic [31: 0] base_v;
        logic [ 7: 0] access_v;
        begin
            base_v               = {12'h0, sel, 4'h0};
            access_v             = is_code ? 8'h9B : 8'h93;
            real_mode_descriptor = {
                base_v[15: 0],
                16'hFFFF,
                base_v[31: 24],
                8'h00,
                access_v,
                base_v[23: 16]
            };
        end
    endfunction

    logic [31: 0] entry_tbl_base;
    logic [15: 0] entry_tbl_limit;
    logic [31: 0] entry_ldtr_base;
    logic [19: 0] entry_ldtr_limit;
    logic [ 1: 0] entry_ldtr_unused_dpl;
    logic [10: 0] entry_dec_unused;

    wire segment_descriptor_pkg::segment_descriptor_t u_entry_ldtr_decode_fields =
        segment_descriptor_pkg::decode_segment_descriptor(i_ldtr_descriptor);
    assign entry_ldtr_base = u_entry_ldtr_decode_fields.base;
    assign entry_ldtr_limit = u_entry_ldtr_decode_fields.limit;
    assign entry_dec_unused[0] = u_entry_ldtr_decode_fields.present;
    assign entry_ldtr_unused_dpl = u_entry_ldtr_decode_fields.privilege_level;
    assign entry_dec_unused[1] = u_entry_ldtr_decode_fields.available_field;
    assign entry_dec_unused[2] = u_entry_ldtr_decode_fields.segment_type;
    assign entry_dec_unused[3] = u_entry_ldtr_decode_fields.granularity;
    assign entry_dec_unused[4] = u_entry_ldtr_decode_fields.default_operation_size;
    assign entry_dec_unused[5] = u_entry_ldtr_decode_fields.executable;
    assign entry_dec_unused[6] = u_entry_ldtr_decode_fields.direction_conforming;
    assign entry_dec_unused[7] = u_entry_ldtr_decode_fields.writable_readable;
    assign entry_dec_unused[8] = u_entry_ldtr_decode_fields.direction_conforming;
    assign entry_dec_unused[9] = u_entry_ldtr_decode_fields.writable_readable;
    assign entry_dec_unused[10] = u_entry_ldtr_decode_fields.accessed;

    always_comb begin
        entry_selector = (i_op_type == LP_OP_MOV_SEG) ? i_selector : i_far_selector;
        entry_target   = ((i_op_type == LP_OP_FAR_JMP) || (i_op_type == LP_OP_FAR_CALL) ||
                            (i_op_type == LP_OP_FAR_RET)) ? `sreg_index_CS : i_target_seg_index;
        // Use current (not latched) GDTR/LDTR so the rise-edge check sees this request
        entry_tbl_base  = entry_selector[2] ? entry_ldtr_base : i_gdtr_base;
        entry_tbl_limit = entry_selector[2] ? entry_ldtr_limit[15: 0] : i_gdtr_limit;
        check_selector_faults(entry_selector, entry_target, i_op_type,
                              entry_tbl_base, entry_tbl_limit,
                              entry_selector_fault_ss, entry_selector_fault_gp);
    end

    // Functional block: Validate the decoded descriptor against the requested segment operation and report NP/SS/GP faults.
    always_comb begin
        descriptor_fault_np = 1'b0;
        descriptor_fault_ss = 1'b0;
        descriptor_fault_gp = 1'b0;
        descriptor_valid    = 1'b0;
        if (real_mode_active) begin
            descriptor_valid = 1'b1;
        end else if (~dec_present) begin
            descriptor_fault_np = 1'b1;
        end else if (~dec_segment_type) begin
            descriptor_fault_gp = 1'b1;
        end else if (load_cs) begin
            if (~dec_executable) begin
                descriptor_fault_gp = 1'b1;
            end else if (~dec_conforming && (dec_dpl > latched_cpl)) begin
                descriptor_fault_gp = 1'b1;
            end
        end else if (is_target_ss) begin
            if (dec_executable || ~dec_writable) begin
                descriptor_fault_ss = 1'b1;
            end else if ((latched_cpl != dec_dpl) || (selector_rpl != latched_cpl)) begin
                descriptor_fault_ss = 1'b1;
            end
        end else begin
            if (dec_executable) begin
                if (~dec_readable) begin
                    descriptor_fault_gp = 1'b1;
                end
            end else if (effective_privilege > dec_dpl) begin
                descriptor_fault_gp = 1'b1;
            end
        end
        if (~(descriptor_fault_np | descriptor_fault_ss | descriptor_fault_gp)) begin
            descriptor_valid = 1'b1;
        end
    end

    // Functional block: Drive bus requests to read descriptor halves and far-return offsets according to the FSM seg_load_state.
    always_comb begin
        o_bus_write_enable = 1'b0;
        o_bus_data_write   = 32'h0;
        o_bus_valid        = 1'b0;
        o_bus_address      = 32'h0;
        unique case (seg_load_state)
            STATE_READ_DESC_LO: begin
                o_bus_valid   = 1'b1;
                o_bus_address = descriptor_addr;
            end
            STATE_READ_DESC_HI: begin
                o_bus_valid   = 1'b1;
                o_bus_address = descriptor_addr + 32'd4;
            end
            STATE_READ_RET_LO: begin
                o_bus_valid   = 1'b1;
                o_bus_address = latched_far_offset;
            end
            STATE_READ_RET_HI: begin
                o_bus_valid   = 1'b1;
                o_bus_address = latched_far_offset + 32'd4;
            end
            default: begin
                o_bus_valid   = 1'b0;
                o_bus_address = 32'h0;
            end
        endcase
    end

    assign o_seg_write_enable     = seg_write_enable_r;
    assign o_seg_write_index      = seg_write_index_r;
    assign o_seg_write_selector   = seg_write_selector_r;
    assign o_seg_write_descriptor = seg_write_descriptor_r;
    assign o_ip_write_enable      = ip_write_enable_r;
    assign o_ip_write_data        = ip_write_data_r;
    assign o_segment_not_present  = fault_np_r;
    assign o_stack_segment_fault  = fault_ss_r;
    assign o_segment_fault        = fault_gp_r;

    // Functional block: Segment-load FSM: fetch descriptors and far pointers, validate access rights, and latch faults.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            seg_load_state                    <= STATE_IDLE;
            o_ready                  <= 1'b0;
            latched_op_type          <= LP_OP_MOV_SEG;
            latched_cpl              <= 2'b00;
            latched_selector         <= 16'h0;
            latched_target_seg_index <= 3'b0;
            latched_gdtr_base        <= 32'h0;
            latched_gdtr_limit       <= 16'h0;
            latched_ldtr_descriptor  <= 64'h0;
            latched_far_offset       <= 32'h0;
            desc_lo_r                <= 32'h0;
            desc_hi_r                <= 32'h0;
            ret_offset_r             <= 32'h0;
            fault_np_r               <= 1'b0;
            fault_ss_r               <= 1'b0;
            fault_gp_r               <= 1'b0;
            seg_write_enable_r       <= 1'b0;
            seg_write_index_r        <= 3'b0;
            seg_write_selector_r     <= 16'h0;
            seg_write_descriptor_r   <= 64'h0;
            ip_write_enable_r        <= 1'b0;
            ip_write_data_r          <= 32'h0;
        end else begin
            o_ready <= 1'b0;
            unique case (seg_load_state)
                STATE_IDLE: begin
                    // One-cycle completion strobes: drop after DONE→ready handshake
                    seg_write_enable_r <= 1'b0;
                    ip_write_enable_r  <= 1'b0;
                    fault_np_r         <= 1'b0;
                    fault_ss_r         <= 1'b0;
                    fault_gp_r         <= 1'b0;
                    if (i_valid_rise) begin
                        // Drop previous completion strobes when a new request starts
                        seg_write_enable_r       <= 1'b0;
                        ip_write_enable_r        <= 1'b0;
                        fault_np_r               <= 1'b0;
                        fault_ss_r               <= 1'b0;
                        fault_gp_r               <= 1'b0;
                        latched_op_type          <= i_op_type;
                        latched_cpl              <= i_cpl;
                        latched_target_seg_index <= i_target_seg_index;
                        latched_gdtr_base        <= i_gdtr_base;
                        latched_gdtr_limit       <= i_gdtr_limit;
                        latched_ldtr_descriptor  <= i_ldtr_descriptor;
                        latched_far_offset       <= i_far_offset;
                        if (i_op_type == LP_OP_FAR_RET) begin
                            latched_selector         <= i_far_selector;
                            latched_target_seg_index <= `sreg_index_CS;
                            seg_load_state                    <= STATE_READ_RET_LO;
                        end else if ((i_op_type == LP_OP_FAR_JMP) || (i_op_type == LP_OP_FAR_CALL)) begin
                            latched_selector         <= i_far_selector;
                            latched_target_seg_index <= `sreg_index_CS;
                            if (entry_selector_fault_gp || entry_selector_fault_ss) begin
                                fault_gp_r <= entry_selector_fault_gp;
                                fault_ss_r <= entry_selector_fault_ss;
                                seg_load_state      <= STATE_DONE;
                            end else if (real_mode_active) begin
                                seg_write_selector_r   <= i_far_selector;
                                seg_write_descriptor_r <= real_mode_descriptor(i_far_selector, 1'b1);
                                seg_write_index_r      <= `sreg_index_CS;
                                seg_write_enable_r     <= 1'b1;
                                ip_write_data_r        <= i_far_offset;
                                ip_write_enable_r      <= 1'b1;
                                seg_load_state                  <= STATE_DONE;
                            end else begin
                                seg_load_state <= STATE_READ_DESC_LO;
                            end
                        end else begin
                            latched_selector         <= i_selector;
                            latched_target_seg_index <= i_target_seg_index;
                            if (entry_selector_fault_gp || entry_selector_fault_ss) begin
                                fault_gp_r <= entry_selector_fault_gp;
                                fault_ss_r <= entry_selector_fault_ss;
                                seg_load_state      <= STATE_DONE;
                            end else if (real_mode_active) begin
                                seg_write_selector_r   <= i_selector;
                                seg_write_descriptor_r <= real_mode_descriptor(
                                    i_selector, (i_target_seg_index == `sreg_index_CS));
                                seg_write_index_r  <= i_target_seg_index;
                                seg_write_enable_r <= 1'b1;
                                seg_load_state              <= STATE_DONE;
                            end else if ((i_selector[15: 3] == 13'b0) && (i_target_seg_index != `sreg_index_SS)) begin
                                seg_write_selector_r   <= 16'h0;
                                seg_write_descriptor_r <= 64'h0;
                                seg_write_index_r      <= i_target_seg_index;
                                seg_write_enable_r     <= 1'b1;
                                seg_load_state                  <= STATE_DONE;
                            end else begin
                                seg_load_state <= STATE_READ_DESC_LO;
                            end
                        end
                    end
                end
                STATE_READ_DESC_LO: begin
                    if (i_bus_ready) begin
                        desc_lo_r <= i_bus_data_read;
                        seg_load_state     <= STATE_READ_DESC_HI;
                    end
                end
                STATE_READ_DESC_HI: begin
                    if (i_bus_ready) begin
                        desc_hi_r <= i_bus_data_read;
                        if (descriptor_valid) begin
                            seg_write_selector_r   <= latched_selector;
                            seg_write_descriptor_r <= assembled_descriptor_next;
                            seg_write_index_r      <= latched_target_seg_index;
                            seg_write_enable_r     <= 1'b1;
                            if (is_far_control) begin
                                ip_write_data_r   <= latched_far_offset;
                                ip_write_enable_r <= 1'b1;
                            end
                        end else begin
                            fault_np_r <= descriptor_fault_np;
                            fault_ss_r <= descriptor_fault_ss;
                            fault_gp_r <= descriptor_fault_gp;
                        end
                        seg_load_state <= STATE_DONE;
                    end
                end
                STATE_READ_RET_LO: begin
                    if (i_bus_ready) begin
                        ret_offset_r <= i_bus_data_read;
                        seg_load_state        <= STATE_READ_RET_HI;
                    end
                end
                STATE_READ_RET_HI: begin
                    if (i_bus_ready) begin
                        logic ret_ss_fault;
                        logic ret_gp_fault;
                        logic [31: 0] ret_tbl_base;
                        logic [15: 0] ret_tbl_limit;
                        latched_selector         <= i_bus_data_read[15: 0];
                        latched_target_seg_index <= `sreg_index_CS;
                        latched_far_offset       <= ret_offset_r;
                        ret_tbl_base             = i_bus_data_read[2] ? ldtr_base : latched_gdtr_base;
                        ret_tbl_limit            = i_bus_data_read[2] ? ldtr_limit[15: 0] : latched_gdtr_limit;
                        check_selector_faults(i_bus_data_read[15: 0], `sreg_index_CS, LP_OP_FAR_RET,
                                              ret_tbl_base, ret_tbl_limit,
                                              ret_ss_fault, ret_gp_fault);
                        if (ret_gp_fault || ret_ss_fault) begin
                            fault_gp_r <= ret_gp_fault;
                            fault_ss_r <= ret_ss_fault;
                            seg_load_state      <= STATE_DONE;
                        end else if (real_mode_active) begin
                            seg_write_selector_r   <= i_bus_data_read[15: 0];
                            seg_write_descriptor_r <= real_mode_descriptor(i_bus_data_read[15: 0], 1'b1);
                            seg_write_index_r      <= `sreg_index_CS;
                            seg_write_enable_r     <= 1'b1;
                            ip_write_data_r        <= ret_offset_r;
                            ip_write_enable_r      <= 1'b1;
                            seg_load_state                  <= STATE_DONE;
                        end else begin
                            seg_load_state <= STATE_READ_DESC_LO;
                        end
                    end
                end
                STATE_DONE: begin
                    o_ready <= 1'b1;
                    seg_load_state   <= STATE_IDLE;
                end
                default: seg_load_state <= STATE_IDLE;
            endcase
        end
    end

endmodule
