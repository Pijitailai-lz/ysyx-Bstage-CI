TOPNAME = top
BUILD_DIR = ./build
OBJ_DIR = $(BUILD_DIR)/obj_dir
BIN = $(BUILD_DIR)/$(TOPNAME)

# 1. 【关键】把 default 放到最前面，确保 make 默认编译整个项目
default: $(BIN)

VERILATOR = verilator
INC_PATH = $(abspath ./include)
LIBCAPSTONE = $(NEMU_HOME)/tools/capstone/repo/libcapstone.so.5

# 编译选项
VERILATOR_CFLAGS += -MMD --build -cc \
				-O3 --x-assign fast --x-initial fast --noassert \
				--trace \
				--public-flat-rw
VERILATOR_LDFLAGS += -lreadline -ldl
VERILATOR_CFLAGS += -CFLAGS -I$(INC_PATH)
VERILATOR_CFLAGS += -CFLAGS -I$(NEMU_HOME)/tools/capstone/repo/include

# 源文件
VSRCS = $(shell find $(abspath ./vsrc) -name "*.v")
CSRCS = $(shell find $(abspath ./csrc) -name "*.c" -o -name "*.cc" -o -name "*.cpp")

# 2. 【依赖】让 BIN 显式依赖库文件，这样库没好会先去编库
$(BIN): $(VSRCS) $(CSRCS) $(LIBCAPSTONE)
	@rm -rf $(OBJ_DIR)
	$(VERILATOR) $(VERILATOR_CFLAGS) \
		--top-module $(TOPNAME) \
		$(VSRCS) $(CSRCS) \
		--Mdir $(OBJ_DIR) \
		--exe -o $(abspath $@) \
		-LDFLAGS "-lreadline -ldl"

# 3. Capstone 的自动编译逻辑
$(LIBCAPSTONE):
	$(MAKE) -C $(NEMU_HOME)/tools/capstone

$(shell mkdir -p $(BUILD_DIR))

# 运行逻辑
run: $(BIN)
	@$(BIN) $(ARGS)

sim: run
	$(call git_commit, "sim RTL")
	@echo "LiZhe zui suai!"

clean:
	rm -rf $(BUILD_DIR)

.PHONY: default run wave sim clean lint