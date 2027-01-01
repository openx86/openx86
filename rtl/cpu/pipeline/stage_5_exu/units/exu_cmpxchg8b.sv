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
//  File       : exu_cmpxchg8b.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  CMPXCHG8B comparison and store selection.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_accumulator, i_source and i_memory.
//
//  The output interface includes o_equal and o_store_data.
//
//  Continuous assignments include o_equal = i_accumulator == i_memory;
//  o_store_data = o_equal ? i_source : i_memory.
// ============================================================================

module exu_cmpxchg8b (
    input  logic [63: 0] i_accumulator, // Accumulator
    input  logic [63: 0] i_source, // Source
    input  logic [63: 0] i_memory, // Memory
    output logic         o_equal, // Equal
    output logic [63: 0] o_store_data // Store data
);

    assign o_equal      = i_accumulator == i_memory;
    assign o_store_data = o_equal ? i_source : i_memory;
endmodule
