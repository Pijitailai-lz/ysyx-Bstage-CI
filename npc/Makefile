# ============================================================================
# NPC / ysyxSoC 仿真
#
#   make menuconfig   选择仿真目标(riscv32e-npc / ysyxSoC) 以及各自的选项
#   make              编译出 build/ysyx_25110284 或 build/ysyxSoCFull
#   make run ARGS=... 直接跑仿真
#   make hello        编译并运行 AM 的 hello
#   make riscv-test   运行 riscv-tests-am 的 RV32E 测试
#   make branchsim    运行静态分支预测性能模拟器
#   make syn / sta    Yosys 综合 / 时序分析
#   make clean
#
# 两个目标各有一套独立的测试台, 由 Kconfig 的 TARGET_* 切换:
#   csrc/      NPC 独立仿真 (顶层 ysyx_25110284, 有 difftest/trace)
#   csrc_soc/  SoC 仿真     (顶层 ysyxSoCFull, Flash XIP 启动)
# ============================================================================

.DEFAULT_GOAL := default

# ---------------------------------------------------------------- Kconfig ---
KCONFIG_CONFIG = $(abspath .config)
AUTOCONF_H     = $(abspath include/generated/autoconf.h)
KCONFIG_PATH   = $(abspath tools/kconfig)
MCONF          = $(KCONFIG_PATH)/build/mconf
CONF           = $(KCONFIG_PATH)/build/conf
-include $(KCONFIG_CONFIG)

# ------------------------------------------------------------ 目录与工具 ---
BUILD_DIR     = ./build
YSYX_HOME    ?= $(abspath $(CURDIR)/..)
YSYXSOC_PERIP := $(YSYX_HOME)/ysyxSoC/perip
YSYXSOC_FULL  := $(YSYX_HOME)/ysyxSoC/build/ysyxSoCFull.v
YOSYS_STA     := $(YSYX_HOME)/yosys-sta
YOSYS_STA_COMPAT := $(abspath ./scripts/yosys-sta)
YOSYS_INCLUDE_DIRS := $(abspath ./vsrc)
CLK_FREQ_MHZ  ?= 1000
YOSYS_DEFINES ?= SOC_TARGET YOSYS

VERILATOR     = verilator
GEN_INC_PATH  = $(abspath ./include/generated)    # autoconf.h 在这儿
LIBCAPSTONE   = $(NEMU_HOME)/tools/capstone/repo/libcapstone.so.5
SDL2_CFLAGS  := $(shell sdl2-config --cflags)
SDL2_LDFLAGS := $(shell sdl2-config --libs)
NVBOARD_HOME ?= $(YSYX_HOME)/nvboard

HELLO_DIR       := $(YSYX_HOME)/am-kernels/kernels/hello
COREMARK_DIR    := $(YSYX_HOME)/am-kernels/benchmarks/coremark
MICROBENCH_DIR  := $(YSYX_HOME)/am-kernels/benchmarks/microbench
RISCV_TEST_DIR  := $(YSYX_HOME)/riscv-tests-am
TYPING_GAME_DIR := $(YSYX_HOME)/am-kernels/kernels/typing-game
RTT_DIR         := $(YSYX_HOME)/rt-thread-am/bsp/abstract-machine
CACHESIM_DIR    := ./sim/cachesim
CACHESIM_ARGS   ?=
BRANCHSIM_DIR   := ./sim/branchsim
BRANCHSIM_ARGS  ?=
PERF_MAINARGS   ?= train
PERF_STA_FREQ   ?= 1000
PERF_DIR        := $(abspath ./build/perf)
PERF_RAW        := $(PERF_DIR)/.microbench-$(PERF_MAINARGS).tmp
PERF_SUMMARY    := $(PERF_DIR)/microbench-$(PERF_MAINARGS)-summary.txt
PERF_STA_DIR    := $(PERF_DIR)/sta/ysyx_25110284-$(PERF_STA_FREQ)MHz
PERF_STA_RPT    := $(PERF_STA_DIR)/ysyx_25110284.rpt
PERF_SYNTH_STAT := $(PERF_STA_DIR)/synth_stat.txt

# ------------------------------------------------- 按 Kconfig 切换目标 ---
# CPU 自身的 RTL (两个目标都要)
NPC_VSRCS = $(shell find $(abspath ./vsrc) -type f -name "*.v")

