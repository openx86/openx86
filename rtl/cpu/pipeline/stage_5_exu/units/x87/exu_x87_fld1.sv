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
//  File       : exu_x87_fld1.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  FLD1 constant load.
// ----------------------------------------------------------------------------
//  Description:
//  The output interface includes o_value.
//
//  Continuous assignments include o_value = 80'h3fff_8000_0000_0000_0000.
// ============================================================================

module exu_x87_fld1 (
    output logic [79: 0] o_value // Value
);

    assign o_value = 80'h3fff_8000_0000_0000_0000;

endmodule
