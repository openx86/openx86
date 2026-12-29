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
//  File       : emu_cycle_capture_pkg.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 03:32:09 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Simulation-only cycle recording DPI interface
// ----------------------------------------------------------------------------
//  Description:
//  Simulation-only cycle recording DPI interface
// ============================================================================

package emu_cycle_capture_pkg;
    import "DPI-C" function int emu_cycle_begin_soc(
        input string            path,
        input string            schema,
        input logic  [  8191:0] state,
        input logic  [    31:0] ram         [],
        input logic  [     7:0] vram        [],
        input logic  [     7:0] rom         [],
        input logic  [     7:0] shadow      [],
        input logic  [131071:0] shadow_valid,
        input bit               ram_present
    );
    import "DPI-C" function int emu_cycle_begin_vga(
        input string          path,
        input string          schema,
        input logic  [8191:0] state,
        input logic  [   7:0] vram  []
    );
    import "DPI-C" function int emu_cycle_write(
        input int unsigned kind,
        input int unsigned offset,
        input int unsigned size,
        input int unsigned value
    );
    import "DPI-C" function int emu_cycle_reset_bios();
    import "DPI-C" function int emu_cycle_replace_vram(input logic [7:0] vram[]);
    import "DPI-C" function int emu_cycle_advance(
        input longint unsigned          cycle,
        input logic            [8191:0] state
    );
    import "DPI-C" function int emu_cycle_end();
endpackage
