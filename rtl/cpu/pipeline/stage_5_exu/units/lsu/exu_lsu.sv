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
//  File       : exu_lsu.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2027-01-01 22:35:57 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Select the load or store request.
// ----------------------------------------------------------------------------
//  Description:
//  The load request is suppressed while pending or complete. Stores provide
//  the address and data directly. The request selection is combinational.
// ============================================================================

module exu_lsu (
    input  logic         i_store,
    input  logic [31: 0] i_base,
    input  logic [31: 0] i_displacement,
    input  logic [31: 0] i_data,
    input  logic         i_pending,
    input  logic         i_complete,
    output logic [31: 0] o_address,
    output logic         o_valid,
    output logic         o_write,
    output logic [31: 0] o_data
);
    logic [31: 0] load_address, store_address, store_data;
    logic load_valid, load_write, store_valid, store_write;
    exu_lsu_load u_load (
        .i_base         (i_base),
        .i_displacement (i_displacement),
        .i_pending      (i_pending),
        .i_complete     (i_complete),
        .o_address      (load_address),
        .o_valid        (load_valid),
        .o_write        (load_write)
    );
    exu_lsu_store u_store (
        .i_base         (i_base),
        .i_displacement (i_displacement),
        .i_data         (i_data),
        .o_address      (store_address),
        .o_valid        (store_valid),
        .o_write        (store_write),
        .o_data         (store_data)
    );
    assign o_address = i_store ? store_address : load_address;
    assign o_valid   = i_store ? store_valid : load_valid;
    assign o_write   = i_store ? store_write : load_write;
    assign o_data    = i_store ? store_data : 32'd0;
endmodule
