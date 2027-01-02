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
//  File       : chip_ns16550_com.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  NS16550-compatible UART (COM1) implementing THR/RBR, line status, divisor
//  latch access and internal loopback with simple RX/TX handshakes.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cs_n, i_rd_n, i_wr_n, i_a, i_d, i_rx_push
//  and i_rx_data.
//
//  The output interface includes o_d.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates rx_wptr, rx_rptr, rx_count, rx_overrun, rd_r, ier, fcr, lcr,
//  mcr, scr, among others.
//
//  Selection logic uses case decoding on fcr[7:6], off and {rx_push &&
//  rx_space, rx_pop}.
//
//  Continuous assignments include off = i_a; dlab = lcr[7]; io_write_strobe =
//  !i_cs_n && !i_wr_n; io_read_strobe = !i_cs_n && !i_rd_n; wr_posedge =
//  io_write_strobe & ~wr_r.
//
//  Clocked updates include wr_r <= io_write_strobe; msr_status_prev <=
//  msr_status; rd_r <= io_read_strobe; rx_fifo[rx_wptr] <= rx_data; rx_wptr <=
//  rx_wptr + 4'd1; rx_rptr <= rx_rptr + 4'd1.
// ============================================================================

// ============================================================================
// NS16550-compatible UART - COM1
// Host interface: nCS/nRD/nWR plus A[ 2: 0] register offsets relative to base 0x3F8
// Simplified: no FIFO depth or divisor timing; THR writes and RBR reads; with MCR.4 internal loopback, THR feeds RBR
// Optional i_rx_push / i_rx_data inject received bytes in simulation
// ============================================================================

