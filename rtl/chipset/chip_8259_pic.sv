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
//  File       : chip_8259_pic.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Intel 8259-compatible programmable interrupt controller with command/data
//  port decoding, IRR/ISR/IMR registers and cascade support.
// ----------------------------------------------------------------------------
//  Description:
//  The host interface uses active-low chip select, read and write strobes. A0
//  selects the command or data port. Initialization commands load ICW1 through
//  ICW4 as required by the configuration. Operational commands update the
//  interrupt mask, issue end-of-interrupt commands and select IRR or ISR
//  reads.
//
//  The priority logic selects the highest eligible interrupt request, with IR0
//  highest. LTIM selects edge or level triggering. An interrupt acknowledge
//  supplies the vector and updates the request and in-service pic_state. Active-
//  low reset returns the controller to its initialization pic_state.
//
//  State transitions include ST_ICW2 to ST_ICW3, ST_ICW4, ST_READY; ST_ICW3 to
//  ST_ICW4, ST_READY; ST_ICW4 to ST_READY.
// ============================================================================

// ============================================================================
// Intel 8259 PIC - single-chip model (cascade-capable)
// Host interface: ISA-style nCS/nRD/nWR plus A0 (0 = command port, 1 = data port)
// Implementation highlights:
// - ICW1..ICW4 initialization sequence (SNGL/IC4/LTIM)
// - OCW1 (IMR), OCW2 (EOI), and OCW3 (IRR/ISR read selection)
// - Fully nested priority (IR0 highest, IR7 lowest)
// - LTIM=0 edge-triggered, LTIM=1 level-triggered
// INTA acknowledges the highest eligible request and advances IRR/ISR.
// ============================================================================

