# main:
KCONFIG_CONFIG = $(abspath .config)
AUTOCONF_H = $(abspath include/generated/autoconf.h)
KCONFIG_PATH = $(abspath tools/kconfig)
MCONF = $(KCONFIG_PATH)/build/mconf
CONF  = $(KCONFIG_PATH)/build/conf
-include $(KCONFIG_CONFIG)

BUILD_DIR = ./build
YSYX_HOME ?= $(abspath $(CURDIR)/..)
YSYXSOC_PERIP := $(YSYX_HOME)/ysyxSoC/perip
YSYXSOC_FULL := $(YSYX_HOME)/ysyxSoC/build/ysyxSoCFull.v

# 按 Kconfig 的仿真目标切换: 顶层模块 / RTL 源文件 / C++ 测试台
#   CONFIG_TARGET_SOC=y -> ysyxSoC;  否则 -> riscv32e-npc(默认)
# 两个目标各用一套独立测试台, 互不干扰:
#   csrc_soc/  : SoC 仿真(顶层 ysyxSoCFull, 只能看 UART 输出)
#   csrc/      : NPC 独立仿真(顶层 ysyx_25110284, 有 difftest/trace)
# CPU/NPC 自身的 RTL(两个目标都需要)
NPC_VSRCS = $(shell find $(abspath ./vsrc) -type f -name "*.v")

ifeq ($(CONFIG_TARGET_SOC), y)
  TOPNAME    = ysyxSoCFull
  VSRCS      = $(shell find $(YSYXSOC_PERIP) -type f -name "*.v")
  VSRCS     += $(YSYXSOC_FULL)
  VSRCS     += $(NPC_VSRCS)
  TARGET_INC = -I$(abspath $(YSYXSOC_PERIP)/uart16550/rtl) \
               -I$(abspath $(YSYXSOC_PERIP)/spi/rtl) \
               -I$(abspath ./vsrc)
  TARGET_DEF = -DSOC_TARGET
  CSRCS      = $(shell find $(abspath ./csrc_soc) -name "*.c" -o -name "*.cc" -o -name "*.cpp")
  SIM_INC    = -I$(abspath ./csrc_soc)
  OBJ_DIR    = $(BUILD_DIR)/obj_dir_soc
else
  TOPNAME    = ysyx_25110284
  VSRCS      = $(NPC_VSRCS)
  TARGET_INC = -I$(abspath ./vsrc)
  TARGET_DEF = -DNPC_TARGET
  CSRCS      = $(shell find $(abspath ./csrc) -name "*.c" -o -name "*.cc" -o -name "*.cpp")
  SIM_INC    = -I$(abspath ./csrc)
  OBJ_DIR    = $(BUILD_DIR)/obj_dir
endif

BIN = $(BUILD_DIR)/$(TOPNAME)
HELLO_DIR := $(YSYX_HOME)/am-kernels/kernels/hello
COREMARK_DIR := $(YSYX_HOME)/am-kernels/benchmarks/coremark
MICROBENCH_DIR := $(YSYX_HOME)/am-kernels/benchmarks/microbench
TYPING_GAME_DIR := $(YSYX_HOME)/am-kernels/kernels/typing-game
RTT_DIR := $(YSYX_HOME)/rt-thread-am/bsp/abstract-machine
YOSYS_STA := $(abspath ../yosys-sta)
SYN_VSRCS := $(VSRCS)
default: $(BIN)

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
				--public-flat-rw \
				--timescale "1ns/1ns" \
				--no-timing
# 每次 $write/$display 之后 fflush; 否则没有换行的输出会卡在 stdio 缓冲区里
VERILATOR_CFLAGS += --autoflush
VERILATOR_CFLAGS += $(TARGET_DEF)
VERILATOR_CFLAGS += $(TARGET_INC)
VERILATOR_LDFLAGS += -lreadline -ldl                #ldl for dlopen
VERILATOR_CFLAGS += -j $(shell nproc)
VERILATOR_CFLAGS += -CFLAGS $(SIM_INC)
VERILATOR_CFLAGS += -CFLAGS -I$(NEMU_HOME)/tools/capstone/repo/include
VERILATOR_CFLAGS += -CFLAGS "$(SDL2_CFLAGS)"

# Kconfig 生成的头文件只有 NPC 侧测试台用NPC得上 (csrc/ 里用到 CONFIG_ITRACE 等宏)。
ifeq ($(CONFIG_TARGET_NPC), y)
VERILATOR_CFLAGS += -CFLAGS -I$(INC_PATH)
VERILATOR_CFLAGS += -CFLAGS -I$(GEN_INC_PATH)
VERILATOR_CFLAGS += -CFLAGS -include -CFLAGS $(AUTOCONF_H)
endif

# FST波形追踪 (Kconfig CONFIG_FST_WAVE)
ifeq ($(CONFIG_FST_WAVE), y)
VERILATOR_CFLAGS += --trace-fst
MY_LDFLAGS += -llz4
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

hello:
	@$(MAKE) -C $(HELLO_DIR) ARCH=riscv32e-npc run mainargs=test

syn:
	$(MAKE) -C $(YOSYS_STA) syn \
	    DESIGN=$(TOPNAME) RTL_FILES="$(SYN_VSRCS)" \
	    SDC_FILE=$(YOSYS_STA)/scripts/default.sdc \
	    CLK_FREQ_MHZ=100 \
	    CLK_PORT_NAME=clock \
	    O=$(abspath ./build)
		
sta:
	$(MAKE) -C $(YOSYS_STA) sta \
	    DESIGN=$(TOPNAME) RTL_FILES="$(SYN_VSRCS)" \
	    SDC_FILE=$(YOSYS_STA)/scripts/default.sdc \
	    CLK_FREQ_MHZ=100 \
	    CLK_PORT_NAME=clock \
	    O=$(abspath ./build)

run: $(BIN)
	@$(BIN) $(ARGS)

sim: run
	$(call git_commit, "sim RTL")
	@echo "LiZhe zui suai!"

clean:
	rm -rf $(BUILD_DIR)
	rm -rf $(abspath ./include/generated)

.PHONY: default run wave sim clean lint menuconfig coremark microbench typing-game RTT
