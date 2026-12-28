# SeaBIOS and SeaVGABIOS

The OpenX86 firmware configuration is stored in `../bios/seabios/openx86-seabios.config`.
The build script copies it to `bios/seabios/.config` and builds both images
from the pinned SeaBIOS checkout. The checkout is local and is ignored by Git.
The generated VGA ROM retains only VBE modes 101h and 111h in its mode table.
The build checks the linked table against the source before changing it and
recalculates the option ROM checksum.

Run these commands in WSL from the repository root.

```sh
./scripts/build_seabios_vga.sh
./scripts/test_seabios_vga_qemu.sh
```

The build needs Git, Make, Python 3, GCC and binutils. The QEMU reference test
also needs NASM, `qemu-system-i386`, and `timeout`. The images are
`bios/seabios/out/bios.bin` and `bios/seabios/out/vgabios.bin`. The test boots
both images with QEMU's standard VGA device and checks legacy INT 10h, VBE
mode discovery and setting, bank access, and LFB access. Logs are written under
`build/firmware/`.

## OpenX86 RTL status

The QEMU test validates the firmware against QEMU VGA hardware. The SoC now
exposes separate VGA ROM write enables, byte strobes and write data. The board
must connect these to writable shadow storage. The simulation model supports
this with `P_SEPARATE_VGA_ROM`.

The OpenX86 VGA RTL still exposes a simplified register interface and does not
implement standard VGA or Bochs DISPI. The SoC also lacks automatic VGA ROM
discovery in its system BIOS. The optional RTL probe currently fails after
loading both images:

```sh
./scripts/sim_tb_verilator.sh --tb tb/openx86_soc_top_tb.sv -- \
  +SEABIOS_BIN=bios/seabios/out/bios.bin \
  +VGABIOS_BIN=bios/seabios/out/vgabios.bin +MAX_CYCLES=1000000
```

The probe checks ROM validity and observes VGA ROM reads and VGA I/O writes.
Passing it would establish only initial activity. Full RTL acceptance also
requires real INT 10h execution, VGA register and memory behavior, DISPI word
I/O, LFB mapping, and scan output verification.
