V_FILE_GEN   = build/ysyxSoCTop.sv
V_FILE_FINAL = build/ysyxSoCFull.v
SCALA_FILES = $(shell find src/ -name "*.scala")

# Firtool version
FIRTOOL_VERSION = 1.105.0
FIRTOOL_PATCH_DIR = $(shell pwd)/patch/firtool

$(V_FILE_FINAL): $(SCALA_FILES)
# Replace firtool with a newer version
# TODO: This can be removed after chisel publishes a new version
	@./patch/update-firtool.sh $(FIRTOOL_VERSION) $(FIRTOOL_PATCH_DIR)
	CHISEL_FIRTOOL_PATH=$(FIRTOOL_PATCH_DIR)/firtool-$(FIRTOOL_VERSION)/bin \
	mill -i ysyxsoc.runMain ysyx.Elaborate --target-dir $(@D)
	mv $(V_FILE_GEN) $@
	sed -i -e 's/_\(aw\|ar\|w\|r\|b\)_\(\|bits_\)/_\1/g' $@
	sed -i '/firrtl_black_box_resource_files.f/, $$d' $@
	@set -eu; \
	  test "$$(grep -Fc '                sdram_bundle_dqm,' $@)" -eq 1; \
	  test "$$(grep -Fc '                sdram_bundle_cs,' $@)" -eq 1; \
	  test "$$(grep -Fc '                sdram_bundle_ras,' $@)" -eq 1; \
	  test "$$(grep -Fc '                sdram_bundle_cas,' $@)" -eq 1; \
	  test "$$(grep -Fc '                sdram_bundle_we,' $@)" -eq 1; \
	  test "$$(grep -Fc '  inout  [15:0] sdram_bundle_dq' $@)" -eq 1; \
	  test "$$(grep -Fc '                sdram_dqm,' $@)" -eq 1; \
	  test "$$(grep -Fc '                sdram_cs,' $@)" -eq 1; \
	  test "$$(grep -Fc '                sdram_ras,' $@)" -eq 1; \
	  test "$$(grep -Fc '                sdram_cas,' $@)" -eq 1; \
	  test "$$(grep -Fc '                sdram_we,' $@)" -eq 1; \
	  test "$$(grep -Fc '  inout  [15:0] sdram_dq,' $@)" -eq 1; \
	  test "$$(grep -Fc '  wire        _asic_sdram_cs;' $@)" -eq 1; \
	  test "$$(grep -Fc '  wire [1:0]  _asic_sdram_dqm;' $@)" -eq 1; \
	  test "$$(grep -Fc '  wire [15:0] _dq_wire;' $@)" -eq 1; \
	  sed -i \
	    -e 's/^                sdram_bundle_dqm,\(.*\)$$/  output [3:0]  sdram_bundle_dqm,\1/' \
	    -e 's/^                sdram_bundle_cs,\(.*\)$$/  output [1:0]  sdram_bundle_cs,\1/' \
	    -e 's/^                sdram_bundle_ras,\(.*\)$$/  output        sdram_bundle_ras,\1/' \
	    -e 's/^                sdram_bundle_cas,\(.*\)$$/  output        sdram_bundle_cas,\1/' \
	    -e 's/^                sdram_bundle_we,\(.*\)$$/  output        sdram_bundle_we,\1/' \
	    -e 's/^  inout  \[15:0\] sdram_bundle_dq\(.*\)$$/  inout  [31:0] sdram_bundle_dq\1/' \
	    -e 's/^                sdram_dqm,\(.*\)$$/  output [3:0]  sdram_dqm,\1/' \
	    -e 's/^                sdram_cs,\(.*\)$$/  output [1:0]  sdram_cs,\1/' \
	    -e 's/^                sdram_ras,\(.*\)$$/  output        sdram_ras,\1/' \
	    -e 's/^                sdram_cas,\(.*\)$$/  output        sdram_cas,\1/' \
	    -e 's/^                sdram_we,\(.*\)$$/  output        sdram_we,\1/' \
	    -e 's/^  inout  \[15:0\] sdram_dq,\(.*\)$$/  inout  [31:0] sdram_dq,\1/' \
	    -e 's/^  wire        _asic_sdram_cs;\(.*\)$$/  wire [1:0]  _asic_sdram_cs;\1/' \
	    -e 's/^  wire \[1:0\]  _asic_sdram_dqm;\(.*\)$$/  wire [3:0]  _asic_sdram_dqm;\1/' \
	    -e 's/^  wire \[15:0\] _dq_wire;\(.*\)$$/  wire [31:0] _dq_wire;\1/' \
	    $@; \
	  test "$$(grep -Fc '  output [3:0]  sdram_bundle_dqm,' $@)" -eq 1; \
	  test "$$(grep -Fc '  output [1:0]  sdram_bundle_cs,' $@)" -eq 1; \
	  test "$$(grep -Fc '  output        sdram_bundle_ras,' $@)" -eq 1; \
	  test "$$(grep -Fc '  output        sdram_bundle_cas,' $@)" -eq 1; \
	  test "$$(grep -Fc '  output        sdram_bundle_we,' $@)" -eq 1; \
	  test "$$(grep -Fc '  inout  [31:0] sdram_bundle_dq' $@)" -eq 1; \
	  test "$$(grep -Fc '  output [3:0]  sdram_dqm,' $@)" -eq 1; \
	  test "$$(grep -Fc '  output [1:0]  sdram_cs,' $@)" -eq 1; \
	  test "$$(grep -Fc '  output        sdram_ras,' $@)" -eq 1; \
	  test "$$(grep -Fc '  output        sdram_cas,' $@)" -eq 1; \
	  test "$$(grep -Fc '  output        sdram_we,' $@)" -eq 1; \
	  test "$$(grep -Fc '  inout  [31:0] sdram_dq,' $@)" -eq 1; \
	  test "$$(grep -Fc '  wire [1:0]  _asic_sdram_cs;' $@)" -eq 1; \
	  test "$$(grep -Fc '  wire [3:0]  _asic_sdram_dqm;' $@)" -eq 1; \
	  test "$$(grep -Fc '  wire [31:0] _dq_wire;' $@)" -eq 1

verilog: $(V_FILE_FINAL)

clean:
	-rm -rf build/

# 固定 ysyxSoC 所依赖的 rocket-chip 版本，保证新环境可复现
ROCKET_CHIP_COMMIT = d0c6b50fdefcdbe121e9788433ea51f7efaf1d32

dev-init:
	test -d rocket-chip || git clone https://github.com/chipsalliance/rocket-chip.git rocket-chip
	cd rocket-chip && git fetch origin $(ROCKET_CHIP_COMMIT) 2>/dev/null || true
	cd rocket-chip && git checkout $(ROCKET_CHIP_COMMIT)
	cd rocket-chip && git submodule update --init --recursive
	cd rocket-chip && (git apply --check ../patch/rocket-chip.patch 2>/dev/null && git apply ../patch/rocket-chip.patch) || true
	@./patch/update-firtool.sh $(FIRTOOL_VERSION) $(FIRTOOL_PATCH_DIR)

.PHONY: verilog clean dev-init