ifeq ($(CONFIG_TARGET_SOC), y)
  TOPNAME    = ysyxSoCFull
  AM_ARCH    = riscv32e-ysyxsoc
  TARGET_DEF = -DSOC_TARGET
  VSRCS      = $(shell find $(YSYXSOC_PERIP) -type f -name "*.v") \
               $(YSYXSOC_FULL) \
               $(NPC_VSRCS)
  TARGET_INC = -I$(YSYXSOC_PERIP)/uart16550/rtl \
               -I$(YSYXSOC_PERIP)/spi/rtl \
               -I$(abspath ./vsrc)
  CSRCS      = $(shell find $(abspath ./csrc_soc) -name "*.cpp")
  SIM_INC    = -I$(abspath ./csrc_soc)
  OBJ_DIR    = $(BUILD_DIR)/obj_dir_soc
else
  TOPNAME    = ysyx_25110284
  AM_ARCH    = riscv32e-npc
  TARGET_DEF = -DNPC_TARGET
  VSRCS      = $(NPC_VSRCS)
  TARGET_INC = -I$(abspath ./vsrc)
  CSRCS      = $(shell find $(abspath ./csrc) -name "*.cpp")
  SIM_INC    = -I$(abspath ./csrc)
  OBJ_DIR    = $(BUILD_DIR)/obj_dir
endif

BIN = $(BUILD_DIR)/$(TOPNAME)

# --------------------------------------------------------- Verilator 参数 ---
VERILATOR_CFLAGS += -MMD --build -cc \
                    -O3 --x-assign fast --x-initial fast --noassert \
                    --public-flat-rw \
                    --timescale "1ns/1ns" \
                    --no-timing \
                    -j $(shell nproc)

# 每次 $write/$display 之后 fflush, 否则没有换行的输出会卡在 stdio 缓冲区里
VERILATOR_CFLAGS += --autoflush
# 把 autoconf.h 并进预编译头(不是用 -include, 避免和 verilator 自带的 PCH 抢位置)
# 这样两个目标的 C++ 测试台都能用 Kconfig 宏 (CONFIG_*)
VERILATOR_CFLAGS += --compiler-include $(AUTOCONF_H)

VERILATOR_CFLAGS += $(TARGET_DEF)
VERILATOR_CFLAGS += $(TARGET_INC)
VERILATOR_CFLAGS += -CFLAGS $(SIM_INC)
VERILATOR_CFLAGS += -CFLAGS -I$(GEN_INC_PATH)
VERILATOR_CFLAGS += -CFLAGS -I$(NEMU_HOME)/tools/capstone/repo/include
VERILATOR_CFLAGS += -CFLAGS "$(SDL2_CFLAGS)"

MY_LDFLAGS += -lreadline -ldl

ifeq ($(CONFIG_SOC_NVBOARD), y)
include $(NVBOARD_HOME)/scripts/nvboard.mk
VERILATOR_CFLAGS += -CFLAGS -I$(NVBOARD_USR_INC)
MY_LDFLAGS += $(NVBOARD_ARCHIVE) -lSDL2_image -lSDL2_ttf
NVBOARD_DEP = $(NVBOARD_ARCHIVE)
endif

MY_LDFLAGS += $(SDL2_LDFLAGS)

# FST 波形 (NPC 侧)
ifeq ($(CONFIG_FST_WAVE), y)
VERILATOR_CFLAGS += --trace-fst
MY_LDFLAGS += -llz4
endif

# Yosys 综合模式
ifeq ($(CONFIG_YOSYS), y)
VERILATOR_CFLAGS += -DYOSYS
endif

# ------------------------------------------------------------- 构建规则 ---
$(shell mkdir -p $(BUILD_DIR))

default: $(BIN)

$(BIN): $(VSRCS) $(CSRCS) $(LIBCAPSTONE) $(AUTOCONF_H) $(NVBOARD_DEP)
	$(VERILATOR) $(VERILATOR_CFLAGS) \
		--top-module $(TOPNAME) \
		$(VSRCS) $(CSRCS) \
		--Mdir $(OBJ_DIR) \
		--exe -o $(abspath $@) \
		-LDFLAGS "$(MY_LDFLAGS)"

$(LIBCAPSTONE):
	$(MAKE) -C $(NEMU_HOME)/tools/capstone

# ----------------------------------------------------------- Kconfig 规则 ---
# 依赖里带上 Kconfig: 改了菜单也要重新生成 autoconf.h
$(AUTOCONF_H): $(KCONFIG_CONFIG) Kconfig
	@mkdir -p $(dir $@)
	@$(MAKE) -s -C $(KCONFIG_PATH) conf NAME=conf
	$(CONF) --syncconfig Kconfig

