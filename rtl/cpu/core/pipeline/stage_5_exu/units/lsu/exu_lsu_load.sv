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
//  File       : exu_lsu_load.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  LOAD memory request.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_base, i_displacement, i_pending and
//  i_complete.
//
//  The output interface includes o_address, o_valid and o_write.
//
//  Continuous assignments include o_address = i_base + i_displacement; o_valid
//  = !i_pending && !i_complete; o_write = 1'b0.
//
//  Interface control equations include o_valid = !i_pending && !i_complete.
// ============================================================================

module exu_lsu_load (
    input  logic [31: 0] i_base, // Base
    input  logic [31: 0] i_displacement, // Displacement
    input  logic         i_pending, // Pending
    input  logic         i_complete, // Complete
    output logic [31: 0] o_address, // Output address
    output logic         o_valid, // Indicates a valid transfer
    output logic         o_write // Write
);

    assign o_address = i_base + i_displacement;
    assign o_valid   = !i_pending && !i_complete;
    assign o_write   = 1'b0;
endmodule
