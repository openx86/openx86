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
//  File       : chip_i8042_ps2.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 19:27:22 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Intel 8042 keyboard controller model supporting keyboard and PS/2 AUX
//  ports, status/command register protocol and IRQ generation.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_cs_n, i_rd_n, i_wr_n, i_a0, i_d, i_kbd_push,
//  i_kbd_data, among others.
//
//  The output interface includes o_d, o_kbd_irq, o_aux_irq, o_chip_i8042_ps2_phy_ps2_kbd_clk_out,
//  o_chip_i8042_ps2_phy_ps2_kbd_clk_oe, o_chip_i8042_ps2_phy_ps2_kbd_dat_out, o_chip_i8042_ps2_phy_ps2_kbd_dat_oe, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates kbd_wptr, kbd_rptr, kbd_count, aux_wptr, aux_rptr, aux_count,
//  use_aux_out, kbd_if_en, aux_if_en, kbd_irq_en, among others.
//
//  Command-byte bit 6 enables keyboard set 2 to set 1 translation.
//  The F0 release prefix is consumed and sets bit 7 of the next code.
//  Buffered reads briefly deassert the corresponding IRQ for edge-triggered PICs.
//  Selection logic uses case decoding on i_d, {kbd_push_event, kbd_pop_event}
//  and {aux_push_event, aux_pop_event}.
//
//  Continuous assignments include gated keyboard and AUX IRQ outputs and
//  o_chip_i8042_ps2_phy_ps2_kbd_clk_out
//  = 1'b1; o_chip_i8042_ps2_phy_ps2_kbd_clk_oe = 1'b0; o_chip_i8042_ps2_phy_ps2_kbd_dat_out = 1'b1.
//
//  Clocked updates include kbd_irq_en <= kbd_irq_en; aux_irq_en <= aux_irq_en;
//  kbd_parity_err <= kbd_parity_err; aux_parity_err <= aux_parity_err;
//  kbd_tx_byte <= kbd_tx_byte; aux_tx_byte <= aux_tx_byte.
//
//  The module instantiates ps2_host_phy (u_kbd_phy) and ps2_host_phy
//  (u_aux_phy).
// ============================================================================

// ============================================================================
// Intel 8042 keyboard controller - keyboard plus PS/2 mouse (AUX)
// 0x60: data port (read output buffer / write to the currently selected port)
// 0x64: status (read) / command (write)
//
// USE_REAL_PS2=1: instantiates two rtl/peripheral/ps2/ps2_host_phy modules, open-drain pins with external pull-ups (via 5 V tolerant level shifting)
// USE_REAL_PS2=0: keeps i_*_push simulation injection, with pin outputs modeled as idle high-impedance
// ============================================================================

