# SeaBIOS and SeaVGABIOS

The OpenX86 firmware configuration is stored in `bios/config/openx86-seabios.config`.
The build script copies it to `artifacts/seabios-vga/src/.config` and builds both images
from the pinned SeaBIOS checkout. The checkout is local and is ignored by Git.
The OpenX86 configuration omits MP and ACPI tables for the current single-CPU
platform. The build applies an aligned dword clear for the option ROM region
to reduce byte transactions on the FPGA memory bus, and limits option ROM
allocation to the 64 KiB writable VGA shadow at C0000h–CFFFFh.
During VGA discovery, the firmware also checks the pre-mapped C0000h ROM for
an x86 PCI option ROM matching the implemented VGA function, and can reserve
and initialize that image in place. The built-in VGA ROM is called in
conventional real mode with its device BDF in AX. The standard PCI ROM scan
and big-real-mode call path remain available for other option ROMs.
The generated VGA ROM retains VBE modes 101h, 105h and 111h in its mode table.
The build checks the linked table against the source before changing it and
recalculates the option ROM checksum.

Run these commands in WSL from the repository root.

```sh
make bios
```

The build needs Git, Make, Python 3, GCC and binutils. The images are
`artifacts/seabios-vga/bios.bin` and `artifacts/seabios-vga/vgabios.bin`.
The combined `flash-bios.bin` starts at flash byte address 0x7D0000. Its
first 64 KiB contain the VGA ROM, padded with 0xFF, and the final 128 KiB
contain the system BIOS.

## OpenX86 RTL status

The board connects the VGA ROM write enables, byte strobes and write data to
independent writable shadow storage. The flash controller selects the VGA ROM
at 0x7D0000 and the system BIOS at 0x7E0000. The simulation model also supports
separate VGA ROM storage.

The SoC exposes PCI identity 1234:1111, a 4 MiB framebuffer BAR, a 64 KiB
expansion ROM BAR mapped to the external BIOS interface, and Bochs DISPI word
I/O. VBE uses the top 4 MiB of the 16 MiB SDRAM address space. The legacy
renderer remains in service for non-VBE modes. The boot probe checks initial
SeaVGABIOS activity:

```sh
make test-tb TB=tb/openx86_soc_top_tb.sv \
  TB_ARGS='+SEABIOS_BIN=artifacts/seabios-vga/bios.bin +VGABIOS_BIN=artifacts/seabios-vga/vgabios.bin +VGA_REQUIRE_POST +VGA_BOOT_DEBUG +MAX_CYCLES=40000000'
```

The system BIOS assigned the VGA framebuffer BAR and expansion ROM BAR,
entered the VGA ROM at C000:0003, produced VGA I/O writes and installed the
INT 10h vector at cycle 32,659,938 in simulation. A separate real-mode firmware
probe invokes the actual SeaVGABIOS
entry point, checks the VBE controller signature and mode information including
the physical framebuffer address, sets mode 105h with
INT 10h AX=4F02h, reads the mode with AX=4F03h, and checks the RTL mode state.

```sh
python3 scripts/build_vga_probe_bios.py
./scripts/sim_tb_verilator.sh --tb tb/openx86_soc_top_tb.sv -- \
  +SEABIOS_BIN=artifacts/seabios-vga/vga-probe.bin \
  +VGABIOS_BIN=artifacts/seabios-vga/vgabios.bin \
  +VGA_REQUIRE_VBE +MAX_CYCLES=20000000
```

The independent probe passed at cycle 12,089,552 with mode 105h (1024×768,
8 bits per pixel) with
the PCI framebuffer BAR relocated to 0xE1000000 and the same physical
framebuffer address returned by VBE INT 10h AX=4F01h.
The current 50 MHz board clock supports 25 MHz effective pixel timing for
640×480 and 50 MHz for 1024×768. Standard 65 MHz timing and sustained
framebuffer scan bandwidth still require board and SDRAM improvements.
