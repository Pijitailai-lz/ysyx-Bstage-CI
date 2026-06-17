# main:
TOPNAME = top
BUILD_DIR = ./build
OBJ_DIR = $(BUILD_DIR)/obj_dir
COREMARK_DIR := /home/lz/ysyx-workbench/am-kernels/benchmarks/coremark
MICROBENCH_DIR := /home/lz/ysyx-workbench/am-kernels/benchmarks/microbench
TYPING_GAME_DIR := /home/lz/ysyx-workbench/am-kernels/kernels/typing-game
RTT_DIR := /home/lz/ysyx-workbench/rt-thread-am/bsp/abstract-machine
BIN = $(BUILD_DIR)/$(TOPNAME)
VSRCS = $(shell find $(abspath ./vsrc) -name "*.v")
CSRCS = $(shell find $(abspath ./csrc) -name "*.c" -o -name "*.cc" -o -name "*.cpp")
default: $(BIN)

# Kconfig
KCONFIG_CONFIG = $(abspath .config)
AUTOCONF_H = $(abspath include/generated/autoconf.h)
KCONFIG_PATH = $(abspath tools/kconfig)
MCONF = $(KCONFIG_PATH)/build/mconf
CONF  = $(KCONFIG_PATH)/build/conf
-include $(KCONFIG_CONFIG)

# 编译环境&库、头文件配置
VERILATOR = verilator
INC_PATH = $(abspath ./include)
GEN_INC_PATH = $(abspath ./include/generated)
LIBCAPSTONE = $(NEMU_HOME)/tools/capstone/repo/libcapstone.so.5
SDL2_CFLAGS := $(shell sdl2-config --cflags)
SDL2_LDFLAGS := $(shell sdl2-config --libs)

# Verilator编译参数
VERILATOR_CFLAGS += -MMD --build -cc \
				-O3 --x-assign fast --x-initial fast --noassert \
				--public-flat-rw
VERILATOR_CFLAGS += -I$(abspath ./vsrc)
VERILATOR_LDFLAGS += -lreadline -ldl                #ldl for dlopen
VERILATOR_CFLAGS += -j $(shell nproc)
VERILATOR_CFLAGS += -CFLAGS -I$(INC_PATH)
VERILATOR_CFLAGS += -CFLAGS -I$(GEN_INC_PATH)
VERILATOR_CFLAGS += -CFLAGS -I$(NEMU_HOME)/tools/capstone/repo/include
VERILATOR_CFLAGS += -CFLAGS -include -CFLAGS $(AUTOCONF_H)
VERILATOR_CFLAGS += -CFLAGS "$(SDL2_CFLAGS)"

# FST波形追踪 (Kconfig CONFIG_FST_WAVE)
ifeq ($(CONFIG_FST_WAVE), y)
VERILATOR_CFLAGS += --trace-fst
VERILATOR_CFLAGS += -CFLAGS -I/home/lz/verilator/include/gtkwave
VERILATOR_CFLAGS += -LDFLAGS "-llz4"
MY_LDFLAGS += -llz4 -L/home/lz/oss-cad-suite/lib
endif

# Yosys综合模式 (Kconfig CONFIG_YOSYS)
ifeq ($(CONFIG_YOSYS), y)
VERILATOR_CFLAGS += -DYOSYS
endif

MY_LDFLAGS += -lreadline -ldl $(SDL2_LDFLAGS)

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

menuconfig:
	@$(MAKE) -s -C $(KCONFIG_PATH) mconf NAME=mconf
	$(MCONF) Kconfig

coremark:
	@$(MAKE) -C $(COREMARK_DIR) ARCH=riscv32e-npc run 
	
microbench:
	@$(MAKE) -C $(MICROBENCH_DIR) ARCH=riscv32e-npc mainargs=train run

typing-game:
	@$(MAKE) -C $(TYPING_GAME_DIR) ARCH=riscv32e-npc run

RTT:
	@$(MAKE) -C $(RTT_DIR) ARCH=riscv32e-npc run

YOSYS_STA := $(abspath ../yosys-sta)
SYN_VSRCS := $(filter-out %/InstBundle.v, $(VSRCS))

sta:
	export CLK_FREQ_MHZ=$(or $(CLK_FREQ_MHZ),100); \
	mkdir -p $(BUILD_DIR)/sta; \
	printf 'verilog_defines -D YOSYS\ntcl %s top icsprout55 "%s" %s\n' \
	    "$(YOSYS_STA)/scripts/yosys.tcl" \
	    "$(SYN_VSRCS)" \
	    "$(abspath $(BUILD_DIR))/sta/top.netlist.v" | yosys -g -l $(BUILD_DIR)/sta/yosys.log -s - && \
	cd $(YOSYS_STA) && ./bin/iEDA -script scripts/sta.tcl \
	    $(YOSYS_STA)/scripts/default.sdc \
	    $(abspath $(BUILD_DIR))/sta/top.netlist.v \
	    top icsprout55 2>&1 | tee $(abspath $(BUILD_DIR))/sta/sta.log

run: $(BIN)
	@$(BIN) $(ARGS)

sim: run
	$(call git_commit, "sim RTL")
	@echo "LiZhe zui suai!"

clean:
	rm -rf $(BUILD_DIR)
	rm -rf $(abspath ./include/generated)

.PHONY: default run wave sim clean lint menuconfig coremark microbench typing-game RTT
