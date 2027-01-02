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
//  File       : eiu_exception_interrupt_unit.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Exception and interrupt arbitration unit sequencing fault/trap entry,
//  optional TSS stack switch and handler dispatch.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_exception_valid, i_exception_vector,
//  i_has_error_code, i_error_code, i_external_intr, i_reload_in_flight, i_nmi,
//  among others.
//
//  The output interface includes o_flush_pipeline, o_clear_if,
//  o_new_eip_valid, o_new_eip, o_new_cs_valid, o_new_cs_selector,
//  o_esp_write_enable, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates state, request_latched_r, latched_is_iret,
//  latched_is_external, latched_vector, latched_has_ec, latched_error_code,
//  latched_need_switch, latched_new_ss, latched_new_esp, among others.
//
//  Selection logic uses case decoding on state.
//
//  Continuous assignments include o_idu_busy = state_active | idu_busy |
//  tss_busy; o_mem_valid = state_is_tss ? tss_bus_valid : idu_mem_valid;
//  o_mem_write_enable = state_is_tss ? tss_bus_we : idu_mem_we; o_mem_size =
//  state_is_tss ? 2'b10 : idu_mem_size; o_mem_address = state_is_tss ?
//  tss_bus_addr : idu_mem_addr.
//
//  Arbitrate pending exception, external interrupt, and software interrupt
//  sources into one delivery request.
//
//  Exception/interrupt FSM: latch the winning vector, gate delivery, and save
//  state for the handler.
//
//  Clocked updates include state <= EIU_IDLE; latched_is_iret <= pending_iret;
//  latched_is_external <= pending_external; latched_vector <= pending_vector;
//  latched_has_ec <= pending_has_ec; latched_error_code <= pending_error_code.
//
//  The module instantiates tss_privilege_stack (u_tss_stack) and
//  eiu_interrupt_delivery_unit (u_idu).
//
//  Arbitrate pending exception, external interrupt, and software interrupt
//  sources into one delivery request.
//
//  Exception/interrupt FSM: latch the winning vector, gate delivery, and save
//  state for the handler.
//
//  Interface control equations include o_new_eip_valid = idu_new_eip_valid;
//  o_new_cs_valid = idu_new_cs_valid; o_inta_req = idu_inta_req;
//  o_error_code_valid = pending_has_ec & pending_intr.
// ============================================================================

