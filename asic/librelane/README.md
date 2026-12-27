# LibreLane design bundle (openx86_soc_top)

This directory holds a **LibreLane** configuration for `openx86_soc_top`.

- `config.base.json`: stable flow/PDK parameters (includes `RUN_LINTER: false` so the Classic flow skips the built-in Verilator lint pass; this repo already runs Verilator in CI).
- `generated.config.json`: produced by `scripts/gen_librelane_config.py` from `sim/filelists/rtl.f` and the RTL tree (Verilog list + include dirs). It is gitignored.

## Local usage

```bash
export PDK_ROOT="$HOME/openx86-pdk"
python3 -m pip install "librelane==3.0.2"
python3 asic/librelane/scripts/gen_librelane_config.py --repo-root "$(pwd)"
# Or from anywhere: sh asic/librelane/scripts/run.sh
python3 -m librelane --dockerized --docker-no-tty --pdk-root "$PDK_ROOT" --flow Classic --design-dir asic/librelane asic/librelane/generated.config.json
```

The flow uses the Slang SystemVerilog frontend with hierarchy preservation during import. The full SoC is not yet validated through GDSII: a LibreLane 3.0.17 run reported undriven internal signals in the hierarchical import. Do not disable synthesis checks or use its output for fabrication until these reports are resolved. Expect long runtimes and high memory usage.
