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
//  File       : exu_x87_trans_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 09:36:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Reference checks for iterative x87 transcendental arithmetic
// ----------------------------------------------------------------------------
//  Description:
//  Reference checks for iterative x87 transcendental arithmetic
// ============================================================================

`include "tb/cpu/core/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"

module exu_x87_trans_tb;
    logic clk;
    logic rst_n;
    logic start;
    logic accept;
    logic cancel;
    logic [3: 0] op;
    logic [1: 0] rc;
    logic [5: 0] mask;
    logic [79: 0] st0;
    logic [79: 0] st1;
    logic busy;
    logic done;
    logic range_flag;
    logic [79: 0] result;
    logic [79: 0] aux;
    logic [5: 0] exceptions;
    logic rounded_up;
    logic [ 3: 0] special_op;
    logic [79: 0] special_a;
    logic [79: 0] special_b;
    logic signed [31: 0] special_exp;
    logic [63: 0] special_sig;
    logic [ 1: 0] special_round;
    exu_x87_trans_special_t special_result;
    logic [79: 0] expected;
    logic [79: 0] expected_aux;
    logic [5: 0] expected_flags;
    logic expected_range;
    int fd;
    int fields;
    int count;
    int cycles;
    int failures;
    string reference_path;

    always #1 clk = ~clk;

    exu_x87_trans dut (
        .i_start          (start),
        .i_accept         (accept),
        .i_cancel         (cancel),
        .i_op             (op),
        .i_st0            (st0),
        .i_st1            (st1),
        .i_round          (rc),
        .i_exception_mask (mask),
        .i_special        (special_result),
        .o_special_op     (special_op),
        .o_special_a      (special_a),
        .o_special_b      (special_b),
        .o_special_exp    (special_exp),
        .o_special_sig    (special_sig),
        .o_special_round  (special_round),
        .o_busy           (busy),
        .o_done           (done),
        .o_range          (range_flag),
        .o_result         (result),
        .o_aux            (aux),
        .o_exceptions     (exceptions),
        .o_rounded_up     (rounded_up),
        .clk              (clk),
        .rst_n            (rst_n)
    );

    exu_x87_trans_special_dispatch_test_adapter u_special (
        .i_op      (special_op),
        .i_a       (special_a),
        .i_b       (special_b),
        .i_exp     (special_exp),
        .i_sig     (special_sig),
        .i_round   (special_round),
        .o_special (special_result)
    );

    function automatic logic f_close(input logic [79: 0] actual, input logic [79: 0] reference_value);
        logic [64: 0] lhs;
        logic [64: 0] rhs;
        logic [64: 0] difference;
        logic [14: 0] lhs_exp;
        logic [14: 0] rhs_exp;
        if (actual[78: 64] == 15'h7fff && reference_value[78: 64] == 15'h7fff &&
            (|actual[62: 0]) && (|reference_value[62: 0]))
            return 1'b1;
        if (actual[79] != reference_value[79])
            return 1'b0;
        if (actual[78: 64] == 15'h7fff || reference_value[78: 64] == 15'h7fff ||
            actual[78: 0] == 79'd0 || reference_value[78: 0] == 79'd0)
            return actual == reference_value;
        lhs = {1'b0, actual[63: 0]};
        rhs = {1'b0, reference_value[63: 0]};
        lhs_exp = actual[78: 64] == 15'd0 ? 15'd1 : actual[78: 64];
        rhs_exp = reference_value[78: 64] == 15'd0 ? 15'd1 : reference_value[78: 64];
        if (lhs_exp + 15'd1 == rhs_exp)
            lhs = lhs >> 1;
        else if (rhs_exp + 15'd1 == lhs_exp)
            rhs = rhs >> 1;
        else if (lhs_exp != rhs_exp)
            return 1'b0;
        difference = lhs > rhs ? lhs - rhs : rhs - lhs;
        return difference <= 65'd8;
    endfunction

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        start = 1'b0;
        accept = 1'b0;
        cancel = 1'b0;
        op = 4'd0;
        rc = 2'd0;
        mask = 6'h3f;
        st0 = 80'd0;
        st1 = 80'd0;
        count = 0;
        failures = 0;
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        reference_path = "tb/cpu/core/pipeline/stage_5_exu/x87_trans_reference.hex";
        void'($value$plusargs("X87_TRANS_REFERENCE=%s", reference_path));
        fd = $fopen(reference_path, "r");
        if (fd == 0)
            $fatal(1, "Cannot open x87 transcendental reference");
        while (!$feof(fd)) begin
            fields = $fscanf(fd, "%h %h %h %h %h %h %h %h %h\n",
                             op, rc, st0, st1, expected, expected_aux, expected_flags, expected_range, mask);
            if (fields == 9) begin
                @(negedge clk);
                start = 1'b1;
                @(negedge clk);
                start = 1'b0;
                cycles = 0;
                while (!done && cycles < 1000) begin
                    @(negedge clk);
                    cycles++;
                end
                if (!done)
                    $fatal(1, "Transcendental operation timed out");
                if (!f_close(result, expected) ||
                    ((op == 4'h2 || op == 4'hb) && !expected_range && !f_close(aux, expected_aux)) ||
                    range_flag != expected_range || exceptions != expected_flags) begin
                    failures++;
                    if (failures <= 20)
                        $display("Mismatch op=%h rc=%h a=%h b=%h result=%h expected=%h aux=%h expected_aux=%h flags=%h expected_flags=%h range=%b expected_range=%b",
                                 op, rc, st0, st1, result, expected, aux, expected_aux,
                                 exceptions, expected_flags, range_flag, expected_range);
                end
                @(negedge clk);
                if (!done)
                    $fatal(1, "Result was not held until accepted");
                accept = 1'b1;
                @(negedge clk);
                accept = 1'b0;
                count++;
            end else if (fields != -1)
                $fatal(1, "Malformed x87 reference row");
        end
        $fclose(fd);
        @(negedge clk);
        op = 4'he;
        st0 = 80'h3ffe_8000_0000_0000_0000;
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        repeat (5) @(negedge clk);
        cancel = 1'b1;
        @(negedge clk);
        cancel = 1'b0;
        if (busy || done)
            $fatal(1, "Cancellation did not clear the unit");
        if (count == 0 || failures != 0)
            $fatal(1, "x87 transcendental reference failures=%0d count=%0d", failures, count);
        $display("PASS exu_x87_trans_tb (%0d vectors)", count);
        $finish;
    end
endmodule
