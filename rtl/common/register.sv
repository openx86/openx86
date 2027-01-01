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
//  File       : register.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Parameterized synchronous register with write enable and asynchronous
//  active-low reset to a configurable reset value.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable and i_write_data.
//
//  The output interface includes o_data.
//
//  With asynchronous active-low reset and rising-edge clocking, the sequential
//  logic updates register_data.
//
//  Continuous assignments include o_data = register_data.
//
//  Clocked updates include register_data <= P_RESET_VALUE; register_data <=
//  i_write_data.
// ============================================================================

module register #(
    parameter int                    P_WIDTH       = 32,  // Storage width in bits
    parameter logic [P_WIDTH - 1: 0] P_RESET_VALUE = '0   // Reset value loaded on ~rst_n
) (
    // =========================
    // storage interface
    // =========================
    input  logic                     i_write_enable, // Enables write
    input  logic [P_WIDTH - 1: 0]    i_write_data, // Write data
    output logic [P_WIDTH - 1: 0]    o_data, // Output data

    // =========================
    // clock and reset
    // =========================
    input  logic                     clk, // Module clock
    input  logic                     rst_n // Active-low reset
);

    logic [P_WIDTH - 1: 0] register_data;

    // 异步低有效复位加载架构默认复位值；写使能有效时在时钟上升沿锁存写数据
    always_ff @(posedge clk or negedge rst_n) begin : ff_register
        if (~rst_n) begin
            register_data <= P_RESET_VALUE;
        end else if (i_write_enable) begin
            register_data <= i_write_data;
        end
    end

    assign o_data = register_data;

endmodule