menuconfig:
	@$(MAKE) -s -C $(KCONFIG_PATH) mconf NAME=mconf
	$(MCONF) Kconfig

# ------------------------------------------------------------- 运行目标 ---

run: $(BIN)
	@$(BIN) $(ARGS)

hello:
	@$(MAKE) -C $(HELLO_DIR) ARCH=$(AM_ARCH) run mainargs=test

coremark:
	@$(MAKE) -C $(COREMARK_DIR) ARCH=$(AM_ARCH) run

microbench:
	@$(MAKE) -C $(MICROBENCH_DIR) ARCH=$(AM_ARCH) mainargs=test run

riscv-test:
	@$(MAKE) -C $(RISCV_TEST_DIR) ARCH=$(AM_ARCH) TEST_ISA=i run

typing-game:
	@$(MAKE) -C $(TYPING_GAME_DIR) ARCH=$(AM_ARCH) run

cachesim:
	@$(MAKE) -C $(CACHESIM_DIR) dse

branchsim:
	@$(MAKE) -C $(BRANCHSIM_DIR)
	@NPC_HOME=$(abspath .) $(BRANCHSIM_DIR)/branchsim $(BRANCHSIM_ARGS)

RTT:
	@$(MAKE) -C $(RTT_DIR) ARCH=$(AM_ARCH) run

perf: $(BIN)
	@test "$(CONFIG_TARGET_SOC)" = "y" || \
	    (echo "make perf requires CONFIG_TARGET_SOC=y"; exit 1)
	@test "$(CONFIG_SOC_BATCH)" = "y" || \
	    (echo "make perf requires CONFIG_SOC_BATCH=y"; exit 1)
	@test "$(CONFIG_SOC_STATISTICS)" = "y" || \
	    (echo "make perf requires CONFIG_SOC_STATISTICS=y"; exit 1)
	@mkdir -p $(PERF_DIR)
	@$(MAKE) -C $(MICROBENCH_DIR) ARCH=$(AM_ARCH) \
	    mainargs=$(PERF_MAINARGS) insert-arg
	@{ \
	    echo "commit  = $$(git -C $(YSYX_HOME) rev-parse --short=12 HEAD 2>/dev/null || echo unknown)"; \
	    echo "tree    = $$(git -C $(YSYX_HOME) status --porcelain --untracked-files=normal -- npc ysyxSoC abstract-machine am-kernels | sed -n '1p' | grep -q . && echo dirty || echo clean)"; \
	    echo "target  = $(TOPNAME)"; \
	    echo "config  = SOC_BATCH=$(CONFIG_SOC_BATCH) SOC_STATISTICS=$(CONFIG_SOC_STATISTICS)"; \
	    echo "apb     = $$(sed -n '2,4p' $(YSYXSOC_PERIP)/amba/apb_delayer.v | tr -s ' ' | tr '\n' ' ')"; \
	    echo "bench   = microbench"; \
	    echo "mainargs= $(PERF_MAINARGS)"; \
	    echo; \
	} > $(PERF_RAW)
	@echo "running microbench $(PERF_MAINARGS)..."
	$(BIN) $(MICROBENCH_DIR)/build/microbench-$(AM_ARCH).bin \
	    $(MICROBENCH_DIR)/build/microbench-$(AM_ARCH).elf \
	    --diff $(NEMU_HOME)/build/riscv32-nemu-interpreter-so \
	    2>&1 | tee -a $(PERF_RAW)
	@grep -q "HIT GOOD TRAP" $(PERF_RAW) || \
	    (echo "simulation did not reach HIT GOOD TRAP"; exit 1)
	@echo "simulation finished"
	@mkdir -p $(PERF_DIR)/sta
	YSYX_YOSYS_SCRIPT_DIR=$(YOSYS_STA)/scripts \
	VERILOG_INCLUDE_DIRS="$(YOSYS_INCLUDE_DIRS)" \
	VERILOG_DEFINES="$(YOSYS_DEFINES)" \
	$(MAKE) -C $(YOSYS_STA) sta \
	    DESIGN=ysyx_25110284 \
	    RTL_FILES="$(NPC_VSRCS)" \
	    SCRIPT_DIR=$(YOSYS_STA_COMPAT) \
	    SDC_FILE=$(YOSYS_STA)/scripts/default.sdc \
	    CLK_FREQ_MHZ=$(PERF_STA_FREQ) \
	    CLK_PORT_NAME=clock \
	    O=$(PERF_DIR)/sta
	@echo "STA reports: $(PERF_DIR)/sta/ysyx_25110284-$(PERF_STA_FREQ)MHz"
	@test -s $(PERF_RAW) || \
	    (echo "missing simulation output: $(PERF_RAW)"; exit 1)
	@test -s $(PERF_STA_RPT) || \
	    (echo "missing STA report: $(PERF_STA_RPT)"; exit 1)
	@sed -n '/总体统计/,$$p' $(PERF_RAW) | \
	    sed -E 's/\x1B\[[0-9;]*[mK]//g; s/^\[statistics\][[:space:]]*//' \
	    > $(PERF_SUMMARY)
	@{ \
	    fmax=$$(awk -F'|' \
	      '/core_clock/ && $$4 ~ /(max|min)/ && $$9 ~ /[0-9]/ { \
	         v=$$9; gsub(/[[:space:]]/, "", v); \
	         if (v + 0 > 0 && (min == 0 || v + 0 < min)) min=v + 0; \
	       } \
	       END { printf "%.3f", min }' $(PERF_STA_RPT)); \
	    area=$$(awk '/Chip area for module/ { area=$$NF } \
	      END { printf "%.3f", area }' $(PERF_SYNTH_STAT)); \
	    printf '\n综合与主频统计\n'; \
	    printf '+--------------+------------+-----------+\n'; \
	    printf '| 指标         | 数值       | 单位      |\n'; \
	    printf '+--------------+------------+-----------+\n'; \
	    printf '| 综合目标频率 | %-10s | MHz       |\n' "$(PERF_STA_FREQ)"; \
	    printf '| 端点频率     | %-10s | MHz       |\n' "$$fmax"; \
	    printf '| 综合面积     | %-10s | cell area |\n' "$$area"; \
	    printf '+--------------+------------+-----------+\n'; \
	} >> $(PERF_SUMMARY)
	@cat $(PERF_SUMMARY)
	@echo "performance summary: $(PERF_SUMMARY)"
	@rm -f $(PERF_RAW)