`include "openx86_defs.h.sv"

module eiu_exception_interrupt_unit (
    input  logic         i_exception_valid, // Indicates a valid exception transfer
    input  logic [7: 0]  i_exception_vector, // Exception vector
    input  logic         i_has_error_code, // Has error code
    input  logic [31: 0] i_error_code, // Error code
    input  logic         i_external_intr, // External interrupt
    // External interrupts are not accepted during the IP reload pulse of a PM-to-RM far jump/branch: at that point i_current_eip/cs
    // hold transient values (0/0 was once latched into the interrupt frame, so IRET returned to 0:0 and ran wild). The PIC holds the IRQ level,
    // so delaying it by one cycle loses nothing.
    input  logic         i_reload_in_flight, // Reload in flight
    input  logic         i_nmi, // Nmi
    input  logic         i_if_flag, // If flag
    input  logic         i_software_int_valid, // Indicates a valid software interrupt transfer
    input  logic [7: 0]  i_software_int_vector, // Software interrupt vector
    input  logic [31: 0] i_software_int_eip, // Software interrupt instruction pointer
    input  logic         i_iret_valid, // Indicates a valid iret transfer
    input  logic [31: 0] i_idtr_base, // IDTR base
    input  logic [15: 0] i_idtr_limit, // IDTR limit
    input  logic         i_protected_mode, // Protected mode
    input  logic [31: 0] i_ss_base, // Ss base
    input  logic [31: 0] i_current_eip, // Current instruction pointer
    input  logic [31: 0] i_external_eip, // External instruction pointer
    input  logic [15: 0] i_current_cs_selector, // Current chip select selector
    input  logic [15: 0] i_current_ss_selector, // Current ss selector
    input  logic [31: 0] i_current_eflags, // Current eflags
    input  logic [31: 0] i_current_esp, // Current esp
    input  logic [1: 0]  i_cpl, // Current privilege level
    input  logic [31: 0] i_tss_base, // TSS base
    input  logic         i_inta_vector_valid, // Indicates a valid inta vector transfer
    input  logic [7: 0]  i_inta_vector, // Inta vector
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
    output logic [7: 0]  o_vector, // Vector
    output logic         o_error_code_valid, // Indicates a valid error code transfer
    output logic [31: 0] o_error_code, // Error code
    output logic         o_inta_req, // Inta request
    output logic         o_idu_busy, // Indicates idu is busy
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

    typedef enum logic [ 1: 0] {
        EIU_IDLE,
        EIU_TSS,
        EIU_IDU
    } eiu_state_t;

    eiu_state_t state;
    wire logic       state_is_tss = (state == EIU_TSS);
    wire logic       state_is_idu = (state == EIU_IDU);
    wire logic       state_active = (state != EIU_IDLE);

    wire logic         pending_intr = i_exception_valid |
                          i_nmi |
                          (i_external_intr & i_if_flag & ~i_reload_in_flight) |
                          i_software_int_valid;
    wire logic         pending_iret = i_iret_valid & ~pending_intr;
    logic         pending_external;
    logic [ 7: 0] pending_vector;
    logic         pending_has_ec;
    logic [31: 0] pending_error_code;
    wire logic         need_tss_fetch = pending_intr & ~pending_iret & i_protected_mode &
                            (i_cpl != 2'b00) & (i_tss_base != 32'h0);
    logic         request_latched_r;
    logic         latched_is_iret;
    logic         latched_is_external;
    logic [ 7: 0] latched_vector;
    logic         latched_has_ec;
    logic [31: 0] latched_error_code;
    logic         latched_need_switch;
    logic [15: 0] latched_new_ss;
    logic [31: 0] latched_new_esp;
    logic [31: 0] latched_eip;
    logic [15: 0] latched_cs;
    logic [15: 0] latched_ss;
    logic [31: 0] latched_eflags;
    logic [31: 0] latched_esp;
    logic [31: 0] latched_ss_base;

    logic         idu_busy;
    wire logic         idu_start = state_is_idu & ~idu_busy & request_latched_r;
    logic         idu_mem_valid;
    logic         idu_mem_we;
    logic [ 1: 0] idu_mem_size;
    logic [31: 0] idu_mem_addr;
    logic [31: 0] idu_mem_wdata;
    logic         idu_flush;
    logic         idu_clear_if;
    logic         idu_new_eip_valid;
    logic [31: 0] idu_new_eip;
    logic         idu_new_cs_valid;
    logic [15: 0] idu_new_cs_selector;
    logic         idu_esp_we;
    logic [31: 0] idu_esp_data;
    logic         idu_eflags_we;
    logic [31: 0] idu_eflags_data;
    logic         idu_inta_req;

    logic         tss_busy;
    logic         tss_done;
    logic [31: 0] tss_new_esp;
    logic [15: 0] tss_new_ss;
    logic         tss_bus_valid;
    logic         tss_bus_we;
    logic [31: 0] tss_bus_addr;
    logic [31: 0] tss_bus_wdata;



    // Functional block: Arbitrate pending exception, external interrupt, and software interrupt sources into one delivery request.
    wire logic cond_i_external_intr_masked = |(i_external_intr & i_if_flag & ~i_reload_in_flight);

    always_comb begin
        pending_vector     = 8'hFF;
        pending_has_ec     = 1'b0;
        pending_error_code = 32'h0;
        pending_external   = 1'b0;
        if (i_exception_valid) begin
            pending_vector     = i_exception_vector;
            pending_has_ec     = i_has_error_code;
            pending_error_code = i_error_code;
        end else if (i_nmi) begin
            pending_vector = 8'h02;
        end else if (cond_i_external_intr_masked) begin
            pending_vector   = 8'h20;
            pending_external = 1'b1;
        end else if (i_software_int_valid) begin
            pending_vector = i_software_int_vector;
        end
    end

    // Privilege change toward ring 0: fetch ESP0/SS0 from TSS when base is valid
    // (protected mode only — real-mode INT must not touch TSS)

    assign o_idu_busy = state_active | idu_busy | tss_busy;

    assign o_mem_valid        = state_is_tss ? tss_bus_valid : idu_mem_valid;
    assign o_mem_write_enable = state_is_tss ? tss_bus_we    : idu_mem_we;
    assign o_mem_size         = state_is_tss ? 2'b10         : idu_mem_size;
    assign o_mem_address      = state_is_tss ? tss_bus_addr  : idu_mem_addr;
    assign o_mem_write_data   = state_is_tss ? tss_bus_wdata : idu_mem_wdata;

    logic         tss_started_r;

    wire logic         tss_start = state_is_tss & ~tss_started_r;

    // Functional block: Exception/interrupt FSM: latch the winning vector, gate delivery, and save state for the handler.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            state               <= EIU_IDLE;
            request_latched_r   <= 1'b0;
            latched_is_iret     <= 1'b0;
            latched_is_external <= 1'b0;
            latched_vector      <= 8'h0;
            latched_has_ec      <= 1'b0;
            latched_error_code  <= 32'h0;
            latched_need_switch <= 1'b0;
            latched_new_ss      <= 16'h0;
            latched_new_esp     <= 32'h0;
            latched_eip         <= 32'h0;
            latched_cs          <= 16'h0;
            latched_ss          <= 16'h0;
            latched_eflags      <= 32'h0;
            latched_esp         <= 32'h0;
            latched_ss_base     <= 32'h0;
            tss_started_r       <= 1'b0;
        end else begin
            unique case (state)
                EIU_IDLE: begin
                    tss_started_r <= 1'b0;
                    if (pending_intr | pending_iret) begin
                        request_latched_r   <= 1'b1;
                        latched_is_iret     <= pending_iret;
                        latched_is_external <= pending_external;
                        latched_vector      <= pending_vector;
                        latched_has_ec      <= pending_has_ec;
                        latched_error_code  <= pending_error_code;
                        latched_need_switch <= 1'b0;
                        latched_new_ss      <= 16'h0;
                        latched_new_esp     <= 32'h0;
                        // Soft INT: push next EIP from EXU. Faults/NMI/IRQ: faulting EIP.
                        latched_eip         <= pending_external ? i_external_eip :
                                               (!pending_iret && i_software_int_valid &&
                                                !i_exception_valid && !i_nmi &&
                                                !(i_external_intr & i_if_flag &
                                                  ~i_reload_in_flight)) ?
                                               i_software_int_eip : i_current_eip;
                        latched_cs     <= i_current_cs_selector;
                        latched_ss     <= i_current_ss_selector;
                        latched_eflags <= i_current_eflags;
                        latched_esp    <= i_current_esp;
                        // Real mode: SS.base = selector<<4 (ignore stale PM descriptor)
                        latched_ss_base     <= i_protected_mode ? i_ss_base :
                                                                  {12'h0, i_current_ss_selector, 4'h0};
                        if (need_tss_fetch) begin
                            state <= EIU_TSS;
                        end else begin
                            state <= EIU_IDU;
                        end
                    end
                end
                EIU_TSS: begin
                    tss_started_r <= 1'b1;
                    if (tss_done) begin
                        latched_need_switch <= 1'b1;
                        latched_new_ss      <= tss_new_ss;
                        latched_new_esp     <= tss_new_esp;
                        state               <= EIU_IDU;
                    end
                end
                EIU_IDU: begin
                    if (idu_busy) begin
                        request_latched_r <= 1'b0;
                    end else if (~request_latched_r & ~idu_busy) begin
                        state <= EIU_IDLE;
                    end
                end
                default: state <= EIU_IDLE;
            endcase
        end
    end

    tss_privilege_stack u_tss_stack (
        .i_start            (tss_start),
        .i_tss_base         (i_tss_base),
        .i_target_cpl       (2'd0),
        .o_busy             (tss_busy),
        .o_done             (tss_done),
        .o_new_esp          (tss_new_esp),
        .o_new_ss           (tss_new_ss),
        .o_bus_valid        (tss_bus_valid),
        .i_bus_ready        (i_mem_ready & state_is_tss),
        .o_bus_write_enable (tss_bus_we),
        .o_bus_address      (tss_bus_addr),
        .i_bus_data_read    (i_mem_rdata),
        .o_bus_data_write   (tss_bus_wdata),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    eiu_interrupt_delivery_unit u_idu (
        .i_start               (idu_start),
        .i_is_iret             (latched_is_iret),
        .i_is_external         (latched_is_external),
        .i_vector              (latched_vector),
        .i_has_error_code      (latched_has_ec),
        .i_error_code          (latched_error_code),
        .i_saved_eip           (latched_eip),
        .i_saved_cs_selector   (latched_cs),
        .i_saved_eflags        (latched_eflags),
        .i_saved_esp           (latched_esp),
        .i_idtr_base           (i_idtr_base),
        .i_idtr_limit          (i_idtr_limit),
        .i_protected_mode      (i_protected_mode),
        .i_ss_base             (latched_ss_base),
        .i_inta_vector_valid   (i_inta_vector_valid),
        .i_inta_vector         (i_inta_vector),
        .i_cpl                 (i_cpl),
        .i_gate_dpl            (2'b00),
        .i_need_stack_switch   (latched_need_switch),
        .i_new_ss              (latched_new_ss),
        .i_new_esp             (latched_new_esp),
        .i_current_ss          (latched_ss),
        .o_busy                (idu_busy),
        .o_inta_req            (idu_inta_req),
        .o_done                (),
        .o_flush_pipeline      (idu_flush),
        .o_clear_if            (idu_clear_if),
        .o_new_eip_valid       (idu_new_eip_valid),
        .o_new_eip             (idu_new_eip),
        .o_new_cs_valid        (idu_new_cs_valid),
        .o_new_cs_selector     (idu_new_cs_selector),
        .o_esp_write_enable    (idu_esp_we),
        .o_esp_write_data      (idu_esp_data),
        .o_eflags_write_enable (idu_eflags_we),
        .o_eflags_write_data   (idu_eflags_data),
        .o_mem_valid           (idu_mem_valid),
        .i_mem_ready           (i_mem_ready & state_is_idu),
        .o_mem_write_enable    (idu_mem_we),
        .o_mem_size            (idu_mem_size),
        .o_mem_address         (idu_mem_addr),
        .o_mem_write_data      (idu_mem_wdata),
        .i_mem_rdata           (i_mem_rdata),
        .clk                   (clk),
        .rst_n                 (rst_n)
    );

    assign o_flush_pipeline      = state_active | idu_flush;
    assign o_clear_if            = idu_clear_if;
    assign o_new_eip_valid       = idu_new_eip_valid;
    assign o_new_eip             = idu_new_eip;
    assign o_new_cs_valid        = idu_new_cs_valid;
    assign o_new_cs_selector     = idu_new_cs_selector;
    assign o_esp_write_enable    = idu_esp_we;
    assign o_esp_write_data      = idu_esp_data;
    assign o_eflags_write_enable = idu_eflags_we;
    assign o_eflags_write_data   = idu_eflags_data;
    assign o_inta_req            = idu_inta_req;


    assign o_vector           = pending_vector;
    assign o_error_code_valid = pending_has_ec & pending_intr;
    assign o_error_code       = pending_error_code;

endmodule
