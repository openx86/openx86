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
//  File       : floppy_flash_media.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Persistent 1.44 MiB floppy media backend that stores sectors in parallel
//  NOR flash using a journaled sector map with snapshot and interrupted-write
//  recovery.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_req, i_we, i_lba, i_byte_addr, i_byte_we,
//  i_wdata, i_nor_ready, among others.
//
//  The output interface includes o_ready, o_present, o_writable, o_done,
//  o_error, o_rdata, o_nor_req, among others.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates pending, media_state, o_present, clear_index, host_lba,
//  load_lba, load_addr, load_logged, group_index, copy_index, among others.
//
//  Selection logic uses case decoding on media_state.
//
//  Continuous assignments include o_ready = media_state == MEDIA_IDLE; o_rdata
//  = host_buffer[i_byte_addr]; o_done = media_state == MEDIA_COMPLETE ||
//  media_state == MEDIA_FAILED; o_error = media_state == MEDIA_FAILED;
//  o_nor_req = start_cycle && !pending && !skip_program && i_nor_ready.
//
//  Helper functions used by the module include f_bank, f_record and
//  f_crc_byte.
//
//  Clocked updates include media_state <= MEDIA_CLEAR;
//  host_buffer[i_byte_addr] <= i_wdata; media_state <= MEDIA_STORE_MARK)
//  group_next[group_index] <= target_slot + 7'd1; media_state <= MEDIA_FAILED;
//  slot_map[clear_index] <= LP_NO_SLOT; media_state <= MEDIA_MAGIC.
// ============================================================================

