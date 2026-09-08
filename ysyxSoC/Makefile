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
