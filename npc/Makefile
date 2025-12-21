TOPNAME = top

VERILATOR = verilator
VERILATOR_CFLAGS += -MMD --build -cc \
				-O3 --x-assign fast --x-initial fast --noassert \
				--trace \
				--public-flat-rw 

BUILD_DIR = ./build
OBJ_DIR = $(BUILD_DIR)/obj_dir
BIN = $(BUILD_DIR)/$(TOPNAME)

# 源文件：Verilog 和 C/C++
VSRCS = $(shell find $(abspath ./vsrc) -name "*.v")
CSRCS = $(shell find $(abspath ./csrc) -name "*.c" -o -name "*.cc" -o -name "*.cpp")

# 确保 build 目录存在
$(shell mkdir -p $(BUILD_DIR))

# 默认目标
default: $(BIN)

# 构建可执行文件
$(BIN): $(VSRCS) $(CSRCS)
	@rm -rf $(OBJ_DIR)
	$(VERILATOR) $(VERILATOR_CFLAGS) \
		--top-module $(TOPNAME) \
		$(VSRCS) $(CSRCS) \
		--Mdir $(OBJ_DIR) \
		--exe -o $(abspath $@)

# 运行仿真
run: $(BIN)
	@$^

# 运行仿真并生成波形
wave: $(BIN)
	@$^

# sim 
sim: run
	$(call git_commit, "sim RTL") # DO NOT REMOVE THIS LINE!!!
	@echo "LiZhe zui suai!"

lint:
	verilator --lint-only \
		--top-module top \
		$(VSRCS)

# 清理
clean:
	rm -rf $(BUILD_DIR)

.PHONY: default run wave sim clean