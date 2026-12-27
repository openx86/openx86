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
//  File        : exu_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Integrated EXU and migrated execution path tests
// ============================================================================

`timescale 1ns/1ps

`include "tb/cpu/pipeline/stage_5_exu/support/exu_flatten_test_adapters.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_dispatcher_alu_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/instruction_matrix_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_x87_core_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_mmx_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_x87_arith_dispatch_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_x87_compare_dispatch_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_x87_mem_dispatch_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_x87_trans_special_dispatch_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_string_dispatch_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_branch_count_dispatch_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_bit_mem_dispatch_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_misc_system_dispatch_cases.svh"

`include "tb/cpu/pipeline/stage_5_exu/support/exu_pipeline_cases.svh"

`include "tb/cpu/pipeline/stage_5_exu/support/exu_int_integration_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_mmx_integration_cases.svh"
`include "tb/cpu/pipeline/stage_5_exu/support/exu_system_integration_cases.svh"

module exu_tb;
    logic [15: 0] done;
    exu_pipeline_cases u_pipeline_cases (
        .done (done[12])
    );
    exu_dispatcher_alu_cases u_exu_dispatcher_alu_cases (
        .done (done[0])
    );
    instruction_matrix_cases u_instruction_matrix_cases (
        .done (done[1])
    );
    exu_x87_core_cases u_exu_x87_core_cases (
        .done (done[2])
    );
    exu_mmx_cases u_exu_mmx_cases (
        .done (done[3])
    );
    exu_x87_arith_dispatch_cases u_exu_x87_arith_dispatch_cases (
        .done (done[4])
    );
    exu_x87_compare_dispatch_cases u_exu_x87_compare_dispatch_cases (
        .done (done[5])
    );
    exu_x87_mem_dispatch_cases u_exu_x87_mem_dispatch_cases (
        .done (done[6])
    );
    exu_x87_trans_special_dispatch_cases u_exu_x87_trans_special_dispatch_cases (
        .done (done[7])
    );
    exu_string_dispatch_cases u_exu_string_dispatch_cases (
        .done (done[8])
    );
    exu_branch_count_dispatch_cases u_exu_branch_count_dispatch_cases (
        .done (done[9])
    );
    exu_bit_mem_dispatch_cases u_exu_bit_mem_dispatch_cases (
        .done (done[10])
    );
    exu_misc_system_dispatch_cases u_exu_misc_system_dispatch_cases (
        .done (done[11])
    );

    exu_int_integration_cases u_int_integration_cases (
        .done (done[13])
    );
    exu_mmx_integration_cases u_mmx_integration_cases (
        .done (done[14])
    );
    exu_system_integration_cases u_system_integration_cases (
        .done (done[15])
    );
    initial begin
        wait (&done);
        $display("PASS exu_tb");
        $finish;
    end

    initial begin
        #1000000;
        $fatal(1, "EXU tests timed out");
    end
endmodule
