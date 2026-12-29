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
//  File       : rf_x87_fpu_bank.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:09 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Architectural x87 register bank.
// ----------------------------------------------------------------------------
//  Description:
//  Owns eight physical 80-bit stack entries and the 16-bit FCW and FSW.
//  Each stack entry has an independent synchronous write enable. Reset
//  values and control/status semantics are inherited from the leaf registers.
//  Stack index interpretation and TOP updates remain in EXU.
// ============================================================================

module rf_x87_fpu_bank (
    input  logic [7: 0]        i_st_we,
    input  logic [7: 0][79: 0] i_st_wdata,
    output logic [7: 0][79: 0] o_st_data,
    input  logic               i_fcw_we,
    input  logic [15: 0]       i_fcw_wdata,
    output logic [15: 0]       o_fcw,
    input  logic               i_fsw_we,
    input  logic [15: 0]       i_fsw_wdata,
    output logic [15: 0]       o_fsw,
    input  logic               clk,
    input  logic               rst_n
);

    rf_x87_fpu_st0 u_rf_fpu_st0 (
        .i_write_enable (i_st_we[0]),
        .i_write_data   (i_st_wdata[0]),
        .o_data         (o_st_data[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st1 u_rf_fpu_st1 (
        .i_write_enable (i_st_we[1]),
        .i_write_data   (i_st_wdata[1]),
        .o_data         (o_st_data[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st2 u_rf_fpu_st2 (
        .i_write_enable (i_st_we[2]),
        .i_write_data   (i_st_wdata[2]),
        .o_data         (o_st_data[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st3 u_rf_fpu_st3 (
        .i_write_enable (i_st_we[3]),
        .i_write_data   (i_st_wdata[3]),
        .o_data         (o_st_data[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st4 u_rf_fpu_st4 (
        .i_write_enable (i_st_we[4]),
        .i_write_data   (i_st_wdata[4]),
        .o_data         (o_st_data[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st5 u_rf_fpu_st5 (
        .i_write_enable (i_st_we[5]),
        .i_write_data   (i_st_wdata[5]),
        .o_data         (o_st_data[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st6 u_rf_fpu_st6 (
        .i_write_enable (i_st_we[6]),
        .i_write_data   (i_st_wdata[6]),
        .o_data         (o_st_data[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_st7 u_rf_fpu_st7 (
        .i_write_enable (i_st_we[7]),
        .i_write_data   (i_st_wdata[7]),
        .o_data         (o_st_data[7]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_fcw u_rf_fpu_fcw (
        .i_write_enable (i_fcw_we),
        .i_write_data   (i_fcw_wdata),
        .o_data         (o_fcw),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x87_fpu_fsw u_rf_fpu_fsw (
        .i_write_enable (i_fsw_we),
        .i_write_data   (i_fsw_wdata),
        .o_data         (o_fsw),
        .clk            (clk),
        .rst_n          (rst_n)
    );
endmodule