sim: run
	$(call git_commit, "sim RTL")
	@echo "LiZhe zui suai!"

# ------------------------------------------------------------- 综合目标 ---
# 面积和时序评估对象固定为 CPU 核，不随 Kconfig 的仿真目标切换。
SYN_VSRCS  := $(NPC_VSRCS)
SYN_TOPNAME := ysyx_25110284

syn:
	YSYX_YOSYS_SCRIPT_DIR=$(YOSYS_STA)/scripts \
	VERILOG_INCLUDE_DIRS="$(YOSYS_INCLUDE_DIRS)" \
	VERILOG_DEFINES="$(YOSYS_DEFINES)" \
	$(MAKE) -C $(YOSYS_STA) syn \
	    DESIGN=$(SYN_TOPNAME) RTL_FILES="$(SYN_VSRCS)" \
	    SCRIPT_DIR=$(YOSYS_STA_COMPAT) \
	    SDC_FILE=$(YOSYS_STA)/scripts/default.sdc \
	    CLK_FREQ_MHZ=$(CLK_FREQ_MHZ) \
	    CLK_PORT_NAME=clock \
	    O=$(abspath ./build)

sta:
	YSYX_YOSYS_SCRIPT_DIR=$(YOSYS_STA)/scripts \
	VERILOG_INCLUDE_DIRS="$(YOSYS_INCLUDE_DIRS)" \
	VERILOG_DEFINES="$(YOSYS_DEFINES)" \
	$(MAKE) -C $(YOSYS_STA) sta \
	    DESIGN=$(SYN_TOPNAME) RTL_FILES="$(SYN_VSRCS)" \
	    SCRIPT_DIR=$(YOSYS_STA_COMPAT) \
	    SDC_FILE=$(YOSYS_STA)/scripts/default.sdc \
	    CLK_FREQ_MHZ=$(CLK_FREQ_MHZ) \
	    CLK_PORT_NAME=clock \
	    O=$(abspath ./build)

# ------------------------------------------------------------------ 清理 ---
clean:
	rm -rf $(BUILD_DIR)
	rm -rf $(abspath ./include/generated)

.PHONY: default run sim clean menuconfig hello coremark microbench riscv-test typing-game cachesim branchsim RTT syn sta perf

include $(YSYX_HOME)/Makefile
