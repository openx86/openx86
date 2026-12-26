# Chipset verification

The directed testbenches are listed in `sim/filelists/ci_verilator_tbs.txt`. Run the commands below inside WSL from the repository root. On Windows, use `wsl.exe -e bash -lc "cd /mnt/d/GitHub/openx86/openx86 && <command>"`.

## UVM regression

```bash
bash scripts/sim_chipset_uvm_verilator.sh --list
bash scripts/sim_chipset_uvm_verilator.sh --lint
bash scripts/sim_chipset_uvm_verilator.sh --seed 123 --jobs 4
bash scripts/sim_chipset_uvm_verilator.sh --module pic --seed 42
python3 scripts/report_chipset_uvm_coverage.py --seed 123
python3 scripts/report_chipset_uvm_coverage.py --seed 123 --missing
python3 scripts/report_chipset_uvm_coverage.py --seed 123 --require-complete
```

The runner builds one combined Verilator simulation and selects one environment per run. It runs eight smoke tests, DMA and LPT stress tests, and FDC, PCI and system-port state tests. Results and coverage databases are under `build/uvm_runs/<module>/`. The build is cached by source content and simulator version. The runner requires Verilator with UVM support, a C++ compiler, make, Python 3 and Git. It fetches the pinned Verilator UVM 2020.3.1 library into `build/uvm-verilator` if it is absent. Set `UVM_HOME` to use another compatible installation. The build uses `UVM_NO_DPI`, so UVM reports the expected DPI-related warnings.

The coverage report counts hit covergroup bins across the selected coverage files. It includes explicit cross bins and reports missing bins with `--missing`. The `--require-complete` option fails if a declared bin or chipset covergroup is missing. Verilator also writes line and branch coverage in the same databases.

## Directed regression

```bash
bash scripts/sim_tb_verilator.sh --tb tb/chipset/chip_8259_pic_tb.sv
bash scripts/test_chipset_verilator.sh
bash scripts/test_cpu.sh
bash scripts/verilator_lint.sh
```

The CPU regression includes other targets and system boot tests that require the artifacts described in the project instructions. The eleven chipset benches can also be run individually using the paths in the CI file list.

| Controller | Enumerated checks |
| --- | --- |
| 8259 PIC | All 256 in-service bitmaps, 256 masks and 256 level requests with fixed priority and non-automatic EOI, plus directed edge and automatic EOI tests |
| 8254 PIT | All 144 channel, access format, raw mode and BCD combinations in status read-back, plus waveform and count tests |
| 8237 DMA | 1,024 channel-2 mode, mask, disable, request and ready combinations, plus transfer, terminal-count and wrap tests |
| 8042 PS/2 | All command-byte values and all keyboard and AUX injection payloads, plus FIFO and IRQ checks |
| LPT | All 65,536 data and control byte pairs |
| UART | Four FIFO triggers crossed with occupancies 0 through 16, plus ordering, overflow, loopback and interrupt checks |
| RTC | All 114 CMOS RAM addresses crossed with all byte values, and both NMI mask values for each index, plus calendar and IRQ tests |
| BIOS EEPROM | All 32,768 aligned words written and read through both aliases, plus boundary wrapping and reset |
| PCI host bridge | Every bus, device and function at the vendor ID, plus disabled cycles and PAM byte values |
| PC system ports | All byte values with both PIT output levels |
| 82077 FDC | All 256 command bytes with zero parameters and absent media, plus directed DMA, media, error and geometry tests |

UVM adds FDC command decoding crossed with all eight media flag combinations, PCI enable crossed with every bus, device and function, and system-port data crossed with both timer levels. BIOS UVM checks shadow writes and reads through both windows. PIT UVM samples the 144 control-word combinations.

These are bounded interface checks. Sequential histories, memory contents and asynchronous timing have a much larger state space. Verilator uses two-state simulation, and the directed PS/2 tests use the register-level interface. The separate PS/2 PHY testbench is under `tb/device/ps2/`. The 8254 read-back implementation follows the count and status latch selection in the [Intel 8254 datasheet](https://www.cs.umb.edu/cs341/Intel8254/I8254PIT.pdf).

With the 5.055 development build used for this verification, whole-tree lint also flags pre-existing declaration-order errors in unrelated CPU, IDE, SDRAM and VGA files. The chipset UVM lint runs without suppression. To inspect the remaining whole-tree warnings on that build, run `VERILATOR_EXTRA_ARGS=-Wno-USEBEFOREDECL bash scripts/verilator_lint.sh`.
