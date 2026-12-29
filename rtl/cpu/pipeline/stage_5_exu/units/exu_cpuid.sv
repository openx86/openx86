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
//  File       : exu_cpuid.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-28 11:58:18 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  CPUID execution unit reporting leaf 0 and leaf 1 feature information for
//  the custom P6-class identity.
// ----------------------------------------------------------------------------
//  Description:
//  The input interface includes i_eax_in and i_ecx_in.
//
//  The output interface includes o_eax, o_ebx, o_ecx and o_edx.
//
//  Selection logic uses case decoding on i_eax_in.
//
//  Continuous assignments include unused_ecx = |i_ecx_in; vendor_ebx =
//  32'h6E65704F; vendor_edx = 32'h2D363858; vendor_ecx = 32'h65657246.
//
//  Return CPUID vendor, version, and feature leaves for the requested EAX
//  input value.
//
//  Return CPUID vendor, version, and feature leaves for the requested EAX
//  input value.
// ============================================================================

`include "openx86_defs.h.sv"

module exu_cpuid (
    input  logic [31: 0] i_eax_in,
    input  logic [31: 0] i_ecx_in,
    output logic [31: 0] o_eax,
    output logic [31: 0] o_ebx,
    output logic [31: 0] o_ecx,
    output logic [31: 0] o_edx
);

    logic [31: 0] vendor_ebx;
    logic [31: 0] vendor_edx;
    logic [31: 0] vendor_ecx;
    logic [31: 0] feature_edx;
    logic [31: 0] version_eax;

    // Unused on leaf 1; keep port for future leaves
    // verilator lint_off UNUSEDSIGNAL
    logic unused_ecx;
    assign unused_ecx = |i_ecx_in;
    // verilator lint_on UNUSEDSIGNAL

    assign vendor_ebx = 32'h6E65704F; // "Open"
    assign vendor_edx = 32'h2D363858; // "X86-"
    assign vendor_ecx = 32'h65657246; // "Free"

    // Standard leaf-1 EAX: {ExtFamily, ExtModel, Type, Family, Model, Stepping}
    assign version_eax = {
        4'b0,
        `cpuid_extended_family_id,
        `cpuid_extended_model_id,
        2'b00,
        `cpuid_processor_type,
        `cpuid_family_id,
        `cpuid_model_id,
        `cpuid_stepping_id
    };

    // Intel CPUID.1 EDX bit layout (bit0 = FPU)
    assign feature_edx = {
        `cpuid_feature_pbe,     // 31
        `cpuid_feature_ia64,    // 30
        `cpuid_feature_tm,      // 29
        `cpuid_feature_htt,     // 28
        1'b0,                   // 27 self-snoop
        1'b0,                   // 26 SSE2
        1'b0,                   // 25 SSE
        `cpuid_feature_fxsr,    // 24
        `cpuid_feature_mmx,     // 23
        `cpuid_feature_acpi,    // 22
        `cpuid_feature_ds,      // 21
        1'b0,                   // 20 reserved
        `cpuid_feature_clfsh,   // 19
        `cpuid_feature_psn,     // 18
        `cpuid_feature_pse36,   // 17
        `cpuid_feature_pat,     // 16
        `cpuid_feature_cmov,    // 15
        `cpuid_feature_mca,     // 14
        `cpuid_feature_pge,     // 13
        `cpuid_feature_mtrr,    // 12
        `cpuid_feature_sep,     // 11
        1'b0,                   // 10 reserved
        `cpuid_feature_apic,    // 9
        `cpuid_feature_cx8,     // 8
        `cpuid_feature_mce,     // 7
        `cpuid_feature_pae,     // 6
        `cpuid_feature_msr,     // 5
        `cpuid_feature_tsc,     // 4
        `cpuid_feature_pse,     // 3
        `cpuid_feature_de,      // 2
        `cpuid_feature_vme,     // 1
        `cpuid_feature_fpu      // 0
    };

    // Functional block: Return CPUID vendor, version, and feature leaves for the requested EAX input value.
    always_comb begin
        o_eax = 32'd0;
        o_ebx = 32'd0;
        o_ecx = 32'd0;
        o_edx = 32'd0;
        unique case (i_eax_in)
            32'd0: begin
                o_eax = `cpuid_max_EAX;
                o_ebx = vendor_ebx;
                o_ecx = vendor_ecx;
                o_edx = vendor_edx;
            end
            32'd1: begin
                o_eax = version_eax;
                o_ebx = 32'd0;
                o_ecx = 32'd0;
                o_edx = feature_edx;
            end
            default: begin
                o_eax = 32'd0;
                o_ebx = 32'd0;
                o_ecx = 32'd0;
                o_edx = 32'd0;
            end
        endcase
    end

endmodule
