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
//  File       : segment_descriptor_decode_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:11 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify descriptor unpacking.
// ----------------------------------------------------------------------------
//  Description:
//  Checks high and low address/limit bits and protection fields.
// ============================================================================

`timescale 1ns/1ps
module segment_descriptor_decode_tb;
    logic [31: 0] base;
    logic [19: 0] limit;
    logic [ 1: 0] dpl;
    logic         present, granularity, operation_size, writable, executable, avl, seg_type;
    wire segment_descriptor_pkg::segment_descriptor_t dut_fields =
        segment_descriptor_pkg::decode_segment_descriptor(64'h5678_BCDE_12DA_D234);
    assign base = dut_fields.base;
    assign limit = dut_fields.limit;
    assign present = dut_fields.present;
    assign dpl = dut_fields.privilege_level;
    assign avl = dut_fields.available_field;
    assign seg_type = dut_fields.segment_type;
    assign granularity = dut_fields.granularity;
    assign operation_size = dut_fields.default_operation_size;
    assign executable = dut_fields.executable;
    assign writable = dut_fields.writable_readable;

    initial begin
        #1;
        if (base !== 32'h1234_5678 || limit !== 20'hABCDE || dpl !== 2'b10 ||
            !present || !granularity || !operation_size || !writable || executable || !avl || !seg_type)
            $fatal(1, "FAIL: descriptor unpacking");
        $display("segment_descriptor_decode_tb PASS");
        $finish;
    end
endmodule
