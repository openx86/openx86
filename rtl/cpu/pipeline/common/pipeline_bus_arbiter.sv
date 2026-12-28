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
//  File   : pipeline_bus_arbiter.sv
//  Author : Chang Wei <changwei1006@gmail.com>
// ----------------------------------------------------------------------------
//  Overview:
//  Arbitrate the shared data bus.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_eiu_mem_addr, i_eiu_mem_size,
//  i_eiu_mem_valid, i_eiu_mem_wdata, i_eiu_mem_we, i_exu_data_io,
//  i_exu_mem_size, among others.
//
//  The output interface includes o_data_address, o_data_data_write,
//  o_data_io_access, o_data_size, o_data_valid, o_data_write_enable and
//  o_pipe_mem_ready.
//
//  Continuous assignments include o_pipe_mem_ready = i_data_ready &
//  ~i_idu_busy & ~i_slu_busy; o_data_valid = i_slu_busy ? i_slu_bus_valid :
//  i_idu_busy ? i_eiu_mem_valid : i_pipe_mem_valid; o_data_write_enable =
//  i_slu_busy ? i_slu_bus_we : i_idu_busy ? i_eiu_mem_we : i_pipe_mem_we;
//  o_data_address = i_slu_busy ? i_slu_bus_addr : i_idu_busy ? i_eiu_mem_addr
//  : i_pipe_mem_addr; o_data_data_write = i_slu_busy ? i_slu_bus_wdata :
//  i_idu_busy ? i_eiu_mem_wdata : i_pipe_mem_wdata.
// ============================================================================

`include "openx86_defs.h.sv"

module pipeline_bus_arbiter (
    input  logic [31: 0] i_eiu_mem_addr,
    input  logic [1: 0]  i_eiu_mem_size,
    input  logic         i_eiu_mem_valid,
    input  logic [31: 0] i_eiu_mem_wdata,
    input  logic         i_eiu_mem_we,
    input  logic         i_exu_data_io,
    input  logic [1: 0]  i_exu_mem_size,
    input  logic         i_data_ready,
    input  logic         i_idu_busy,
    input  logic [31: 0] i_pipe_mem_addr,
    input  logic         i_pipe_mem_valid,
    input  logic [31: 0] i_pipe_mem_wdata,
    input  logic         i_pipe_mem_we,
    input  logic [31: 0] i_slu_bus_addr,
    input  logic         i_slu_bus_valid,
    input  logic [31: 0] i_slu_bus_wdata,
    input  logic         i_slu_bus_we,
    input  logic         i_slu_busy,
    output logic [31: 0] o_data_address,
    output logic [31: 0] o_data_data_write,
    output logic         o_data_io_access,
    output logic [1: 0]  o_data_size,
    output logic         o_data_valid,
    output logic         o_data_write_enable,
    output logic         o_pipe_mem_ready
);

    assign o_pipe_mem_ready    = i_data_ready & ~i_idu_busy & ~i_slu_busy;
    assign o_data_valid        = i_slu_busy ? i_slu_bus_valid :
                                 i_idu_busy ? i_eiu_mem_valid : i_pipe_mem_valid;
    assign o_data_write_enable = i_slu_busy ? i_slu_bus_we :
                                   i_idu_busy ? i_eiu_mem_we : i_pipe_mem_we;
    assign o_data_address      = i_slu_busy ? i_slu_bus_addr :
                                 i_idu_busy ? i_eiu_mem_addr : i_pipe_mem_addr;
    assign o_data_data_write   = i_slu_busy ? i_slu_bus_wdata :
                                   i_idu_busy ? i_eiu_mem_wdata : i_pipe_mem_wdata;

    // EIU and SLU addresses always refer to memory, even when interrupt
    // delivery takes ownership immediately after a port instruction.
    assign o_data_io_access = i_exu_data_io && !i_idu_busy && !i_slu_busy;
    assign o_data_size      = i_slu_busy ? 2'b10 :
                              (i_idu_busy ? i_eiu_mem_size : i_exu_mem_size);

endmodule
