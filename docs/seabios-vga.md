# SeaBIOS and SeaVGABIOS

The OpenX86 firmware configuration is stored in `bios/config/openx86-seabios.config`.
The build script copies it to `artifacts/seabios-vga/src/.config` and builds both images
from the pinned SeaBIOS checkout. The checkout is local and is ignored by Git.
The generated VGA ROM retains only VBE modes 101h and 111h in its mode table.
The build checks the linked table against the source before changing it and
recalculates the option ROM checksum.

Run these commands in WSL from the repository root.

```sh
make bios
```

The build needs Git, Make, Python 3, GCC and binutils. The images are
`artifacts/seabios-vga/bios.bin` and `artifacts/seabios-vga/vgabios.bin`.

## OpenX86 RTL status

The SoC now
exposes separate VGA ROM write enables, byte strobes and write data. The board
must connect these to writable shadow storage. The simulation model supports
this with `P_SEPARATE_VGA_ROM`.

The OpenX86 VGA RTL still exposes a simplified register interface and does not
implement standard VGA or Bochs DISPI. The SoC also lacks automatic VGA ROM
discovery in its system BIOS. The optional RTL probe currently fails after
loading both images:

```sh
make test-tb TB=tb/openx86_soc_top_tb.sv \
  TB_ARGS='+SEABIOS_BIN=artifacts/seabios-vga/bios.bin +VGABIOS_BIN=artifacts/seabios-vga/vgabios.bin +MAX_CYCLES=1000000'
```

The probe checks ROM validity and observes VGA ROM reads and VGA I/O writes.
Passing it would establish only initial activity. Full RTL acceptance also
requires real INT 10h execution, VGA register and memory behavior, DISPI word
I/O, LFB mapping, and scan output verification.
