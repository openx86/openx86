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
//  File       : exu_x87_fistp16.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  FISTP16 memory or state request.
// ----------------------------------------------------------------------------
//  Description:
//  The output interface includes o_req.
// ============================================================================

`include "exu_common.h.sv"

module exu_x87_fistp16 (
    output exu_x87_mem_req_t  o_req //  request
);

    always_comb begin
        o_req          = '0;
        o_req.store    = 1'b1;
        o_req.pop      = 1'b1;
        o_req.int_mode = 1'b1;
        o_req.int16    = 1'b1;
    end

endmodule