module floppy_flash_media #(
    parameter logic [22: 0] P_IMAGE_BASE   = 23'h01_0000,
    parameter logic [22: 0] P_JOURNAL_BASE = 23'h23_0000,
    parameter int P_SECTORS = 2880
) (
    input  logic         i_req,
    input  logic         i_we,
    input  logic [12: 0] i_lba,
    output logic         o_ready,
    output logic         o_present,
    output logic         o_writable,
    output logic         o_done,
    output logic         o_error,
    input  logic [8: 0]  i_byte_addr,
    input  logic         i_byte_we,
    input  logic [7: 0]  i_wdata,
    output logic [7: 0]  o_rdata,
    output logic         o_nor_req,
    output logic [1: 0]  o_nor_op,
    output logic [22: 0] o_nor_addr,
    output logic [7: 0]  o_nor_wdata,
    input  logic         i_nor_ready,
    input  logic         i_nor_writable,
    input  logic         i_nor_done,
    input  logic         i_nor_error,
    input  logic [7: 0]  i_nor_rdata,
    input  logic         clk,
    input  logic         rst_n
);

    localparam int LP_GROUPS = (P_SECTORS + 63) / 64;
    localparam logic [ 6: 0] LP_NO_SLOT = 7'h7F;
    localparam logic [ 6: 0] LP_SLOTS = 7'd120;
    localparam logic [ 7: 0] LP_BANK_VALID = 8'hA5;
    localparam logic [ 7: 0] LP_RECORD_VALID = 8'h69;
    localparam logic [63: 0] LP_IMAGE_MAGIC = 64'h3143_4446_3638_584F;
    localparam logic [ 1: 0] LP_READ = 2'd0;
    localparam logic [ 1: 0] LP_PROGRAM = 2'd1;
    localparam logic [ 1: 0] LP_ERASE = 2'd2;

    typedef enum logic [ 4: 0] {
        MEDIA_CLEAR, MEDIA_MAGIC, MEDIA_SCAN_BANK, MEDIA_PICK_BANK, MEDIA_SCAN_TAG,
        MEDIA_SCAN_MARK, MEDIA_SCAN_END, MEDIA_IDLE, MEDIA_LOAD_SELECT, MEDIA_LOAD,
        MEDIA_LOAD_CRC, MEDIA_STORE_PREP, MEDIA_ERASE_BANK, MEDIA_GENERATION,
        MEDIA_COPY_NEXT, MEDIA_STORE_TAG, MEDIA_STORE_DATA, MEDIA_STORE_CRC,
        MEDIA_STORE_MARK, MEDIA_AFTER_RECORD, MEDIA_BANK_MARK, MEDIA_MAP,
        MEDIA_COMPLETE, MEDIA_FAILED
    } media_state_t;

    media_state_t media_state;
    // Volatile index rebuilt from committed records after every cold boot.
    logic [ 6: 0] slot_map [ 0:P_SECTORS-1];
    logic         group_valid [ 0:LP_GROUPS-1];
    logic         group_bank  [ 0:LP_GROUPS-1];
    logic [31: 0] group_epoch [ 0:LP_GROUPS-1];
    logic [ 6: 0] group_next  [ 0:LP_GROUPS-1];
    logic [ 7: 0] host_buffer [ 0:511];
    logic [ 7: 0] copy_buffer [ 0:511];

    logic [11: 0] clear_index, host_lba, load_lba, scan_lba;
    logic [ 5: 0] group_index, copy_index, scan_tag;
    logic [ 6: 0] scan_slot, next_slot, target_slot;
    logic         scan_bank, scan_valid [0:1];
    logic [31: 0] scan_epoch [0:1];
    logic [31: 0] scan_inverse;
    logic [31: 0] epoch_inverse;
    logic         chosen_bank, target_bank, load_logged, copying, new_bank;
    logic [31: 0] target_epoch, crc;
    logic [ 3: 0] field_index;
    logic [ 8: 0] byte_index;
    logic [22: 0] load_addr, record_addr, bank_addr;
    logic [ 7: 0] store_byte;
    logic         pending, start_cycle, advance_cycle, skip_program, last_copy;
    logic [ 1: 0] raw_op;

    function automatic logic [22: 0] f_bank(
        input logic [ 5: 0] group_num, input logic bank_num
    );
        f_bank = P_JOURNAL_BASE + {group_num, bank_num, 16'h0000};
    endfunction

    function automatic logic [22: 0] f_record(
        input logic [22: 0] block_addr, input logic [ 6: 0] slot
    );
        f_record = block_addr + 23'd32 + 23'(slot) * 23'd544;
    endfunction

    function automatic logic [31: 0] f_crc_byte(
        input logic [31: 0] previous, input logic [ 7: 0] data
    );
        logic [31: 0] shifted;
        shifted = previous ^ {24'h0, data};
        for (int bit_index = 0; bit_index < 8; bit_index++)
            shifted = (shifted >> 1) ^ (shifted[0] ? 32'hEDB8_8320 : 32'h0);
        return shifted;
    endfunction

    assign o_ready = media_state == MEDIA_IDLE;
    assign o_writable = o_present && i_nor_writable &&
                        24'(P_IMAGE_BASE) + (24'(P_SECTORS) + 24'd1) * 24'd512 <= 24'(P_JOURNAL_BASE);
    assign o_rdata = host_buffer[i_byte_addr];
    assign o_done = media_state == MEDIA_COMPLETE || media_state == MEDIA_FAILED;
    assign o_error = media_state == MEDIA_FAILED;
    assign o_nor_req = start_cycle && !pending && !skip_program && i_nor_ready;
    assign o_nor_op = raw_op;
    assign skip_program = start_cycle && raw_op == LP_PROGRAM && o_nor_wdata == 8'hFF;
    assign advance_cycle = (pending && i_nor_done && !i_nor_error) || skip_program;
    assign chosen_bank = scan_valid[1] && (!scan_valid[0] || scan_epoch[1] > scan_epoch[0]);
    assign epoch_inverse = ~target_epoch;
    assign scan_lba = {group_index, scan_tag};
    assign bank_addr = f_bank(group_index, target_bank);
    assign record_addr = f_record(bank_addr, target_slot);
    assign store_byte = copying && load_lba != host_lba ? copy_buffer[byte_index] : host_buffer[byte_index];
    assign last_copy = copy_index == 6'd63 || {group_index, copy_index} == 12'(P_SECTORS - 1);

    always_comb begin
        start_cycle = 1'b1;
        raw_op      = LP_READ;
        o_nor_addr  = 23'd0;
        o_nor_wdata = 8'hFF;
        case (media_state)
            MEDIA_MAGIC: o_nor_addr = P_IMAGE_BASE + 23'(field_index);
            MEDIA_SCAN_BANK: o_nor_addr = f_bank(group_index, scan_bank) + 23'(field_index);
            MEDIA_SCAN_TAG: o_nor_addr = f_record(f_bank(group_index, target_bank), scan_slot);
            MEDIA_SCAN_MARK: o_nor_addr = f_record(f_bank(group_index, target_bank), scan_slot) + 23'd31;
            MEDIA_LOAD: o_nor_addr = load_addr + 23'(byte_index);
            MEDIA_LOAD_CRC: o_nor_addr = load_addr - 23'd31 + 23'(field_index);
            MEDIA_ERASE_BANK: begin
                raw_op     = LP_ERASE;
                o_nor_addr = bank_addr;
            end
            MEDIA_GENERATION: begin
                raw_op      = LP_PROGRAM;
                o_nor_addr  = bank_addr + 23'd1 + 23'(field_index);
                o_nor_wdata = field_index[2] ? epoch_inverse[8 * field_index[1:0] +: 8] :
                                             target_epoch[8 * field_index[1:0] +: 8];
            end
            MEDIA_STORE_TAG: begin
                raw_op      = LP_PROGRAM;
                o_nor_addr  = record_addr;
                o_nor_wdata = {2'b0, copying ? copy_index : host_lba[5:0]};
            end
            MEDIA_STORE_DATA: begin
                raw_op      = LP_PROGRAM;
                o_nor_addr  = record_addr + 23'd32 + 23'(byte_index);
                o_nor_wdata = store_byte;
            end
            MEDIA_STORE_CRC: begin
                raw_op      = LP_PROGRAM;
                o_nor_addr  = record_addr + 23'd1 + 23'(field_index);
                o_nor_wdata = ~crc[8 * field_index +: 8];
            end
            MEDIA_STORE_MARK: begin
                raw_op      = LP_PROGRAM;
                o_nor_addr  = record_addr + 23'd31;
                o_nor_wdata = LP_RECORD_VALID;
            end
            MEDIA_BANK_MARK: begin
                raw_op      = LP_PROGRAM;
                o_nor_addr  = bank_addr;
                o_nor_wdata = LP_BANK_VALID;
            end
            default: start_cycle = 1'b0;
        endcase
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pending     <= 1'b0;
            media_state <= MEDIA_CLEAR;
            o_present   <= 1'b0;
            clear_index <= 12'd0;
            host_lba    <= 12'd0;
            load_lba    <= 12'd0;
            load_addr   <= 23'd0;
            load_logged <= 1'b0;
            group_index <= 6'd0;
            copy_index  <= 6'd0;
            scan_tag    <= 6'd0;
            scan_slot   <= 7'd0;
            next_slot   <= 7'd0;
            target_slot <= 7'd0;
            target_bank <= 1'b0;
            scan_bank   <= 1'b0;
            target_epoch <= 32'd0;
            crc         <= 32'hFFFF_FFFF;
            field_index <= 4'd0;
            byte_index  <= 9'd0;
            new_bank    <= 1'b0;
            copying     <= 1'b0;
            scan_valid[0] <= 1'b0;
            scan_valid[1] <= 1'b0;
            scan_epoch[0] <= 32'd0;
            scan_epoch[1] <= 32'd0;
            scan_inverse  <= 32'd0;
        end else begin
            if (o_nor_req)
                pending <= 1'b1;
            if (i_nor_done)
                pending <= 1'b0;
            if (i_byte_we && media_state == MEDIA_IDLE)
                host_buffer[i_byte_addr] <= i_wdata;
            if (pending && i_nor_done && i_nor_error) begin
                // An attempted slot cannot be reused until its whole block is erased.
                if (!new_bank && media_state >= MEDIA_STORE_TAG && media_state <= MEDIA_STORE_MARK)
                    group_next[group_index] <= target_slot + 7'd1;
                media_state <= MEDIA_FAILED;
            end else begin
                case (media_state)
                    MEDIA_CLEAR: begin
                        slot_map[clear_index] <= LP_NO_SLOT;
                        if (clear_index == 12'(P_SECTORS - 1))
                            media_state <= MEDIA_MAGIC;
                        else
                            clear_index <= clear_index + 12'd1;
                    end
                    MEDIA_MAGIC: if (advance_cycle) begin
                        if (i_nor_rdata != LP_IMAGE_MAGIC[8 * field_index +: 8])
                            media_state <= MEDIA_IDLE;
                        else if (field_index == 4'd7) begin
                            field_index <= 4'd0;
                            media_state <= MEDIA_SCAN_BANK;
                        end else
                            field_index <= field_index + 4'd1;
                    end
                    MEDIA_SCAN_BANK: if (advance_cycle) begin
                        if (field_index == 4'd0) begin
                            scan_valid[scan_bank] <= i_nor_rdata == LP_BANK_VALID;
                            if (i_nor_rdata == LP_BANK_VALID)
                                field_index <= 4'd1;
                            else if (scan_bank)
                                media_state <= MEDIA_PICK_BANK;
                            else
                                scan_bank <= 1'b1;
                        end else begin
                            if (field_index <= 4'd4)
                                scan_epoch[scan_bank][8 * (field_index - 4'd1) +: 8] <= i_nor_rdata;
                            else if (field_index < 4'd8)
                                scan_inverse[8 * (field_index - 4'd5) +: 8] <= i_nor_rdata;
                            if (field_index == 4'd8) begin
                                // A partially erased epoch cannot be mistaken for a newer bank.
                                scan_valid[scan_bank] <=
                                    scan_epoch[scan_bank] == ~{i_nor_rdata, scan_inverse[23:0]};
                                field_index <= 4'd0;
                                if (scan_bank)
                                    media_state <= MEDIA_PICK_BANK;
                                else
                                    scan_bank <= 1'b1;
                            end else
                                field_index <= field_index + 4'd1;
                        end
                    end
                    MEDIA_PICK_BANK: begin
                        group_valid[group_index] <= scan_valid[0] || scan_valid[1];
                        group_bank[group_index]  <= chosen_bank;
                        group_epoch[group_index] <= scan_epoch[chosen_bank];
                        target_bank <= chosen_bank;
                        scan_slot   <= 7'd0;
                        next_slot   <= 7'd0;
                        media_state <= (scan_valid[0] || scan_valid[1]) ? MEDIA_SCAN_TAG : MEDIA_SCAN_END;
                    end
                    MEDIA_SCAN_TAG: if (advance_cycle) begin
                        if (i_nor_rdata != 8'hFF)
                            next_slot <= scan_slot + 7'd1;
                        if (i_nor_rdata < 8'd64) begin
                            scan_tag    <= i_nor_rdata[5:0];
                            media_state <= MEDIA_SCAN_MARK;
                        end else if (scan_slot == LP_SLOTS - 7'd1)
                            media_state <= MEDIA_SCAN_END;
                        else
                            scan_slot <= scan_slot + 7'd1;
                    end
                    MEDIA_SCAN_MARK: if (advance_cycle) begin
                        if (i_nor_rdata == LP_RECORD_VALID && scan_lba < 12'(P_SECTORS))
                            slot_map[scan_lba] <= scan_slot;
                        if (scan_slot == LP_SLOTS - 7'd1)
                            media_state <= MEDIA_SCAN_END;
                        else begin
                            scan_slot   <= scan_slot + 7'd1;
                            media_state <= MEDIA_SCAN_TAG;
                        end
                    end
                    MEDIA_SCAN_END: begin
                        // Skip one blank tag after recovery: an interrupted first program
                        // operation may still read as erased and must not be reused.
                        group_next[group_index] <= next_slot < LP_SLOTS ? next_slot + 7'd1 : LP_SLOTS;
                        scan_bank   <= 1'b0;
                        scan_valid[0] <= 1'b0;
                        scan_valid[1] <= 1'b0;
                        if (group_index == 6'(LP_GROUPS - 1)) begin
                            o_present   <= 1'b1;
                            media_state <= MEDIA_IDLE;
                        end else begin
                            group_index <= group_index + 6'd1;
                            media_state <= MEDIA_SCAN_BANK;
                        end
                    end
                    MEDIA_IDLE: if (i_req) begin
                        host_lba    <= i_lba[11: 0];
                        load_lba    <= i_lba[11: 0];
                        group_index <= i_lba[11:6];
                        copying     <= 1'b0;
                        new_bank    <= 1'b0;
                        if (!o_present || i_lba >= 13'(P_SECTORS) || (i_we && !o_writable))
                            media_state <= MEDIA_FAILED;
                        else
                            media_state <= i_we ? MEDIA_STORE_PREP : MEDIA_LOAD_SELECT;
                    end
                    MEDIA_LOAD_SELECT: begin
                        load_logged <= slot_map[load_lba] != LP_NO_SLOT;
                        load_addr   <= slot_map[load_lba] == LP_NO_SLOT ?
                            P_IMAGE_BASE + 23'd512 + {2'b0, load_lba, 9'd0} :
                            f_record(f_bank(group_index, group_bank[group_index]), slot_map[load_lba]) + 23'd32;
                        byte_index  <= 9'd0;
                        crc         <= 32'hFFFF_FFFF;
                        media_state <= MEDIA_LOAD;
                    end
                    MEDIA_LOAD: if (advance_cycle) begin
                        if (copying)
                            copy_buffer[byte_index] <= i_nor_rdata;
                        else
                            host_buffer[byte_index] <= i_nor_rdata;
                        crc <= f_crc_byte(crc, i_nor_rdata);
                        if (byte_index == 9'd511) begin
                            field_index <= 4'd0;
                            media_state <= load_logged ? MEDIA_LOAD_CRC :
                                           (copying ? MEDIA_STORE_TAG : MEDIA_COMPLETE);
                        end else
                            byte_index <= byte_index + 9'd1;
                    end
                    MEDIA_LOAD_CRC: if (advance_cycle) begin
                        if (i_nor_rdata != ~crc[8 * field_index +: 8])
                            media_state <= MEDIA_FAILED;
                        else if (field_index == 4'd3)
                            media_state <= copying ? MEDIA_STORE_TAG : MEDIA_COMPLETE;
                        else
                            field_index <= field_index + 4'd1;
                    end
                    MEDIA_STORE_PREP: begin
                        if (group_valid[group_index] && group_next[group_index] < LP_SLOTS) begin
                            target_bank <= group_bank[group_index];
                            target_slot <= group_next[group_index];
                            media_state <= MEDIA_STORE_TAG;
                        end else begin
                            target_bank  <= group_valid[group_index] && !group_bank[group_index];
                            target_slot  <= 7'd0;
                            target_epoch <= group_valid[group_index] ? group_epoch[group_index] + 32'd1 : 32'd1;
                            new_bank     <= 1'b1;
                            copying      <= group_valid[group_index];
                            copy_index   <= 6'd0;
                            media_state  <= MEDIA_ERASE_BANK;
                        end
                    end
                    MEDIA_ERASE_BANK: if (advance_cycle) begin
                        field_index <= 4'd0;
                        media_state <= MEDIA_GENERATION;
                    end
                    MEDIA_GENERATION: if (advance_cycle) begin
                        if (field_index == 4'd7)
                            media_state <= copying ? MEDIA_COPY_NEXT : MEDIA_STORE_TAG;
                        else
                            field_index <= field_index + 4'd1;
                    end
                    MEDIA_COPY_NEXT: begin
                        target_slot <= {1'b0, copy_index};
                        load_lba    <= {group_index, copy_index};
                        media_state <= {group_index, copy_index} == host_lba ? MEDIA_STORE_TAG : MEDIA_LOAD_SELECT;
                    end
                    MEDIA_STORE_TAG: if (advance_cycle) begin
                        byte_index  <= 9'd0;
                        crc         <= 32'hFFFF_FFFF;
                        media_state <= MEDIA_STORE_DATA;
                    end
                    MEDIA_STORE_DATA: if (advance_cycle) begin
                        crc <= f_crc_byte(crc, store_byte);
                        if (byte_index == 9'd511) begin
                            field_index <= 4'd0;
                            media_state <= MEDIA_STORE_CRC;
                        end else
                            byte_index <= byte_index + 9'd1;
                    end
                    MEDIA_STORE_CRC: if (advance_cycle) begin
                        if (field_index == 4'd3)
                            media_state <= MEDIA_STORE_MARK;
                        else
                            field_index <= field_index + 4'd1;
                    end
                    MEDIA_STORE_MARK: if (advance_cycle)
                        media_state <= MEDIA_AFTER_RECORD;
                    MEDIA_AFTER_RECORD: begin
                        if (copying && !last_copy) begin
                            copy_index <= copy_index + 6'd1;
                            media_state <= MEDIA_COPY_NEXT;
                        end else if (new_bank) begin
                            media_state <= MEDIA_BANK_MARK;
                        end else begin
                            slot_map[host_lba]      <= target_slot;
                            group_next[group_index] <= target_slot + 7'd1;
                            media_state             <= MEDIA_COMPLETE;
                        end
                    end
                    MEDIA_BANK_MARK: if (advance_cycle) begin
                        group_valid[group_index] <= 1'b1;
                        group_bank[group_index]  <= target_bank;
                        group_epoch[group_index] <= target_epoch;
                        group_next[group_index]  <= target_slot + 7'd1;
                        if (copying) begin
                            copy_index  <= 6'd0;
                            media_state <= MEDIA_MAP;
                        end else begin
                            slot_map[host_lba] <= target_slot;
                            media_state        <= MEDIA_COMPLETE;
                        end
                    end
                    MEDIA_MAP: begin
                        slot_map[{group_index, copy_index}] <= {1'b0, copy_index};
                        if (last_copy)
                            media_state <= MEDIA_COMPLETE;
                        else
                            copy_index <= copy_index + 6'd1;
                    end
                    MEDIA_COMPLETE, MEDIA_FAILED: media_state <= MEDIA_IDLE;
                    default: media_state <= MEDIA_IDLE;
                endcase
            end
        end
    end

endmodule
