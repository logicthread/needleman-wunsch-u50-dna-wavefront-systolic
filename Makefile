# nw-fpga-u50 -- Needleman-Wunsch (global, linear gap) accelerator for the Alveo U50.
# Build output goes to build/.  `make help` lists targets.
#
# STATUS OF EACH TARGET (see docs/ENVIRONMENT.md and docs/WORKLOG.md):
#   verify  laptop-only, see docs/VERIFICATION.md (VERIFIED on macOS).
#   test    runs on any machine with clang + python3 + the ap_int headers (VERIFIED on macOS).
#   sw_emu / hw_emu / hw / host / run / bench need Vitis 2025.1 + XRT (+ a U50 card for
#           run/bench). They are transcribed from the scripts that produced the measured
#           build and have NOT been executed on the machine that wrote this Makefile
#           (no Vitis there).
SHELL    := /bin/bash
BUILD    ?= build
PE       ?= 3968
TILE_PE  ?= 128
TILES    := $(shell echo $$(( $(PE) / $(TILE_PE) )))
FREQ     ?= 300
PLATFORM ?= xilinx_u50_gen3x16_xdma_5_202210_1
KERNEL   := nw_tile_u50
SRC      := linear/src/kernel_tile_1b_s1t.cpp
# Defines of the measured S1t build. Confirmed against the `v++ -c` command line recorded in
# that build's nw_tile_u50.xo.compile_summary (job 113498): identical macro list.
DEFS     := -D NW_PE=$(PE) -D WV_TILE_PE=$(TILE_PE) -D WV_TRACEBACK -D WV_DIR_B3 -D WV_SEAM_RELAY \
            -D WV_QDEPTH=65536 -D WV_RDEPTH=65536 -D WV_BDEPTH=1048576 -D WV_DIRDEPTH=8388608
# Bench arguments of the 181 kbp measurement (INFLIGHT.md, S1t entry; ledger row 35a63b96).
BENCH_ARGS ?= --check-bands 2 --check-n 20000 --perf-bands 46 --perf-n 181019 --reps 3
PBLOCK   := $(if $(filter 3968,$(PE)),$(CURDIR)/linear/cfg/pblock_3968c.tcl,)
XCLBIN   ?= $(BUILD)/hw/$(KERNEL).xclbin

# Open-source ap_int headers for the laptop checks; `make ap_int` fetches the tested commit and applies a two-line fix.
AP_INT_INC ?= $(CURDIR)/third_party/HLS_arbitrary_Precision_Types/include
export AP_INT_INC

.PHONY: help ap_int fetch-xclbin test verify sw_emu hw_emu hw host run bench clean
help:
	@echo "targets: ap_int | fetch-xclbin | test | verify | sw_emu | hw_emu | hw | host | run | bench | clean"
	@echo "vars: PE=$(PE) TILE_PE=$(TILE_PE) (tiles=$(TILES)) FREQ=$(FREQ) PLATFORM=$(PLATFORM)"
	@echo "      AP_INT_INC=$(AP_INT_INC)  (fetched by: make ap_int)"
	@echo "emulation needs a small array, e.g.  make sw_emu PE=512"

# ---- local, no Vitis: clang csim of the on-card walker ----
# The S1t bitstream measured in docs/RESULTS.md, as a release asset (md5 below; 49,419,288 bytes).
# Then:  make bench XCLBIN=build/release/nw_tile_u50_hw.xclbin   (needs XRT and a U50)
RELEASE_URL ?= https://github.com/logicthread/needleman-wunsch-u50-dna-wavefront-systolic/releases/download/v1.0-s1t
XCLBIN_MD5  := 30c0725b8999912b4f81b019325845a8
fetch-xclbin:
	@mkdir -p build/release
	curl -fL --progress-bar $(RELEASE_URL)/nw_tile_u50_hw.xclbin -o build/release/nw_tile_u50_hw.xclbin
	@python3 -c "import hashlib,sys; h=hashlib.md5(open('build/release/nw_tile_u50_hw.xclbin','rb').read()).hexdigest(); print('md5',h); sys.exit(0 if h=='$(XCLBIN_MD5)' else 'md5 MISMATCH')"

ap_int:
	@test -f "$(AP_INT_INC)/ap_int.h" || bash scripts/fetch_ap_int.sh

test: ap_int
	bash linear/scripts/walk_local.sh 512

# ---- full laptop verification (docs/VERIFICATION.md): needs PY=<python with biopython> (AP_INT_INC is fetched by `make ap_int`); ~21 min (QUICK=1: ~2 min)
verify: ap_int
	linear/verify/verify_all.sh

# ---- Vitis flows (run `source scripts/env.sh` first) ----
$(BUILD)/%/link.cfg:
	@mkdir -p $(dir $@)
	python3 linear/tools/gen_link_cfg.py --tiles $(TILES) $(if $(PBLOCK),--pblock $(PBLOCK)) > $@

define VPP_FLOW
$(BUILD)/$(1)/$(KERNEL).xclbin: $(SRC) $(BUILD)/$(1)/link.cfg
	v++ -c -t $(1) --platform $(PLATFORM) -k $(KERNEL) -o $(BUILD)/$(1)/$(KERNEL).xo $(SRC) \
	    --advanced.prop kernel.$(KERNEL).kernel_flags="-std=c++14" -I linear/src $(DEFS) \
	    --kernel_frequency $(FREQ) --temp_dir $(BUILD)/$(1)/_x --log_dir $(BUILD)/$(1)/logs \
	    --report_dir $(BUILD)/$(1)/reports
	v++ -l -t $(1) --save-temps --platform $(PLATFORM) -o $$@ $(BUILD)/$(1)/$(KERNEL).xo \
	    --config $(BUILD)/$(1)/link.cfg --kernel_frequency $(FREQ) \
	    --temp_dir $(BUILD)/$(1)/_xl --log_dir $(BUILD)/$(1)/logs_l --report_dir $(BUILD)/$(1)/reports_l
endef
$(eval $(call VPP_FLOW,sw_emu))
$(eval $(call VPP_FLOW,hw_emu))
$(eval $(call VPP_FLOW,hw))
sw_emu: $(BUILD)/sw_emu/$(KERNEL).xclbin
hw_emu: $(BUILD)/hw_emu/$(KERNEL).xclbin
# hw at PE=3968: ~5 h of place&route (NOTES N81: one run exceeded a 6 h limit). v++ auto-scales
# the kernel clock instead of failing: ALWAYS read AUTO-FREQ-SCALING from the log.
hw: $(BUILD)/hw/$(KERNEL).xclbin
	@grep -rhoE "automatically changed to [0-9.]+ MHz|AUTO-FREQ-SCALING.*" $(BUILD)/hw/logs_l | sort -u || true

host:
	PE=$(PE) OUT_DIR=$(CURDIR)/$(BUILD)/host bash linear/scripts/build_host.sh

# run: 2-band correctness check on the card.  bench: the 181 kbp measurement (3 reps).
run: host
	cd $(BUILD)/host && ./host_$(PE) $(abspath $(XCLBIN)) --check-bands 2 --check-n 20000
bench: host
	cd $(BUILD)/host && ./host_$(PE) $(abspath $(XCLBIN)) $(BENCH_ARGS)

clean:
	$(RM) -r $(BUILD)
