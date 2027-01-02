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
//  File       : eiu_interrupt_delivery_unit.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Interrupt and exception delivery state machine that fetches gate
//  descriptors from the IDT/IVT and updates CS:EIP and flags.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_start, i_is_iret, i_is_external, i_vector,
//  i_has_error_code, i_error_code, i_saved_eip, among others.
//
//  The output interface includes o_busy, o_inta_req, o_done, o_flush_pipeline,
//  o_clear_if, o_new_eip_valid, o_new_eip, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates state, vector_r, has_error_r, error_code_r, saved_eip_r,
//  saved_cs_r, saved_eflags_r, esp_r, ss_base_r, pm_r, among others.
//
//  Selection logic uses case decoding on state.
//
//  Continuous assignments include o_mem_valid = mem_issue_r; o_busy =
//  state_active; o_flush_pipeline = state_active; o_inta_req = (state ==
//  S_INTA); gate_addr_c = pm_r ? (i_idtr_base + {21'd0, vector_r, 3'b000}) :
//  ({22'd0, vector_r, 2'b00}).
//
//  Helper functions used by the module include f_idt_limit_fault.
//
//  Check whether a vector's IDT gate lies beyond the programmed IDT limit.
//
//  Interrupt delivery FSM: read the IDT gate, push the saved frame, and
//  redirect to the handler or unwind on IRET.
//
//  Clocked updates include state <= S_IDLE; vector_r <= i_vector; has_error_r
//  <= i_has_error_code; error_code_r <= i_error_code; saved_eip_r <=
//  i_saved_eip; saved_cs_r <= i_saved_cs_selector.
//
//  Interrupt delivery FSM: read the IDT gate, push the saved frame, and
//  redirect to the handler or unwind on IRET.
// ============================================================================

