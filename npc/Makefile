TOPNAME = top
BUILD_DIR = ./build
OBJ_DIR = $(BUILD_DIR)/obj_dir
BIN = $(BUILD_DIR)/$(TOPNAME)

# --- Kconfig 配置路径 ---
KCONFIG_CONFIG = $(abspath .config)
# 宏定义头文件存放位置
AUTOCONF_H = $(abspath include/generated/autoconf.h)
# 工具路径（指向你刚刚拷贝的目录）
KCONFIG_PATH = $(abspath tools/kconfig)
MCONF = $(KCONFIG_PATH)/build/mconf
CONF  = $(KCONFIG_PATH)/build/conf

# 引入 .config，这样 Makefile 也能根据配置切换功能（如更改编译选项）
-include $(KCONFIG_CONFIG)

default: $(BIN)

VERILATOR = verilator
INC_PATH = $(abspath ./include)
# 增加一个搜索路径指向生成的头文件目录
GEN_INC_PATH = $(abspath ./include/generated)
LIBCAPSTONE = $(NEMU_HOME)/tools/capstone/repo/libcapstone.so.5

# 编译选项
VERILATOR_CFLAGS += -MMD --build -cc \
				-O3 --x-assign fast --x-initial fast --noassert \
				--trace \
				--public-flat-rw
VERILATOR_LDFLAGS += -lreadline -ldl
VERILATOR_CFLAGS += -CFLAGS -I$(INC_PATH)
VERILATOR_CFLAGS += -CFLAGS -I$(GEN_INC_PATH)
VERILATOR_CFLAGS += -CFLAGS -I$(NEMU_HOME)/tools/capstone/repo/include

# 核心修改：让编译器自动包含生成的配置头文件，无需在 .cpp 里手动 #include
VERILATOR_CFLAGS += -CFLAGS -include -CFLAGS $(AUTOCONF_H)

# 源文件
VSRCS = $(shell find $(abspath ./vsrc) -name "*.v")
CSRCS = $(shell find $(abspath ./csrc) -name "*.c" -o -name "*.cc" -o -name "*.cpp")

# --- Kconfig 目标 ---

# 运行菜单配置：显式传递 NAME=mconf 触发 NEMU 脚本中的 mconf 编译分支
menuconfig:
	@$(MAKE) -s -C $(KCONFIG_PATH) mconf NAME=mconf
	$(MCONF) Kconfig

# 生成 autoconf.h：显式传递 NAME=conf
# 生成 autoconf.h：显式传递 NAME=conf
$(AUTOCONF_H): $(KCONFIG_CONFIG)
	@mkdir -p $(dir $@)
	@$(MAKE) -s -C $(KCONFIG_PATH) conf NAME=conf
	$(CONF) --syncconfig Kconfig

# --- 编译目标 ---

# 确保编译二进制前，配置头文件已经生成
$(BIN): $(VSRCS) $(CSRCS) $(LIBCAPSTONE) $(AUTOCONF_H)
	@rm -rf $(OBJ_DIR)
	$(VERILATOR) $(VERILATOR_CFLAGS) \
		--top-module $(TOPNAME) \
		$(VSRCS) $(CSRCS) \
		--Mdir $(OBJ_DIR) \
		--exe -o $(abspath $@) \
		-LDFLAGS "-lreadline -ldl"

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
