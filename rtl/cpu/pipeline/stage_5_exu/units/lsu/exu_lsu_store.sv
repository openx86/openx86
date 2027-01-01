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
//  File       : exu_lsu_store.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  STORE memory request.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_base, i_displacement and i_data.
//
//  The output interface includes o_address, o_valid, o_write and o_data.
//
//  Continuous assignments include o_address = i_base + i_displacement; o_valid
//  = 1'b1; o_write = 1'b1; o_data = i_data.
//
//  Interface control equations include o_valid = 1'b1.
// ============================================================================

module exu_lsu_store (
    input  logic [31: 0] i_base, // Base
    input  logic [31: 0] i_displacement, // Displacement
    input  logic [31: 0] i_data, // Input data
    output logic [31: 0] o_address, // Output address
    output logic         o_valid, // Indicates a valid transfer
    output logic         o_write, // Write
    output logic [31: 0] o_data // Output data
);

    assign o_address = i_base + i_displacement;
    assign o_valid   = 1'b1;
    assign o_write   = 1'b1;
    assign o_data    = i_data;
endmodule