`include "openx86_defs.h.sv"

module eiu_interrupt_delivery_unit (
    input  logic         i_start, // Start
    input  logic         i_is_iret, // Indicates whether iret
    input  logic         i_is_external, // Indicates whether external
    input  logic [7: 0]  i_vector, // Vector
    input  logic         i_has_error_code, // Has error code
    input  logic [31: 0] i_error_code, // Error code
    input  logic [31: 0] i_saved_eip, // Saved instruction pointer
    input  logic [15: 0] i_saved_cs_selector, // Saved chip select selector
    input  logic [31: 0] i_saved_eflags, // Saved eflags
    input  logic [31: 0] i_saved_esp, // Saved esp
    input  logic [31: 0] i_idtr_base, // IDTR base
    input  logic [15: 0] i_idtr_limit, // IDTR limit
    input  logic         i_protected_mode, // Protected mode
    input  logic [31: 0] i_ss_base, // Ss base
    input  logic         i_inta_vector_valid, // Indicates a valid inta vector transfer
    input  logic [7: 0]  i_inta_vector, // Inta vector
    input  logic [1: 0]  i_cpl, // Current privilege level
    input  logic [1: 0]  i_gate_dpl, // Gate descriptor privilege level
    input  logic         i_need_stack_switch, // Need stack switch
    input  logic [15: 0] i_new_ss, // New ss
    input  logic [31: 0] i_new_esp, // New esp
    input  logic [15: 0] i_current_ss, // Current ss
    output logic         o_busy, // Indicates the module is busy
    output logic         o_inta_req, // Inta request
    output logic         o_done, // Done
    output logic         o_flush_pipeline, // Flush pipeline
    output logic         o_clear_if, // Clear if
    output logic         o_new_eip_valid, // Indicates a valid new instruction pointer transfer
    output logic [31: 0] o_new_eip, // New instruction pointer
    output logic         o_new_cs_valid, // Indicates a valid new chip select transfer
    output logic [15: 0] o_new_cs_selector, // New chip select selector
    output logic         o_esp_write_enable, // Enables esp write
    output logic [31: 0] o_esp_write_data, // Esp write data
    output logic         o_eflags_write_enable, // Enables eflags write
    output logic [31: 0] o_eflags_write_data, // Eflags write data
    output logic         o_mem_valid, // Indicates a valid memory transfer
    input  logic         i_mem_ready, // Indicates readiness for memory
    output logic         o_mem_write_enable, // Enables memory write
    output logic [1: 0]  o_mem_size, // Memory size
    output logic [31: 0] o_mem_address, // Memory address
    output logic [31: 0] o_mem_write_data, // Memory write data
    input  logic [31: 0] i_mem_rdata, // Memory read data
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    typedef enum logic [ 3: 0] {
        S_IDLE,
        S_INTA,
        S_RD_GATE_LO,
        S_RD_GATE_HI,
        S_PUSH_OLD_SS,
        S_PUSH_OLD_ESP,
        S_PUSH_EFLAGS,
        S_PUSH_CS,
        S_PUSH_EIP,
        S_PUSH_ERR,
        S_COMMIT,
        S_IRET_POP_EIP,
        S_IRET_POP_CS,
        S_IRET_POP_EFLAGS,
        S_IRET_COMMIT
    } idu_state_t;

    idu_state_t state;

    logic [ 7: 0] vector_r;
    logic         has_error_r;
    logic [31: 0] error_code_r;
    logic [31: 0] saved_eip_r;
    logic [15: 0] saved_cs_r;
    logic [31: 0] saved_eflags_r;
    logic [31: 0] saved_esp_r;
    logic [31: 0] esp_r;
    logic [31: 0] ss_base_r;
    logic         pm_r;
    logic [31: 0] gate_lo_r;
    logic [31: 0] gate_hi_r;
    logic [31: 0] iret_eip_r;
    logic [15: 0] iret_cs_r;
    logic [31: 0] iret_eflags_r;
    logic         idt_fault_r;
    logic         need_stack_switch_r;
    logic [15: 0] old_ss_r;
    logic [31: 0] old_esp_r;
    logic [ 1: 0] cpl_r;
    logic [ 1: 0] gate_dpl_r;
    logic [15: 0] new_ss_r;

    wire logic [ 7: 0] gate_access = gate_hi_r[15: 8];
    wire logic [ 3: 0] gate_type = gate_access[ 3: 0];
    wire logic [31: 0] gate_offset = pm_r ?
                           {gate_hi_r[31: 16], gate_lo_r[15: 0]} :
                           {16'h0, gate_lo_r[15: 0]};
    wire logic [15: 0] gate_selector = gate_lo_r[31: 16];
    wire logic         clear_if = pm_r ?
                           ((gate_type == 4'hE) | (gate_type == 4'h6)) :
                           1'b1;
    wire logic [31: 0] stack_delta = pm_r ? 32'd4 : 32'd2;
    wire logic [31: 0] stack_lin = pm_r ? esp_r : (ss_base_r + {16'h0, esp_r[15: 0]});
    wire logic [ 1: 0] stack_size = pm_r ? 2'b10 : 2'b01;
    wire logic [31: 0] push_wdata_flags = pm_r ? saved_eflags_r : {16'h0, saved_eflags_r[15: 0]};
    wire logic [31: 0] push_wdata_cs = {16'h0, saved_cs_r};
    wire logic [31: 0] push_wdata_ip = pm_r ? saved_eip_r : {16'h0, saved_eip_r[15: 0]};
    wire logic [31: 0] gate_addr_c = pm_r ?
                         (i_idtr_base + {21'd0, vector_r, 3'b000}) :
                         ({22'd0, vector_r, 2'b00});
    wire logic [31: 0] stack_lane_rdata = (pm_r || stack_lin[ 1: 0] == 2'b11) ? i_mem_rdata :
                                                                                i_mem_rdata >> {stack_lin[ 1: 0], 3'b000};
    logic         mem_issue_r;
    wire logic         mem_issue_done = mem_issue_r & i_mem_ready;
    wire logic         state_active = (state != S_IDLE);

    // Functional block: Check whether a vector's IDT gate lies beyond the programmed IDT limit.
    function automatic logic f_idt_limit_fault (
        input  logic [7: 0]  vec,
        input  logic         protected_mode,
        input  logic [15: 0] limit
    );
        if (protected_mode)
            return (({21'd0, vec, 3'b000} + 32'd7) > {16'd0, limit});
        // Real mode: the IVT occupies 0x000-0x3FF with a fixed limit of 0x3FF; IDTR is not read
        return (({22'd0, vec, 2'b00} + 32'd3) > 16'h03FF);
    endfunction

    // Real mode: IVT entry = vector*4 (real-mode interrupts always use 0:vector*4,
    // independent of IDTR so a leftover protected-mode LIDT from the BIOS cannot affect real-mode delivery);
    // Protected: IDT gate = base + vector*8
    // Real mode: linear = SS.base + SP; PM: ESP is already a flat linear address
    // Cache responses for cross-dword accesses already place the operand in the low bits.
    // Release the completed request before issuing the next stack or gate access.
    assign o_mem_valid      = mem_issue_r;
    assign o_busy           = state_active;
    assign o_flush_pipeline = state_active;
    assign o_inta_req       = (state == S_INTA);

    // Functional block: Interrupt delivery FSM: read the IDT gate, push the saved frame, and redirect to the handler or unwind on IRET.
    always_ff @(posedge clk or negedge rst_n) begin : ff_idu_fsm
        if (~rst_n) begin
            state                 <= S_IDLE;
            vector_r              <= 8'h0;
            has_error_r           <= 1'b0;
            error_code_r          <= 32'h0;
            saved_eip_r           <= 32'h0;
            saved_cs_r            <= 16'h0;
            saved_eflags_r        <= 32'h0;
            esp_r                 <= 32'h0;
            ss_base_r             <= 32'h0;
            pm_r                  <= 1'b0;
            gate_lo_r             <= 32'h0;
            gate_hi_r             <= 32'h0;
            iret_eip_r            <= 32'h0;
            iret_cs_r             <= 16'h0;
            iret_eflags_r         <= 32'h0;
            idt_fault_r           <= 1'b0;
            need_stack_switch_r   <= 1'b0;
            old_ss_r              <= 16'h0;
            old_esp_r             <= 32'h0;
            saved_esp_r           <= 32'h0;
            cpl_r                 <= 2'b00;
            gate_dpl_r            <= 2'b00;
            new_ss_r              <= 16'h0;
            o_done                <= 1'b0;
            o_clear_if            <= 1'b0;
            o_new_eip_valid       <= 1'b0;
            o_new_eip             <= 32'h0;
            o_new_cs_valid        <= 1'b0;
            o_new_cs_selector     <= 16'h0;
            o_esp_write_enable    <= 1'b0;
            o_esp_write_data      <= 32'h0;
            o_eflags_write_enable <= 1'b0;
            o_eflags_write_data   <= 32'h0;
            o_mem_write_enable    <= 1'b0;
            o_mem_size            <= 2'b10;
            o_mem_address         <= 32'h0;
            o_mem_write_data      <= 32'h0;
            mem_issue_r           <= 1'b0;
        end else begin
            o_done                <= 1'b0;
            o_clear_if            <= 1'b0;
            o_new_eip_valid       <= 1'b0;
            o_new_cs_valid        <= 1'b0;
            o_esp_write_enable    <= 1'b0;
            o_eflags_write_enable <= 1'b0;
            o_mem_size            <= 2'b10;

            unique case (state)
                S_IDLE: begin
                    mem_issue_r <= 1'b0;
                    if (i_start) begin
                        vector_r            <= i_vector;
                        has_error_r         <= i_has_error_code;
                        error_code_r        <= i_error_code;
                        saved_eip_r         <= i_saved_eip;
                        saved_cs_r          <= i_saved_cs_selector;
                        saved_eflags_r      <= i_saved_eflags;
                        saved_esp_r         <= i_saved_esp;
                        ss_base_r           <= i_ss_base;
                        pm_r                <= i_protected_mode;
                        need_stack_switch_r <= i_need_stack_switch & i_protected_mode;
                        old_esp_r           <= i_saved_esp;
                        old_ss_r            <= i_current_ss;
                        cpl_r               <= i_cpl;
                        gate_dpl_r          <= i_gate_dpl;
                        new_ss_r            <= i_new_ss;
                        if (i_need_stack_switch & i_protected_mode) begin
                            esp_r <= i_new_esp;
                        end else begin
                            esp_r <= i_saved_esp;
                        end
                        idt_fault_r <= 1'b0;
                        if (i_is_iret) begin
                            state <= S_IRET_POP_EIP;
                        end else if (i_is_external) begin
                            state <= S_INTA;
                        end else if (f_idt_limit_fault(i_vector, i_protected_mode, i_idtr_limit)) begin
                            idt_fault_r <= 1'b1;
                            state       <= S_COMMIT;
                        end else begin
                            state <= S_RD_GATE_LO;
                        end
                    end
                end
                S_INTA: begin
                    if (i_inta_vector_valid) begin
                        vector_r <= i_inta_vector;
                        if (f_idt_limit_fault(i_inta_vector, pm_r, i_idtr_limit)) begin
                            idt_fault_r <= 1'b1;
                            state       <= S_COMMIT;
                        end else begin
                            state <= S_RD_GATE_LO;
                        end
                    end
                end
                S_RD_GATE_LO: begin
                    o_mem_write_enable <= 1'b0;
                    o_mem_size         <= 2'b10;
                    o_mem_address      <= gate_addr_c;
                    if (mem_issue_done) begin
                        gate_lo_r   <= i_mem_rdata;
                        mem_issue_r <= 1'b0;
                        if (~pm_r) begin
                            gate_hi_r <= 32'h0;
                            esp_r     <= esp_r - stack_delta;
                            state     <= S_PUSH_EFLAGS;
                        end else begin
                            state <= S_RD_GATE_HI;
                        end
                    end else begin
                        mem_issue_r <= 1'b1;
                    end
                end
                S_RD_GATE_HI: begin
                    o_mem_write_enable <= 1'b0;
                    o_mem_size         <= 2'b10;
                    o_mem_address      <= gate_addr_c + 32'd4;
                    if (mem_issue_done) begin
                        gate_hi_r   <= i_mem_rdata;
                        mem_issue_r <= 1'b0;
                        if (need_stack_switch_r) begin
                            esp_r <= esp_r - stack_delta;
                            state <= S_PUSH_OLD_SS;
                        end else begin
                            esp_r <= esp_r - stack_delta;
                            state <= S_PUSH_EFLAGS;
                        end
                    end else begin
                        mem_issue_r <= 1'b1;
                    end
                end
                S_PUSH_OLD_SS: begin
                    o_mem_write_enable <= 1'b1;
                    o_mem_size         <= stack_size;
                    o_mem_address      <= stack_lin;
                    o_mem_write_data   <= {16'h0, old_ss_r};
                    if (mem_issue_done) begin
                        esp_r       <= esp_r - stack_delta;
                        state       <= S_PUSH_OLD_ESP;
                        mem_issue_r <= 1'b0;
                    end else begin
                        mem_issue_r <= 1'b1;
                    end
                end
                S_PUSH_OLD_ESP: begin
                    o_mem_write_enable <= 1'b1;
                    o_mem_size         <= stack_size;
                    o_mem_address      <= stack_lin;
                    o_mem_write_data   <= old_esp_r;
                    if (mem_issue_done) begin
                        esp_r       <= esp_r - stack_delta;
                        state       <= S_PUSH_EFLAGS;
                        mem_issue_r <= 1'b0;
                    end else begin
                        mem_issue_r <= 1'b1;
                    end
                end
                S_PUSH_EFLAGS: begin
                    o_mem_write_enable <= 1'b1;
                    o_mem_size         <= stack_size;
                    o_mem_address      <= stack_lin;
                    o_mem_write_data   <= push_wdata_flags;
                    if (mem_issue_done) begin
                        esp_r       <= esp_r - stack_delta;
                        state       <= S_PUSH_CS;
                        mem_issue_r <= 1'b0;
                    end else begin
                        mem_issue_r <= 1'b1;
                    end
                end
                S_PUSH_CS: begin
                    o_mem_write_enable <= 1'b1;
                    o_mem_size         <= stack_size;
                    o_mem_address      <= stack_lin;
                    o_mem_write_data   <= push_wdata_cs;
                    if (mem_issue_done) begin
                        esp_r       <= esp_r - stack_delta;
                        state       <= S_PUSH_EIP;
                        mem_issue_r <= 1'b0;
                    end else begin
                        mem_issue_r <= 1'b1;
                    end
                end
                S_PUSH_EIP: begin
                    o_mem_write_enable <= 1'b1;
                    o_mem_size         <= stack_size;
                    o_mem_address      <= stack_lin;
                    o_mem_write_data   <= push_wdata_ip;
                    if (mem_issue_done) begin
                        mem_issue_r <= 1'b0;
                        if (has_error_r & pm_r) begin
                            esp_r <= esp_r - stack_delta;
                            state <= S_PUSH_ERR;
                        end else begin
                            state <= S_COMMIT;
                        end
                    end else begin
                        mem_issue_r <= 1'b1;
                    end
                end
                S_PUSH_ERR: begin
                    o_mem_write_enable <= 1'b1;
                    o_mem_size         <= 2'b10;
                    o_mem_address      <= stack_lin;
                    o_mem_write_data   <= error_code_r;
                    if (mem_issue_done) begin
                        state       <= S_COMMIT;
                        mem_issue_r <= 1'b0;
                    end else begin
                        mem_issue_r <= 1'b1;
                    end
                end
                S_COMMIT: begin
                    mem_issue_r        <= 1'b0;
                    o_esp_write_enable <= ~idt_fault_r;
                    o_esp_write_data   <= esp_r;
                    o_new_eip_valid    <= 1'b1;
                    o_new_cs_valid     <= ~idt_fault_r;
                    o_clear_if         <= clear_if & ~idt_fault_r;
                    if (idt_fault_r) begin
                        o_new_eip         <= 32'hFFFF_FFF0;
                        o_new_cs_selector <= 16'h0;
                    end else begin
                        o_new_eip         <= gate_offset;
                        o_new_cs_selector <= gate_selector;
                    end
                    o_done <= 1'b1;
                    state  <= S_IDLE;
                end
                S_IRET_POP_EIP: begin
                    o_mem_write_enable <= 1'b0;
                    o_mem_size         <= stack_size;
                    o_mem_address      <= stack_lin;
                    if (mem_issue_done) begin
                        iret_eip_r  <= pm_r ? i_mem_rdata : {16'h0, stack_lane_rdata[15: 0]};
                        esp_r       <= esp_r + stack_delta;
                        state       <= S_IRET_POP_CS;
                        mem_issue_r <= 1'b0;
                    end else begin
                        mem_issue_r <= 1'b1;
                    end
                end
                S_IRET_POP_CS: begin
                    o_mem_write_enable <= 1'b0;
                    o_mem_size         <= stack_size;
                    o_mem_address      <= stack_lin;
                    if (mem_issue_done) begin
                        iret_cs_r   <= stack_lane_rdata[15: 0];
                        esp_r       <= esp_r + stack_delta;
                        state       <= S_IRET_POP_EFLAGS;
                        mem_issue_r <= 1'b0;
                    end else begin
                        mem_issue_r <= 1'b1;
                    end
                end
                S_IRET_POP_EFLAGS: begin
                    o_mem_write_enable <= 1'b0;
                    o_mem_size         <= stack_size;
                    o_mem_address      <= stack_lin;
                    if (mem_issue_done) begin
                        iret_eflags_r <= pm_r ? i_mem_rdata :
                                                {16'h0, stack_lane_rdata[15: 0]};
                        esp_r       <= esp_r + stack_delta;
                        state       <= S_IRET_COMMIT;
                        mem_issue_r <= 1'b0;
                    end else begin
                        mem_issue_r <= 1'b1;
                    end
                end
                S_IRET_COMMIT: begin
                    mem_issue_r           <= 1'b0;
                    o_new_eip_valid       <= 1'b1;
                    o_new_eip             <= iret_eip_r;
                    o_new_cs_valid        <= 1'b1;
                    o_new_cs_selector     <= iret_cs_r;
                    o_eflags_write_enable <= 1'b1;
                    o_eflags_write_data   <= iret_eflags_r;
                    o_esp_write_enable    <= 1'b1;
                    o_esp_write_data      <= esp_r;
                    o_done                <= 1'b1;
                    state                 <= S_IDLE;
                end
                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
