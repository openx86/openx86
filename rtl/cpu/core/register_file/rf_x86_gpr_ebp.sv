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
//  File       : rf_x86_gpr_ebp.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  General-purpose register EBP (32-bit EBP with 16-bit BP view) with
//  independent write enables for each view.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_write_enable_EBP, i_write_enable_BP,
//  i_write_data_EBP and i_write_data_BP.
//
//  The output interface includes o_EBP.
//
//  Continuous assignments include o_EBP = register_data; write_enable =
//  i_write_enable_EBP | i_write_enable_BP.
//
//  The module instantiates register (u_register).
// ============================================================================

module rf_x86_gpr_ebp (
    // Write ports
    input  logic         i_write_enable_EBP, // Write enable ebp
    input  logic         i_write_enable_BP, // Write enable bp
    input  logic [31: 0] i_write_data_EBP, // Write data ebp
    input  logic [15: 0] i_write_data_BP, // Write data bp
    // Read port (natural width)
    output logic [31: 0] o_EBP, // Ebp
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

logic [31: 0] register_data;
logic [31: 0] write_data;
logic         write_enable;

register #(
    .P_WIDTH       (32),
    .P_RESET_VALUE (32'h0)
) u_register (
    .i_write_enable (write_enable),
    .i_write_data   (write_data),
    .o_data         (register_data),
    .clk            (clk),
    .rst_n          (rst_n)
);

assign write_enable = i_write_enable_EBP | i_write_enable_BP;

// 按全宽/16 位/8 位写使能优先级合成下一拍写入数据
always_comb begin : comb_write_data
    write_data = register_data;
    if (i_write_enable_EBP) begin
        write_data = i_write_data_EBP;
    end else if (i_write_enable_BP) begin
        write_data[15: 0] = i_write_data_BP;
    end
end

assign o_EBP = register_data;

endmodule
