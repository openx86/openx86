# DE2-115 peripheral models

The board's FPGA connections are defined in
`fpga/boards/de2_115/x86_soc_on_de2_115.v`. The vendor datasheets supplied for
the board include several device families; their existence does not establish
the exact ordering suffix populated on a particular board.

| Device | Datasheet family | Model status |
| --- | --- | --- |
| Parallel NOR Flash | S29GL064N | Existing partial model; uniform, bottom boot, and top boot erase geometry |
| Asynchronous SRAM | IS61WV102416 | Functional asynchronous read and byte write model |
| SDRAM | IS42S16320B | Burst read/write model with initialization and command timing checks |
| EEPROM | 24LC32A | I2C byte/page write, random/sequential read and busy model |
| PS/2 keyboard and mouse | PS/2 | Open-drain framing and common keyboard/mouse commands |
| SD card | SDHC native mode | Initialization, CRC-checked single-block read/write and busy model |

The SRAM model uses separate data and per-byte output-enable signals so that
testbenches can resolve bus ownership explicitly. It checks the 10 ns speed
grade's write pulse, address setup and data setup limits, including writes
terminated by byte enables. It does not model read access delay or analog
voltage levels. SRAM contents are
unspecified until written. The unused `clk` and `rst_n` ports follow repository
port naming conventions; neither clears the contents.

The NOR model uses `P_BOOT_LAYOUT`: 0 for uniform sectors, 1 for bottom boot
sectors and 2 for top boot sectors. It checks the 35 ns minimum write pulse
and the 35 ns WE-controlled or 45 ns CE-controlled data setup times. Its
command decoder and timing remain partial; in
particular this is not a complete S29GL064N implementation.

The IS42S16320B model stores the complete bank, row, and column address in a
sparse array and supports sequential and interleaved bursts, byte masks, CAS 2
or 3, auto-precharge, eight initialization refreshes, and selected command
recovery checks measured in clock cycles. An unwritten location reads as zero
for reproducible tests, although real power-up contents are unspecified. Burst
interruption, self-refresh, analog timing, and overlapping commands are not
modeled. The board test uses the model with the real controller and 200 us
initialization delay; the short controller test explicitly overrides that delay.

The 24LC32A model supports device-address selection, open-drain acknowledge,
random and sequential reads, 32-byte page wrapping, write protection sampled at
STOP, and ACK polling during a configurable write cycle. It oversamples I2C on
`clk`; its default SCL high/low timing limits assume a 50 MHz model clock. The
initial contents are set to 0xff for reproducible tests. The board wrapper does
not yet provide an EEPROM controller, so its board-level coverage checks the
attached device's inactive state while the independent test exercises I2C.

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
./scripts/sim_tb_verilator.sh --tb tb/peripheral/sram/is61wv102416_model_tb.sv
```