module chip_i8042_ps2 #(
    parameter bit P_USE_REAL_PS2 = 1'b0,   // 1: connect to a real PS/2 PHY; 0: simulation injection / idle pin model
    parameter int P_CLK_HZ       = 50_000_000  // PHY bit-timing reference clock frequency
) (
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
    // simulation injection interface
    // =========================
    input  logic        i_kbd_push, // Keyboard push
    input  logic [7: 0] i_kbd_data, // Keyboard data
    input  logic        i_aux_push, // Auxiliary push
    input  logic [7: 0] i_aux_data, // Auxiliary data
    // =========================
    // interrupt outputs
    // =========================
    output logic        o_kbd_irq, // Keyboard interrupt
    output logic        o_aux_irq, // Auxiliary interrupt
    // =========================
    // PS/2 keyboard interface
    // =========================
    output logic        o_chip_i8042_ps2_phy_ps2_kbd_clk_out, // PS/2 keyboard clock out
    output logic        o_chip_i8042_ps2_phy_ps2_kbd_clk_oe, // PS/2 keyboard clock output enable
    input  logic        i_chip_i8042_ps2_phy_ps2_kbd_clk_in, // PS/2 keyboard clock in
    output logic        o_chip_i8042_ps2_phy_ps2_kbd_dat_out, // PS/2 keyboard data out
    output logic        o_chip_i8042_ps2_phy_ps2_kbd_dat_oe, // PS/2 keyboard data output enable
    input  logic        i_chip_i8042_ps2_phy_ps2_kbd_dat_in, // PS/2 keyboard data in
    // =========================
    // PS/2 auxiliary (mouse) interface
    // =========================
    output logic        o_chip_i8042_ps2_phy_ps2_aux_clk_out, // PS/2 auxiliary clock out
    output logic        o_chip_i8042_ps2_phy_ps2_aux_clk_oe, // PS/2 auxiliary clock output enable
    input  logic        i_chip_i8042_ps2_phy_ps2_aux_clk_in, // PS/2 auxiliary clock in
    output logic        o_chip_i8042_ps2_phy_ps2_aux_dat_out, // PS/2 auxiliary data out
    output logic        o_chip_i8042_ps2_phy_ps2_aux_dat_oe, // PS/2 auxiliary data output enable
    input  logic        i_chip_i8042_ps2_phy_ps2_aux_dat_in, // PS/2 auxiliary data in
    // =========================
    // clock and reset
    // =========================
    input  logic        clk, // Module clock
    input  logic        rst_n // Active-low reset
);

    // ============================================================
    // bus transaction signals
    // ============================================================
    wire logic io_write_strobe = !i_cs_n && !i_wr_n;
    wire logic io_read_strobe = !i_cs_n && !i_rd_n;


    // ============================================================
    // FIFO depth parameters
    // ============================================================
    localparam int LP_KBD_D = 16; // Keyboard data constant
    localparam int LP_AUX_D = 16; // Auxiliary data constant
    localparam logic [ 4: 0] LP_KBD_D_W = 5'(LP_KBD_D); // Width or value of keyboard data in its destination representation
    localparam logic [ 4: 0] LP_AUX_D_W = 5'(LP_AUX_D); // Width or value of auxiliary data in its destination representation

    // ============================================================
    // keyboard and AUX FIFOs
    // ============================================================
    logic [ 7: 0] kbd_fifo [0:LP_KBD_D-1];
    logic [ 7: 0] aux_fifo [0:LP_AUX_D-1];
    logic [ 3: 0] kbd_wptr, kbd_rptr;
    logic [ 4: 0] kbd_count;
    logic [ 3: 0] aux_wptr, aux_rptr;
    logic [ 4: 0] aux_count;
    wire logic         kbd_fifo_empty = (kbd_count == 5'h0);
    wire logic         aux_fifo_empty = (aux_count == 5'h0);
    wire logic         fifos_empty = kbd_fifo_empty & aux_fifo_empty;
    wire logic         kbd_fifo_has_space = (kbd_count < LP_KBD_D_W);
    wire logic         aux_fifo_has_space = (aux_count < LP_AUX_D_W);
    logic       use_aux_out;

    // ============================================================
    // output buffer full flags
    // ============================================================
    wire logic kbd_obf = (kbd_count != 5'h0);
    wire logic aux_obf = (aux_count != 5'h0);


    // ============================================================
    // interface enable and control signals
    // ============================================================
    logic kbd_if_en;
    logic aux_if_en;
    logic kbd_irq_en;
    logic aux_irq_en;
    logic last_wr_cmd;
    logic next_wr_to_aux;
    logic [7: 0] command_byte;
    logic cmd_byte_pending;
    logic kbd_push_event, aux_push_event, kbd_pop_event, aux_pop_event;
    logic [7: 0] kbd_push_data, aux_push_data;
    logic kbd_break_pending;
    logic kbd_irq_gap;
    logic aux_irq_gap;

    // Translate keyboard set 2 make codes to set 1. Extended prefixes pass
    // through unchanged and F0 is handled by the receive-side state below.
    function automatic logic [7: 0] translate_set2(input logic [7: 0] code);
        case (code)
            8'h76  : translate_set2 = 8'h01;
            8'h16  : translate_set2 = 8'h02;
            8'h1e  : translate_set2 = 8'h03;
            8'h26  : translate_set2 = 8'h04;
            8'h25  : translate_set2 = 8'h05;
            8'h2e  : translate_set2 = 8'h06;
            8'h36  : translate_set2 = 8'h07;
            8'h3d  : translate_set2 = 8'h08;
            8'h3e  : translate_set2 = 8'h09;
            8'h46  : translate_set2 = 8'h0a;
            8'h45  : translate_set2 = 8'h0b;
            8'h4e  : translate_set2 = 8'h0c;
            8'h55  : translate_set2 = 8'h0d;
            8'h66  : translate_set2 = 8'h0e;
            8'h0d  : translate_set2 = 8'h0f;
            8'h15  : translate_set2 = 8'h10;
            8'h1d  : translate_set2 = 8'h11;
            8'h24  : translate_set2 = 8'h12;
            8'h2d  : translate_set2 = 8'h13;
            8'h2c  : translate_set2 = 8'h14;
            8'h35  : translate_set2 = 8'h15;
            8'h3c  : translate_set2 = 8'h16;
            8'h43  : translate_set2 = 8'h17;
            8'h44  : translate_set2 = 8'h18;
            8'h4d  : translate_set2 = 8'h19;
            8'h54  : translate_set2 = 8'h1a;
            8'h5b  : translate_set2 = 8'h1b;
            8'h5a  : translate_set2 = 8'h1c;
            8'h14  : translate_set2 = 8'h1d;
            8'h1c  : translate_set2 = 8'h1e;
            8'h1b  : translate_set2 = 8'h1f;
            8'h23  : translate_set2 = 8'h20;
            8'h2b  : translate_set2 = 8'h21;
            8'h34  : translate_set2 = 8'h22;
            8'h33  : translate_set2 = 8'h23;
            8'h3b  : translate_set2 = 8'h24;
            8'h42  : translate_set2 = 8'h25;
            8'h4b  : translate_set2 = 8'h26;
            8'h4c  : translate_set2 = 8'h27;
            8'h52  : translate_set2 = 8'h28;
            8'h0e  : translate_set2 = 8'h29;
            8'h12  : translate_set2 = 8'h2a;
            8'h5d  : translate_set2 = 8'h2b;
            8'h1a  : translate_set2 = 8'h2c;
            8'h22  : translate_set2 = 8'h2d;
            8'h21  : translate_set2 = 8'h2e;
            8'h2a  : translate_set2 = 8'h2f;
            8'h32  : translate_set2 = 8'h30;
            8'h31  : translate_set2 = 8'h31;
            8'h3a  : translate_set2 = 8'h32;
            8'h41  : translate_set2 = 8'h33;
            8'h49  : translate_set2 = 8'h34;
            8'h4a  : translate_set2 = 8'h35;
            8'h59  : translate_set2 = 8'h36;
            8'h7c  : translate_set2 = 8'h37;
            8'h11  : translate_set2 = 8'h38;
            8'h29  : translate_set2 = 8'h39;
            8'h58  : translate_set2 = 8'h3a;
            8'h05  : translate_set2 = 8'h3b;
            8'h06  : translate_set2 = 8'h3c;
            8'h04  : translate_set2 = 8'h3d;
            8'h0c  : translate_set2 = 8'h3e;
            8'h03  : translate_set2 = 8'h3f;
            8'h0b  : translate_set2 = 8'h40;
            8'h83  : translate_set2 = 8'h41;
            8'h0a  : translate_set2 = 8'h42;
            8'h01  : translate_set2 = 8'h43;
            8'h09  : translate_set2 = 8'h44;
            8'h77  : translate_set2 = 8'h45;
            8'h7e  : translate_set2 = 8'h46;
            8'h6c  : translate_set2 = 8'h47;
            8'h75  : translate_set2 = 8'h48;
            8'h7d  : translate_set2 = 8'h49;
            8'h7b  : translate_set2 = 8'h4a;
            8'h6b  : translate_set2 = 8'h4b;
            8'h73  : translate_set2 = 8'h4c;
            8'h74  : translate_set2 = 8'h4d;
            8'h79  : translate_set2 = 8'h4e;
            8'h69  : translate_set2 = 8'h4f;
            8'h72  : translate_set2 = 8'h50;
            8'h7a  : translate_set2 = 8'h51;
            8'h70  : translate_set2 = 8'h52;
            8'h71  : translate_set2 = 8'h53;
            8'h61  : translate_set2 = 8'h56;
            8'h78  : translate_set2 = 8'h57;
            8'h07  : translate_set2 = 8'h58;
            8'h84  : translate_set2 = 8'h54;
            default: translate_set2 = code;
        endcase
    endfunction
    logic cmd_d2_pending;
    logic cmd_d3_pending;
    logic kbd_parity_err;
    logic aux_parity_err;

    // ============================================================
    // PHY transmit interface
    // ============================================================
    logic        kbd_tx_req;
    logic [ 7: 0]  kbd_tx_byte;
    logic         kbd_tx_busy;
    logic         kbd_rx_str;  // keyboard receive strobe
    logic [ 7: 0] kbd_rx_dat;
    logic         kbd_rx_err;
    logic         kbd_tx_done;
    logic         kbd_tx_err;

    logic        aux_tx_req;
    logic [ 7: 0]  aux_tx_byte;
    logic         aux_tx_busy;
    logic         aux_rx_str;
    logic [ 7: 0] aux_rx_dat;
    logic         aux_rx_err;
    logic         aux_tx_done;
    logic         aux_tx_err;

    logic        kbd_tx_pending;  // THR-style pending transmission
    logic [ 7: 0]  kbd_tx_hold;
    logic        aux_tx_pending;
    logic [ 7: 0]  aux_tx_hold;
    logic        rd_data_port_d;  // one-cycle delayed alignment for FIFO pop after a read

    wire logic         obf_stat = kbd_obf | aux_obf;       // Status port: aggregated output buffer full
    wire logic         obf_from_aux = aux_obf && (use_aux_out || !kbd_obf);   // Selects whether AUX or KBD data is currently presented
    logic         ibf_stat;       // Input buffer full (host to device)
    wire logic         phy_tx_activity = kbd_tx_req | aux_tx_req | kbd_tx_byte[0] | aux_tx_byte[0]; // Keeps the TX request/data path marked as consumed when no PHY is configured
    wire logic [ 7: 0] kbd_head = kbd_fifo[kbd_rptr];
    wire logic [ 7: 0] aux_head = aux_fifo[aux_rptr];

    assign ibf_stat       = kbd_tx_pending | aux_tx_pending | next_wr_to_aux | cmd_d2_pending | cmd_d3_pending |
                            (1'b0 & phy_tx_activity);

    // Reassert IRQ for the next buffered byte after the previous one is read.
    assign o_kbd_irq = kbd_if_en && kbd_irq_en && kbd_obf && !kbd_irq_gap;
    assign o_aux_irq = aux_if_en && aux_irq_en && aux_obf && !aux_irq_gap;

    wire logic [ 7: 0] status_rd = {
        kbd_parity_err | aux_parity_err,
        1'b0,
        obf_from_aux,
        1'b0,
        last_wr_cmd,
        1'b0,
        ibf_stat,
        obf_stat
    };  // 0x64 read status bit concatenation


    assign kbd_pop_event = rd_data_port_d && !(io_read_strobe && !i_a0) && !obf_from_aux && kbd_obf;
    assign aux_pop_event = rd_data_port_d && !(io_read_strobe && !i_a0) && obf_from_aux && aux_obf;
    wire logic cond_P_USE_REAL_PS2_eq = P_USE_REAL_PS2 && kbd_rx_str && !(command_byte[6] && kbd_rx_dat == 8'hf0);
    wire logic cond_P_USE_REAL_PS2_and = P_USE_REAL_PS2 && aux_rx_str;
    wire logic cond_io_write_strobe_and = io_write_strobe && i_a0;
    wire logic cond_io_write_strobe_and_2 = io_write_strobe && !i_a0 && cmd_d2_pending;
    wire logic cond_io_write_strobe_and_3 = io_write_strobe && !i_a0 && cmd_d3_pending;

    always_comb begin
        kbd_push_event = 1'b0;
        aux_push_event = 1'b0;
        kbd_push_data = 8'h00;
        aux_push_data = 8'h00;
        if (cond_P_USE_REAL_PS2_eq) begin
            kbd_push_event = 1'b1;
            kbd_push_data = command_byte[6] ? translate_set2(kbd_rx_dat) |
                            (kbd_break_pending ? 8'h80 : 8'h00) : kbd_rx_dat;
        end
        if (i_kbd_push) begin
            kbd_push_event = 1'b1;
            kbd_push_data = i_kbd_data;
        end
        if (cond_P_USE_REAL_PS2_and) begin
            aux_push_event = 1'b1;
            aux_push_data = aux_rx_dat;
        end
        if (i_aux_push) begin
            aux_push_event = 1'b1;
            aux_push_data = i_aux_data;
        end
        if (cond_io_write_strobe_and) begin
            case (i_d)
                8'h20: begin kbd_push_event = 1'b1; kbd_push_data = command_byte; end
                8'hAA: begin kbd_push_event = 1'b1; kbd_push_data = 8'h55; end
                8'hAB, 8'hA9: begin kbd_push_event = 1'b1; kbd_push_data = 8'h00; end
                default: ;
            endcase
        end
        if (cond_io_write_strobe_and_2) begin
            kbd_push_event = 1'b1;
            kbd_push_data = i_d;
        end
        if (cond_io_write_strobe_and_3) begin
            aux_push_event = 1'b1;
            aux_push_data = i_d;
        end
        kbd_push_event = kbd_push_event && (kbd_fifo_has_space || kbd_pop_event);
        aux_push_event = aux_push_event && (aux_fifo_has_space || aux_pop_event);
    end
    generate
        if (P_USE_REAL_PS2) begin : g_phy
            ps2_host_phy #(
                .P_CLK_HZ ( P_CLK_HZ )
            ) u_kbd_phy (
                .i_ps2_host_phy_clk_in  ( i_chip_i8042_ps2_phy_ps2_kbd_clk_in ),
                .i_ps2_host_phy_dat_in  ( i_chip_i8042_ps2_phy_ps2_kbd_dat_in ),
                .o_ps2_host_phy_clk_out ( o_chip_i8042_ps2_phy_ps2_kbd_clk_out ),
                .o_ps2_host_phy_clk_oe  ( o_chip_i8042_ps2_phy_ps2_kbd_clk_oe ),
                .o_ps2_host_phy_dat_out ( o_chip_i8042_ps2_phy_ps2_kbd_dat_out ),
                .o_ps2_host_phy_dat_oe  ( o_chip_i8042_ps2_phy_ps2_kbd_dat_oe ),
                .i_tx_req               ( kbd_tx_req ),
                .i_tx_byte              ( kbd_tx_byte ),
                .o_tx_busy              ( kbd_tx_busy ),
                .o_tx_done              ( kbd_tx_done ),
                .o_tx_err               ( kbd_tx_err ),
                .o_rx_strobe            ( kbd_rx_str ),
                .o_rx_byte              ( kbd_rx_dat ),
                .o_rx_err               ( kbd_rx_err ),
                .clk                    ( clk ),
                .rst_n                  ( rst_n )
            );

            ps2_host_phy #(
                .P_CLK_HZ ( P_CLK_HZ )
            ) u_aux_phy (
                .i_ps2_host_phy_clk_in  ( i_chip_i8042_ps2_phy_ps2_aux_clk_in ),
                .i_ps2_host_phy_dat_in  ( i_chip_i8042_ps2_phy_ps2_aux_dat_in ),
                .o_ps2_host_phy_clk_out ( o_chip_i8042_ps2_phy_ps2_aux_clk_out ),
                .o_ps2_host_phy_clk_oe  ( o_chip_i8042_ps2_phy_ps2_aux_clk_oe ),
                .o_ps2_host_phy_dat_out ( o_chip_i8042_ps2_phy_ps2_aux_dat_out ),
                .o_ps2_host_phy_dat_oe  ( o_chip_i8042_ps2_phy_ps2_aux_dat_oe ),
                .i_tx_req               ( aux_tx_req ),
                .i_tx_byte              ( aux_tx_byte ),
                .o_tx_busy              ( aux_tx_busy ),
                .o_tx_done              ( aux_tx_done ),
                .o_tx_err               ( aux_tx_err ),
                .o_rx_strobe            ( aux_rx_str ),
                .o_rx_byte              ( aux_rx_dat ),
                .o_rx_err               ( aux_rx_err ),
                .clk                    ( clk ),
                .rst_n                  ( rst_n )
            );
        end else begin : g_no_phy
            assign o_chip_i8042_ps2_phy_ps2_kbd_clk_out = 1'b1;
            assign o_chip_i8042_ps2_phy_ps2_kbd_clk_oe  = 1'b0;
            assign o_chip_i8042_ps2_phy_ps2_kbd_dat_out = 1'b1;
            assign o_chip_i8042_ps2_phy_ps2_kbd_dat_oe  = 1'b0;
            assign o_chip_i8042_ps2_phy_ps2_aux_clk_out = 1'b1;
            assign o_chip_i8042_ps2_phy_ps2_aux_clk_oe  = 1'b0;
            assign o_chip_i8042_ps2_phy_ps2_aux_dat_out = 1'b1;
            assign o_chip_i8042_ps2_phy_ps2_aux_dat_oe  = 1'b0;
            assign kbd_tx_busy       = 1'b0;
            assign kbd_rx_str        = 1'b0;
            assign kbd_rx_dat        = 8'h00;
            assign kbd_rx_err        = 1'b0;
            assign kbd_tx_done       = 1'b0;
            assign kbd_tx_err        = 1'b0;
            assign aux_tx_busy       = 1'b0;
            assign aux_rx_str        = 1'b0;
            assign aux_rx_dat        = 8'h00;
            assign aux_rx_err        = 1'b0;
            assign aux_tx_done       = 1'b0;
            assign aux_tx_err        = 1'b0;
        end
    endgenerate

    // 8042 command/data ports, FIFO, PHY transmit/receive, and post-read pop timing.
    always_ff @(posedge clk or negedge rst_n) begin
        if (~rst_n) begin
            kbd_wptr       <= '0;
            kbd_rptr       <= '0;
            kbd_count      <= '0;
            aux_wptr       <= '0;
            aux_rptr       <= '0;
            aux_count      <= '0;
            use_aux_out    <= 1'b0;
            kbd_if_en      <= 1'b1;
            aux_if_en      <= 1'b1;
            kbd_irq_en     <= 1'b1;
            aux_irq_en     <= 1'b1;
            last_wr_cmd    <= 1'b0;
            next_wr_to_aux <= 1'b0;
            command_byte   <= 8'h03;
            cmd_byte_pending <= 1'b0;
            cmd_d2_pending <= 1'b0;
            cmd_d3_pending <= 1'b0;
            kbd_parity_err <= 1'b0;
            kbd_break_pending <= 1'b0;
            kbd_irq_gap <= 1'b0;
            aux_irq_gap <= 1'b0;
            aux_parity_err <= 1'b0;
            kbd_tx_req     <= 1'b0;
            aux_tx_req     <= 1'b0;
            kbd_tx_byte    <= '0;
            aux_tx_byte    <= '0;
            kbd_tx_pending <= 1'b0;
            kbd_tx_hold    <= '0;
            aux_tx_pending <= 1'b0;
            aux_tx_hold    <= '0;
            rd_data_port_d <= 1'b0;
        end else begin
            kbd_irq_gap <= kbd_pop_event;
            aux_irq_gap <= aux_pop_event;
            if (!command_byte[6])
                kbd_break_pending <= 1'b0;
            else if (P_USE_REAL_PS2 && kbd_rx_str)
                kbd_break_pending <= kbd_rx_dat == 8'hf0;
            kbd_tx_req     <= 1'b0;
            aux_tx_req     <= 1'b0;
            kbd_irq_en     <= kbd_irq_en;
            aux_irq_en     <= aux_irq_en;
            kbd_parity_err <= kbd_parity_err;
            aux_parity_err <= aux_parity_err;
            kbd_tx_byte    <= kbd_tx_byte;
            aux_tx_byte    <= aux_tx_byte;
            kbd_tx_pending <= kbd_tx_pending;
            kbd_tx_hold    <= kbd_tx_hold;
            aux_tx_pending <= aux_tx_pending;
            aux_tx_hold    <= aux_tx_hold;

            if (kbd_push_event) begin
                kbd_fifo[kbd_wptr] <= kbd_push_data;
                kbd_wptr <= kbd_wptr + 4'd1;
            end
            if (aux_push_event) begin
                aux_fifo[aux_wptr] <= aux_push_data;
                aux_wptr <= aux_wptr + 4'd1;
            end
            case ({kbd_push_event, kbd_pop_event})
                2'b10  : kbd_count <= kbd_count + 5'd1;
                2'b01  : kbd_count <= kbd_count - 5'd1;
                default: ;
            endcase
            case ({aux_push_event, aux_pop_event})
                2'b10  : aux_count <= aux_count + 5'd1;
                2'b01  : aux_count <= aux_count - 5'd1;
                default: ;
            endcase
            if (kbd_pop_event)
                kbd_rptr <= kbd_rptr + 4'd1;
            if (aux_pop_event)
                aux_rptr <= aux_rptr + 4'd1;
            if (fifos_empty && (kbd_push_event || aux_push_event))
                use_aux_out <= !kbd_push_event && aux_push_event;
            else if (kbd_pop_event && kbd_count == 5'd1 && !kbd_push_event && (aux_obf || aux_push_event))
                use_aux_out <= 1'b1;
            else if (aux_pop_event && aux_count == 5'd1 && !aux_push_event && (kbd_obf || kbd_push_event))
                use_aux_out <= 1'b0;
            if (P_USE_REAL_PS2 && kbd_rx_err)
                kbd_parity_err <= 1'b1;
            if (P_USE_REAL_PS2 && aux_rx_err)
                aux_parity_err <= 1'b1;
            if (io_write_strobe && i_a0) begin
                last_wr_cmd <= 1'b1;
                cmd_byte_pending <= 1'b0;
                cmd_d2_pending <= 1'b0;
                cmd_d3_pending <= 1'b0;
                next_wr_to_aux <= 1'b0;
                unique case (i_d)
                    8'h20, 8'hAA, 8'hAB, 8'hA9: ;
                    8'h60: begin
                        cmd_byte_pending <= 1'b1;
                        cmd_d2_pending <= 1'b0;
                        cmd_d3_pending <= 1'b0;
                        next_wr_to_aux <= 1'b0;
                    end
                    8'hD4: begin
                        // Route the next data-port write to AUX
                        next_wr_to_aux <= 1'b1;
                        cmd_d2_pending <= 1'b0;
                        cmd_d3_pending <= 1'b0;
                    end
                    8'hD2: begin
                        // Write output buffer to keyboard
                        cmd_d2_pending <= 1'b1;
                        cmd_d3_pending <= 1'b0;
                        next_wr_to_aux <= 1'b0;
                    end
                    8'hD3: begin
                        // Write output buffer to AUX
                        cmd_d2_pending <= 1'b0;
                        cmd_d3_pending <= 1'b1;
                        next_wr_to_aux <= 1'b0;
                    end
                    8'hAE: begin kbd_if_en <= 1'b1; command_byte[4] <= 1'b0; end
                    8'hAD: begin kbd_if_en <= 1'b0; command_byte[4] <= 1'b1; end
                    8'hA7: begin aux_if_en <= 1'b0; command_byte[5] <= 1'b1; end
                    8'hA8: begin aux_if_en <= 1'b1; command_byte[5] <= 1'b0; end
                    default: ;
                endcase
            end

            if (io_write_strobe && !i_a0) begin
                last_wr_cmd <= 1'b0;
                if (cmd_byte_pending) begin
                    command_byte <= i_d;
                    kbd_irq_en <= i_d[0];
                    aux_irq_en <= i_d[1];
                    kbd_if_en <= !i_d[4];
                    aux_if_en <= !i_d[5];
                    cmd_byte_pending <= 1'b0;
                end else if (cmd_d2_pending) begin
                    cmd_d2_pending <= 1'b0;
                end else if (cmd_d3_pending) begin
                    cmd_d3_pending <= 1'b0;
                end else if (P_USE_REAL_PS2) begin
                    if (next_wr_to_aux) begin
                        if (aux_if_en) begin
                            if (!aux_tx_busy && !aux_tx_pending) begin
                                aux_tx_req  <= 1'b1;
                                aux_tx_byte <= i_d;
                            end else if (!aux_tx_pending) begin
                                aux_tx_pending <= 1'b1;
                                aux_tx_hold    <= i_d;
                            end
                        end
                    end else if (kbd_if_en) begin
                        if (!kbd_tx_busy && !kbd_tx_pending) begin
                            kbd_tx_req  <= 1'b1;
                            kbd_tx_byte <= i_d;
                        end else if (!kbd_tx_pending) begin
                            kbd_tx_pending <= 1'b1;
                            kbd_tx_hold    <= i_d;
                        end
                    end
                end
                next_wr_to_aux <= 1'b0;
            end

            if (P_USE_REAL_PS2 && kbd_tx_done && kbd_tx_pending) begin
                kbd_tx_req     <= 1'b1;
                kbd_tx_byte    <= kbd_tx_hold;
                kbd_tx_pending <= 1'b0;
            end
            if (P_USE_REAL_PS2 && kbd_tx_err)
                kbd_tx_pending <= 1'b0;

            if (P_USE_REAL_PS2 && aux_tx_done && aux_tx_pending) begin
                aux_tx_req     <= 1'b1;
                aux_tx_byte    <= aux_tx_hold;
                aux_tx_pending <= 1'b0;
            end
            if (P_USE_REAL_PS2 && aux_tx_err)
                aux_tx_pending <= 1'b0;

            rd_data_port_d <= (io_read_strobe && !i_a0);

        end
    end

    // Read 0x60/0x64: data FIFO or status register.
    always_comb begin
        o_d = 8'hFF;
        if (io_read_strobe) begin
            if (!i_a0) begin
                o_d = ((|(obf_from_aux)) === 1'b1) ? aux_head :
                      ((|(kbd_obf)) === 1'b1)      ? kbd_head :
                                                     8'h00;
            end else
                o_d = status_rd;
        end
    end

endmodule
