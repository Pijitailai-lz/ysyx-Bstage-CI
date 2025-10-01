TOPNAME = top
NXDC_FILES = constr/top.nxdc
INC_PATH ?=

VERILATOR = verilator
VERILATOR_CFLAGS += -MMD --build -cc  \
				-O3 --x-assign fast --x-initial fast --noassert

# 仿真相关配置
SIM_BUILD_DIR = $(BUILD_DIR)/sim
SIM_BIN = $(SIM_BUILD_DIR)/$(TOPNAME)_sim

BUILD_DIR = ./build
OBJ_DIR = $(BUILD_DIR)/obj_dir
BIN = $(BUILD_DIR)/$(TOPNAME)

default: $(BIN)

$(shell mkdir -p $(BUILD_DIR) $(SIM_BUILD_DIR))

# constraint file
SRC_AUTO_BIND = $(abspath $(BUILD_DIR)/auto_bind.cpp)
$(SRC_AUTO_BIND): $(NXDC_FILES)
	python3 $(NVBOARD_HOME)/scripts/auto_pin_bind.py $^ $@

# project source
VSRCS = $(shell find $(abspath ./vsrc) -name "*.v")
CSRCS = $(shell find $(abspath ./csrc) -name "*.c" -or -name "*.cc" -or -name "*.cpp")
CSRCS += $(SRC_AUTO_BIND)

# 仿真专用源文件（如果有）
SIM_VSRCS = $(shell find $(abspath ./vsrc/sim) -name "*.v" 2>/dev/null)
SIM_CSRCS = $(shell find $(abspath ./csrc/sim) -name "*.c" -or -name "*.cc" -or -name "*.cpp" 2>/dev/null)

# rules for NVBoard
include $(NVBOARD_HOME)/scripts/nvboard.mk

# rules for verilator
INCFLAGS = $(addprefix -I, $(INC_PATH))
CXXFLAGS += $(INCFLAGS) -DTOP_NAME="\"V$(TOPNAME)\""
SIM_CXXFLAGS += $(CXXFLAGS) -DSIMULATION  # 仿真模式宏定义

$(BIN): $(VSRCS) $(CSRCS) $(NVBOARD_ARCHIVE)
	@rm -rf $(OBJ_DIR)
	$(VERILATOR) $(VERILATOR_CFLAGS) \
		--top-module $(TOPNAME) $^ \
		$(addprefix -CFLAGS , $(CXXFLAGS)) $(addprefix -LDFLAGS , $(LDFLAGS)) \
		--Mdir $(OBJ_DIR) --exe -o $(abspath $(BIN))

# 仿真目标构建规则
$(SIM_BIN): $(VSRCS) $(SIM_VSRCS) $(CSRCS) $(SIM_CSRCS) $(NVBOARD_ARCHIVE)
	@rm -rf $(SIM_BUILD_DIR)/obj_dir
	$(VERILATOR) $(VERILATOR_CFLAGS) \
		--top-module $(TOPNAME) $^ \
		$(addprefix -CFLAGS , $(SIM_CXXFLAGS)) $(addprefix -LDFLAGS , $(LDFLAGS)) \
		--Mdir $(SIM_BUILD_DIR)/obj_dir --exe -o $(abspath $(SIM_BIN))

# 合并第二个Makefile的目标
all: default

# 仿真目标，保留Git追踪命令
sim: $(SIM_BIN)
	$(call git_commit, "sim RTL") # DO NOT REMOVE THIS LINE!!!
	@echo "Starting simulation..."
	$(SIM_BIN)  # 执行仿真
	@echo "Simulation completed. Check simulation results in $(SIM_BUILD_DIR)"

run: $(BIN)
	@$^

clean:
	rm -rf $(BUILD_DIR)

# 保留外部Makefile包含
include ../Makefile

.PHONY: default all clean run sim

