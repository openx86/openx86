#!/usr/bin/env python3
"""Architectural x86 bit-field definitions for the replay register inspector."""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class BitField:
    """A named field spanning ``width`` bits starting at bit ``lsb``."""

    name: str
    lsb: int
    width: int
    description: str


@dataclass(frozen=True)
class RegisterLayout:
    """Named bit layout for an architectural register."""

    key: str
    title: str
    width: int
    fields: tuple[BitField, ...]


def _fields(*items: tuple[str, int, int, str]) -> tuple[BitField, ...]:
    return tuple(BitField(name, lsb, width, desc) for name, lsb, width, desc in items)


EFLAGS = RegisterLayout(
    "cpu.eflags",
    "EFLAGS",
    32,
    _fields(
        ("CF", 0, 1, "Carry Flag: set when an arithmetic operation carries or borrows out of the most-significant bit."),
        ("PF", 2, 1, "Parity Flag: set when the low byte of the result has an even number of set bits."),
        ("AF", 4, 1, "Auxiliary Carry Flag: set when a carry or borrow occurs out of bit 3."),
        ("ZF", 6, 1, "Zero Flag: set when the arithmetic or logical result is zero."),
        ("SF", 7, 1, "Sign Flag: equal to the most-significant bit of the result."),
        ("TF", 8, 1, "Trap Flag: enables single-step debugging exceptions when set."),
        ("IF", 9, 1, "Interrupt Enable Flag: permits maskable hardware interrupts when set."),
        ("DF", 10, 1, "Direction Flag: selects auto-decrement (1) or auto-increment (0) for string operations."),
        ("OF", 11, 1, "Overflow Flag: set when a signed arithmetic result overflows."),
        ("IOPL", 12, 2, "I/O Privilege Level: two-bit current I/O privilege level (0-3)."),
        ("NT", 14, 1, "Nested Task: indicates the current task is linked to a parent task."),
        ("RF", 16, 1, "Resume Flag: suppresses debug faults for one instruction after a debug exception."),
        ("VM", 17, 1, "Virtual-8086 Mode: enables virtual-8086 mode when set."),
        ("AC", 18, 1, "Alignment Check: enables alignment checking at privilege level 3 when set."),
        ("VIF", 19, 1, "Virtual Interrupt Flag: virtual image of IF in virtual-8086 mode."),
        ("VIP", 20, 1, "Virtual Interrupt Pending: indicates a pending virtual interrupt."),
        ("ID", 21, 1, "Identification Flag: indicates support for the CPUID instruction."),
    ),
)

CR0 = RegisterLayout(
    "cpu.cr0",
    "CR0",
    32,
    _fields(
        ("PE", 0, 1, "Protected Mode Enable: switches the processor into protected mode when set."),
        ("MP", 1, 1, "Monitor Coprocessor: controls WAIT instruction behavior with TS."),
        ("EM", 2, 1, "Emulation: indicates floating-point instructions are emulated in software."),
        ("TS", 3, 1, "Task Switched: defers x87 context saving until the next x87 instruction."),
        ("ET", 4, 1, "Extension Type: indicates 80287 vs 80387 presence on 80386; reserved on later CPUs."),
        ("NE", 5, 1, "Numeric Error: enables internal x87 exception reporting."),
        ("WP", 16, 1, "Write Protect: prevents supervisor writes to read-only pages."),
        ("AM", 18, 1, "Alignment Mask: enables alignment checking at privilege level 3 with EFLAGS.AC."),
        ("NW", 29, 1, "Not Write-through: disables write-through caching when CD is set."),
        ("CD", 30, 1, "Cache Disable: disables internal and external memory caching."),
        ("PG", 31, 1, "Paging: enables paging when PE is also set."),
    ),
)

