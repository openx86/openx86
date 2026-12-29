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
//  File       : emu_trace_pkg.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-26 16:20:09 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Tab-separated trace protocol shared by emulator testbenches
// ----------------------------------------------------------------------------
//  Description:
//  Tab-separated trace protocol shared by emulator testbenches
// ============================================================================
//  Package Overview:
//  Emulator testbenches call these tasks to emit timeline telemetry into
//  <EMU_RUN_DIR>/trace.log. The Python backend merges trace.log, frames.log and
//  the VGA frame dumps into a recording manifest consumed by the GUI.
//
//  Line formats (fields separated by TAB):
//    META  <key> <value>
//    MARK  <cycle> <kind> <title> <detail>
//    INFO  <cycle> <key> <value>
//    UART  <cycle> <hex byte>
//    UART_RX <cycle> <hex byte>
//    KEY   <cycle> <PS/2 scancode byte>
//    RUN   <total_cycles> <verdict> <summary>
// ============================================================================

package emu_trace_pkg;

    string g_run_dir;
    integer g_trace_fd;
    bit g_trace_ready;

    // Functional block: Open trace.log in the run directory selected by +EMU_RUN_DIR.
    task automatic emu_trace_open(input string tb_name, input int clock_hz, input int frame_width,
                                  input int frame_height);
        g_trace_ready = 1'b0;
        if (!$value$plusargs("EMU_RUN_DIR=%s", g_run_dir)) begin
            g_run_dir = "emulator/runs/manual";
        end
        g_trace_fd = $fopen({g_run_dir, "/trace.log"}, "w");
        if (g_trace_fd == 0) begin
            $display("emulator_trace: FAIL cannot open %s/trace.log", g_run_dir);
            $finish;
        end
        g_trace_ready = 1'b1;
        $fdisplay(g_trace_fd, "META\ttb\t%s", tb_name);
        $fdisplay(g_trace_fd, "META\tclock_hz\t%0d", clock_hz);
        $fdisplay(g_trace_fd, "META\tframe_width\t%0d", frame_width);
        $fdisplay(g_trace_fd, "META\tframe_height\t%0d", frame_height);
        $fdisplay(g_trace_fd, "META\tpixel_format\trgb444");
        $fflush(g_trace_fd);
    endtask

    // Functional block: Emit one timeline marker (checkpoint, milestone, note).
    task automatic emu_mark(input int cycle, input string kind, input string title,
                            input string detail);
        if (g_trace_ready) begin
            $fdisplay(g_trace_fd, "MARK\t%0d\t%s\t%s\t%s", cycle, kind, title, detail);
            $fflush(g_trace_fd);
        end
    endtask

    // Functional block: Emit one snapshot key/value pair at a cycle.
    task automatic emu_info(input int cycle, input string key, input string value);
        if (g_trace_ready) begin
            $fdisplay(g_trace_fd, "INFO\t%0d\t%s\t%s", cycle, key, value);
        end
    endtask

    // Functional block: Emit one captured UART byte with its cycle timestamp.
    task automatic emu_uart(input int cycle, input logic [7:0] data);
        if (g_trace_ready) begin
            $fdisplay(g_trace_fd, "UART\t%0d\t%02x", cycle, data);
            $fflush(g_trace_fd);
        end
    endtask

    task automatic emu_key(input int cycle, input logic [7:0] data);
        if (g_trace_ready) begin
            $fdisplay(g_trace_fd, "KEY\t%0d\t%02x", cycle, data);
            $fflush(g_trace_fd);
        end
    endtask

    // Functional block: Flush buffered INFO lines (call once per snapshot).
    task automatic emu_trace_flush();
        if (g_trace_ready) begin
            $fflush(g_trace_fd);
        end
    endtask

    // Functional block: Emit the final run summary before $finish.
    task automatic emu_finish(input int total_cycles, input string verdict, input string summary);
        if (g_trace_ready) begin
            $fdisplay(g_trace_fd, "RUN\t%0d\t%s\t%s", total_cycles, verdict, summary);
            $fflush(g_trace_fd);
        end
    endtask

endpackage
