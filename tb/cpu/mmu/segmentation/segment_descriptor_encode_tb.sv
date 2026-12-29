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
//  File       : segment_descriptor_encode_tb.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:11 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Verify descriptor packing.
// ----------------------------------------------------------------------------
//  Description:
//  Checks the complete internal descriptor bit layout.
// ============================================================================

`timescale 1ns/1ps
module segment_descriptor_encode_tb;
    logic [63: 0] descriptor;
    segment_descriptor_encode dut (
        .i_base                                     (32'h1234_5678),
        .i_limit                                    (20'hABCDE),
        .i_present                                  (1'b1),
        .i_privilege_level                          (2'b10),
        .i_available_field                          (1'b1),
        .i_descriptor_type                          (1'b1),
        .i_data_or_code_granularity                 (1'b1),
        .i_data_or_code_default_operation_size      (1'b1),
        .i_data_or_code_executable                  ('0),
        .i_data_expansion_direction_code_conforming ('0),
        .i_data_writable_code_readable              (1'b1),
        .i_data_or_code_accessed                    ('0),
        .o_descriptor                               (descriptor)
    );

    initial begin
        #1;
        if (descriptor !== 64'h5678_BCDE_12DA_D234)
            $fatal(1, "FAIL: descriptor packing %h", descriptor);
        $display("segment_descriptor_encode_tb PASS");
        $finish;
    end
endmodule