CR4 = RegisterLayout(
    "cpu.cr4",
    "CR4",
    32,
    _fields(
        ("VME", 0, 1, "Virtual-8086 Mode Extensions: enables virtual interrupt masking in virtual-8086 mode."),
        ("PVI", 1, 1, "Protected-Mode Virtual Interrupts: enables virtual interrupt flags in protected mode."),
        ("TSD", 2, 1, "Time Stamp Disable: restricts RDTSC/RDTSCP to privilege level 0."),
        ("DE", 3, 1, "Debugging Extensions: enables I/O breakpoints and CR4.DE debug controls."),
        ("PSE", 4, 1, "Page Size Extensions: enables 4 MiB large pages."),
        ("PAE", 5, 1, "Physical Address Extension: enables 36-bit physical addresses and 2 MiB pages."),
        ("PGE", 7, 1, "Global Page Enabled: enables the global page table bit (PAT/PGE)."),
        ("PCE", 8, 1, "Performance-Monitoring Counter Enable: allows RDPMC at any privilege level."),
        ("OSFXSR", 9, 1, "Operating System FXSAVE/FXRSTOR Support: enables FXSAVE/FXRSTOR and SSE."),
        ("OSXMMEXCPT", 10, 1, "Operating System Unmasked Exception Support: enables SIMD floating-point #XM."),
        ("VMXE", 13, 1, "VMX Enable: enables Intel Virtualization Technology instructions."),
        ("SMXE", 14, 1, "SMX Enable: enables Safer Mode Extensions."),
        ("PCIDE", 17, 1, "PCID Enable: enables process-context identifiers for TLB tagging."),
        ("OSXSAVE", 18, 1, "XSAVE Enable: enables XSAVE/XRSTOR and XGETBV/XSETBV."),
        ("SMEP", 20, 1, "Supervisor Mode Execution Prevention: blocks supervisor execution of user pages."),
        ("SMAP", 21, 1, "Supervisor Mode Access Prevention: blocks supervisor access to user pages."),
        ("PKE", 22, 1, "Protection Keys Enable: enables memory protection keys for user pages."),
    ),
)

FCW = RegisterLayout(
    "cpu.fcw",
    "FCW",
    16,
    _fields(
        ("IM", 0, 1, "Invalid Operation Mask: masks invalid arithmetic exceptions."),
        ("DM", 1, 1, "Denormal Operand Mask: masks denormal operand exceptions."),
        ("ZM", 2, 1, "Zero Divide Mask: masks divide-by-zero exceptions."),
        ("OM", 3, 1, "Numeric Overflow Mask: masks numeric overflow exceptions."),
        ("UM", 4, 1, "Numeric Underflow Mask: masks numeric underflow exceptions."),
        ("PM", 5, 1, "Precision Mask: masks inexact result (precision) exceptions."),
        ("PC", 8, 2, "Precision Control: 00 = single, 10 = double, 11 = extended precision."),
        ("RC", 10, 2, "Rounding Control: 00 = nearest, 01 = down, 10 = up, 11 = truncate."),
        ("X", 12, 1, "Infinity Control: affine (0) vs projective (1) infinity on 8087/80287."),
    ),
)

FSW = RegisterLayout(
    "cpu.fsw",
    "FSW",
    16,
    _fields(
        ("IE", 0, 1, "Invalid Operation Exception: invalid operand or stack underflow/overflow."),
        ("DE", 1, 1, "Denormal Operand Exception: at least one operand is denormal."),
        ("ZE", 2, 1, "Zero Divide Exception: division by zero."),
        ("OE", 3, 1, "Numeric Overflow Exception: exponent exceeds representable range."),
        ("UE", 4, 1, "Numeric Underflow Exception: result is too small to represent."),
        ("PE", 5, 1, "Precision Exception: result is inexact."),
        ("SF", 6, 1, "Stack Fault: indicates stack underflow or overflow."),
        ("ES", 7, 1, "Error Summary Status: set when any unmasked exception flag is set."),
        ("C0", 8, 1, "Condition Flag 0: instruction-specific comparison result bit."),
        ("C1", 9, 1, "Condition Flag 1: rounding direction or stack overflow/underflow indicator."),
        ("C2", 10, 1, "Condition Flag 2: instruction-specific comparison result bit."),
        ("TOP", 11, 3, "Top of Stack: three-bit register-stack pointer."),
        ("C3", 14, 1, "Condition Flag 3: instruction-specific comparison result bit."),
        ("B", 15, 1, "FPU Busy: set while the x87 unit is executing an instruction."),
    ),
)

BIT_LAYOUTS: dict[str, RegisterLayout] = {
    layout.key: layout for layout in (EFLAGS, CR0, CR4, FCW, FSW)
}


def bit_columns(layout: RegisterLayout) -> list[tuple[str, str]]:
    """Return ``(label, tooltip)`` pairs from the most-significant bit down to bit 0."""
    field_at: dict[int, BitField] = {}
    for field in layout.fields:
        for bit in range(field.lsb, field.lsb + field.width):
            field_at[bit] = field
    columns: list[tuple[str, str]] = []
    for bit in range(layout.width - 1, -1, -1):
        field = field_at.get(bit)
        if field is None:
            columns.append(("—", f"Reserved bit {bit} of {layout.title}"))
        elif field.width == 1:
            columns.append((field.name, f"{field.name} — {field.description} (bit {bit})"))
        else:
            index = bit - field.lsb
            label = f"{field.name}{index}"
            columns.append((label, f"{field.name} — {field.description} (bit {bit})"))
    return columns


def register_value(value: object) -> int:
    """Parse a recorded hexadecimal register value into an integer."""
    if isinstance(value, int):
        return value
    text = str(value or "").strip().removeprefix("0x").removeprefix("0X")
    return int(text, 16) if text else 0
