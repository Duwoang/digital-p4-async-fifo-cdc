# Asynchronous FIFO / CDC project. Run in WSL2 (make, Verilator 5.020, Yosys 0.33, Python 3).
#   make sim T=tb_async_fifo             # one testbench; WAVE=1 dumps wave.vcd; SEED=7 picks the $urandom seed
#   make sim T=tb_cdc_skew SKEW_PS=8000  # pointer bits cross with a random delay of 0..8000 ps each (tb/cdc/ptr_sync.sv)
#   make sim T=tb_cdc_skew GRAY=0        # binary pointers: the deliberately wrong design of the experiment
#   make regress                         # every testbench + lint, logs in results/
#   make seeds T=tb_async_fifo N=20      # seeds 1..N
#   make cdc_exp N=50                    # Gray / binary x ideal / skewed crossing, N seeds each
#   make cdc_check                       # lists every path between the two clocks in the synthesized netlist
#   make lint | cov | synth | libs | synth_sky130 | sta
T       ?= tb_async_fifo
SEED    ?= 1
N       ?= 20
GRAY    ?= 1
SKEW_PS ?= 0
WR      ?= 10
RD      ?= 20
PDK     ?= $(HOME)/pdk
RTL_DIR ?= rtl
BLD     ?= $(HOME)/.cache/p4-build/$(T)_g$(GRAY)_s$(SKEW_PS)
export PDK WR RD

HAS_GRAY := $(shell grep -l 'parameter int GRAY' tb/$(T).sv 2>/dev/null)
# SKEW_PS > 0 replaces the RTL synchronizer by the model with the same name in tb/cdc/.
RTL     := $(if $(filter-out 0,$(SKEW_PS)),$(filter-out %/ptr_sync.sv,$(wildcard $(RTL_DIR)/*.sv)) tb/cdc/ptr_sync.sv,$(wildcard $(RTL_DIR)/*.sv))
SRC     := $(RTL) $(wildcard sva/*.sv) tb/$(T).sv
# --assert is required: without it Verilator skips every SVA assertion silently.
VFLAGS  := --binary --timing --assert -j 0 -Icommon -Wno-TIMESCALEMOD -DSKEW_PS=$(SKEW_PS) $(if $(HAS_GRAY),-GGRAY=$(GRAY))

.PHONY: sim build regress lint cov seeds synth libs synth_sky130 sta cdc_exp cdc_check clean

build:
	@mkdir -p $(BLD)
	@verilator $(VFLAGS) --Mdir $(BLD) --top-module $(T) $(if $(WAVE),--trace -DWAVE=1) $(SRC) >$(BLD)/build.log 2>&1 || { cat $(BLD)/build.log; echo "BUILD ERROR"; exit 1; }

sim: build
	@echo "INFO $(T) seed=$(SEED)$(if $(HAS_GRAY), GRAY=$(GRAY)) SKEW_PS=$(SKEW_PS)"
	@$(BLD)/V$(T) +verilator+seed+$(SEED)

regress:
	@bash scripts/regress.sh
lint:
	@bash scripts/lint.sh
cov:
	@bash scripts/func_cov.sh
seeds:
	@bash scripts/seeds.sh $(T) $(N)
synth:
	@bash scripts/synth.sh
libs:
	@bash scripts/get_libs.sh
synth_sky130:
	@bash scripts/synth_sky130.sh
sta:
	@bash scripts/sta_cdc.sh
cdc_exp:
	@bash scripts/cdc_exp.sh $(N)
cdc_check:
	@bash scripts/cdc_check.sh
clean:
	rm -rf $(HOME)/.cache/p4-build wave.vcd
