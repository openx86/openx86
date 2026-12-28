# LibreLane design bundle (openx86_soc_top)

This directory holds a **LibreLane** configuration for `openx86_soc_top`.

- `config.base.json`: stable flow/PDK parameters (includes `RUN_LINTER: false` so the Classic flow skips the built-in Verilator lint pass; this repo already runs Verilator in CI).
- `generated.config.json`: produced by `scripts/gen_librelane_config.py` from `sim/filelists/rtl.f` and the RTL tree (Verilog list + include dirs). It is gitignored.

## Local usage

```bash
export PDK_ROOT="$HOME/openx86-pdk"
python3 -m pip install "librelane==3.0.2"
make asic-config
make asic
```

Use `make asic-synth`, `make asic-floorplan`, `make asic-place`, or
`make asic-route` to run from RTL to a selected step. Each run has its own
directory under `asic/librelane/runs/`. Docker is required for the flow.

The flow uses the Slang SystemVerilog frontend with hierarchy preservation during import. The full SoC is not yet validated through GDSII: a LibreLane 3.0.17 run reported undriven internal signals in the hierarchical import. Do not disable synthesis checks or use its output for fabrication until these reports are resolved. Expect long runtimes and high memory usage.
