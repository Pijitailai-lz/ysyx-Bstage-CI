TOPNAME = top
BUILD_DIR = ./build
OBJ_DIR = $(BUILD_DIR)/obj_dir
BIN = $(BUILD_DIR)/$(TOPNAME)
VERILATOR = verilator
INC_PATH = $(abspath ./include)
# 编译选项
VERILATOR_CFLAGS += -MMD --build -cc \
				-O3 --x-assign fast --x-initial fast --noassert \
				--trace \
				--public-flat-rw
VERILATOR_LDFLAGS += -lreadline
VERILATOR_CFLAGS += -CFLAGS -I$(INC_PATH)
# 源文件
VSRCS = $(shell find $(abspath ./vsrc) -name "*.v")
CSRCS = $(shell find $(abspath ./csrc) -name "*.c" -o -name "*.cc" -o -name "*.cpp")

$(shell mkdir -p $(BUILD_DIR))

default: $(BIN)

$(BIN): $(VSRCS) $(CSRCS)
	@rm -rf $(OBJ_DIR)
	$(VERILATOR) $(VERILATOR_CFLAGS) \
		-LDFLAGS "$(VERILATOR_LDFLAGS)" \
		--top-module $(TOPNAME) \
		$(VSRCS) $(CSRCS) \
		--Mdir $(OBJ_DIR) \
		--exe -o $(abspath $@)

# 这样你可以运行：make run ARGS=xxx.bin
run: $(BIN)
	@$(BIN) $(ARGS)

sim: run
	$(call git_commit, "sim RTL")
	@echo "LiZhe zui suai!"

clean:
	rm -rf $(BUILD_DIR)

.PHONY: default run wave sim clean lint