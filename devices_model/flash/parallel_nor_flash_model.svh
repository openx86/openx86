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
//  File        : parallel_nor_flash_model.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : S29GL064N parallel NOR flash functional and timing model
// ============================================================================

`ifndef OPENX86_PARALLEL_NOR_FLASH_MODEL
`define OPENX86_PARALLEL_NOR_FLASH_MODEL
// Datasheet: S29GL064N (64 Mb, x8 byte addressing on this 8-bit pin model).
// P_BOOT_LAYOUT: 0 = uniform 128 x 64 KiB, 1 = bottom boot (8 x 8 KiB + 126 x 64 KiB),
// 2 = top boot (126 x 64 KiB + 8 x 8 KiB). WP# protects the first or last sector.
// Embedded program/erase complete immediately by default for compatibility with
// existing tests; set P_PROGRAM_TIME_NS/P_ERASE_TIME_NS to exercise RY/BY#,
// DQ7 Data# polling, DQ6/DQ2 toggle bits, DQ5 timeout and suspend/resume.
module parallel_nor_flash_model #(
    parameter int   P_BOOT_LAYOUT        = 0,
    parameter bit   P_PROTECT_TOP        = 1'b1,
    parameter bit   P_CHECK_WRITE_TIMING = 1'b1,
    parameter real  P_PROGRAM_TIME_NS    = 0.0,
    parameter real  P_ERASE_TIME_NS      = 0.0,
    parameter real  P_TIMEOUT_FACTOR     = 2.0,
    parameter real  P_MIN_WRITE_CYCLE_NS = 0.0,
    parameter real  P_MIN_WRITE_HIGH_NS  = 0.0
) (
    input  logic [22: 0] i_addr,
    input  logic [ 7: 0] i_data,
    input  logic         i_drive,
    input  logic         i_ce_n,
    input  logic         i_oe_n,
    input  logic         i_we_n,
    input  logic         i_rst_n,
    input  logic         i_wp_n,
    input  logic         i_force_busy,
    output logic [ 7: 0] o_data,
    output logic         o_ready
);

    timeunit 1ns;
    timeprecision 1ps;
    typedef enum logic [3: 0] {
        NOR_READ,
        NOR_CFI,
        NOR_AUTOSELECT,
        NOR_BYPASS,
        NOR_BYPASS_ARMED,
        NOR_BUFFER_LOAD,
        NOR_ABORTED,
        NOR_CMDSET
    } nor_mode_t;
    typedef enum logic [2: 0] {
        CMDSET_LOCK,
        CMDSET_PASSWORD,
        CMDSET_PPB,
        CMDSET_PPB_LOCK,
        CMDSET_DYB
    } nor_cmdset_t;

    logic [7:0] mem [0:8388607];
    nor_mode_t mode;
    nor_cmdset_t cmdset;
    logic       write_cycle;
    int         sequence_step;
    int         program_count;
    int         erase_count;
    realtime write_start, write_end, prev_write_end, data_change;
    realtime op_start, op_typical;
    logic    op_active, op_suspended, op_is_erase;
    logic    buffer_abort, timeout_flag, toggle_state;
    logic [22:0] op_addr, last_buffer_addr;
    logic [7:0]  last_program_data;
    logic [22:0] erase_list [0:133];
    int          erase_list_count;
    logic [22:0] buffer_addr [0:31];
    logic [7:0]  buffer_data [0:31];
    int          buffer_count;
    logic [22:0] buffer_page;
    logic [63:0] password;
    logic [ 3: 0] password_bytes;
    logic        password_unlocked;
    logic        ppb_locked;
    logic        dyb_protected [0:133];
    logic        ppb_protected [0:133];
    event        operation_done;

    assign o_ready = !i_force_busy && !(op_active && !op_suspended);

    initial begin
        for (int i = 0; i < 8388608; i++)
            mem[i] = 8'hFF;
        for (int i = 0; i < 134; i++) begin
            dyb_protected[i] = 1'b0;
            ppb_protected[i] = 1'b0;
        end
        mode              = NOR_READ;
        cmdset            = CMDSET_LOCK;
        write_cycle       = 1'b0;
        sequence_step     = 0;
        program_count     = 0;
        erase_count       = 0;
        erase_list_count  = 0;
        write_start       = 0.0;
        write_end         = 0.0;
        prev_write_end    = 0.0;
        data_change       = 0.0;
        op_start          = 0.0;
        op_typical        = 0.0;
        op_active         = 1'b0;
        op_suspended      = 1'b0;
        op_is_erase       = 1'b0;
        buffer_abort      = 1'b0;
        timeout_flag      = 1'b0;
        toggle_state      = 1'b0;
        op_addr           = 23'h0;
        last_buffer_addr  = 23'h0;
        last_program_data = 8'hFF;
        buffer_count      = 0;
        buffer_page       = 23'h0;
        password          = 64'h0;
        password_bytes    = 4'h0;
        password_unlocked = 1'b0;
        ppb_locked        = 1'b0;
    end

    always @(i_data) data_change = $realtime;

    function automatic int sector_index(input logic [22: 0] address);
        if (P_BOOT_LAYOUT == 1)
            sector_index = (address < 23'h010000) ? int'(address[22: 13]) :
                                                    8 + int'(address[22: 16]);
        else if (P_BOOT_LAYOUT == 2)
            sector_index = (address < 23'h7f0000) ? int'(address[22: 16]) :
                                                    126 + int'(address[15: 13]);
        else
            sector_index = int'(address[22: 16]);
    endfunction

    function automatic logic [22: 0] sector_base_by_index(input int idx);
        if (P_BOOT_LAYOUT == 1 && idx < 8)
            sector_base_by_index = 23'(idx * 8192);
        else if (P_BOOT_LAYOUT == 2 && idx >= 126)
            sector_base_by_index = 23'h7f0000 + 23'((idx - 126) * 8192);
        else if (P_BOOT_LAYOUT == 1)
            sector_base_by_index = 23'h010000 + 23'((idx - 8) * 65536);
        else
            sector_base_by_index = 23'(idx * 65536);
    endfunction

    function automatic logic [22: 0] sector_base(input logic [22: 0] address);
        if ((P_BOOT_LAYOUT == 1 && address < 23'h010000) ||
            (P_BOOT_LAYOUT == 2 && address >= 23'h7f0000))
            sector_base = {address[22: 13], 13'h0000};
        else
            sector_base = {address[22: 16], 16'h0000};
    endfunction

    function automatic int sector_size_by_index(input int idx);
        if ((P_BOOT_LAYOUT == 1 && idx < 8) || (P_BOOT_LAYOUT == 2 && idx >= 126))
            sector_size_by_index = 8192;
        else
            sector_size_by_index = 65536;
    endfunction

    function automatic int sector_size(input logic [22: 0] address);
        sector_size = sector_size_by_index(sector_index(address));
    endfunction

    function automatic logic hardware_protected(input logic [22: 0] address);
        if (P_BOOT_LAYOUT == 1)
            hardware_protected = address < 23'h002000;
        else if (P_BOOT_LAYOUT == 2)
            hardware_protected = address >= 23'h7fe000;
        else if (P_PROTECT_TOP)
            hardware_protected = address >= 23'h7f0000;
        else
            hardware_protected = address < 23'h010000;
    endfunction

    function automatic logic protected_address(input logic [22: 0] address);
        int idx;
        begin
            idx = sector_index(address);
            protected_address = (!i_wp_n && hardware_protected(address)) ||
                                dyb_protected[idx] || ppb_protected[idx];
        end
    endfunction

    function automatic logic in_erase_list(input logic [22: 0] address);
        int base, size;
        begin
            in_erase_list = 1'b0;
            for (int i = 0; i < erase_list_count; i++) begin
                base = int'(erase_list[i]);
                size = sector_size(erase_list[i]);
                if (int'(address) >= base && int'(address) < base + size)
                    in_erase_list = 1'b1;
            end
        end
    endfunction

    function automatic logic [7: 0] cfi_data(input logic [22: 0] address);
        logic [15: 0] word;
        begin
            word = 16'h0000;
            case (address[11: 1])
                11'h010: word = 16'h0051; // Q
                11'h011: word = 16'h0052; // R
                11'h012: word = 16'h0059; // Y
                11'h013: word = 16'h0002; // primary OEM command set (x16 13h)
                11'h014: word = 16'h0000;
                11'h015: word = 16'h0040; // primary extended table at x16 40h
                11'h016: word = 16'h0000;
                11'h017: word = 16'h0000; // no alternate command set
                11'h018: word = 16'h0000;
                11'h019: word = 16'h0000;
                11'h01A: word = 16'h0000;
                11'h01B: word = 16'h0027; // VCC min 2.7 V (x16 1Bh)
                11'h01C: word = 16'h0036; // VCC max 3.6 V
                11'h01D: word = 16'h0000; // no VPP pin
                11'h01E: word = 16'h0000;
                11'h01F: word = 16'h0007; // reserved
                11'h020: word = 16'h0007; // min buffer write timeout 2^7 us
                11'h021: word = 16'h000A; // block erase timeout 2^10 ms
                11'h022: word = 16'h0000; // full chip erase not reported by CFI
                11'h023: word = 16'h0003; // max program timeout multiplier
                11'h024: word = 16'h0005; // max buffer write multiplier
                11'h025: word = 16'h0004; // max block erase multiplier
                11'h026: word = 16'h0000;
                11'h027: word = 16'h0017; // device size 2^23 bytes (64 Mb)
                11'h029: word = 16'h0002; // x8/x16 interface
                11'h02A: word = 16'h0005; // max multi-byte write = 2^5 = 32 bytes
                11'h02C: word = P_BOOT_LAYOUT == 0 ? 16'h0001 : 16'h0002;
                11'h02D: word = P_BOOT_LAYOUT == 1 ? 16'h0007 :
                                P_BOOT_LAYOUT == 2 ? 16'h007E : 16'h007F;
                11'h02E: word = 16'h0000;
                11'h02F: word = P_BOOT_LAYOUT == 1 ? 16'h0020 : 16'h0000;
                11'h030: word = P_BOOT_LAYOUT == 2 ? 16'h0000 : 16'h0001;
                11'h031: word = P_BOOT_LAYOUT == 0 ? 16'h0000 :
                                P_BOOT_LAYOUT == 1 ? 16'h007E : 16'h0007;
                11'h032: word = 16'h0000;
                11'h033: word = P_BOOT_LAYOUT == 2 ? 16'h0020 : 16'h0000;
                11'h034: word = P_BOOT_LAYOUT == 1 ? 16'h0001 : 16'h0000;
                11'h040: word = 16'h0050; // P
                11'h041: word = 16'h0052; // R
                11'h042: word = 16'h0049; // I
                11'h043: word = 16'h0031; // major version '1'
                11'h044: word = 16'h0033; // minor version '3'
                11'h045: word = 16'h0012; // MirrorBit 110 nm, unlock required
                11'h046: word = 16'h0002; // erase suspend read and write
                11'h047: word = 16'h0001; // sector protect granularity
                11'h048: word = 16'h0000; // no temporary unprotect
                11'h049: word = 16'h0008; // advanced sector protection
                11'h04A: word = 16'h0000; // no simultaneous operation
                11'h04B: word = 16'h0000; // no burst mode
                11'h04C: word = 16'h0002; // 8-word page mode
                11'h04D: word = 16'h00B5; // ACC min 11.5 V
                11'h04E: word = 16'h00C5; // ACC max 12.5 V
                11'h04F: word = P_BOOT_LAYOUT == 1 ? 16'h0002 :
                                P_BOOT_LAYOUT == 2 ? 16'h0003 :
                                P_PROTECT_TOP ? 16'h0005 : 16'h0004;
                11'h050: word = 16'h0001; // program suspend
                default: word = 16'h0000;
            endcase
            cfi_data = address[0] ? word[15: 8] : word[ 7: 0];
        end
    endfunction

    function automatic logic [7: 0] autoselect_data(input logic [22: 0] address);
        begin
            case (address[5: 0])
                6'h00: autoselect_data = 8'h01; // Spansion manufacturer ID
                6'h02: autoselect_data = 8'h7E; // S29GL064N device ID cycle 1
                6'h1C: autoselect_data = P_BOOT_LAYOUT == 2 ? 8'h10 :
                                         P_BOOT_LAYOUT == 1 ? 8'h13 : 8'h0C;
                6'h1E: autoselect_data = P_BOOT_LAYOUT == 2 ? 8'h01 : 8'h00;
                default: begin
                    if (address[11: 6] == 6'h00 && address[1: 0] == 2'b00)
                        autoselect_data = protected_address(address) ? 8'h01 : 8'h00;
                    else
                        autoselect_data = 8'h00;
                end
            endcase
        end
    endfunction

    function automatic logic [7: 0] status_data(input logic [22: 0] address);
        logic [7: 0] result;
        begin
            result = mem[address];
            if (op_suspended) begin
                if (in_erase_list(address)) begin
                    result[7] = 1'b1;
                    result[6] = 1'b1; // DQ6 does not toggle in erase-suspended sector
                    result[2] = toggle_state;
                end else begin
                    result = mem[address];
                end
            end else if (op_is_erase || mode == NOR_ABORTED) begin
                result[7] = op_is_erase ? 1'b0 : ~last_program_data[7];
                result[6] = toggle_state;
                result[5] = timeout_flag;
                result[3] = op_is_erase ? 1'b1 : result[3];
                result[2] = op_is_erase && in_erase_list(address) ? toggle_state : result[2];
                result[1] = buffer_abort;
            end else begin
                result[7] = (address == op_addr || address == last_buffer_addr) ?
                            ~last_program_data[7] : mem[address][7];
                result[6] = toggle_state;
                result[5] = timeout_flag;
                result[2] = 1'b0;
                result[1] = buffer_abort;
            end
            status_data = result;
        end
    endfunction

    task automatic add_erase_sector(input logic [22: 0] address);
        begin
            if (erase_list_count < 134) begin
                erase_list[erase_list_count] = sector_base(address);
                erase_list_count = erase_list_count + 1;
            end
        end
    endtask

    task automatic finish_operation;
        begin
            if (op_is_erase) begin
                for (int i = 0; i < erase_list_count; i++) begin
                    if (!i_force_busy && !protected_address(erase_list[i])) begin
                        int base, size;
                        base = int'(erase_list[i]);
                        size = sector_size(erase_list[i]);
                        for (int j = 0; j < size; j++)
                            mem[23'(base + j)] = 8'hFF;
                        erase_count = erase_count + 1;
                    end
                end
                erase_list_count = 0;
            end
            op_active    = 1'b0;
            op_suspended = 1'b0;
            timeout_flag = 1'b0;
            toggle_state = 1'b0;
        end
    endtask

    task automatic start_operation(input logic is_erase, input real typical_ns);
        begin
            op_active    = 1'b1;
            op_suspended = 1'b0;
            op_is_erase  = is_erase;
            op_start     = $realtime;
            op_typical   = typical_ns;
            timeout_flag = 1'b0;
            toggle_state = 1'b0;
            if (typical_ns <= 0.0) begin
                finish_operation();
            end else begin
                fork
                    begin : operation_timer
                        realtime remaining;
                        realtime step;
                        remaining = typical_ns;
                        while (remaining > 0.0) begin
                            if (op_suspended) begin
                                #(10.0);
                            end else begin
                                step = remaining < 100.0 ? remaining : 100.0;
                                #(step);
                                if (!op_suspended) begin
                                    remaining = remaining - step;
                                    if (P_TIMEOUT_FACTOR > 0.0 &&
                                        $realtime - op_start > typical_ns * P_TIMEOUT_FACTOR)
                                        timeout_flag = 1'b1;
                                end
                            end
                        end
                        -> operation_done;
                    end
                join_none
            end
        end
    endtask

    task automatic program_byte(input logic [22: 0] address, input logic [7: 0] value);
        begin
            if (!i_force_busy && !protected_address(address)) begin
                mem[address] = mem[address] & value;
                program_count = program_count + 1;
            end
            op_addr           = address;
            last_program_data = value;
            start_operation(1'b0, P_PROGRAM_TIME_NS);
        end
    endtask

    always @(operation_done) finish_operation();

    always @(negedge i_oe_n or negedge i_ce_n) begin
        if (i_rst_n && i_we_n && !i_ce_n && !i_oe_n && op_active && !op_suspended)
            toggle_state = ~toggle_state;
    end

    always_comb begin
        o_data = 8'hFF;
        if (i_rst_n && !i_ce_n && !i_oe_n && i_we_n) begin
            if (mode == NOR_CFI)
                o_data = cfi_data(i_addr);
            else if (mode == NOR_AUTOSELECT)
                o_data = autoselect_data(i_addr);
            else if (op_active || op_suspended || mode == NOR_ABORTED)
                o_data = status_data(i_addr);
            else if (mode == NOR_CMDSET) begin
                if (cmdset == CMDSET_DYB)
                    o_data = dyb_protected[sector_index(i_addr)] ? 8'h00 : 8'h01;
                else if (cmdset == CMDSET_PPB)
                    o_data = ppb_protected[sector_index(i_addr)] ? 8'h00 : 8'h01;
                else
                    o_data = 8'h01;
            end else begin
                o_data = mem[i_addr];
            end
        end
    end

    always @(negedge i_rst_n or negedge i_we_n or negedge i_ce_n or posedge i_we_n or posedge i_ce_n) begin
        if (!i_rst_n) begin
            mode          = NOR_READ;
            cmdset        = CMDSET_LOCK;
            write_cycle   = 1'b0;
            sequence_step = 0;
            buffer_abort  = 1'b0;
            timeout_flag  = 1'b0;
            op_active     = 1'b0;
            op_suspended  = 1'b0;
            erase_list_count = 0;
            password_unlocked = 1'b0;
            ppb_locked        = 1'b0;
        end else if (!i_ce_n && !i_we_n && i_oe_n && i_drive) begin
            if (!write_cycle) write_start = $realtime;
            write_cycle = 1'b1;
        end else if (write_cycle && (i_ce_n || i_we_n)) begin
            write_end = $realtime;
            if (P_CHECK_WRITE_TIMING && write_end - write_start < 35.0)
                $fatal(1, "NOR write pulse is shorter than 35 ns");
            if (P_CHECK_WRITE_TIMING &&
                write_end - data_change < ((i_ce_n && !i_we_n) ? 45.0 : 35.0))
                $fatal(1, "NOR data setup to write end is too short");
            if (P_MIN_WRITE_HIGH_NS > 0.0 && prev_write_end > 0.0 &&
                write_start - prev_write_end < P_MIN_WRITE_HIGH_NS)
                $fatal(1, "NOR write pulse high time is too short");
            if (P_MIN_WRITE_CYCLE_NS > 0.0 && prev_write_end > 0.0 &&
                write_start - prev_write_end < P_MIN_WRITE_CYCLE_NS)
                $fatal(1, "NOR write cycle time is too short");
            prev_write_end = write_end;
            write_cycle = 1'b0;
            handle_write_cycle();
        end
    end

    task automatic handle_write_cycle;
        logic unlock1, unlock2;
        begin
            if (i_force_busy) begin
                sequence_step = 0;
                return;
            end
            unlock1 = i_addr[11: 0] == 12'hAAA && i_data == 8'hAA;
            unlock2 = i_addr[11: 0] == 12'h555 && i_data == 8'h55;
            if (i_data == 8'hB0 && op_active && !op_suspended) begin
                op_suspended = 1'b1;
                return;
            end
            if (i_data == 8'h30 && op_suspended) begin
                op_suspended = 1'b0;
                return;
            end
            if (op_active) return;
            if (mode == NOR_ABORTED) begin
                case (sequence_step)
                    0: sequence_step = unlock1 ? 7 : 0;
                    7: sequence_step = unlock2 ? 8 : 0;
                    8: begin
                        sequence_step = 0;
                        if (i_addr[11: 0] == 12'hAAA && i_data == 8'hF0) begin
                            mode = NOR_READ;
                            buffer_abort = 1'b0;
                        end
                    end
                    default: sequence_step = 0;
                endcase
                return;
            end
            if (mode == NOR_BYPASS_ARMED) begin
                mode = NOR_BYPASS;
                program_byte(i_addr, i_data);
                return;
            end
            if (mode == NOR_BYPASS) begin
                if (i_data == 8'hA0) mode = NOR_BYPASS_ARMED;
                else if (i_data == 8'h90) sequence_step = 9;
                else if (sequence_step == 9 && i_data == 8'h00) begin
                    mode          = NOR_READ;
                    sequence_step = 0;
                end else sequence_step = 0;
                return;
            end
            if (mode == NOR_CMDSET) begin
                handle_cmdset_cycle(unlock1, unlock2);
                return;
            end
            if (mode == NOR_BUFFER_LOAD) begin
                handle_buffer_cycle();
                return;
            end
            // The fourth cycle of a program sequence carries program data;
            // 0xF0 there is data, not a reset command.
            if (sequence_step == 3) begin
                sequence_step = 0;
                program_byte(i_addr, i_data);
                return;
            end
            if (i_data == 8'hF0) begin
                mode          = NOR_READ;
                cmdset        = CMDSET_LOCK;
                sequence_step = 0;
                buffer_abort  = 1'b0;
                timeout_flag  = 1'b0;
                erase_list_count = 0;
                password_unlocked = 1'b0;
                return;
            end
            if (i_addr[11: 0] == 12'h0AA && i_data == 8'h98) begin
                mode = NOR_CFI;
                return;
            end
            case (sequence_step)
                0: sequence_step = unlock1 ? 1 : 0;
                1: sequence_step = unlock2 ? 2 : 0;
                2: begin
                    if (i_addr[11: 0] == 12'hAAA) begin
                        case (i_data)
                            8'hA0: sequence_step = 3; // byte program
                            8'h80: sequence_step = 4; // erase setup
                            8'h20: begin mode = NOR_BYPASS; sequence_step = 0; end
                            8'h90: begin mode = NOR_AUTOSELECT; sequence_step = 0; end
                            default: sequence_step = 0;
                        endcase
                    end else if (i_data == 8'h25) begin // write to buffer
                        mode = NOR_BUFFER_LOAD;
                        buffer_page = {i_addr[22: 5], 5'h00};
                        buffer_count = 0;
                        buffer_abort = 1'b0;
                        sequence_step = 0;
                    end else if (i_data == 8'h40 || i_data == 8'h60 ||
                                 i_data == 8'hC0 || i_data == 8'h50 || i_data == 8'hE0) begin
                        mode = NOR_CMDSET;
                        cmdset = i_data == 8'h60 ? CMDSET_PASSWORD :
                                 i_data == 8'hC0 ? CMDSET_PPB :
                                 i_data == 8'h50 ? CMDSET_PPB_LOCK :
                                 i_data == 8'hE0 ? CMDSET_DYB : CMDSET_LOCK;
                        sequence_step = 0;
                    end else sequence_step = 0;
                end
                4: sequence_step = unlock1 ? 5 : 0;
                5: sequence_step = unlock2 ? 6 : 0;
                6: begin
                    sequence_step = 0;
                    if (i_addr[11: 0] == 12'hAAA && i_data == 8'h10) begin
                        erase_list_count = 0;
                        for (int i = 0; i < 134; i++)
                            add_erase_sector(sector_base_by_index(i));
                        start_operation(1'b1, P_ERASE_TIME_NS);
                    end else if (i_data == 8'h30) begin
                        erase_list_count = 0;
                        add_erase_sector(i_addr);
                        start_operation(1'b1, P_ERASE_TIME_NS);
                    end
                end
                default: sequence_step = 0;
            endcase
        end
    endtask

    task automatic handle_buffer_cycle;
        begin
            if (sequence_step == 0) begin
                // SA + word count minus one (maximum 32 bytes)
                if (i_data > 8'h1F) begin
                    buffer_abort = 1'b1;
                    buffer_data[0] = i_data;
                    mode = NOR_ABORTED;
                end else begin
                    buffer_count = int'(i_data) + 1;
                    sequence_step = 1;
                end
            end else if (sequence_step <= buffer_count) begin
                if ({i_addr[22: 5], 5'h00} != buffer_page) begin
                    buffer_abort = 1'b1;
                    mode = NOR_ABORTED;
                end else begin
                    buffer_addr[sequence_step - 1] = i_addr;
                    buffer_data[sequence_step - 1] = i_data;
                    sequence_step = sequence_step + 1;
                end
            end else if (i_data == 8'h29 &&
                         sector_base(i_addr) == sector_base(buffer_page)) begin
                mode = NOR_READ;
                sequence_step = 0;
                for (int i = 0; i < buffer_count; i++) begin
                    if (!i_force_busy && !protected_address(buffer_addr[i]))
                        mem[buffer_addr[i]] = mem[buffer_addr[i]] & buffer_data[i];
                end
                program_count = program_count + buffer_count;
                op_addr = buffer_addr[buffer_count - 1];
                last_buffer_addr = op_addr;
                last_program_data = buffer_data[buffer_count - 1];
                start_operation(1'b0, P_PROGRAM_TIME_NS);
            end else begin
                buffer_abort = 1'b1;
                mode = NOR_ABORTED;
            end
        end
    endtask

    task automatic handle_cmdset_cycle(input logic unlock1, input logic unlock2);
        int idx;
        begin
            idx = sector_index(i_addr);
            if (i_data == 8'h90 && unlock1)
                sequence_step = 20; // command set exit
            else if (sequence_step == 20 && i_data == 8'h00) begin
                mode = NOR_READ;
                cmdset = CMDSET_LOCK;
                sequence_step = 0;
            end else if (sequence_step == 0 && unlock1)
                sequence_step = 1;
            else if (sequence_step == 1 && unlock2)
                sequence_step = 2;
            else if (sequence_step == 2 && i_addr[11: 0] == 12'hAAA &&
                     ((cmdset == CMDSET_PASSWORD && i_data == 8'h60) ||
                      (cmdset == CMDSET_PPB && i_data == 8'hC0) ||
                      (cmdset == CMDSET_PPB_LOCK && i_data == 8'h50) ||
                      (cmdset == CMDSET_DYB && i_data == 8'hE0)))
                sequence_step = 3;
            else if (sequence_step == 3) begin
                case (cmdset)
                    CMDSET_PASSWORD: begin
                        if (i_data == 8'hA0 && i_addr[2: 0] < 3'd4)
                            sequence_step = 36; // password program data
                        else if (i_data == 8'h25)
                            sequence_step = 30; // password unlock
                        else sequence_step = 0;
                    end
                    CMDSET_PPB: begin
                        if (!ppb_locked || password_unlocked) begin
                            if (i_data == 8'hA0 && i_addr[1: 0] == 2'b00)
                                ppb_protected[idx] = 1'b1;
                            else if (i_data == 8'h80) sequence_step = 4;
                            else sequence_step = 0;
                        end else sequence_step = 0;
                    end
                    CMDSET_PPB_LOCK: begin
                        if (i_data == 8'hA0 && i_addr[1: 0] == 2'b00) begin
                            for (int i = 0; i < 134; i++) ppb_protected[i] = 1'b1;
                            ppb_locked        = 1'b1;
                            password_unlocked = 1'b0;
                        end
                        sequence_step = 0;
                    end
                    CMDSET_DYB: begin
                        if ((!ppb_locked || password_unlocked) && i_data == 8'hA0) begin
                            if (i_addr[1: 0] == 2'b00) dyb_protected[idx] = 1'b1;
                            else if (i_addr[1: 0] == 2'b01) dyb_protected[idx] = 1'b0;
                        end
                        sequence_step = 0;
                    end
                    default: sequence_step = 0;
                endcase
            end else if (sequence_step == 4 && cmdset == CMDSET_PPB &&
                         i_data == 8'h30 && i_addr[1: 0] == 2'b00 &&
                         (!ppb_locked || password_unlocked)) begin
                for (int i = 0; i < 134; i++) ppb_protected[i] = 1'b0;
                sequence_step = 0;
            end else if (sequence_step == 36) begin
                if (i_addr[2: 0] < 3'd4) begin
                    password[8 * int'(i_addr[2: 0]) +: 8] = i_data;
                    password_bytes[2'(i_addr[1: 0])] = 1'b1;
                end
                sequence_step = 0;
            end else if (sequence_step >= 30 && sequence_step <= 34) begin
                // Password unlock: 00/25, 00/03, 00/PWD0..03/PWD3, 00/29 (x16 word view).
                if (sequence_step == 30 && i_data == 8'h03) sequence_step = 31;
                else if (sequence_step >= 31 && password_bytes == 4'hF &&
                         8'(password >> (8 * (sequence_step - 31))) == i_data)
                    sequence_step = sequence_step + 1;
                else sequence_step = 0;
            end else if (sequence_step == 35 && i_data == 8'h29 &&
                         password_bytes == 4'hF) begin
                password_unlocked = 1'b1;
                mode = NOR_READ;
                cmdset = CMDSET_LOCK;
                sequence_step = 0;
            end else sequence_step = 0;
        end
    endtask

endmodule
`endif
