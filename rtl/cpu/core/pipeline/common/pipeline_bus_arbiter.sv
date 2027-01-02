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
//  File       : pipeline_bus_arbiter.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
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
    input  logic [31: 0] i_eiu_mem_addr, // Interrupt delivery unit memory address
    input  logic [1: 0]  i_eiu_mem_size, // Interrupt delivery unit memory size
    input  logic         i_eiu_mem_valid, // Indicates a valid interrupt delivery unit memory transfer
    input  logic [31: 0] i_eiu_mem_wdata, // Interrupt delivery unit memory write data
    input  logic         i_eiu_mem_we, // Interrupt delivery unit memory write enable
    input  logic         i_exu_data_io, // Execution unit data I/O
    input  logic [1: 0]  i_exu_mem_size, // Execution unit memory size
    input  logic         i_data_ready, // Indicates readiness for data
    input  logic         i_idu_busy, // Indicates idu is busy
    input  logic [31: 0] i_pipe_mem_addr, // Pipe memory address
    input  logic         i_pipe_mem_valid, // Indicates a valid pipe memory transfer
    input  logic [31: 0] i_pipe_mem_wdata, // Pipe memory write data
    input  logic         i_pipe_mem_we, // Pipe memory write enable
    input  logic [31: 0] i_slu_bus_addr, // Slu bus address
    input  logic         i_slu_bus_valid, // Indicates a valid slu bus transfer
    input  logic [31: 0] i_slu_bus_wdata, // Slu bus write data
    input  logic         i_slu_bus_we, // Slu bus write enable
    input  logic         i_slu_busy, // Indicates slu is busy
    output logic [31: 0] o_data_address, // Data address
    output logic [31: 0] o_data_data_write, // Data write data
    output logic         o_data_io_access, // Data I/O access
    output logic [1: 0]  o_data_size, // Data size
    output logic         o_data_valid, // Indicates a valid data transfer
    output logic         o_data_write_enable, // Enables data write
    output logic         o_pipe_mem_ready // Indicates readiness for pipe memory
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
