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
//  File       : exu_x87_load_store_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:40:42 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  x87 memory conversion boundary tests
// ----------------------------------------------------------------------------
//  Description:
//  x87 memory conversion boundary tests
// ============================================================================

`timescale 1ns/1ns
module exu_x87_load_store_tb;
    logic load_en;
    logic store_en;
    logic integer_mode;
    logic word_mode;
    logic bcd_mode;
    logic [1: 0] rc;
    logic [79: 0] mem_data;
    logic [79: 0] st_val;
    logic [79: 0] st_out;
    logic [79: 0] mem_out;
    logic real64;
    logic mem_we;
    logic [5: 0] store_exceptions;
    logic [5: 0] load_exceptions;
    logic store_rounded_up;
    logic [175: 0] vectors [0: 65535];
    logic [167: 0] load_vectors [0: 8191];
    logic [191: 0] bcd_vectors [0: 8191];
    logic [63: 0] result_mask;
    string reference_path;
    int vector_count;
    int load_count;
    int bcd_count;

    exu_x87_load_store dut (
        .i_load             (load_en),
        .i_store            (store_en),
        .i_real64           (real64),
        .i_real80           (1'b0),
        .i_integer          (integer_mode),
        .i_int16            (word_mode),
        .i_bcd              (bcd_mode),
        .i_round_mode       (rc),
        .i_mem_data         (mem_data),
        .i_st_val           (st_val),
        .o_st_val           (st_out),
        .o_mem_data         (mem_out),
        .o_mem_write_enable (mem_we),
        .o_store_exceptions (store_exceptions),
        .o_load_exceptions  (load_exceptions),
        .o_store_rounded_up (store_rounded_up)
    );

    initial begin
        bcd_mode = 1'b0;
        real64 = 1'b0;
        load_en = 1'b1;
        store_en = 1'b0;
        integer_mode = 1'b0;
        word_mode = 1'b0;
        rc = 2'b00;
        st_val = 80'd0;
        mem_data = 80'h0000_0001;
        #1;
        if (st_out !== 80'h3f6a_8000_0000_0000_0000)
            $fatal(1, "FAIL FLD minimum subnormal result=%h", st_out);
        load_en = 1'b0;
        store_en = 1'b1;
        st_val = 80'h3f6a_8000_0000_0000_0000;
        #1;
        if (!mem_we || mem_out !== 80'h0000_0001)
            $fatal(1, "FAIL FST minimum subnormal result=%h", mem_out);
        integer_mode = 1'b1;
        st_val = 80'hc000_e000_0000_0000_0000;
        for (int mode = 0; mode < 4; mode++) begin
            rc = 2'(mode);
            #1;
            if (!mem_we || mem_out !== ((mode == 0 || mode == 1) ? 80'hffff_fffc : 80'hffff_fffd))
                $fatal(1, "FAIL FIST negative rounding rc=%0d result=%h", mode, mem_out);
        end
        word_mode = 1'b1;
        st_val = 80'h400e_8000_0000_0000_0000;
        #1;
        if (mem_out !== 80'h0000_8000)
            $fatal(1, "FAIL FIST word overflow result=%h", mem_out);
        real64 = 1'b1;
        word_mode = 1'b0;
        integer_mode = 1'b0;
        load_en = 1'b1;
        store_en = 1'b0;
        mem_data = 80'h0000_0000_0000_0001;
        #1;
        if (st_out !== 80'h3bcd_8000_0000_0000_0000)
            $fatal(1, "FAIL FLD double subnormal result=%h", st_out);
        load_en = 1'b0;
        store_en = 1'b1;
        st_val = st_out;
        #1;
        if (mem_out !== 80'd1)
            $fatal(1, "FAIL FST double subnormal result=%h", mem_out);
        integer_mode = 1'b1;
        load_en = 1'b1;
        store_en = 1'b0;
        mem_data = 80'h8000_0000_0000_0000;
        #1;
        if (st_out !== 80'hc03e_8000_0000_0000_0000)
            $fatal(1, "FAIL FILD qword minimum result=%h", st_out);
        load_en = 1'b0;
        store_en = 1'b1;
        st_val = st_out;
        #1;
        if (mem_out !== 80'h8000_0000_0000_0000)
            $fatal(1, "FAIL FIST qword minimum result=%h", mem_out);
        reference_path = "tb/cpu/core/pipeline/stage_5_exu/x87_store_reference.hex";
        void'($value$plusargs("X87_STORE_REFERENCE=%s", reference_path));
        if (!$value$plusargs("X87_STORE_COUNT=%d", vector_count)) vector_count = 360;
        $readmemh(reference_path, vectors, 0, vector_count - 1);
        for (int i = 0; i < vector_count; i++) begin
            load_en = 1'b0;
            store_en = 1'b1;
            integer_mode = vectors[i][175: 168] >= 8'd2;
            word_mode = vectors[i][175: 168] == 8'd2;
            real64 = vectors[i][175: 168] == 8'd1 || vectors[i][175: 168] == 8'd4;
            rc = vectors[i][161: 160];
            st_val = vectors[i][143: 64];
            case (vectors[i][175: 168])
                8'd0, 8'd3: result_mask = 64'h0000_0000_ffff_ffff;
                8'd2      : result_mask = 64'h0000_0000_0000_ffff;
                default   : result_mask = 64'hffff_ffff_ffff_ffff;
            endcase
            #1;
            if ((mem_out[63: 0] & result_mask) !== (vectors[i][63: 0] & result_mask) ||
                store_exceptions !== vectors[i][149: 144] || store_rounded_up !== vectors[i][153])
                $fatal(1, "FAIL x87 store vector=%0d src=%h op=%0d rc=%0d result=%h flags=%h c1=%b expected=%h flags=%h c1=%b",
                       i, st_val, vectors[i][175: 168], rc, mem_out, store_exceptions,
                       store_rounded_up, vectors[i][63: 0], vectors[i][149: 144], vectors[i][153]);
        end
        reference_path = "tb/cpu/core/pipeline/stage_5_exu/x87_load_reference.hex";
        void'($value$plusargs("X87_LOAD_REFERENCE=%s", reference_path));
        if (!$value$plusargs("X87_LOAD_COUNT=%d", load_count)) load_count = 20;
        $readmemh(reference_path, load_vectors, 0, load_count - 1);
        for (int i = 0; i < load_count; i++) begin
            load_en = 1'b1;
            store_en = 1'b0;
            integer_mode = 1'b0;
            real64 = load_vectors[i][167: 160] == 8'd1;
            mem_data = {16'd0, load_vectors[i][143: 80]};
            #1;
            if (st_out !== load_vectors[i][79: 0] || load_exceptions !== load_vectors[i][149: 144])
                $fatal(1, "FAIL x87 load vector=%0d src=%h result=%h flags=%h expected=%h flags=%h",
                       i, mem_data, st_out, load_exceptions, load_vectors[i][79: 0], load_vectors[i][149: 144]);
        end
        reference_path = "tb/cpu/core/pipeline/stage_5_exu/x87_bcd_reference.hex";
        void'($value$plusargs("X87_BCD_REFERENCE=%s", reference_path));
        if (!$value$plusargs("X87_BCD_COUNT=%d", bcd_count)) bcd_count = 1280;
        if (bcd_count < 1 || bcd_count > 8192) $fatal(1, "FAIL invalid BCD vector count");
        $readmemh(reference_path, bcd_vectors, 0, bcd_count - 1);
        bcd_mode = 1'b1;
        for (int i = 0; i < bcd_count; i++) begin
            load_en = bcd_vectors[i][191: 184] == 8'd0;
            store_en = !load_en;
            rc = bcd_vectors[i][177: 176];
            mem_data = bcd_vectors[i][159: 80];
            st_val = bcd_vectors[i][159: 80];
            #1;
            if ((load_en && (st_out !== bcd_vectors[i][79: 0] || load_exceptions !== bcd_vectors[i][165: 160])) ||
                (store_en && (mem_out !== bcd_vectors[i][79: 0] || store_exceptions !== bcd_vectors[i][165: 160] ||
                              store_rounded_up !== bcd_vectors[i][169])))
                $fatal(1, "FAIL BCD vector=%0d load=%b rc=%b src=%h result=%h expected=%h flags=%h expected_flags=%h c1=%b",
                       i, load_en, rc, st_val, load_en ? st_out : mem_out, bcd_vectors[i][79: 0],
                       load_en ? load_exceptions : store_exceptions, bcd_vectors[i][165: 160], store_rounded_up);
        end
        $display("PASS exu_x87_load_store_tb");
        $finish;
    end
endmodule
