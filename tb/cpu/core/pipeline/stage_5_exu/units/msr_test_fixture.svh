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
//  File       : msr_test_fixture.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  MSR test fixture.
// ----------------------------------------------------------------------------
//  Description:
//  Connects individual register modules to the EXU MSR selector for simulation.
// ============================================================================

module msr_test_fixture (
    input logic i_valid, i_write,
    input logic [31: 0] i_address, i_eax, i_edx,
    input logic [63: 0] i_tsc,
    input logic i_pmc_user,
    output logic o_pmc_valid,
    output logic [63: 0] o_pmc_data,
    output logic o_address_valid,
    output logic [31: 0] o_eax, o_edx, o_sysenter_cs, o_sysenter_esp, o_sysenter_eip,
    input logic clk, rst_n
);
    logic [1: 0][39: 0] sr_msr_pmc;
    logic [1: 0][31: 0] sr_msr_event_select;
    logic [63: 0] sr_msr_sysenter_cs;
    logic [63: 0] sr_msr_sysenter_esp;
    logic [63: 0] sr_msr_sysenter_eip;
    logic [63: 0] sr_msr_pat;
    logic [63: 0] sr_msr_mtrrdef;
    logic [7: 0][63: 0] sr_msr_mtrr_base;
    logic [7: 0][63: 0] sr_msr_mtrr_mask;
    logic [63: 0] sr_msr_wdata;
    assign sr_msr_wdata = {i_edx, i_eax};
    rf_x86_pmc0 u_rf_pmc0 (
        .i_enable       ((sr_msr_event_select[0][22] && (sr_msr_event_select[0][7: 0] == 8'h79) && (i_pmc_user ? sr_msr_event_select[0][16] : sr_msr_event_select[0][17]))),
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h000000c1))),
        .i_write_data   (sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_pmc[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_evtsel0 u_rf_evtsel0 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000186))),
        .i_write_data   (sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_event_select[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_pmc1 u_rf_pmc1 (
        .i_enable       ((sr_msr_event_select[1][22] && (sr_msr_event_select[1][7: 0] == 8'h79) && (i_pmc_user ? sr_msr_event_select[1][16] : sr_msr_event_select[1][17]))),
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h000000c2))),
        .i_write_data   (sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_pmc[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_evtsel1 u_rf_evtsel1 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000187))),
        .i_write_data   (sr_msr_wdata[31: 0]),
        .o_data         (sr_msr_event_select[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_sysenter_cs u_rf_msr_sysenter_cs (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000174))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_sysenter_cs),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_sysenter_esp u_rf_msr_sysenter_esp (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000175))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_sysenter_esp),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_sysenter_eip u_rf_msr_sysenter_eip (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000176))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_sysenter_eip),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_pat u_rf_msr_pat (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000277))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_pat),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrrdef u_rf_msr_mtrrdef (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h000002ff))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrrdef),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base0 u_rf_mtrr_base0 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000200))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask0 u_rf_mtrr_mask0 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000201))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[0]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base1 u_rf_mtrr_base1 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000202))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask1 u_rf_mtrr_mask1 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000203))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[1]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base2 u_rf_mtrr_base2 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000204))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask2 u_rf_mtrr_mask2 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000205))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[2]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base3 u_rf_mtrr_base3 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000206))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask3 u_rf_mtrr_mask3 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000207))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[3]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base4 u_rf_mtrr_base4 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000208))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask4 u_rf_mtrr_mask4 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h00000209))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[4]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base5 u_rf_mtrr_base5 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h0000020a))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask5 u_rf_mtrr_mask5 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h0000020b))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[5]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base6 u_rf_mtrr_base6 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h0000020c))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask6 u_rf_mtrr_mask6 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h0000020d))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[6]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_base7 u_rf_mtrr_base7 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h0000020e))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_base[7]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    rf_x86_msr_mtrr_mask7 u_rf_mtrr_mask7 (
        .i_write_enable (((i_valid && i_write) && (i_address == 32'h0000020f))),
        .i_write_data   (sr_msr_wdata),
        .o_data         (sr_msr_mtrr_mask[7]),
        .clk            (clk),
        .rst_n          (rst_n)
    );

    exu_msr dut (
        .i_write                (i_write),
        .i_address              (i_address),
        .i_tsc                  (i_tsc),
        .i_pmc                  (sr_msr_pmc),
        .i_event_select         (sr_msr_event_select),
        .i_sysenter_cs          (sr_msr_sysenter_cs),
        .i_sysenter_esp         (sr_msr_sysenter_esp),
        .i_sysenter_eip         (sr_msr_sysenter_eip),
        .i_pat                  (sr_msr_pat),
        .i_mtrrdef              (sr_msr_mtrrdef),
        .i_mtrr_base            (sr_msr_mtrr_base),
        .i_mtrr_mask            (sr_msr_mtrr_mask),
        .o_pmc_valid            (o_pmc_valid),
        .o_pmc_data             (o_pmc_data),
        .o_address_valid        (o_address_valid),
        .o_eax                  (o_eax),
        .o_edx                  (o_edx),
        .o_sysenter_cs          (o_sysenter_cs),
        .o_sysenter_esp         (o_sysenter_esp),
        .o_sysenter_eip         (o_sysenter_eip)
    );
endmodule
