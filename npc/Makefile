TOPNAME = top
BUILD_DIR = ./build
OBJ_DIR = $(BUILD_DIR)/obj_dir
BIN = $(BUILD_DIR)/$(TOPNAME)

KCONFIG_CONFIG = $(abspath .config)
AUTOCONF_H = $(abspath include/generated/autoconf.h)
KCONFIG_PATH = $(abspath tools/kconfig)
MCONF = $(KCONFIG_PATH)/build/mconf
CONF  = $(KCONFIG_PATH)/build/conf

-include $(KCONFIG_CONFIG)

default: $(BIN)

VERILATOR = verilator
INC_PATH = $(abspath ./include)
GEN_INC_PATH = $(abspath ./include/generated)
LIBCAPSTONE = $(NEMU_HOME)/tools/capstone/repo/libcapstone.so.5
SDL2_CFLAGS := $(shell sdl2-config --cflags)
SDL2_LDFLAGS := $(shell sdl2-config --libs)

VERILATOR_CFLAGS += -MMD --build -cc \
				-O3 --x-assign fast --x-initial fast --noassert \
				--public-flat-rw
VERILATOR_LDFLAGS += -lreadline -ldl                #ldl for dlopen
VERILATOR_CFLAGS += -j $(shell nproc)
VERILATOR_CFLAGS += -CFLAGS -I$(INC_PATH)
VERILATOR_CFLAGS += -CFLAGS -I$(GEN_INC_PATH)
VERILATOR_CFLAGS += -CFLAGS -I$(NEMU_HOME)/tools/capstone/repo/include
VERILATOR_CFLAGS += -CFLAGS -include -CFLAGS $(AUTOCONF_H)
VERILATOR_CFLAGS += -CFLAGS "$(SDL2_CFLAGS)"
MY_LDFLAGS += -lreadline -ldl $(SDL2_LDFLAGS)

VSRCS = $(shell find $(abspath ./vsrc) -name "*.v")
CSRCS = $(shell find $(abspath ./csrc) -name "*.c" -o -name "*.cc" -o -name "*.cpp")

menuconfig:
	@$(MAKE) -s -C $(KCONFIG_PATH) mconf NAME=mconf
	$(MCONF) Kconfig

$(AUTOCONF_H): $(KCONFIG_CONFIG)
	@mkdir -p $(dir $@)
	@$(MAKE) -s -C $(KCONFIG_PATH) conf NAME=conf
	$(CONF) --syncconfig Kconfig

$(BIN): $(VSRCS) $(CSRCS) $(LIBCAPSTONE) $(AUTOCONF_H)
	$(VERILATOR) $(VERILATOR_CFLAGS) \
		--top-module $(TOPNAME) \
		$(VSRCS) $(CSRCS) \
		--Mdir $(OBJ_DIR) \
		--exe -o $(abspath $@) \
		-LDFLAGS "$(MY_LDFLAGS)"

$(LIBCAPSTONE):
	$(MAKE) -C $(NEMU_HOME)/tools/capstone

$(shell mkdir -p $(BUILD_DIR))

run: $(BIN)
	@$(BIN) $(ARGS)

sim: run
	$(call git_commit, "sim RTL")
	@echo "LiZhe zui suai!"

clean:
	rm -rf $(BUILD_DIR)
	rm -rf $(abspath ./include/generated)

.PHONY: default run wave sim clean lint menuconfig
