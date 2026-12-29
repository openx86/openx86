"""Side-effect-free physical and x86 address reads from a captured snapshot."""

from __future__ import annotations

from dataclasses import dataclass


class MemoryUnavailable(ValueError):
    """The requested byte cannot be safely read or translated."""


@dataclass(frozen=True)
class Region:
    base: int
    data: bytes
    name: str = "memory"


@dataclass(frozen=True)
class Segment:
    base: int
    limit: int
    valid: bool = True
    expand_down: bool = False
    default_32: bool = True


class MemoryView:
    """Read captured memory only; no emulated bus transaction is issued.

    Regions are resolved in supplied order, allowing higher-priority aliases to
    precede underlying RAM. An absent address represents unmapped or unsafe I/O.
    """

    def __init__(self, regions: list[Region], *, a20_enabled: bool = True):
        self.regions = regions
        self.a20_enabled = a20_enabled

    def read_physical(self, address: int, length: int) -> bytes:
        if address < 0 or length < 0 or address + length > 0x100000000:
            raise MemoryUnavailable("Physical address is out of range")
        out = bytearray()
        for position in range(address, address + length):
            physical = position if self.a20_enabled else position & ~(1 << 20)
            for region in self.regions:
                offset = physical - region.base
                if 0 <= offset < len(region.data):
                    out.append(region.data[offset])
                    break
            else:
                raise MemoryUnavailable(f"Physical address {physical:08X} is unavailable")
        return bytes(out)

    def _word(self, address: int) -> int:
        return int.from_bytes(self.read_physical(address, 4), "little")

    def linear_to_physical(self, linear: int, *, cr0: int, cr3: int, cr4: int = 0) -> int:
        if not 0 <= linear <= 0xFFFFFFFF:
            raise MemoryUnavailable("Linear address is out of range")
        if not cr0 & (1 << 31):
            return linear
        directory = cr3 & 0xFFFFF000
        pde = self._word(directory + ((linear >> 22) & 0x3FF) * 4)
        if not pde & 1:
            raise MemoryUnavailable("Page directory entry is not present")
        # The current RTL paging unit always performs a two-level 4 KiB walk;
        # it does not yet interpret the PDE page-size bit or CR4.PSE.
        pte = self._word((pde & 0xFFFFF000) + ((linear >> 12) & 0x3FF) * 4)
        if not pte & 1:
            raise MemoryUnavailable("Page table entry is not present")
        return (pte & 0xFFFFF000) | (linear & 0xFFF)

    def read_linear(self, address: int, length: int, *, cr0: int, cr3: int, cr4: int = 0) -> bytes:
        if address < 0 or length < 0 or address + length > 0x100000000:
            raise MemoryUnavailable("Linear address is out of range")
        return bytes(self.read_physical(self.linear_to_physical(address + offset, cr0=cr0, cr3=cr3, cr4=cr4), 1)[0]
                     for offset in range(length))

    def read_segmented(self, segment: Segment, offset: int, length: int, *,
                       cr0: int, cr3: int, cr4: int = 0) -> bytes:
        upper = 0xFFFFFFFF if segment.default_32 else 0xFFFF
        maximum = upper if segment.expand_down else 0xFFFFFFFF
        if not segment.valid or offset < 0 or length < 0 or (length and offset + length - 1 > maximum):
            raise MemoryUnavailable("Invalid segment or offset")
        if length and (offset <= segment.limit if segment.expand_down else offset + length - 1 > segment.limit):
            raise MemoryUnavailable("Segment limit exceeded")
        linear = (segment.base + offset) & 0xFFFFFFFF
        return self.read_linear(linear, length, cr0=cr0, cr3=cr3, cr4=cr4)