module chip_ns16550_com (
    // =========================
    // CPU bus interface
    // =========================
    input  logic        i_cs_n, // Chip select (active-low)
    input  logic        i_rd_n, // Read (active-low)
    input  logic        i_wr_n, // Write (active-low)
    input  logic [2: 0] i_a, // Address
    input  logic [7: 0] i_d, // Data
    output logic [7: 0] o_d, // Data

    // =========================
    // simulation injection interface
    // =========================
    input  logic        i_rx_push, // Rx push
    input  logic [7: 0] i_rx_data, // Rx data

    // =========================
    // clock and reset
    // =========================
    input  logic        clk, // Module clock
    input  logic        rst_n // Active-low reset
);

    localparam int LP_FIFO_D = 16; // FIFO data constant
    localparam int LP_DIV_W = 16; // Width or value of division in its destination representation
    localparam int LP_BAUD_W = 16; // Width or value of baud in its destination representation
    localparam logic [ 3: 0] LP_IIR_NONE = 4'b0001; // Iir none constant
    localparam logic [ 3: 0] LP_IIR_MS   = 4'b0000; // Iir ms constant
    localparam logic [ 3: 0] LP_IIR_THRE = 4'b0010; // Iir thre constant
    localparam logic [ 3: 0] LP_IIR_RDA  = 4'b0100; // Iir rda constant

    // ============================================================
    // register index
    // ============================================================
    wire logic [ 2: 0] off = i_a;


    // ============================================================
    // UART registers
    // ============================================================
    logic         rbr_valid;
    logic [7: 0] rx_fifo [0:LP_FIFO_D-1];
    logic [3: 0] rx_wptr, rx_rptr;
    logic [4: 0] rx_count;
    logic         rx_overrun, rx_push, rx_pop, rx_clear, rx_space;
    logic [4: 0] rx_trigger;
    logic         rd_r, rd_posedge;
    logic [ 7: 0] ier;
    logic [ 7: 0] fcr;
    logic [ 7: 0] lcr;
    logic [ 7: 0] mcr;
    logic [ 7: 0] scr;
    logic [ 7: 0] dll;
    logic [ 7: 0] dlm;

    // ============================================================
    // control signals
    // ============================================================
    wire logic         dlab = lcr[7];
    wire logic         io_write_strobe = !i_cs_n && !i_wr_n;
    wire logic         io_read_strobe = !i_cs_n && !i_rd_n;

    // Bus may hold WR# for multiple clocks; treat writes as one-cycle edges.
    logic         wr_r;
    wire logic         wr_posedge = io_write_strobe & ~wr_r;

    // ============================================================
    // transmit status
    // ============================================================
    logic         thr_empty;
    logic         tx_empty;
    logic         tx_drain_pending;
    logic         thre_irq_pending;

    // ============================================================
    // modem status register
    // ============================================================
    logic [ 3: 0] msr_status;
    logic [ 3: 0] msr_status_prev;
    logic [ 3: 0] msr_delta;
    wire logic [ 7: 0] msr = {msr_status, msr_delta};


    // ============================================================
    // interrupt conditions
    // ============================================================
    wire logic         irq_line = ier[2] && rx_overrun;
    wire logic         irq_rda = ier[0] && rx_count >= (fcr[0] ? rx_trigger : 5'd1);
    wire logic         irq_thre = ier[1] && thre_irq_pending;
    wire logic         irq_ms = ier[3] && (|msr_delta);
    logic [ 3: 0] iir_code;
    wire logic [ 1: 0] iir_fifo_bits = fcr[0] ? 2'b11 : 2'b00;
    wire logic [ 7: 0] iir = {iir_fifo_bits, 2'b00, iir_code[3: 1], iir_code[0]};

    // ============================================================
    // line status register
    // ============================================================
    wire logic [ 7: 0] lsr = {1'b0, tx_empty, thr_empty, 1'b0, 1'b0, 1'b0, rx_overrun, rbr_valid};

    wire logic [ 7: 0] rbr = rbr_valid ? rx_fifo[rx_rptr] : 8'h00;
    assign rbr_valid     = rx_count != 5'd0;
    assign rd_posedge    = io_read_strobe && !rd_r;
    assign rx_pop        = rd_posedge && off == 3'd0 && !dlab && rbr_valid;
    assign rx_clear      = wr_posedge && off == 3'd2 &&
                           ((fcr[0] != i_d[0]) || (i_d[0] && i_d[1]));
    assign rx_push       = i_rx_push || (wr_posedge && off == 3'd0 && !dlab && mcr[4]);
    wire logic [7: 0] rx_data = wr_posedge && off == 3'd0 && !dlab && mcr[4] ? i_d : i_rx_data;
    assign rx_space      = rx_count < (fcr[0] ? 5'd16 : 5'd1) || rx_pop;
    always_comb begin
        case (fcr[7:6])
            2'b00: rx_trigger = 5'd1;
            2'b01: rx_trigger = 5'd4;
            2'b10: rx_trigger = 5'd8;
            2'b11: rx_trigger = 5'd14;
        endcase
    end

    // MSR upper nibble: reflects MCR bits in loopback mode; otherwise unmodeled external modem inputs read as 0.
    always_comb begin
        if (mcr[4])
            // loopback mode: MSR[7: 4] reflects internal modem outputs
            msr_status = {mcr[3], mcr[2], mcr[0], mcr[1]};
        else
            // external modem inputs are not modeled in this chipset bridge
            msr_status = 4'b0000;
    end

    // IIR interrupt priority: RDA > THRE > modem status.
    always_comb begin
        // implemented priorities: RDA > THRE > Modem Status
        iir_code = ((|(irq_line)) === 1'b1) ? 4'b0110     :
                   ((|(irq_rda)) === 1'b1)  ? LP_IIR_RDA  :
                   ((|(irq_thre)) === 1'b1) ? LP_IIR_THRE :
                   ((|(irq_ms)) === 1'b1)   ? LP_IIR_MS   :
                                              LP_IIR_NONE;
    end

    // Simulation TX probe — hierarchical path:
    //   dut.u_bus_controller.u_chip_com1.thr_shadow
    //   dut.u_bus_controller.u_chip_com1.thr_write_pulse
    logic [ 7: 0] thr_shadow;
    logic         thr_write_pulse;

    // Registers, simplified transmit/receive paths, MSR edge detection, and read-to-clear logic.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            rx_wptr <= 4'd0;
            rx_rptr <= 4'd0;
            rx_count <= 5'd0;
            rx_overrun <= 1'b0;
            rd_r <= 1'b0;
            ier       <= 8'h0;
            fcr       <= 8'h0;
            lcr       <= 8'h03;
            mcr       <= 8'h0;
            scr       <= 8'h0;
            dll       <= 8'h01;
            dlm       <= 8'h0;

            thr_empty        <= 1'b1;
            tx_empty         <= 1'b1;
            tx_drain_pending <= 1'b0;
            thre_irq_pending <= 1'b1;
            thr_shadow       <= 8'h0;
            thr_write_pulse  <= 1'b0;
            wr_r             <= 1'b0;
            msr_status_prev <= 4'b0000;
            msr_delta       <= 4'b0000;
        end else begin
            thr_write_pulse <= 1'b0;
            wr_r            <= io_write_strobe;
            if (tx_drain_pending) begin
                tx_drain_pending <= 1'b0;
                thr_empty        <= 1'b1;
                tx_empty         <= 1'b1;
                thre_irq_pending <= 1'b1;
            end

            if (msr_status[0] != msr_status_prev[0])
                msr_delta[0] <= 1'b1;
            if (msr_status[1] != msr_status_prev[1])
                msr_delta[1] <= 1'b1;
            if (msr_status_prev[2] && !msr_status[2])
                msr_delta[2] <= 1'b1;
            if (msr_status[3] != msr_status_prev[3])
                msr_delta[3] <= 1'b1;
            msr_status_prev <= msr_status;

            rd_r <= io_read_strobe;
            if (rd_posedge && off == 3'd5)
                rx_overrun <= 1'b0;
            if (rx_clear) begin
                rx_wptr <= 4'd0;
                rx_rptr <= 4'd0;
                rx_count <= 5'd0;
                rx_overrun <= 1'b0;
            end else begin
                if (rx_push && rx_space) begin
                    rx_fifo[rx_wptr] <= rx_data;
                    rx_wptr <= rx_wptr + 4'd1;
                end
                if (rx_push && !rx_space)
                    rx_overrun <= 1'b1;
                if (rx_pop)
                    rx_rptr <= rx_rptr + 4'd1;
                case ({rx_push && rx_space, rx_pop})
                    2'b10  : rx_count <= rx_count + 5'd1;
                    2'b01  : rx_count <= rx_count - 5'd1;
                    default: ;
                endcase
            end
            if (wr_posedge) begin
                unique case (off)
                    3'd0: begin
                        if (dlab)
                            dll <= i_d;
                        else begin
                            thr_empty        <= 1'b0;
                            tx_empty         <= 1'b0;
                            tx_drain_pending <= 1'b1;
                            thre_irq_pending <= 1'b0;
                            thr_shadow       <= i_d;
                            thr_write_pulse  <= 1'b1;

                        end
                    end
                    3'd1: begin
                        if (dlab)
                            dlm <= i_d;
                        else begin
                            ier <= {i_d[7: 6], 2'b00, i_d[3: 0]};
                            if (!ier[1] && i_d[1] && thr_empty)
                                thre_irq_pending <= 1'b1;
                        end
                    end
                    3'd2: begin
                        // FCR is write-only; bit[0] gates FIFO-specific controls,
                        // bit[4] (DMA-end signaling) remains directly writable.
                        fcr <= {
                            (i_d[0] ? i_d[7: 6] : 2'b00),
                            1'b0,
                            i_d[4],
                            (i_d[0] ? i_d[3] : 1'b0),
                            2'b00,
                            i_d[0]
                        };

                        if (i_d[0] && i_d[2]) begin
                            thr_empty        <= 1'b1;
                            tx_empty         <= 1'b1;
                            tx_drain_pending <= 1'b0;
                            thre_irq_pending <= 1'b1;
                        end
                    end
                    3'd3: lcr <= i_d;
                    3'd4: mcr <= {3'b000, i_d[4: 0]};
                    3'd5: ; // LSR read-only
                    3'd6: ; // MSR
                    3'd7: scr <= i_d;
                endcase
            end


            if (io_read_strobe && off == 3'd6)
                msr_delta <= 4'b0000;

            if (io_read_strobe && off == 3'd2 && iir_code == LP_IIR_THRE)
                thre_irq_pending <= 1'b0;
        end
    end

    // Register reads: DLAB selects between DLL/DLM and THR.
    always_comb begin
        o_d = 8'hFF;
        if (io_read_strobe) begin
            unique case (off)
                3'd0: o_d = dlab ? dll : rbr;
                3'd1: o_d = dlab ? dlm : ier;
                3'd2: o_d = iir;
                3'd3: o_d = lcr;
                3'd4: o_d = mcr;
                3'd5: o_d = lsr;
                3'd6: o_d = msr;
                3'd7: o_d = scr;
            endcase
        end
    end

endmodule
