#!/usr/bin/env python3
"""Point the SeaBIOS boot thunk's IVT[13h] at the compiled openx86 service.

The pc-profile startBoot plants F000:8400, which is the legacy Python-generated
stub hole. The real-mode services from seabios_pc_services.S are assembled at a
linker-determined address, so resolve their entry_13 signature after the build
and rewrite the thunk's immediate. The legacy stub remains harmless in ROM; the
floppy DPT at F000:8700 is still in use.
"""
from pathlib import Path
import sys

bios = Path(sys.argv[1])
d = bytearray(bios.read_bytes())

entry_sig = bytes.fromhex('5589e51e50b840008ed884d2')
idx = d.find(entry_sig)
if idx < 0:
    raise SystemExit('error: entry_13 signature not found in %s' % bios)
pa = 0xE0000 + idx
if pa >> 16 != 0xF:
    raise SystemExit('error: entry_13 outside F000 segment: %#x' % pa)
offset = pa & 0xFFFF

thunk = bytes.fromhex('c7064c000084c7064e0000f0')
ti = d.find(thunk)
if ti < 0:
    raise SystemExit('error: startBoot IVT[13] thunk not found')
if d.find(bytes.fromhex('c7064c00') + offset.to_bytes(2, 'little') +
          bytes.fromhex('c7064e0000f0')) >= 0:
    print('IVT13 thunk already points to F000:%04X' % offset)
    sys.exit(0)
d[ti + 4:ti + 6] = offset.to_bytes(2, 'little')
bios.write_bytes(d)
print('patched IVT13 thunk -> F000:%04X (PA %#X)' % (offset, pa))
