# OpenX86 build and verification entry points. Run on Linux or in WSL.
.DEFAULT_GOAL := all
# Quartus and LibreLane write shared project files. Keep targets ordered.
.NOTPARALLEL:

PYTHON ?= python3
FPGA_DIR := fpga/boards/de2_115
FPGA_PROJECT := x86_soc_on_de2_115
FPGA_LOCK := $(CURDIR)/build/locks/quartus.lock
ASIC_DIR := asic/librelane
PDK_ROOT ?= $(HOME)/openx86-pdk
POST_BIOS := artifacts/seabios/bios.bin
QUARTUS_OK := $(shell command -v quartus_sh >/dev/null 2>&1 && echo yes)
LIBRELANE_OK := $(shell $(PYTHON) -c 'import importlib.util, sys; sys.exit(importlib.util.find_spec("librelane") is None)' >/dev/null 2>&1 && command -v docker >/dev/null 2>&1 && echo yes)
BIOS_INPUTS := scripts/_patch_seabios_good.py scripts/_patch_seabios_boot_output.py scripts/fetch_build_seabios.sh scripts/build_openx86_dos_bios.py

.PHONY: all lint test test-images test-tb test-chipset test-uvm bios fpga asic fpga-check fpga-synth fpga-fit fpga-asm fpga-sta asic-check asic-config asic-synth asic-floorplan asic-place asic-route skip-fpga skip-asic help

all: $(if $(QUARTUS_OK),,skip-fpga) $(if $(LIBRELANE_OK),,skip-asic) lint test bios $(if $(QUARTUS_OK),fpga) $(if $(LIBRELANE_OK),asic)

skip-fpga:
	@echo "SKIP FPGA: quartus_sh is not on PATH"

skip-asic:
	@echo "SKIP ASIC: LibreLane Python module or Docker is not available"

lint:
	sh scripts/verilator_lint.sh

test: test-images
	sh scripts/test_cpu.sh

test-images: $(POST_BIOS)

# Run one TB with make test-tb TB=tb/path/name_tb.sv.
test-tb:
	@test -n "$(TB)" || { echo 'error: set TB=tb/path/name_tb.sv' >&2; exit 2; }
	sh scripts/sim_tb_verilator.sh --tb "$(TB)" $(if $(TOP),--top "$(TOP)") $(if $(TB_ARGS),-- $(TB_ARGS))

test-chipset:
	bash scripts/test_chipset_verilator.sh

test-uvm:
	bash scripts/sim_chipset_uvm_verilator.sh $(UVM_ARGS)

bios:
	sh scripts/build_seabios_vga.sh

$(POST_BIOS): $(BIOS_INPUTS)
	SEABIOS_BOOT_PROFILE=post sh scripts/fetch_build_seabios.sh

fpga-check:
	@command -v quartus_sh >/dev/null 2>&1 || { echo 'error: quartus_sh is required' >&2; exit 127; }
	@command -v flock >/dev/null 2>&1 || { echo 'error: flock is required' >&2; exit 127; }
	@mkdir -p "$(dir $(FPGA_LOCK))"

fpga: fpga-check
	cd $(FPGA_DIR) && flock "$(FPGA_LOCK)" quartus_sh --flow compile $(FPGA_PROJECT)

fpga-synth: fpga-check
	cd $(FPGA_DIR) && flock "$(FPGA_LOCK)" quartus_map $(FPGA_PROJECT) -c $(FPGA_PROJECT)

fpga-fit: fpga-synth
	cd $(FPGA_DIR) && flock "$(FPGA_LOCK)" quartus_fit $(FPGA_PROJECT) -c $(FPGA_PROJECT)

fpga-asm: fpga-fit
	cd $(FPGA_DIR) && flock "$(FPGA_LOCK)" quartus_asm $(FPGA_PROJECT) -c $(FPGA_PROJECT)

fpga-sta: fpga-fit
	cd $(FPGA_DIR) && flock "$(FPGA_LOCK)" quartus_sta $(FPGA_PROJECT) -c $(FPGA_PROJECT)

asic-check:
	@$(PYTHON) -c 'import librelane' >/dev/null 2>&1 || { echo 'error: LibreLane Python module is required' >&2; exit 127; }
	@command -v docker >/dev/null 2>&1 || { echo 'error: Docker is required' >&2; exit 127; }

asic-config:
	$(PYTHON) $(ASIC_DIR)/scripts/gen_librelane_config.py --repo-root "$(CURDIR)"

# Each partial ASIC run starts from RTL and uses its own run directory.
ASIC_TARGETS := asic asic-synth asic-floorplan asic-place asic-route
$(ASIC_TARGETS): asic-check asic-config
	@mkdir -p "$(PDK_ROOT)"
	@tag="$@-$$(date +%Y%m%d-%H%M%S)-$$$$"; \
	case "$@" in \
	  asic-synth) step='--to Yosys.Synthesis' ;; \
	  asic-floorplan) step='--to OpenROAD.Floorplan' ;; \
	  asic-place) step='--to OpenROAD.DetailedPlacement' ;; \
	  asic-route) step='--to OpenROAD.DetailedRouting' ;; \
	  *) step='' ;; \
	esac; \
	$(PYTHON) -m librelane --dockerized --docker-no-tty --pdk-root "$(PDK_ROOT)" \
	  --flow Classic --design-dir $(ASIC_DIR) --run-tag "$$tag" $$step $(ASIC_DIR)/generated.config.json

help:
	@echo 'make [all|lint|test|bios|fpga|asic]'
	@echo 'FPGA: fpga-synth fpga-fit fpga-asm fpga-sta'
	@echo 'ASIC: asic-config asic-synth asic-floorplan asic-place asic-route'
	@echo 'Single TB: make test-tb TB=tb/path/name_tb.sv'
	@echo 'Other tests: test-chipset test-uvm [UVM_ARGS="--module pic"]'
