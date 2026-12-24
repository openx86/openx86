// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : is42s16320b_model.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : IS42S16320B SDR SDRAM functional and command timing model
// ============================================================================

`ifndef OPENX86_IS42S16320B_MODEL
`define OPENX86_IS42S16320B_MODEL
module is42s16320b_model #(
    parameter int   P_TRCD = 1,
    parameter int   P_TRP  = 1,
    parameter int   P_TRAS = 3,
    parameter int   P_TRC  = 3,
    parameter int   P_TRFC = 3,
    parameter int   P_TWR  = 1,
    parameter int   P_TMRD = 2,
    parameter int   P_TRRD = 2,
    parameter int   P_POWERUP_CYCLES = 0,
    parameter real  P_MAX_REFRESH_INTERVAL_NS = 0.0,
    parameter bit   P_CHECK_TIMING = 1'b1
) (
    input  logic [12: 0] i_addr,
    input  logic [ 1: 0] i_ba,
    input  logic         i_cke,
    input  logic         i_cs_n,
    input  logic         i_ras_n,
    input  logic         i_cas_n,
    input  logic         i_we_n,
    input  logic [ 1: 0] i_dqm,
    input  logic [15: 0] i_dq,
    input  logic         i_dq_oe,
    output logic [15: 0] o_dq,
    output logic [ 1: 0] o_dq_oe,
    input  logic         clk,
    input  logic         rst_n
);

    // The sparse store preserves all address bits without allocating 64 MiB.
    logic [15: 0] mem [logic [24: 0]];
    logic [12: 0] open_row [0:3];
    logic [ 3: 0] bank_open;
    longint signed cycle_count;
    longint signed active_cycle [0:3];
    longint signed bank_ready [0:3];
    longint signed command_ready;
    longint signed last_active_cycle;
    realtime last_refresh_time;
    logic self_refresh;
    logic power_down;
    int unsigned burst_length;
    int unsigned cas_latency;
    logic interleaved;
    logic single_write;
    logic mode_loaded;
    logic precharged;
    int unsigned init_refreshes;
    logic read_pending;
    logic write_pending;
    logic auto_precharge;
    logic [ 1: 0] transfer_bank;
    logic [12: 0] transfer_row;
    logic [ 9: 0] transfer_col;
    int unsigned transfer_index;
    int unsigned transfer_length;
    int unsigned read_delay;
    logic [ 1: 0] dqm_delayed_1;
    logic [ 1: 0] dqm_delayed_2;

    function automatic logic [ 9: 0] burst_column(
        input logic [ 9: 0] base,
        input int unsigned index,
        input int unsigned length,
        input logic interleave
    );
        logic [ 9: 0] mask;
        logic [ 9: 0] increment;
        begin
            mask = 10'(length - 1);
            increment = 10'(index);
            if (interleave)
                burst_column = (base & ~mask) | ((base ^ increment) & mask);
            else
                burst_column = (base & ~mask) | ((base + increment) & mask);
        end
    endfunction

    task automatic end_transfer(input logic write_access);
        longint signed precharge_cycle;
        begin
            if (auto_precharge) begin
                precharge_cycle = active_cycle[transfer_bank] + longint'(P_TRAS);
                if (write_access && precharge_cycle < cycle_count + longint'(P_TWR))
                    precharge_cycle = cycle_count + longint'(P_TWR);
                if (!write_access && precharge_cycle < cycle_count)
                    precharge_cycle = cycle_count;
                bank_open[transfer_bank] = 1'b0;
                bank_ready[transfer_bank] = precharge_cycle + longint'(P_TRP);
            end
        end
    endtask

    task automatic abort_burst;
        begin
            read_pending   = 1'b0;
            write_pending  = 1'b0;
            auto_precharge = 1'b0;
            o_dq_oe        <= 2'b00;
        end
    endtask

    task automatic write_beat;
        logic [24: 0] key;
        logic [15: 0] old_word;
        begin
            if (!i_dq_oe)
                $fatal(1, "SDRAM write beat has no data driver");
            key = {transfer_bank, transfer_row,
                   burst_column(transfer_col, transfer_index, burst_length, interleaved)};
            old_word = (mem.exists(key) != 0) ? mem[key] : 16'h0000;
            if (!i_dqm[0]) old_word[7: 0] = i_dq[7: 0];
            if (!i_dqm[1]) old_word[15: 8] = i_dq[15: 8];
            mem[key] = old_word;
            transfer_index = transfer_index + 1;
            if (transfer_index == transfer_length) begin
                write_pending = 1'b0;
                end_transfer(1'b1);
            end
        end
    endtask

    always @(posedge clk) begin : model_clock
        logic [24: 0] key;
        int unsigned bank_index;
        logic was_self_refresh;
        if (!rst_n) begin
            cycle_count        = 0;
            command_ready      = 0;
            last_active_cycle  = -longint'(P_TRRD);
            last_refresh_time  = 0.0;
            self_refresh       = 1'b0;
            power_down         = 1'b0;
            bank_open          = 4'b0000;
            mode_loaded    = 1'b0;
            precharged     = 1'b0;
            init_refreshes = 0;
            burst_length   = 1;
            cas_latency    = 2;
            interleaved    = 1'b0;
            single_write   = 1'b0;
            read_pending   = 1'b0;
            write_pending  = 1'b0;
            auto_precharge = 1'b0;
            transfer_bank  = 2'b00;
            transfer_row   = 13'h0000;
            transfer_col   = 10'h000;
            transfer_index = 0;
            transfer_length = 0;
            read_delay     = 0;
            dqm_delayed_1  = 2'b00;
            dqm_delayed_2  = 2'b00;
            o_dq           <= 16'h0000;
            o_dq_oe        <= 2'b00;
            for (int i = 0; i < 4; i++) begin
                open_row[i]    = 13'h0000;
                active_cycle[i] = -longint'(P_TRC);
                bank_ready[i]  = 0;
            end
        end else if (power_down || self_refresh) begin
            // CKE rising edge exits power-down/self-refresh; only NOP is valid
            // on this edge and the next command must wait for recovery.
            was_self_refresh = self_refresh;
            power_down    = 1'b0;
            self_refresh  = 1'b0;
            command_ready = cycle_count + (was_self_refresh ? longint'(P_TRFC) : 64'd1);
            dqm_delayed_2 = dqm_delayed_1;
            dqm_delayed_1 = i_dqm;
        end else if (i_cke) begin
            cycle_count = cycle_count + 1;
            o_dq_oe <= 2'b00;
            if (write_pending)
                write_beat();
            if (read_pending) begin
                if (read_delay != 0)
                    read_delay = read_delay - 1;
                if (read_delay == 0) begin
                    key = {transfer_bank, transfer_row,
                           burst_column(transfer_col, transfer_index, burst_length, interleaved)};
                    o_dq <= (mem.exists(key) != 0) ? mem[key] : 16'h0000;
                    o_dq_oe <= ~dqm_delayed_2;
                    transfer_index = transfer_index + 1;
                    if (transfer_index == transfer_length) begin
                        read_pending = 1'b0;
                        end_transfer(1'b0);
                    end
                end
            end
            if (!i_cs_n) begin
                bank_index = int'(i_ba);
                case ({i_ras_n, i_cas_n, i_we_n})
                    3'b111: begin end // NOP / DESL
                    3'b110: begin // BURST TERMINATE
                        if (P_CHECK_TIMING && auto_precharge)
                            $fatal(1, "SDRAM BURST TERMINATE with auto-precharge active");
                        if (read_pending || write_pending)
                            abort_burst();
                    end
                    3'b010: begin // PRECHARGE
                        if (P_CHECK_TIMING && (cycle_count < command_ready ||
                            (!precharged && cycle_count < longint'(P_POWERUP_CYCLES))))
                            $fatal(1, "SDRAM PRECHARGE before global recovery");
                        if (read_pending || write_pending) begin
                            if (P_CHECK_TIMING && auto_precharge)
                                $fatal(1, "SDRAM PRECHARGE interrupts auto-precharge burst");
                            abort_burst();
                        end
                        for (int i = 0; i < 4; i++) begin
                            if (i_addr[10] || i == bank_index) begin
                                if (P_CHECK_TIMING && bank_open[i] && cycle_count - active_cycle[i] < longint'(P_TRAS))
                                    $fatal(1, "SDRAM PRECHARGE violates tRAS");
                                bank_open[i] = 1'b0;
                                bank_ready[i] = cycle_count + longint'(P_TRP);
                            end
                        end
                        if (i_addr[10]) precharged = 1'b1;
                    end
                    3'b001: begin // AUTO REFRESH
                        if (read_pending || write_pending)
                            abort_burst();
                        if (!precharged || bank_open != 4'b0000)
                            $fatal(1, "SDRAM REFRESH while a bank is active");
                        if (P_CHECK_TIMING && cycle_count < command_ready)
                            $fatal(1, "SDRAM REFRESH violates tRFC/tMRD");
                        if (P_MAX_REFRESH_INTERVAL_NS > 0.0 && mode_loaded &&
                            last_refresh_time > 0.0 &&
                            $realtime - last_refresh_time > P_MAX_REFRESH_INTERVAL_NS)
                            $fatal(1, "SDRAM refresh interval exceeded");
                        last_refresh_time = $realtime;
                        for (int i = 0; i < 4; i++) begin
                            if (P_CHECK_TIMING && cycle_count < bank_ready[i])
                                $fatal(1, "SDRAM REFRESH before precharge recovery");
                        end
                        if (!mode_loaded) init_refreshes = init_refreshes + 1;
                        command_ready = cycle_count + longint'(P_TRFC);
                    end
                    3'b000: begin // LOAD MODE REGISTER
                        if (!precharged || init_refreshes < 8 || bank_open != 4'b0000)
                            $fatal(1, "SDRAM mode register loaded before initialization");
                        if (P_CHECK_TIMING && cycle_count < command_ready)
                            $fatal(1, "SDRAM mode register loaded before refresh recovery");
                        case (i_addr[ 2: 0])
                            3'b000: burst_length = 1;
                            3'b001: burst_length = 2;
                            3'b010: burst_length = 4;
                            3'b011: burst_length = 8;
                            3'b111: burst_length = 1024;
                            default: $fatal(1, "Unsupported SDRAM burst length");
                        endcase
                        if (i_addr[ 6: 4] != 3'd2 && i_addr[ 6: 4] != 3'd3)
                            $fatal(1, "Unsupported SDRAM CAS latency");
                        cas_latency  = int'(i_addr[ 6: 4]);
                        interleaved  = i_addr[3];
                        single_write = i_addr[9];
                        mode_loaded  = 1'b1;
                        command_ready = cycle_count + longint'(P_TMRD);
                    end
                    3'b011: begin // ACTIVE
                        if (!mode_loaded || bank_open[bank_index])
                            $fatal(1, "SDRAM ACTIVE before initialization or on open bank");
                        if (P_CHECK_TIMING && (cycle_count < longint'(P_POWERUP_CYCLES) ||
                            cycle_count < command_ready || cycle_count < bank_ready[bank_index] ||
                            cycle_count - active_cycle[bank_index] < longint'(P_TRC) ||
                            cycle_count - last_active_cycle < longint'(P_TRRD)))
                            $fatal(1, "SDRAM ACTIVE violates recovery timing");
                        bank_open[bank_index] = 1'b1;
                        open_row[bank_index] = i_addr;
                        active_cycle[bank_index] = cycle_count;
                        last_active_cycle = cycle_count;
                    end
                    3'b101, 3'b100: begin // READ or WRITE
                        if (!bank_open[bank_index])
                            $fatal(1, "SDRAM access without open bank");
                        if (read_pending || write_pending) begin
                            if (P_CHECK_TIMING && auto_precharge)
                                $fatal(1, "SDRAM column interrupt with auto-precharge active");
                            abort_burst();
                        end
                        if (P_CHECK_TIMING && cycle_count - active_cycle[bank_index] < longint'(P_TRCD))
                            $fatal(1, "SDRAM access violates tRCD");
                        transfer_bank   = i_ba;
                        transfer_row    = open_row[bank_index];
                        transfer_col    = i_addr[9:0];
                        transfer_index  = 0;
                        auto_precharge  = i_addr[10];
                        transfer_length = (i_we_n || !single_write) ? burst_length : 1;
                        if (i_we_n) begin
                            read_pending = 1'b1;
                            read_delay = cas_latency;
                        end else begin
                            write_pending = 1'b1;
                            write_beat();
                        end
                    end
                    default: $fatal(1, "Unsupported SDRAM command");
                endcase
            end
            dqm_delayed_2 = dqm_delayed_1;
            dqm_delayed_1 = i_dqm;
        end else begin
            // CKE low suspends the clock; AUTO REFRESH with CKE low enters
            // self-refresh, otherwise the idle device enters power-down.
            if (!i_cs_n && {i_ras_n, i_cas_n, i_we_n} == 3'b001)
                self_refresh = 1'b1;
            else if (!read_pending && !write_pending)
                power_down = 1'b1;
        end
    end

endmodule
`endif
