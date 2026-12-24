# DE2-115 peripheral models

The board's FPGA connections are defined in
`fpga/boards/de2_115/x86_soc_on_de2_115.v`. The vendor datasheets supplied for
the board include several device families; their existence does not establish
the exact ordering suffix populated on a particular board.

| Device | Datasheet family | Model status |
| --- | --- | --- |
| Parallel NOR Flash | S29GL064N | CFI, autoselect, program, write buffer, unlock bypass, erase, suspend/resume, advanced sector protection and status polling |
| Asynchronous SRAM | IS61WV102416 | Asynchronous read and byte write with -10 speed grade timing checks |
| SDRAM | IS42S16320B | Burst read/write, initialization, command timing, self-refresh and power-down |
| EEPROM | 24LC32A | I2C byte/page write, random/current/sequential read, busy and timing checks |
| PS/2 keyboard and mouse | PS/2 | Open-drain framing and common keyboard/mouse commands |
| SD card | SDHC native mode | Initialization, CRC-checked single-block read/write and busy model |

The SRAM model uses separate data and per-byte output-enable signals so that
testbenches can resolve bus ownership explicitly. It checks the 10 ns speed
grade's tWC, CE/byte-enable/address setup, write pulse, and data setup limits,
including writes terminated by byte enables. `P_READ_DELAY_NS` optionally adds
an inertial read access delay; analog voltage levels are not modeled. SRAM
contents are unspecified until written. The unused `clk` and `rst_n` ports
follow repository port naming conventions; neither clears the contents.

The NOR model uses `P_BOOT_LAYOUT`: 0 for uniform sectors, 1 for bottom boot
sectors and 2 for top boot sectors, and `P_PROTECT_TOP` to select the WP#
protected end sector in uniform layout. It implements CFI query, autoselect,
byte program, write-to-buffer, unlock bypass, chip/sector erase, erase/program
suspend and resume, advanced sector protection (PPB, DYB, PPB lock and password
unlock), and DQ7/DQ6/DQ5/DQ3/DQ2/DQ1/RY-BY# status reporting. Program and erase
complete immediately by default; set `P_PROGRAM_TIME_NS` and `P_ERASE_TIME_NS`
to exercise busy timing and status polling. It checks the 35 ns minimum write
pulse and the 35 ns WE-controlled or 45 ns CE-controlled data setup times.
Command/CFI addresses follow the x16-style address convention used by the
on-chip controller even though the memory array is byte-addressed on this
8-bit pin model; ACC high-voltage programming and the Secured Silicon Sector
are not modeled.

The IS42S16320B model stores the complete bank, row, and column address in a
sparse array and supports sequential and interleaved bursts, byte masks, CAS 2
or 3, auto-precharge, eight initialization refreshes, full-page burst, burst
terminate, active-burst interruption, self-refresh, power-down, and command
recovery checks (tRCD, tRP, tRAS, tRC, tRFC, tWR, tMRD, tRRD, refresh interval)
measured in clock cycles and nanoseconds. An unwritten location reads as zero
for reproducible tests, although real power-up contents are unspecified. Analog
timing and overlapping commands are not modeled. The board test uses the model
with the real controller and 200 us initialization delay; the short controller
test explicitly overrides that delay.

The 24LC32A model supports device-address selection, open-drain acknowledge,
random, current-address and sequential reads, 32-byte page wrapping, write
protection sampled at STOP, ACK polling during a configurable write cycle, and
I2C timing checks (SCL high/low, START setup/hold, STOP setup, bus free and SDA
setup). It oversamples I2C on `clk`; its default timing limits assume a 50 MHz
model clock and 400 kHz I2C. The initial contents are set to 0xff for
reproducible tests. The board wrapper does not yet provide an EEPROM
controller, so its board-level coverage checks the attached device's inactive
state while the independent test exercises I2C.

The PS/2 keyboard model drives open-drain clock and data, sends queued scan
bytes, receives host frames with odd-parity and stop checks, and responds to
reset, identify, echo, scan enable/disable, LED, scan-set and typematic commands.
The mouse wrapper supplies mouse reset/identify and reporting controls and can
send test-provided packet bytes. Clock rate is parameterized; board tests use a
shortened clock period. Movement generation and advanced mouse modes are not
modeled.

The SD card model implements SDHC native-mode initialization, RCA selection,
four-bit mode and single-block read/write, including command CRC7, four data
CRC16 lanes, write response and busy signaling. Its sector array is deliberately
small and configurable for tests. SPI, multiple-block transfers, SDUC and
physical signal integrity are outside its current scope. The board test reads a
sector through the CPU and ATA controller, and the ATA integration test verifies
write persistence, reset/readback and CRC-error propagation.

Run a model test in WSL, for example:

```sh
./scripts/sim_tb_verilator.sh --tb devices_model/sram/is61wv102416_model_tb.sv
```
