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
//  File       : rf_x86_gpr_bank.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 17:15:09 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Architectural general-purpose register bank.
// ----------------------------------------------------------------------------
//  Description:
//  Holds EAX, ECX, EDX, EBX, ESP, EBP, ESI and EDI in x86 register-index
//  order. Separate write-enable and data lanes represent dword, word and
//  low/high byte writes. Only the first four registers have byte aliases.
//  Existing register modules retain their subregister write priority and
//  synchronous write, asynchronous-read semantics and reset values.
// ============================================================================

module rf_x86_gpr_bank (
    input  logic [7: 0]        i_write_enable_dword,
    input  logic [7: 0][31: 0] i_write_data_dword,
    input  logic [7: 0]        i_write_enable_word,
    input  logic [7: 0][15: 0] i_write_data_word,
    input  logic [3: 0]        i_write_enable_low,
    input  logic [3: 0][7: 0]  i_write_data_low,
    input  logic [3: 0]        i_write_enable_high,
    input  logic [3: 0][7: 0]  i_write_data_high,
    output logic [7: 0][31: 0] o_data,
    input  logic               clk,
    input  logic               rst_n
);

    rf_x86_gpr_eax u_rf_gpr_eax (
        .i_write_enable_EAX (i_write_enable_dword[0]),
        .i_write_enable_AX  (i_write_enable_word[0]),
        .i_write_enable_AL  (i_write_enable_low[0]),
        .i_write_enable_AH  (i_write_enable_high[0]),
        .i_write_data_EAX   (i_write_data_dword[0]),
        .i_write_data_AX    (i_write_data_word[0]),
        .i_write_data_AL    (i_write_data_low[0]),
        .i_write_data_AH    (i_write_data_high[0]),
        .o_EAX              (o_data[0]),
        .o_AX               (),
        .o_AH               (),
        .o_AL               (),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_ecx u_rf_gpr_ecx (
        .i_write_enable_ECX (i_write_enable_dword[1]),
        .i_write_enable_CX  (i_write_enable_word[1]),
        .i_write_enable_CL  (i_write_enable_low[1]),
        .i_write_enable_CH  (i_write_enable_high[1]),
        .i_write_data_ECX   (i_write_data_dword[1]),
        .i_write_data_CX    (i_write_data_word[1]),
        .i_write_data_CL    (i_write_data_low[1]),
        .i_write_data_CH    (i_write_data_high[1]),
        .o_ECX              (o_data[1]),
        .o_CX               (),
        .o_CH               (),
        .o_CL               (),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_edx u_rf_gpr_edx (
        .i_write_enable_EDX (i_write_enable_dword[2]),
        .i_write_enable_DX  (i_write_enable_word[2]),
        .i_write_enable_DL  (i_write_enable_low[2]),
        .i_write_enable_DH  (i_write_enable_high[2]),
        .i_write_data_EDX   (i_write_data_dword[2]),
        .i_write_data_DX    (i_write_data_word[2]),
        .i_write_data_DL    (i_write_data_low[2]),
        .i_write_data_DH    (i_write_data_high[2]),
        .o_EDX              (o_data[2]),
        .o_DX               (),
        .o_DH               (),
        .o_DL               (),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_ebx u_rf_gpr_ebx (
        .i_write_enable_EBX (i_write_enable_dword[3]),
        .i_write_enable_BX  (i_write_enable_word[3]),
        .i_write_enable_BL  (i_write_enable_low[3]),
        .i_write_enable_BH  (i_write_enable_high[3]),
        .i_write_data_EBX   (i_write_data_dword[3]),
        .i_write_data_BX    (i_write_data_word[3]),
        .i_write_data_BL    (i_write_data_low[3]),
        .i_write_data_BH    (i_write_data_high[3]),
        .o_EBX              (o_data[3]),
        .o_BX               (),
        .o_BH               (),
        .o_BL               (),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_esp u_rf_gpr_esp (
        .i_write_enable_ESP (i_write_enable_dword[4]),
        .i_write_enable_SP  (i_write_enable_word[4]),
        .i_write_data_ESP   (i_write_data_dword[4]),
        .i_write_data_SP    (i_write_data_word[4]),
        .o_ESP              (o_data[4]),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_ebp u_rf_gpr_ebp (
        .i_write_enable_EBP (i_write_enable_dword[5]),
        .i_write_enable_BP  (i_write_enable_word[5]),
        .i_write_data_EBP   (i_write_data_dword[5]),
        .i_write_data_BP    (i_write_data_word[5]),
        .o_EBP              (o_data[5]),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_esi u_rf_gpr_esi (
        .i_write_enable_ESI (i_write_enable_dword[6]),
        .i_write_enable_SI  (i_write_enable_word[6]),
        .i_write_data_ESI   (i_write_data_dword[6]),
        .i_write_data_SI    (i_write_data_word[6]),
        .o_ESI              (o_data[6]),
        .clk                (clk),
        .rst_n              (rst_n)
    );

    rf_x86_gpr_edi u_rf_gpr_edi (
        .i_write_enable_EDI (i_write_enable_dword[7]),
        .i_write_enable_DI  (i_write_enable_word[7]),
        .i_write_data_EDI   (i_write_data_dword[7]),
        .i_write_data_DI    (i_write_data_word[7]),
        .o_EDI              (o_data[7]),
        .clk                (clk),
        .rst_n              (rst_n)
    );
endmodule
