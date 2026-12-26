// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : isa_test_ldmxcsr_reserved_real_tb.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : End-to-end LDMXCSR reserved_real tests
// ----------------------------------------------------------------------------
//  Module Overview:
//  End-to-end ISA regression for LDMXCSR reserved_real: runs encoded
//  instruction vectors through cpu_core and checks GPR, EFLAGS and memory
//  results.
// ============================================================================

`timescale 1ns/1ns
module isa_test_ldmxcsr_reserved_real_tb;
    `include "tb/cpu/isa/isa_test_harness.svh"
    logic [2721: 0] vectors [0: 4];
    string labels [0: 4];

    initial begin
        clk = 1'b0;
        rst_n = 1'b0;
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x34], ax
        // mov ax, cs
        // mov word ptr [0x36], ax
        // mov dword ptr [0x224], 0x1f80
        // ldmxcsr [0x224]
        // mov dword ptr [0x220], 0
        // mov bx, 0
        // stc
        // faulting: ldmxcsr [0x220]
        // after_load: stmxcsr [0x200]
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_load-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[0] = 2722'hffffffff0000000000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb02001eae0f022016ae0ff90000bb00000000022006c766022416ae0f00001f80022406c7660036a3c88c0034a3003305580000e80800bc00020043;
        labels[0] = "value_00000000_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x34], ax
        // mov ax, cs
        // mov word ptr [0x36], ax
        // mov dword ptr [0x224], 0x1f80
        // ldmxcsr [0x224]
        // mov dword ptr [0x220], 8064
        // mov bx, 0
        // stc
        // faulting: ldmxcsr [0x220]
        // after_load: stmxcsr [0x200]
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_load-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[1] = 2722'hffffffff00001f8000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb02001eae0f022016ae0ff90000bb00001f80022006c766022416ae0f00001f80022406c7660036a3c88c0034a3003305580000e80800bc00020043;
        labels[1] = "value_00001f80_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x34], ax
        // mov ax, cs
        // mov word ptr [0x36], ax
        // mov dword ptr [0x224], 0x1f80
        // ldmxcsr [0x224]
        // mov dword ptr [0x220], 65535
        // mov bx, 0
        // stc
        // faulting: ldmxcsr [0x220]
        // after_load: stmxcsr [0x200]
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_load-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[2] = 2722'hffffffff0000ffff00000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb02001eae0f022016ae0ff90000bb0000ffff022006c766022416ae0f00001f80022406c7660036a3c88c0034a3003305580000e80800bc00020043;
        labels[2] = "value_0000ffff_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x34], ax
        // mov ax, cs
        // mov word ptr [0x36], ax
        // mov dword ptr [0x224], 0x1f80
        // ldmxcsr [0x224]
        // mov dword ptr [0x220], 65536
        // mov bx, 0
        // stc
        // faulting: ldmxcsr [0x220]
        // after_load: stmxcsr [0x200]
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_load-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[3] = 2722'hffffffff00001f8000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff000012340000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb02001eae0f022016ae0ff90000bb00010000022006c766022416ae0f00001f80022406c7660036a3c88c0034a3003305580000e80800bc00020043;
        labels[3] = "value_00010000_mode0";
        // mov sp, 0x800
        // call here
        // here: pop ax
        // add ax, handler-here
        // mov word ptr [0x34], ax
        // mov ax, cs
        // mov word ptr [0x36], ax
        // mov dword ptr [0x224], 0x1f80
        // ldmxcsr [0x224]
        // mov dword ptr [0x220], 2147491712
        // mov bx, 0
        // stc
        // faulting: ldmxcsr [0x220]
        // after_load: stmxcsr [0x200]
        // jmp done
        // handler: mov bp, sp
        // add word ptr [bp], after_load-faulting
        // mov bx, 0x1234
        // iret
        // done:
        vectors[4] = 2722'hffffffff00001f8000000001000000010000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffff000012340000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000cf1234bb05004683e5890aeb02001eae0f022016ae0ff90000bb80001f80022006c766022416ae0f00001f80022406c7660036a3c88c0034a3003305580000e80800bc00020043;
        labels[4] = "value_80001f80_mode0";
        for (int i = 0; i < 5; i++)
            run_vector(vectors[i], labels[i]);
        $display("isa_test_ldmxcsr_reserved_real_tb PASS");
        $finish;
    end
endmodule
