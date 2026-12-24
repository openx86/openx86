# DE2-115 peripheral models

The board's FPGA connections are defined in
`fpga/boards/de2_115/x86_soc_on_de2_115.v`. The vendor datasheets supplied for
the board include several device families; their existence does not establish
the exact ordering suffix populated on a particular board.

| Device | Datasheet family | Model status |
| --- | --- | --- |
| Parallel NOR Flash | S29GL064N | Existing partial model; uniform, bottom boot, and top boot erase geometry |
| Asynchronous SRAM | IS61WV102416 | Functional asynchronous read and byte write model |
| SDRAM | IS42S16320B | Not yet modeled here |
| EEPROM | 24LC32 | Not yet modeled here |
| USB controller | CY7C67200 | Not yet modeled here |
| Ethernet PHYs | 88E1111 | Not yet modeled here |
| Audio codec | WM8731 | Not yet modeled here |
| Video decoder | ADV7180 | Not yet modeled here |
| Video DAC | ADV7123 | Not yet modeled here |
| RS-232 transceiver | ZT3232E | Digital two-channel level inversion model |
| Character LCD | CFAH1602BTMCJP | Not yet modeled here |
| Infrared receiver | IRM-V538N7 | Ideal demodulated envelope model |
| PS/2 keyboard and mouse | PS/2 | Not yet modeled here |
| SD card | SD | Not yet modeled here |

The SRAM model uses separate data and per-byte output-enable signals so that
testbenches can resolve bus ownership explicitly. It does not yet check device
access times, write setup/hold, or analog voltage levels. SRAM contents are
unspecified until written. The unused `clk` and `rst_n` ports follow repository
port naming conventions; neither clears the contents.

The NOR model uses `P_BOOT_LAYOUT`: 0 for uniform sectors, 1 for bottom boot
sectors and 2 for top boot sectors. Its command decoder and timing remain
partial; in particular this is not a complete S29GL064N implementation.

The RS-232 model represents positive line voltage as digital high and negative
line voltage as digital low. It does not simulate analog thresholds, slew,
charge-pump startup, disconnected inputs, or propagation delay.

The IR model accepts an already validated 38 kHz burst envelope. It models
active-low output polarity only; carrier discrimination, optical sensitivity,
minimum burst length, automatic gain control, and propagation delay are absent.

Run a model test in WSL, for example:

```sh
./scripts/sim_tb_verilator.sh --tb tb/peripheral/sram/is61wv102416_model_tb.sv
```