module chip_8259_pic (
    // =========================
    // CPU bus interface
    // =========================
    input  logic        i_cs_n, // Chip select (active-low)
    input  logic        i_rd_n, // Read (active-low)
    input  logic        i_wr_n, // Write (active-low)
    input  logic        i_a0, // A0
    input  logic [7: 0] i_d, // Data
    output logic [7: 0] o_d, // Data
    // =========================
    // interrupt interface
    // =========================
    input  logic [7: 0] i_ir, // Ir
    input  logic [7: 0] i_elcr, // Elcr
    input  logic        i_inta, // Inta
    output logic        o_intr, // Interrupt
    output logic [7: 0] o_inta_vector, // Inta vector
    // =========================
    // clock and reset
    // =========================
    input  logic        clk, // Module clock
    input  logic        rst_n // Active-low reset
);

    // ============================================================
    // PIC initialization pic_state machine
    // ============================================================
    typedef enum logic [ 2: 0] {
        ST_RESET,  // waiting for ICW1
        ST_ICW2,   // receive ICW2 (vector base)
        ST_ICW3,   // receive ICW3 (cascade/slave ID)
        ST_ICW4,   // receive ICW4 (mode bits)
        ST_READY   // running pic_state: data port writes OCW1(IMR)
    } pic_state_t;

    // Functional block: Return the index of the lowest-numbered asserted interrupt request line.
    function automatic logic [ 2: 0] f_highest_prio_idx(input logic [ 7: 0] i_vec);
        logic found;
        integer i;
        begin
            f_highest_prio_idx = 3'd0;
            found              = 1'b0;
            for (i = 0; i < 8; i = i + 1) begin
                if (!found && i_vec[i]) begin
                    f_highest_prio_idx = i[2: 0];
                    found              = 1'b1;
                end
            end
        end
    endfunction

    // ============================================================
    // initialization FSM pic_state and configuration
    // ============================================================
    pic_state_t          pic_state, pic_state_n;
    logic                need_icw3, need_icw3_n;
    logic                need_icw4, need_icw4_n;
    logic                ltim, ltim_n;
    logic                aeoi, aeoi_n;
    logic                read_isr, read_isr_n;
    logic [ 7: 0]        icw1, icw1_n;
    logic [ 7: 0]        icw2_vec, icw2_vec_n;
    logic [ 7: 0]        icw3, icw3_n;
    logic [ 7: 0]        icw4, icw4_n;

    // ============================================================
    // interrupt registers
    // ============================================================
    logic [ 7: 0]        imr, imr_n;
    logic [ 7: 0]        irr, irr_n;
    logic [ 7: 0]        isr, isr_n;
    logic [ 7: 0]        inta_vector, inta_vector_n;
    logic [ 7: 0]        ir_prev, ir_prev_n;
    wire logic [ 7: 0]        level_mask = i_elcr | {8{ltim}};

    // ============================================================
    // interrupt priority and eligibility
    // ============================================================
    wire logic                io_write_strobe = !i_cs_n && !i_wr_n;
    wire logic                io_read_strobe = !i_cs_n && !i_rd_n;
    logic [ 7: 0]        masked_irr;
    logic                pending_valid;
    logic [ 2: 0]        pending_idx;
    logic                isr_valid;
    logic [ 2: 0]        isr_idx;
    logic                irq_eligible;


    // ============================================================
    // masked IRR, priority index, and INTR condition
    // ============================================================
    always_comb begin : comb_priority_logic
        masked_irr    = irr & ~imr;
        pending_valid = |masked_irr;
        pending_idx   = f_highest_prio_idx(masked_irr);
        isr_valid     = |isr;
        isr_idx       = f_highest_prio_idx(isr);

        irq_eligible  = (pic_state == ST_READY) && pending_valid && (!isr_valid || (pending_idx < isr_idx));
    end

    assign o_intr = irq_eligible;
    assign o_inta_vector = irq_eligible ? (icw2_vec + {5'h0, pending_idx}) : inta_vector;

    // Next-pic_state logic and write side effects: ICW/OCW decode, IRR sampling, and interrupt acknowledgement.
    wire logic cond_i_a0_eq = i_a0 == 1'b0;
    wire logic cond_pic_state_eq = pic_state == ST_READY;
    wire logic cond_i_inta_and = i_inta && irq_eligible;

    always_comb begin
        pic_state_n      = pic_state;
        need_icw3_n  = need_icw3;
        need_icw4_n  = need_icw4;
        ltim_n       = ltim;
        aeoi_n       = aeoi;
        read_isr_n   = read_isr;
        icw1_n       = icw1;
        icw2_vec_n   = icw2_vec;
        inta_vector_n = inta_vector;
        icw3_n       = icw3;
        icw4_n       = icw4;
        imr_n        = imr;
        irr_n        = irr;
        isr_n        = isr;
        ir_prev_n    = ir_prev;

        irr_n = ((irr | ((~ir_prev) & i_ir)) & ~level_mask) |
                (i_ir & level_mask);

        ir_prev_n = i_ir;

        if (io_write_strobe) begin
            if (cond_i_a0_eq) begin
                // Command port: ICW1 (D4=1) or OCW2/OCW3
                if (i_d[4]) begin
                    icw1_n      = i_d;
                    need_icw3_n = !i_d[1];
                    need_icw4_n = i_d[0];
                    ltim_n      = i_d[3];
                    aeoi_n      = 1'b0;
                    read_isr_n  = 1'b0;
                    icw4_n      = 8'h00;
                    imr_n       = 8'h00;
                    irr_n       = 8'h00;
                    isr_n       = 8'h00;
                    ir_prev_n   = i_ir;
                    pic_state_n     = ST_ICW2;
                end else if (cond_pic_state_eq) begin
                    if (i_d[3]) begin
                        // OCW3: IRR/ISR read selection
                        if (i_d[1]) begin
                            read_isr_n = i_d[0];
                        end
                    end else begin
                        // OCW2: specific and non-specific EOI
                        if (i_d[5]) begin
                            if (i_d[6]) begin
                                isr_n[i_d[2: 0]] = 1'b0;
                            end else if (|isr_n) begin
                                isr_n[f_highest_prio_idx(isr_n)] = 1'b0;
                            end
                        end
                    end
                end
            end else begin
                // Data port: ICW2/3/4 sequence or operational IMR (OCW1)
                unique case (pic_state)
                    ST_RESET: ;
                    ST_ICW2: begin
                        icw2_vec_n = {i_d[7:3], 3'b000};
                        pic_state_n = ((|(need_icw3)) === 1'b1) ? ST_ICW3 :
                                      ((|(need_icw4)) === 1'b1) ? ST_ICW4 :
                                                                  ST_READY;
                    end
                    ST_ICW3: begin
                        icw3_n = i_d;
                        if (need_icw4)
                            pic_state_n = ST_ICW4;
                        else
                            pic_state_n = ST_READY;
                    end
                    ST_ICW4: begin
                        icw4_n  = i_d;
                        aeoi_n  = i_d[1];
                        pic_state_n = ST_READY;
                    end
                    ST_READY: begin
                        imr_n = i_d;
                    end
                endcase
            end
        end

        if (cond_i_inta_and) begin
            irr_n[pending_idx] = 1'b0;
            if (!aeoi)
                isr_n[pending_idx] = 1'b1;
            inta_vector_n = icw2_vec + {5'h0, pending_idx};
        end
    end

    // Sequential register sampling (IRR/ISR next states are computed combinationally).
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            pic_state      <= ST_RESET;
            need_icw3  <= 1'b0;
            need_icw4  <= 1'b0;
            ltim       <= 1'b0;
            aeoi       <= 1'b0;
            read_isr   <= 1'b0;
            icw1       <= '0;
            icw2_vec   <= '0;
            icw3       <= '0;
            icw4       <= '0;
            imr        <= 8'hFF;
            irr        <= '0;
            isr        <= '0;
            ir_prev    <= '0;
            inta_vector <= 8'hFF;
        end else begin
            pic_state      <= pic_state_n;
            need_icw3  <= need_icw3_n;
            need_icw4  <= need_icw4_n;
            ltim       <= ltim_n;
            aeoi       <= aeoi_n;
            read_isr   <= read_isr_n;
            icw1       <= icw1_n;
            icw2_vec   <= icw2_vec_n;
            icw3       <= icw3_n;
            icw4       <= icw4_n;
            imr        <= imr_n;
            irr        <= irr_n;
            isr        <= isr_n;
            ir_prev    <= ir_prev_n;
            inta_vector <= inta_vector_n;
        end
    end

    // Read path: command port returns IRR or ISR; data port returns IMR.
    wire logic cond_i_a0_eq_2 = i_a0 == 1'b0;

    always_comb begin
        o_d = 8'hFF;
        if (io_read_strobe) begin
            if (cond_i_a0_eq_2)
                o_d = read_isr ? isr : irr;
            else
                o_d = imr;
        end
    end

endmodule
